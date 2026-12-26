# Run: Player classes, Mage, totems, companions

- Player setup: `PlayerClassData.skill_pool` (5), `skills` = default pair; `SaveManager.get_player_skills` / `set_player_skill` (Detonate first). `RunState.player_skills` holds the pair for the run. The ultimate: `ultimate()`, meter `ultimate_charge` (0..100, taken from the sim in `finish_battle`), `awakening()` = bosses beaten (0..3), `take_awakening()` tells a new stage once.

## Classes that place no heroes or merge spells (the Mage; `PlayerClassData.places_heroes`, `merges_spells`)
- `heroes()` = real heroes, `totems()`, `board_pieces()` = what may stand on the board, `bench()` = those not placed. Totems level by copies without a perk, have no origin and hold no gear.
- A totem is a HERO card whose unit has `totem`, `totem_rule` and `totem_values` (+ `<key>_up` per level; rules in `TotemRules`): a copy levels it, placing it costs energy.
- Merged spells (`CardData.merge_of`, one resource per pair, no file): both effects, the dearest cost, one level above the highest; halves of the same element deal more (`SAME_ELEMENT_MERGE_BONUS`), others set off their combo. Details: `run-merges.md`.
- Heroes of such a class are `offstage`: no gear, wounds or merging. `companions()` (max `companion_limit()`, `set_companion`) lend their skills; new ones join while there is room, `start_next_act` fills up. `settle_class()` converts old saves.
- Offers go through `_offer_pool()` / `_suits()`: class, `min_act`, and for such a class no `CardData.only_buffs_hero_attacks()`, relics for heroes. A hero offer is a totem at `totem_offer_share` (`RunOffers.hero_offers`; the shop has both kinds).
- First three bosses: `totem_offer` / `take_totem_offer(index)`.
- `starting_extras` come on top of the deck; deck cards of a later world wait in `reserve`.
- Clearing all acts records `SaveManager.won_classes` and sets `last_unlocked_class`; `is_class_unlocked()`, `default_class()`; `CardDB.cards_for(class)` for the deck builder.
- Granted cards: a worn skill with `CardData.granted_card` (Earth Spike) adds cards to the fight only: `granted_cards()` builds them (Thorns from the wearer's DEF), `FightDeck.set_granted()` puts them in; never in `deck`.
