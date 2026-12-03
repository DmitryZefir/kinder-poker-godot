#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [[ -z "${GODOT_BIN:-}" ]]; then
  GODOT_BIN="$(command -v godot || true)"
  GODOT_BIN="${GODOT_BIN:-$HOME/Applications/Godot.app/Contents/MacOS/Godot}"
fi
export GODOT_BIN
case "${1:-play}" in
  play|test|uitest|shot|editor) mode="${1:-play}"; if [[ $# -gt 0 ]]; then shift; fi ;;
  *) printf 'Usage: %s [play|test|uitest|shot|editor]\n' "$0" >&2; exit 2 ;;
esac

if [[ "$mode" == test ]]; then
  exec python3 tests/run.py "$@"
fi
if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  printf 'Godot not found: %s. Set GODOT_BIN to your Godot 4 executable.\n' "$GODOT_BIN" >&2
  exit 1
fi

shopt -s nullglob
textures=(.godot/imported/twin_spades.svg-*.ctex)
if (( ${#textures[@]} == 0 )) || [[ assets/twin_spades.svg -nt "${textures[0]}" || assets/twin_spades.svg.import -nt "${textures[0]}" ]]; then
  log=$(mktemp "${TMPDIR:-/tmp}/kinder-poker-import.XXXXXX")
  trap 'rm -f -- "$log"' EXIT
  if ! "$GODOT_BIN" --headless --path . --import >"$log" 2>&1 || grep -Eq '^(SCRIPT ERROR|ERROR):' "$log"; then
    python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).read_text())' "$log" >&2
    exit 1
  fi
  rm -f -- "$log"
fi

case "$mode" in
  play) exec "$GODOT_BIN" --path . "$@" ;;
  editor) exec "$GODOT_BIN" --path . --editor "$@" ;;
  uitest) exec python3 tests/run.py --ui "$@" ;;
  shot)
    if [[ $# -lt 1 ]]; then printf 'Usage: %s shot OUTPUT.png [--scene=table] [--res=1280x800]\n' "$0" >&2; exit 2; fi
    out="$1"; shift
    mkdir -p -- "$(dirname "$out")"
    exec "$GODOT_BIN" --path . -- "--shot=$out" "$@"
    ;;
esac
