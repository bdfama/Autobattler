# Autobattler

Roguelite deckbuilder autobattler. The player builds a deck before a run, buys, buffs and removes cards during the run, and unlocks new cards with meta currency.

## Language rule
- Talk to Davy in **Dutch**.
- Everything in the game and repo is **English**: UI text, card names and descriptions, code, comments, commit messages.

## Stack
- Godot **4.7.2**, GDScript only (no C#).
- Art: Aseprite (pixel art), exported PNGs land in `art/`. Code threads ignore Aseprite and its MCP.
- Card art reference: 96x144 card template, blue card with gold border, 4 elements: Water, Nature, Fire, Shadow.

## Architecture (decided 2026-12-21)
- **Data-driven content**: cards (`CardData`), enemies (`EnemyData` + `EnemyAction`), heroes (`HeroData`) and encounters (`EncounterData`) are `.tres` files in `data/` (subfolders allowed). Behaviour is a list of reusable `Effect` resources (`scripts/data/effects/`). New content needs no code; a new *kind* of effect is one new script extending `Effect`.
- **Combat**: `CombatSim` (`scripts/combat/`) is pure logic with a seeded RNG and returns a list of event dictionaries, each with a snapshot of all units. `scripts/screens/combat_screen.gd` plays them back (1x/2x/4x/skip).
- **Autoloads**: `EventBus` (screen switching via `EventBus.go_to("map")`), `SaveManager` (gems, unlocks, stats in `user://save.json`), `CardDB` (wraps `ContentLibrary`), `RunState` (current run, map, deck, gold), `DevChat`.
- **Screens**: `scenes/main.tscn` swaps the screens in `scenes/screens/`. UI is built in code with `UiKit`, `CardView`, `UnitView`, `DeckPicker` (placeholders until real art).
- **DevChat**: F1 overlay; `InboxChatBackend` appends to `feedback/inbox.jsonl` with a screenshot and run context. Toggle: Project Settings `autobattler/dev/dev_chat_enabled`; always off in non-debug exports. A future live backend extends `ChatBackend`.

## Content guide
- New card: FileSystem dock, right click `data/cards` > Create New > Resource > `CardData`. Fill name, cost, element, rarity; add effects in the `effects` array. Leave `description` empty to auto-generate it.
- Effects: `DamageEffect`, `BlockEffect`, `HealEffect`, `ApplyStatusEffect` (Burn, Poison, Regen, Strength, Weak), `DrawCardsEffect`, `GainEnergyEffect`. `per_level` is the bonus per upgrade.
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.
- New enemy: `EnemyData` in `data/enemies`, actions loop in order (or random). Then add it to an `EncounterData` in `data/encounters` (Kind: Normal, Elite, Boss).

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
- Tests: `godot --headless --path . -s tests/run_tests.gd` (exit code 0 = pass). It also prints a win-rate table per encounter for balance.
- Combat changes: run the sim with a fixed seed and compare the event log.

## Git
- Commit `*.uid` files. Do not commit `.godot/` (cache). Do commit `*.import` files: they store per-asset import settings such as nearest filtering for pixel art.
