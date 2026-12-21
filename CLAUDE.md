# Autobattler

Roguelite deckbuilder autobattler. The player builds a deck before a run, buys, buffs and removes cards during the run, and unlocks new cards with meta currency.

## Language rule
- Talk to Davy in **Dutch**.
- Everything in the game and repo is **English**: UI text, card names and descriptions, code, comments, commit messages.

## Stack
- Godot **4.7.2**, GDScript only (no C#).
- Art: Aseprite (pixel art), exported PNGs land in `art/`. Code threads ignore Aseprite and its MCP.
- Card art reference: 96x144 card template, blue card with gold border, 4 elements: Water, Nature, Fire, Shadow.

## Architecture (proposal, pending Davy's choice)
See the architecture page in the project thread. Current direction:
- **Data-driven content**: cards, enemies, heroes and encounters are custom `Resource` files (`.tres`) in `data/`. Card behaviour is a list of reusable `Effect` resources (`scripts/data/effects/`). New content should not need new code.
- **Combat**: `CombatSim` is pure logic (no nodes, seeded RNG) and returns a list of events; `CombatView` plays them back with animations.
- **Autoloads**: `CardDB` (loads all data), `RunState` (current run), `SaveManager` (meta progress in `user://`), `EventBus` (signals).
- **DevChat**: in-game overlay (F1) for feedback to Claude. Toggled by `dev_chat_enabled`, stripped from release builds (`OS.is_debug_build()`).

## Folder layout
```
data/      cards/, enemies/, encounters/, heroes/   (.tres content)
art/       exported sprites
scenes/    screens/, ui/, main.tscn
scripts/   autoload/, data/, combat/, dev/
addons/    editor tools (card_workshop)
tests/     headless tests
feedback/  DevChat inbox (not exported)
```

## Conventions
- Follow the official GDScript style guide: `snake_case` files, functions and variables; `PascalCase` for `class_name`; `UPPER_SNAKE_CASE` constants.
- Use static typing everywhere (`var hp: int = 10`, `func deal(amount: int) -> void`).
- One `class_name` per script; data classes extend `Resource`.
- Prefer signals over direct node references across scenes.
- Gameplay logic must not depend on frame timing; keep it in `CombatSim` and other pure scripts so it can run headless.
- Never commit API keys; local secrets go in `*.local.cfg` (git-ignored).

## Testing
- Headless run: `godot --headless --path . --quit-after 1` should start without errors.
- Tests live in `tests/` and run headless: `godot --headless --path . -s tests/run_tests.gd` (to be added with the first code).
- Combat changes: run the sim with a fixed seed and compare the event log.

## Git
- Do not commit `.godot/` (cache). Do commit `*.import` files: they store per-asset import settings such as nearest filtering for pixel art.
