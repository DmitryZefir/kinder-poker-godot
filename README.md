# Kinder Poker

An English-language Godot trick-taking game for 3–5 players. Pick 2–4 computer opponents, bid on your tricks, and play a 28-round match. This build has the full-screen table, Twin Spades card back, and live scorecard. Opponents use first-pass policies; cumulative statistics and resuming unfinished matches are not in this build.

## Play

Requires Godot 4. The launcher finds `godot` on `PATH` or Godot.app under `~/Applications`. Set `GODOT_BIN` to use a different executable. It imports the card art on first launch.

```sh
./run.sh
```

The game opens full-screen. Select your opponents and click **Start Match**. Click a number to bid, and click a legal card to play it. When you select 7♠, choose **Win the trick** or **Discard**. The **Scorecard** pauses the game and shows every bid, round score, and running total. Use its paging buttons, mouse wheel, or arrow keys to browse. **F11** toggles full screen; **Esc** first closes a panel or cancels an unplayed 7♠ selection.

## Test and capture

Tests require Python 3; `uitest` and screenshot commands open a real Godot window.

```sh
./run.sh test --mutations
./run.sh uitest
./run.sh shot out/table.png --scene=table --res=1920x1080
```

Screenshot scenes: `setup`, `table`, `dark`, `scorecard`. Omit `--res` to capture a full-screen viewport. Test and capture modes do not touch player data.

| File | Purpose |
| --- | --- |
| [SPEC.md](SPEC.md) | Confirmed rules and remaining v1 scope |
| [scripts/rules.gd](scripts/rules.gd) | Round schedule, legality, trick resolution, scoring |
| [scripts/match.gd](scripts/match.gd) | Seeded deals, bidding and play phases, scorecard, player-specific views |
| [scripts/table.gd](scripts/table.gd) | Match controls, input, and turn pacing |
| [scripts/table_painter.gd](scripts/table_painter.gd) | Responsive full-screen layout, card table, and scorecard |
| [scripts/opponents.gd](scripts/opponents.gd) | Selectable opponent roster and first-pass bot policies |
| [assets/twin_spades.svg](assets/twin_spades.svg) | Original 5:7 card back |
| [tests/ui_test.gd](tests/ui_test.gd) | Complete match driven by clicks through a real viewport |
