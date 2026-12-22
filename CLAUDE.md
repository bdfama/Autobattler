# Autobattler

Roguelite deckbuilder autobattler (Godot 4.7.2, GDScript only). Build a deck, place heroes on a
TFT-style board, auto-battle, play spells during the fight, walk a branching map through 3 acts,
then endless Eternal mode with a 2-week leaderboard.

## Language rule
- Talk to Davy in **Dutch**.
- Everything in the game and repo is **English**: UI text, card names, code, comments, commits.

## Save tokens: read only what your task needs
Details live in a CLAUDE.md per area. Open only the one for the area you work on:
- `scripts/battle/CLAUDE.md`: combat rules and `BattleSim` (stats, mana, statuses, skills, curses in fights).
- `scripts/autoload/CLAUDE.md`: run flow in `RunState` (map, shop/rest/well, wounds, acts, Eternal, leaderboard, saves).
- `scripts/ui/CLAUDE.md`: screens and UI (`CardView`, board, map view, FX, DevChat).
- `data/CLAUDE.md`: content (cards, units, encounters, relics, perks, classes, `rules.tres`).
Area agents in `.claude/agents/` (battle, run, ui, content) each work in one area. Prefer them, or a fresh
thread per feature, over one long conversation: long context is what costs the most tokens.

## Stack and folders
- Art: Aseprite pixel art exported to `art/` (cards 96x144 template, 5 elements: Water, Nature, Fire, Shadow, Light). Code threads ignore Aseprite and its MCP.
- `data/` content resources, `scripts/` (autoload, data, battle, screens, ui, dev, leaderboard), `scenes/`, `tests/`, `feedback/` (DevChat inbox, git-ignored), `addons/`.
- Autoloads: `EventBus` (`go_to("map")`), `SaveManager`, `CardDB` (content + `rules`), `RunState`, `DevChat`.

## Conventions
- GDScript style guide: `snake_case` files/functions/vars, `PascalCase` class_name, `UPPER_SNAKE_CASE` constants.
- Static typing everywhere. One `class_name` per script; data classes extend `Resource`.
- Prefer signals over direct node references across scenes.
- Gameplay logic never depends on frame timing; keep it in pure scripts (`BattleSim`, `RunState`) so it runs headless.
- Never commit API keys; local secrets go in `*.local.cfg` (git-ignored). Talo lives in git-ignored `addons/talo/`.

## Testing
- Tests: `godot --headless --path . -s tests/run_tests.gd` (exit code 0 = pass; prints a win-rate table).
- After adding a `class_name` or assets: `godot --headless --path . --import`.
- Headless start: `godot --headless --path . --quit-after 30`.

## Git
- Commit `*.uid` and `*.import` files. Never commit `.godot/`.
