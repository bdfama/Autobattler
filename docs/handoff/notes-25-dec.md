# Notes of 25 December

Paused before any code was written: the new heroes and items go first. Nothing below is built or tested.
Based on main at PR 146; check the line of thought again when heroes and items have landed.

## Goal and plan
1. **Rewards before the shop.** After a win the free offers open by themselves, one after another, then the shop
   shows. After a boss the chest comes first, then its rewards. Today they wait in the "Free" row.
   - `shop_screen.gd`: `_ready` builds the shop; `_open_free`, `_open_pick` and `_open_chest` already open each
     choice. `FreeChoice.leave` (set = "Take nothing") exists but is unused: use it, so every offer is settled.
   - `ChestView`: its button is renamed "Back to the shop" by `_open_chest`; in the new flow keep "Take the rewards".
   - A level-up picker can open after a card (`_claimed`): the next offer waits for it.
   - Old expectations to change: `tests/shop_ui_tests.gd` (gifts, leave warning), `tests/chest_ui_tests.gd`.
2. **Two packs and one random service.** `RunState.shop_pack()` gives one kind: make two different ones, also in
   `open_shop()`, `leave_shop()` (`shop_kept["pack"]`, old saves hold one name) and `_buy_pack`. Services: draw one of
   remove, upgrade, heal from `RunState.rng`. This reading was told to Davy, who has not answered.
3. **One copy in deck building.** At most 1 of the same Detonate card and of the same Legendary card; a run may still
   offer a second. The limit lives in three places: `ContentLibrary.validate_deck`, `DeckGroups.limit`,
   `SaveManager._with_own_cards`; make it one function. No starting deck breaks it today. Still to solve: saved decks
   (`get_deck` falls back to the starting deck), `kept_deck` and old codes (`DeckCode.decode`) with more copies.
4. **Cursed Blade also hurts David.** `data/cards/curses/cursed_blade.tres` targets ALL_ALLIES (12). Add a second
   DamageEffect on YOU; card text and `_test_curses` in `tests/run_tests.gd` (says the player is not hit) change too.
   Not said: whether it also counts for Gwyn.
5. **Aiming a hero's skill steers that hero only** (confirmed by Davy). It walks to that enemy and keeps attacking it
   until it is dead or another is picked. `BattleSim.play_skill` gets `focus` and `aim`; `_act` keeps `unit.target`
   while it lives, but a unit that stands still, a taunt, and `_hunt` (`prey` of assassins) can replace it. An aimed
   circle without a clicked unit needs a choice: the enemy nearest its center.
6. **Hide the Merge badge while there is no merge.** `MergeBadge.for_hero` shows a grey one (`spent`); tests in
   `tests/plate_merge_tests.gd`.

Not here: the look of the map, the 12 ready-made decks, balance.
