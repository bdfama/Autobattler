# Autobattler

Roguelite deckbuilder autobattler. The player builds a deck before a run, buys, buffs and removes cards during the run, and unlocks new cards with meta currency.

## Language rule
- Talk to Davy in **Dutch**.
- Everything in the game and repo is **English**: UI text, card names and descriptions, code, comments, commit messages.

## Stack
- Godot **4.7.2**, GDScript only (no C#).
- Art: Aseprite (pixel art), exported PNGs land in `art/`. Code threads ignore Aseprite and its MCP.
- Card art reference: 96x144 card template, blue card with gold border, 4 elements: Water, Nature, Fire, Shadow.

## Game rules (decided by Davy 2026-12-21)
- Main menu: New game (pick a class first), Build deck (20 cards, one saved deck per class), Unlock cards (gems).
- Classes ("you"): `PlayerClassData` in `data/classes/` sets HP, gold, starting deck and a passive (`RelicData`, not in the relic pool). Warrior = heroes + items, Mage = mostly spells, +1 energy.
- Board 7 wide x 10 rows: rows 0-4 enemies, rows 5-9 player (5-6 front, 7 middle, 8-9 back). Heroes in their preferred zone get `GameRules.zone_bonus`.
- Each fight: draw a hand (5, +1 every 3 floors, + relics), 3 energy at the start plus +1 every `energy_regen_seconds` (5) during the fight, max `max_energy`. Prep: click a hero/item card to pick it up (TFT style, it follows the pointer and valid cells light up), then click a cell; dragging also works. Right click / Esc cancels. Then Start: auto battle; click spells to cast them.
- Heroes stay on the board between fights, also when they level up (another copy levels a hero/item up, max Lv4). Heroes that die in a fight leave the board and go back to the draw pile with their level and items. Item slots = hero level.
- Mana: units with an ability (`UnitData.ability_*`) gain `mana_per_attack` and `mana_per_hit`; a full bar casts the ability.
- Level-up perks: on every level-up the player picks 1 of 3 `PerkData` (`LevelUpPicker` overlay; options rolled with the run RNG). Perks give unit stats, start statuses, on-hit effects, or run bonuses (gold per win, draw, energy).
- Spells have uses per run (`max_uses`); the last use removes the card from the deck. In a fight the draw pile is shuffled; cast spells go to a discard pile that is shuffled back in when the pile runs out.
- Wounds: heroes keep their damage between fights (`CardInstance.wound`, fraction of HP missing). Fallen heroes come back with `fallen_wound`. Campfires heal heroes fully; wells (map node `WELL`, `well_screen.gd`) sell a heal (`well_heal_price`) and blessings (`data/blessings`, temporary `RelicData` buffs for `well_blessing_fights` fights, kept in `RunState.blessings`).
- Skill cards (kind SKILL, `data/cards/skills`): socketed into a hero like items (sockets: 1 at Lv1-2, 2 at Lv3-4, `CardInstance.skills`). Cast with the hero's ability when its mana is full (heroes without an ability get a mana bar of `skill_mana`). Two skills of different elements fuse into a combo (`SkillComboData` in `data/combos`, 6 combos: Magma Eruption, Steam Blast, Bloom Tide, Hellfire, Abyssal Drown, Plague Spores), each with its own `BattleFx.skill()` effect and Aseprite sheet (`art/fx/<combo>_sheet.png` + `.json`, SpriteFrames `.tres`). Skill cards show `art/cards/skill_icon_<element>.png`. Skills merge to Lv4 like items.
- Nasty enemies: enemy abilities can add curse cards to your deck (`AddCurseCardEffect`, they stay after the fight), Silence (no mana) and Disarm (items do nothing). From act 2 normal/elite fights get `reinforcements_per_act` extra enemies per act; Eternal acts multiply enemy stats by `eternal_scaling`.
- Player HP: with no heroes left, enemies hit the player (`player_damage_factor`). HP 0 ends the run. Retreat ends a fight without reward. You can win with spells only.
- Elite curses: the toughest enemy of an elite fight is the Curser (purple border and mana bar). When its mana (`elite_curse_mana`) is full it curses you during the fight (`RunState.apply_elite_curse`); kill it first to avoid that. A curse is a CURSE card in your deck (unplayable, triggers its effects on your side when drawn) or an affliction (`RelicData` in `data/afflictions`, negative start-of-fight effects). Remove curse cards with "Remove a card", cleanse afflictions in the shop (`cleanse_price`), or purify everything at a campfire.
- Relics: passive team bonuses (`RelicEffect` subclasses). Map: 5 lanes (`RunState.LANES`); paths go straight up or to a neighbouring lane, 3-4 nodes per floor, at most `MAX_CROSSINGS` (2) crossing paths per act map. Fight nodes show their main element; available nodes pulse.
- Combat stats (`UnitData` "Combat stats"): crit chance (basic attacks, `rules.crit_multiplier`), magic damage (% bonus for abilities, skills and spells), damage resist (armor, vs attacks and on-hit), magic resist (vs abilities, skills, spells), and per-element resists (negative = weakness; every unit also resists its own element by `rules.own_element_resist`, capped at `max_resist`). Crits show as gold numbers.
- Hero cards: the front says what the ability and passive (on-hit) do; right click flips the card to the back with all combat stats (`CardView.flipped`, `stat_rows()`). The hover readout shows both.
- Worlds (acts): `GameRules.bosses_per_act` = [1, 2, 3] boss fights at the end of acts 1-3 (`act_names`). Each act has `map_floors` + extra boss floors, enemies get `enemy_scaling_per_act` stronger, and you heal to full between acts. Encounters have `min_act`. After act 3 the run is a win and goes **Eternal**: endless acts with `eternal_bosses` bosses each.
- Eternal leaderboard: score = Eternal floors cleared. `Leaderboard` (scripts/leaderboard) keeps 2-week seasons (epoch 2026-12-21 UTC) locally; the online backend is Talo (`TaloLeaderboardBackend`, found at runtime via the `Talo` autoload, so the game also runs without it). Talo setup per machine: install the Talo plugin into `addons/talo/` (git-ignored), enable it, put the access key in `addons/talo/settings.cfg`, and the Talo leaderboard has internal name `Leaderboard` (`TaloLeaderboardBackend.INTERNAL_NAME`; descending, not unique). Entries carry props `season`, `class`, `total_floor`; the online top is filtered by `season`. Players pick a name on the leaderboard screen (`SaveManager.player_name`). Top 10 per season get a special skin (to do).

## Architecture
- **Data-driven content** in `data/` (subfolders allowed): `CardData` (kind HERO / SPELL / ITEM / PLAYER / CURSE; PLAYER cards buff you, the player), `PlayerClassData`, `UnitData` (heroes and enemies), `EncounterData` + `EncounterSlot` (enemy positions), `RelicData` + `RelicEffect`, and all numbers in `data/rules.tres` (`GameRules`). Spell and on-hit behaviour are lists of reusable `Effect` resources (`scripts/data/effects/`).
- **Battle**: `BattleSim` (`scripts/battle/`) is pure logic, 10 ticks per second, seeded RNG. `battle_screen.gd` calls `step()` every tick and animates the returned events; spells go through `play_spell()`. `run_to_end()` runs a whole fight headless.
- **Autoloads**: `EventBus` (`EventBus.go_to("map")`), `SaveManager` (gems, unlocks, saved deck, stats in `user://save.json`), `CardDB` (wraps `ContentLibrary`, exposes `rules`), `RunState` (deck, board, HP, gold, relics, map), `DevChat`.
- **Screens**: `scenes/main.tscn` swaps the screens in `scenes/screens/`. UI is built in code (palette per card kind in `UiKit`: hero teal, player sand, item stone, spell rust, relic orange): `UiKit`, `CardView` (text auto-fits the template slices; clicks fire on release; `CardReadout` shows big card text on hover or on a touch hold), `UnitToken`, `BoardView`, `MapView`, `DeckPicker` (placeholders until real art).
- **Spell FX**: `BattleFx` (`scripts/ui/fx/`) plays sprite-sheet effects from `art/fx/` (SpriteFrames `.tres` built from the Aseprite sheets + JSON frame durations), glow and heat-haze shaders, CPU particles (embers, smoke, droplets), `PointLight2D` flashes and screen shake. Fire spells throw fireballs; the sim waits until they land, then hit-stop + slow motion (`_fx_hold`, `_time_scale` in `battle_screen.gd`). Water spells splash; fire on a WATER unit adds a steam burst. Units can have animated sprites via `UnitData.sprite_frames` ("idle" loop + "hit").
- **Run map**: `MapView` draws the Aseprite run-map art in `art/map/` at 2x (animated Earth background, node icons + visited variants, glow ring on available nodes, element pips, dotted paths; `RunState.visited` holds the path). Wells have their own icon (node_well).
- **Main menu**: background `art/backgrounds/main_menu.png` with slow drift and fireflies.
- **DevChat**: F1 overlay; `InboxChatBackend` appends to `feedback/inbox.jsonl` with a screenshot and run context. Toggle: Project Settings `autobattler/dev/dev_chat_enabled`; always off in non-debug exports.

## Content guide
- New card: right click `data/cards/<kind>` > Create New > Resource > `CardData`. Set kind, cost, element, rarity. Hero: pick a `UnitData`. Spell: add effects and `max_uses`. Item: set bonuses.
- New unit: `UnitData` in `data/units/heroes` or `data/units/enemies` (stats, range, zone, on-hit effects, ability name/mana/effects).
- Effects: `DamageEffect`, `BlockEffect`, `HealEffect`, `ApplyStatusEffect` (Burn, Poison, Regen, Strength, Weak, Thorns), `DrawCardsEffect`, `GainEnergyEffect`. `per_level` is the bonus per level.
- New encounter: `EncounterData` in `data/encounters` with slots (unit, level, cell in rows 0-4), kind, `min_floor`, `min_act`.
- New class: `PlayerClassData` in `data/classes` (max_hp, starting_gold, starting_deck of 20, passive RelicData with RelicEffects).
- New perk: `PerkData` in `data/perks` (for heroes and/or items, stackable, unit stats, start status, on-hit effects, gold/draw/energy bonus).
- New curse: `CardData` kind CURSE in `data/cards/curses` (effects with ALL_ALLIES / SELF targets, `in_reward_pool` off), or an affliction `RelicData` in `data/afflictions`.
- New relic: `RelicData` in `data/relics` with `RelicEffect`s (draw, energy, element damage, class stats, start status).
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.

## Folder layout
```
data/      cards/, units/, encounters/, relics/, classes/, perks/, afflictions/, rules.tres
art/       exported sprites
scenes/    screens/, ui/, main.tscn
scripts/   autoload/, data/, battle/, screens/, ui/, dev/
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
- Battle changes: run the sim with a fixed seed (`run_to_end()`) and compare results.

## Git
- Commit `*.uid` files. Do not commit `.godot/` (cache). Do commit `*.import` files: they store per-asset import settings such as nearest filtering for pixel art.
