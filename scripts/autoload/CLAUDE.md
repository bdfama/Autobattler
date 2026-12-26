# Run flow (RunState and friends)

`RunState` holds the run: deck (`CardInstance`s), board, HP, gold, relics, map, `visited`.
`SaveManager` stores gems, unlocks, saved decks per class, stats and `player_name` in `user://save.json`.

## Details: read only the file for your job
| File | Read when the job is about |
|---|---|
| `docs/areas/run-deck.md` | new game, deck building and rules, start picks, spell upgrades, hand |
| `docs/areas/run-heroes.md` | board slots, hero levels and kits, death and buy-back, gear and gem lock, origins |
| `docs/areas/run-merges.md` | merging heroes, skills or spells |
| `docs/areas/run-shop.md` | shop, packs, free offers, card odds, rerolls, interest |
| `docs/areas/run-map.md` | map, worlds, Eternal, bosses, bans, encounters, converting old saves |
| `docs/areas/run-rewards.md` | boss chest, fight rating, relics |
| `docs/areas/run-extras.md` | secret recipes, tutorial, adventure |
| `docs/areas/run-saves.md` | autosave, run log, leaderboard, unlocks, gem and debug locks, shelved cards |
| `docs/areas/run-classes.md` | player classes, the Mage, totems, companions, player skills, ultimate |

## Rules that prevent mistakes
- Saved by reflection: every script variable of `RunState` and its objects (`RunSave.SKIP` lists the exceptions). New value types need a case in `_encode`/`_decode`.
- Anything a screen rolls comes from `RunState.rng` or a seed: `main.gd` checkpoints before a screen and `resume()` must give the same rolls.
- Old saves must keep loading (`RunSave.resume`, `settle_*`).
- HP is about 100, fights count points (`PlayerHp`, 1.4 per HP): `BattleSim` gets `to_points(hp/max_hp)`, `finish_battle` takes points.
- `deck` holds everything owned, only `CardData.is_combat_card()` is drawn; heroes wait on `bench()`, gear in `bag()`. Kit hero cards are in `granted_cards()`, never in `deck`.
- Take random or listed cards from `CardDB` or `ContentLibrary.active_cards()` (shelved cards are out); `library.cards` / `get_card` only load by id.
- Card offers go through `_offer_pool()` / `_suits()` (class, `min_act`, classes that place no heroes).
- Rare or better from a free draw goes through `quota.narrow()` (fair rarity, `run-shop.md`).
- Card locks are decided only in `UnlockRules` (+ `GameRules`); offers include locked cards (`run-saves.md`).
- Heroes owned: `roster_limit()` = `board_limit()` + `rules.bench_places`, at most `rules.roster_size`; old saves keep more.
- `CardData.on_you_text` follows the class (`player_class` setter): false leaves "On you" out of card texts.
- A merge takes both halves out of the hero pool; the merged hero is in it instead, drawn flat (`MergedHalves`).
- Items and skills exist once per run; a hero may wear several Legendaries (`ItemRules`).
- The number of worlds comes only from `rules.worlds_per_run`; per-world numbers live in `data/run_plans/worlds_N.tres` (`rules.use_worlds()`), not in `rules.tres`.
- Keep `RunMap.choices_ahead` in step with `RunRewards.finish_battle`, `_offer_*` and `RunShop.free_offers`.
- Treasure is not on the map. Saved data paths that no longer exist are dropped on load (`run-saves.md`).
- A hero stops at level 3; spells, skill cards, totems and player skills at `rules.max_level` (`max_level_of`).
- Headless runs must not change the boss rotation (`tracks_bosses()`).

## Where things are
- `scripts/autoload/`: `run_state.gd` (the run; it does not grow, a new rule gets its own file), `run_shop.gd` (`RunShop`: shop, buying, rerolls, interest), `run_offers.gd` (`RunOffers`: card odds, shop sections, relic draws), `run_map.gd` (`RunMap`: map line, bosses, bans, encounters, old maps of saves), `eternal_pattern.gd` (`EternalPattern`: Eternal's node types, squads, passive counts), `eternal_fade.gd` (`EternalFade`: relics and items switched off in Eternal), `run_rewards.gd` (`RunRewards`: battle gold, fight rating, boss chest, `finish_battle`, reward cards, relics gained, end of run), `run_start.gd` (`RunStart`: `start_run`, starting cards), `run_picks.gd` (`RunPicks`: pick queue, hero pick options, start relic), `run_merges.gd` (`RunMerges`: origins, hero, skill and spell merges), `run_levels.gd` (`RunLevels`: hero and spell levels, level-up perks), `run_passives.gd` (`RunPassives`: random boss and Elite passives on map nodes), `run_steal.gd` (`RunSteal`: items stolen in a fight), `run_board.gd` (`RunBoard`: board, companions, gear, granted cards, hero preview), `run_save.gd` (autosave), `save_manager.gd`, `card_db.gd`, `recipe_book.gd`, `run_recipes.gd` (`RunRecipes`: the recipe slot between fights), `run_hand.gd` (`RunHand`: hand limit), `healer_spots.gd` (`HealerSpots`: where the Elite Healer stands), `run_log.gd`, `fight_log.gd`, `event_bus.gd`, `music_player.gd`, `sfx.gd`.
- `scripts/leaderboard/`: seasons and the Talo backend.
- `scripts/data/` (top level): data classes such as `CardData`, `CardInstance`, `GameRules`, `PlayerClassData`, `EternalSquad` (composes Eternal fights), `ChestRating`, `UnlockGoal`. `effects/` and `relics/` belong to `battle`.
- Numbers live in `GameRules` and `data/`; `data/` belongs to `content` and `balance`.
