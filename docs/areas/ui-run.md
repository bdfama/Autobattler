# UI: Map, shop, rewards, boss rules, pickers

## Rewards screen (`rewards_screen`, after every won fight; then the shop)
- Run header, "AfterFight" (fight class or `ChestClass`, which reopens the chest, world cleared, unlocks), a line per thing you got ("Gains": the difference in deck, relics and gold after each step), "ToShop" (`leave_rewards`) once all is handed out. Nothing to give or tell: straight to the shop, deferred. Tests: `tests/shop_ui_tests.gd`.
- Rewards open by themselves over it, one at a time (`_advance`, again whenever a child leaves): after a boss `ChestView` ("ChestShade"), then each `open_rewards()` offer (`FreeChoice`, "Take nothing"), then `PickScreen` until no pick is left. A new slot is one line in "AfterFight" ("NewSlot"); a `LevelUpPicker` comes first. Passed offers are gone.
- `FreeChoice`: cards and totems are the shop's tiles ("Reward_<id>" / "Totem_<id>", grouped `Group_<key>`), a click opens `OfferPopup` with "Take"; relics are `RelicColumn`s. Packs are `PackPicker` ("PackCard_<i>"). `TeamScreen.deck_button(host)` ("ViewDeck") opens the Deck tab on top.
- "RatingLine" (not bosses) from `RunState.fight_rating`: letter in `ChestView.color_of`, turns and m:ss, next class in the tooltip.
- Boss chest (`ChestView`): a full step before the choices whenever `RunState.boss_chest` is set on a boss node. Turns and time count up (no rows without counted turns), the class letter stamps in, "Open chest" lists the contents and what the next class would add (no cards there for classes that place heroes). One clock (`advance`, `skip`, no tweens); the chest is a dummy drawn in code. Before the boss: "Chest" chip and "Chest so far" on the boss `DestinationCard` (`chest_progress()`).
- `reward_screen` is only the treasure node (a relic as `OfferTile`, then the map), in one carved window (`_add_frame`: `art/ui/reward_frame.png`, `reward_ribbon.png`).

