#!/usr/bin/env python3
"""Run the headless suites and optionally prove that targeted mutations fail."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_GODOT = Path.home() / "Applications/Godot.app/Contents/MacOS/Godot"
GODOT = os.environ.get("GODOT_BIN") or shutil.which("godot") or str(DEFAULT_GODOT)
SUITES = ("rules", "match", "art", "profile", "bots")
UI_SUITES = ("ui", "profile_ui")
ENGINE_ERROR = re.compile(r"(?m)^(?:SCRIPT ERROR|ERROR|WARNING):")
MUTATIONS = (
    ("score surplus only", "rules", "rules", "\t\treturn won\n", "\t\treturn won - bid\n"),
    ("multiply zero bonus", "rules", "rules", "\t\treturn 5\n", "\t\treturn 5 * multiplier(round_number)\n"),
    ("reveal 7♠ as trump", "rules", "rules", " or indicator == SEVEN_SPADES", ""),
    ("ignore follow-suit obligation", "rules", "rules", "if not follow.is_empty():", "if follow.size() > 99:"),
    ("allow a lower trump on 7♠ Win lead", "rules", "rules", "eligible = [trumps.max()]", "eligible = trumps"),
    ("discarded 7♠ can win", "rules", "rules", "if move.y == DISCARD:", "if move.y == 99:"),
    ("ignore later cards of fallback suit", "rules", "rules", "range(2, trick.size())", "range(2, 2)"),
    ("dealer can tie available tricks", "match", "match", "options.erase(cards_in_round - bid_total)", "options.erase(-1)"),
    ("show Dark hand before bids are locked", "match", "match", "phase != BIDDING:", "phase == BIDDING:"),
    ("do not rotate dealer", "match", "match", "dealer = _next(dealer)", "dealer = (dealer + 0) % player_count"),
    ("lose winner's lead", "match", "match", "actor = winner_seat", "actor = _next(winner_seat)"),
    ("allow a stale profile to overwrite progress", "profile", "profile", " or not unchanged", ""),
    ("resume without restoring completed rounds", "profile", "profile", 'game.restore_completed_rounds(saved["rounds"])', "game.restore_completed_rounds([])"),
    ("permit recording incomplete games", "profile", "profile", " or game.phase != Match.COMPLETE", ""),
    ("Rowan ignores known cards", "opponents", "bots", "_threat_count(move, trump, knowledge)", "_threat_count(move, trump, {})"),
    ("Mara ignores which opponents can follow", "opponents", "bots", "if can_follow or can_trump:", "if can_follow or can_trump or seat != -1:"),
    ("Finn never blunders", "opponents", "bots", "BLUNDER_CHANCE := 0.045", "BLUNDER_CHANCE := 0.0"),
)


def run_suite(root, suite):
    flags = [] if suite in UI_SUITES else ["--headless"]
    try:
        proc = subprocess.run(
            [GODOT, *flags, "--path", str(root), "-s", f"res://tests/{suite}_test.gd"],
            capture_output=True, text=True, timeout=90 if suite in UI_SUITES else 30, check=False,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise SystemExit(f"Could not run Godot ({GODOT}): {exc}") from exc
    output = re.sub(r"(?m)^(Godot Engine [^\n]+) - https://godotengine\.org$", r"\1", proc.stdout) + proc.stderr
    result = re.search(rf"(?im)^RESULT {suite}: ([1-9]\d*) checks, (\d+) failed$", output)
    if not result or ENGINE_ERROR.search(output):
        raise SystemExit(f"Invalid output from Godot running {suite}:\n{output}")
    if proc.returncode != (0 if int(result[2]) == 0 else 1):
        raise SystemExit(f"Unexpected exit code {proc.returncode} running {suite}:\n{output}")
    return int(result[2]), output


def mutations():
    with tempfile.TemporaryDirectory(prefix="kinder-poker-mutants-") as temp_dir:
        sandbox = Path(temp_dir)
        shutil.copy2(ROOT / "project.godot", sandbox)
        for folder in ("scripts", "tests"):
            shutil.copytree(ROOT / folder, sandbox / folder, ignore=shutil.ignore_patterns("__pycache__"))
        for name, script, suite, old, new in MUTATIONS:
            path = sandbox / "scripts" / f"{script}.gd"
            source = path.read_text(encoding="utf-8")
            if source.count(old) != 1:
                raise SystemExit(f"Stale mutation anchor: {name}")
            try:
                path.write_text(source.replace(old, new), encoding="utf-8")
                failures, _ = run_suite(sandbox, suite)
                if not failures:
                    raise SystemExit(f"MUTANT SURVIVED: {name}")
                print(f"Caught: {name}")
            finally:
                path.write_text(source, encoding="utf-8")
    print(f"RESULT mutations: {len(MUTATIONS)} caught, 0 survived")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mutations", action="store_true", help="also run mutation checks in a temporary project copy")
    parser.add_argument("--ui", action="store_true", help="also play a match through real window clicks")
    args = parser.parse_args()
    for suite in (*SUITES, *UI_SUITES) if args.ui else SUITES:
        failures, output = run_suite(ROOT, suite)
        print(output, end="")
        if failures:
            raise SystemExit(1)
    if args.mutations:
        mutations()


if __name__ == "__main__":
    main()
