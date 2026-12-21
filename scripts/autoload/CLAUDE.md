# Run flow (RunState and friends)

`RunState` holds the run: deck (`CardInstance`s), board, HP, gold, relics, blessings, afflictions, map, `visited`.
`SaveManager` stores gems, unlocks, saved decks per class, stats and `player_name` in `user://save.json`.

## Rules
- New game: pick a class (`PlayerClassData`: HP, gold, starting deck of 20, passive relic). Warrior = heroes + items, Mage = spells, +1 energy.
- `deck` holds everything you own, but only combat cards (`CardData.is_combat_card()`: spells, player cards, curses) are drawn. Heroes wait on the `bench()`, gear (items and skills, `is_gear()`) in the `bag()`.
- Start: `_deal_starting_cards` gives all combat cards but only `starting_heroes` + `starting_gear` random ones from the deck; the rest waits in `reserve`. `reward_cards()` offers mostly from the reserve after each win. Elites give a relic plus `elite_reward_picks` of `elite_reward_options`.
- Spells: `acquire()` of a spell you own calls `upgrade_spell()`: every copy +1 level, +1 use and one shared spell perk. Also at shops (`upgrade_spell_price`) and campfires. `reward_cards()` always offers one upgrade.
- Hand: 5 cards, +1 every `floors_per_extra_card` floors (one per world), + relics/perks, at most `max_hand_size`. Spells have `max_uses` per run; the last use removes the card.
- Heroes stay on the board between fights; a copy levels a hero/item up (max Lv4) and the player picks 1 of 3 `PerkData` (`LevelUpPicker`). Fallen heroes go back to the bench with `fallen_wound`.
- Gear slots = hero level, shared by items and skills (`CardInstance.items`; `skills` is a filtered view). `equip()` / `unequip()` are free and swap when the slot is taken. Only placing a hero costs energy.
- Map (`_generate_map`): `LANES` = 5 columns, paths go straight up or to a neighbouring lane, 3-4 nodes per floor, at most `MAX_CROSSINGS` crossing paths per act. Node types: fight, elite, shop, rest, well, treasure, boss. Fight nodes show their main element. `_fix_services` then changes types only: never two shops in a row (path or same lane), a shop/rest/well within `SERVICE_REACH` = 3 floors of every node, and a shop and a heal reachable from every start before the pre-boss rest.
- Rest heals heroes fully and can purify curses; shop sells cards/relics, removes cards, cleanses afflictions (`cleanse_price`); wells sell a heal (`well_heal_price`) and blessings (`data/blessings`, last `well_blessing_fights` fights).
- Acts: `bosses_per_act` = [1, 2, 3], `act_names`; heal to full between acts. After act 3 the run is a win and goes Eternal (endless acts, `eternal_bosses` bosses each).
- Leaderboard (`scripts/leaderboard`): score = Eternal floors cleared, 2-week seasons from 2026-12-21 UTC, kept locally; online via Talo (`TaloLeaderboardBackend`, internal name `Leaderboard`, found at runtime through the `Talo` autoload). Entries carry `season`, `class`, `total_floor`. Top 10 per season get a special skin (to do).