## Shop
- `shop_screen.gd` (`ShopScreen`) keeps the state, shelves, offers and counter; its parts are `ShopServices`, `ShopPacks` and `ShopBossCorner` (`shop_*.gd`).
- `open_shop()` / `leave_shop(unsold)`; every `_build` first calls `refresh_stock` (`_restock`: an offer that can't grow any more is replaced, its hero origin rolled). A `LevelUpPicker` opens for what you buy; "Lock" toggles `shop_locked` (gold button, `LockMark` padlock on the offers). "Reroll" redraws offers and relics (`reroll_shop`, passing what was shown), not packs or service.
- Painted stall (`art/places/shop.png` via `PlaceChoice.add_place`), signs `Section_<key>`, places `Offer_<key>_<i>` / `Pack_<i>` / `Service` with an `OfferTile` (132x132, brass or rarity frame, art in `art/ui/shop/`; null picture = `stand_in`) and a price plate (red when short); sold = small "Sold". `Offer_fallen_<i>` = buy back.
- A click opens `OfferPopup` (picture card with element glow, info card with strip, Buy/Close; fill with `card_info`, `relic_info` or a dictionary; reusable).
- One service per shop ("service": Remove, Upgrade, Heal or Retrain); Remove and Upgrade open `DeckPicker` at once.
- Up to two surprise packs of different kinds (kinds, title, tip, price and picture from `PackRules` / `RunState.pack_state`; tint and "PackBadge" word, dummy art): popup Buy, then `open_pack` and `PackPicker` (close-up, take one with `acquire`, or "Skip").
- Interest: chip "Interest" beside the gold, header coin tooltip (`UiKit.interest_rule()`), "+n" in `VictoryPanel` apart from the fight gold.
- `BossCorner` (top right, only while `can_swap_boss()`): boss, ban titles, `SwapBoss`, `BanBreaker`.

## Offer popups and relics
- `OfferPopup` info card: headings and texts wrap in `BODY_WIDTH`; `_fit_text` picks the biggest size (21 to 15) that fits, else it scrolls. Test `offer_fit` covers everything it can show.
- `RelicColumn` (`FreeChoice` and `PickScreen`): a relic in full (picture, name, rarity, element, scrolling text with term meanings, "Comes with" cards), one click anywhere takes it; wheel and a press dragged off do not. A choice adds "ClickGuard" on the root for `GUARD_TIME`, so a double click hits nothing that follows (tests with real clicks wait it out). Up to 4 side by side. Tests: `tests/relic_column_ui_tests.gd`.

## Map and pickers
- `map_screen` = the world screen: the fights of the world as `DestinationCard`s (role, picture, element, enemies, `BossRulePanel` in full on the boss with room for one more line in "Extras", rewards from `choices_ahead`; states won / next / later). The next one is raised with "Fight" (click or Enter). Below: hero portraits (only played heroes and wounded ones on the bench) and `WorldBar`. Popups must be direct children, so Enter pauses. `WorldInfo` has `world_of`, sky/island names, fight icons (`art/icons/node_*.png`) and the fight tooltip. Tests: `tests/world_screen_tests.gd`.
- Bans, tricks, hunters: `ThreatPanel` (red ban and purple trick panels, `forbidden_sign`) on the boss and Epic card; hunter lines from `UnitData.HUNT_TEXTS`. A full card gives up room in `DestinationCard._fit` (picture, then words to the tooltip; bans and trick stay); compare with `room()`, never `column.size`. Tests: `tests/ban_ui_tests.gd`.
- `BossRulePanel.create(encounter, act, width)`: this world's boss and its rule, on the map, while placing in a boss fight and in the fight with the live state (`show_status(sim.boss_rules.status(sim))`; the text moves to the tooltip).
- Map texts never say an enemy level: `EncounterData.describe()` counts equal enemies together. Only the fight's enemy info shows levels.
- `PickScreen`: full-screen choice of 3 on the map while `RunState.next_pick()` is not empty (start relic, hero, skill, recruit; relics are `RelicColumn`s "Pick_<i>" with `start_relic_cards`; "RerollRelics" calls `reroll_start_relics`). The map opens a waiting `LevelUpPicker`.
- Choices ahead (`ChoiceKit`, `RunState.choices_ahead` / `places_to_hero_pick`): reward chips on `DestinationCard`, `HeroCountdown` on the map, lines in `WorldInfo.tooltip`; the same words as on the choice screens. Choice screens say why (`PickScreen` "Why", reward headings); kind words from `OfferPopup.kind_word`.
- Locked find (`FreeChoice.is_find`): `OfferTile.for_card` puts a padlock "Locked" on the tile everywhere; the free choice adds `OfferTile.mark_find` + `OfferPopup.add_find_note`; "Unlocks" line after a world boss; padlock on `found_cards` in the Deck tab. Tests: `tests/card_find_ui_tests.gd`.
- Eternal (`RunState.is_eternal()`): no rewards screen (map after a fight, shop after a boss); screens promise no reward (the map says "Shop after the boss"). Unlocks: `UnlockNews` on the map and in the shop.

## Player setup
- `player_setup_screen` (after Player selection): big picture (`PlayerClassData.big_art`) before `setup_background`, tabs Skills / Deck / Card design with open/total counts, `RibbonButton` Back and Start run. `refresh()` rebuilds the tab; the Deck tab is the `DeckEditorView` (`ui-menus.md`), made once. `DeckGroups`: counts and limits of the three deck groups ("Hero 1/1" for a class with `hero_limit`, adding swaps the hero).
- Locks: padlock plus the `UnlockGoal` text or the gem price (price 0: how to find it, no button; also in `unlocks_screen`). Deck use goes by `SaveManager.can_use_in_deck`; `DeckShelf` lists `ready_decks` below your own and disables one with locked cards; debug builds have "DevLocks". Tests: `tests/short_run_ui_tests.gd`.

## Fight
- `VictoryPanel.show_fast_win` (line under the results, gold in the OK total). `BattleScreen.pace()` = speed button x `TURN_PACE` for the running turn; ultimate and boss shows keep `speed`.
