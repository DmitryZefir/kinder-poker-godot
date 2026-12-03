# Kinder Poker

A 28-round trick-taking game for 3–5 players. The first milestone implements the Godot rules engine. It does not yet include a playable table, AI opponents, graphics, or save files.

## Run the rules engine tests

Requires Godot 4 and Python 3. The runner looks for `godot` on `PATH` or Godot.app under `~/Applications`. Set `GODOT_BIN` to override the executable.

```sh
python3 tests/run.py
python3 tests/run.py --mutations
```

The second command also tests targeted intentional regressions in a temporary copy. It does not edit the project.

| File | Purpose |
| --- | --- |
| [SPEC.md](SPEC.md) | Confirmed rules and remaining v1 scope |
| [scripts/rules.gd](scripts/rules.gd) | Round schedule, legality, trick resolution, scoring |
| [scripts/match.gd](scripts/match.gd) | Seeded deals, bidding and play phases, scorecard, player-specific views |
| [tests/rules_test.gd](tests/rules_test.gd) | Table-driven scoring and card-play cases |
| [tests/match_test.gd](tests/match_test.gd) | Full-match simulations, visibility, rejection and conservation checks |
