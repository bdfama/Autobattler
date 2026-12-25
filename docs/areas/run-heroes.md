# Run: Heroes: slots, levels, death, gear, kits

- Slots: `board_limit()` = `start_slots` (1) + 1 per beaten world boss (`worlds_beaten()`, at once through `pending_next_act`), max `max_slots` (6) and `roster_limit()` 7 (`acquire` refuses a new hero when full): 1, 2, 3, 4, 5 in Eternal. Totems are free of it. `place_cost(card)` 0 for heroes, `get_cost()` for totems.
- Heroes stay on the board between fights; a copy levels a hero up (max Lv4) and the player picks 1 of 3 `PerkData` (`LevelUpPicker`). Items and skills exist once per run, at most one Legendary per hero (`ItemRules`).
- Permanent death: after a won fight a fallen hero (not revived) leaves the run (`_bury`; merged ones with both halves, gear to the bag unlocked, love and hearts lost) and queues one `deck_hero` pick per death, without those heroes, at `replacement_level()` (perk per level, `pick_level()` for screens). Fallen totems go back to the bench with `fallen_wound`; companions are untouched.
- Fallen heroes (`fallen`, saved as they were, wound 0): `shop_offers()["fallen"]` (CardInstance, highest level first, max 3) takes places of "heroes"; `buy_back_price` = shop price + `buy_back_level_price` per level above 1; `buy_back()`. While there, `can_acquire` refuses their data and part.
- Gear slots = hero level, shared by items and skills (`CardInstance.items`; `skills` is a filtered view). `equip()` / `unequip()` are free and swap when the slot is taken. Placing a hero costs no energy, a totem does.
- `you` (`CardInstance` with `is_you`) also holds gear: `you_slots` + 1 per act up to `you_max_slots`, plus relic effects with `you_slots()`. Passed to `BattleSim`; `preview_unit(you)` is the commander. A class with `you_wears_items = false` (David) has 0 slots: its gear goes back to the bag, also on load (`settle_class`), and it is not offered relics that only add slots.
- Gem lock: `lock_gear()` (battle screen, fight start) sticks the gear of board heroes and you; locked gear can't be moved or replaced. `unlock_gear()` runs every new act and as campfire "free_gems".
- Origins: heroes are Nature or Mech (`offered_origin(data)`, fixed by `UnitData.hero_type`). `random_cards` offers heroes at `hero_offer_share`, often known ones (`known_hero_share`). A copy levels the same origin (or a hybrid with that main); the other origin is a new hero.

## Heroes with levels 1 to 3 (Warrior)
- `has_kit(data)`, `max_level_of(data)` (3, else `rules.max_level`), `hero_moves`/`_hero_cards`: its cards are not in `deck` but in `granted_cards()`, so they leave with the hero.
- Joining, every level and every copy after level 3 queue 1 of 3 in `pending_level_ups` (at least one SKILL and one PASSIVE). A third SKILL adds an entry with `replace_with`; a merge with more than 2 SKILLs one with `drop`.
- Merge of kits: no free level, highest level stays, CARDs and PASSIVEs of both. Start: 1 hero, `start_slots` 1, one more per boss. The shop always has a hero you own (`_with_known_hero`).
