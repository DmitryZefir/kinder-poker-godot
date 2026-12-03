# Kinder Poker

An English-language Godot trick-taking game for 3–5 players. Pick 2–4 opponents from a roster of eight, bid on your tricks, and play a 28-round match. The game runs offline and uses its own Twin Spades card back.

## Play

Requires Godot 4.7 (tested with 4.7.2). The launcher finds `godot` on `PATH` or Godot.app under `~/Applications`. Set `GODOT_BIN` to use a different executable. It imports the card art on first launch.

```sh
./run.sh
```

The game opens full-screen. Select your opponents and click **Start Match**. Click a number to bid, and click a legal card to play it. When you select 7♠, choose **Win the trick** or **Discard**. The **Scorecard** pauses the game and shows every bid, round score, and running total. Use its paging buttons, mouse wheel, or arrow keys to browse. **F11** toggles full screen; **Esc** first closes a panel or cancels an unplayed 7♠ selection.

**Continue Game** resumes the same deal at the beginning of the saved round. The game saves when a match starts and after each finished round. Starting a new match while one is saved asks before replacing it. **Stats** shows games, wins, and total points for you and every opponent; only completed matches count. Scores and the single checkpoint are stored on this device in `user://kinder-poker-profile.json`.

## Test and capture

Tests require Python 3; `uitest` and screenshot commands open a real Godot window.

```sh
./run.sh test --mutations
./run.sh uitest
./run.sh shot out/table.png --scene=table --res=1920x1080
```

Screenshot scenes: `setup`, `table`, `dark`, `scorecard`, `stats`, `resume`. Omit `--res` to capture a full-screen viewport. Test and capture modes do not touch player data.

| File | Purpose |
| --- | --- |
| [SPEC.md](SPEC.md) | Confirmed rules and v1 design |
| [scripts/rules.gd](scripts/rules.gd) | Round schedule, legality, trick resolution, scoring |
| [scripts/match.gd](scripts/match.gd) | Seeded deals, bidding and play phases, scorecard, player-specific views |
| [scripts/table.gd](scripts/table.gd) | Match controls, input, and turn pacing |
| [scripts/table_painter.gd](scripts/table_painter.gd) | Responsive table, scorecard, and lifetime stats |
| [scripts/opponents.gd](scripts/opponents.gd) | Selectable opponent roster and play styles |
| [scripts/profile.gd](scripts/profile.gd) | Round checkpoints and cumulative statistics |
| [assets/twin_spades.svg](assets/twin_spades.svg) | Original 5:7 card back |
| [tests/ui_test.gd](tests/ui_test.gd) | Complete match driven by clicks through a real viewport |
| [tests/profile_ui_test.gd](tests/profile_ui_test.gd) | Menu, save, resume, replacement, and lifetime points through real UI clicks |
