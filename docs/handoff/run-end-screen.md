# Run end screen with filterable stats

Goal: build the approved mockup in the game. Davy said yes on 2026-12-23.
Mockup: https://claude.ai/artifact/SUhwMVUAFRvMKvckUt9bHv, source `/mnt/project-files/ui_review/run_end/site/index.html`
(positions and calculations), pictures in `mockup_shots/` next to it.

Done: `tests/fixtures/run_log.json`, a real bot run of 25 fights in the agreed shape. No game code yet.

## Part 1, agent `run`
- `scripts/autoload/run_log.gd`, `class_name RunLog`: `entry(sim, encounter, act, floor_number, gold, won) -> Dictionary`
  (shape of the fixture), `pack(entry) -> String` (compact JSON), `unpack(text) -> Dictionary` ({} when broken).
- `RunState.fight_log: PackedStringArray` (cleared in `start_run`, kept by `end_run`), `log_fight(sim, won, gold)`,
  `fights() -> Array[Dictionary]`. Old saves load with an empty log.
- `_end_battle` in `battle_screen.gd` logs the fight once, where the VictoryPanel gets its numbers.
- Counters for biggest hit, cards played and broken combos: look for existing ones first. No fight outcome may change.
- `_tick_spot`: own source row "Ember floor" (kind other, id ember); it is now part of "Other". Damage stays the same.

## Part 2, agent `ui`
- `scripts/ui/run_stats.gd` (pure: filters, sums, sorting) and `scripts/ui/run_end_view.gd`, opened by `result_screen.gd`.
- Reuse TeamScreen tabs and frames, PortraitView, DamageBar and the source icons of VictoryPanel.
- Tabs Overview, Heroes, Cards & skills, Fights; filters on the left apply to every tab; Q/E, F1 and focus work.
- Keep: title per outcome, place and floor, gems, Eternal score and Leaderboard, node names NewRun and MainMenu.
- Eternal runs: one extra world button, and the fight chart scrolls (100+ fights). No fights logged: a short line, no tabs.
- Unknown hero or source ids get a neutral icon.

Then: tests for both parts, screenshots of every tab, whole suite once, pull request to main.
The Worldeater standing on the Ember spot belongs to the thread about boss rules, not here.
