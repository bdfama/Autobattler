# The Mage's own way of playing

Goal (Davy, 2026-12-22 and 23): the Mage places no heroes. Heroes in the deck give their skill cards on a timer,
totems (dummy heroes) take the hits, and only the Mage can merge spells. A won Warrior run unlocks the Mage.
Built on the timed charms (PR 71).

## Contract between the areas (data fields are in place)
- `PlayerClassData`: `places_heroes`, `merges_spells`, `unlocked_by`, `starting_extras`. `GameRules` group "Mage".
- `CardData`: `for_class`, `min_act`, `is_totem()`, `fits_class(id)`, `merge_of(a, b)` (one shared resource per pair, no file),
  `halves`, `is_merged_spell()`, `effect_element(i)`, `merge_combo()`, `has_same_element_bonus()`.
- `UnitData`: `totem`, `totem_rule`, `totem_values` (+ `<key>_up` per level), `totem_value(key, level)`, `describe_totem(level)`.
  A totem card is Kind.HERO with a totem unit: a copy levels it, it is placed for energy, it holds no gear.
- `CardInstance.offstage`: a hero of a class that does not place heroes (no gear slots).
- `BattleSim.use_companions(cards: Array[CardInstance])` before `start()`. Companions are `BattleUnit`s with `companion = true`,
  in `sim.companions`, not in `sim.units`; their rows are in `skill_cards()` / `ready_skills()` with "companion": true and
  "seconds" (until ready); `play_skill(unit, aim)`, `skill_aim(unit)`, `outlook_skill(unit)` and `find_unit(id)` work for them.
- `RunState`: `heroes()` = real heroes; `totems()`; `bench()` = what can be placed and is not on the board (Mage: totems);
  `companions()`, `companion_limit()`, `set_companion(card, on)`; `can_merge_spells(a, b)`, `merge_spells(a, b)`,
  `spell_merge_preview(a, b)`, `spell_merge_perks(a, b)`; `SaveManager.is_class_unlocked(player_class)`.

## Totems
| id | element, rarity, cost, world | rule | text and numbers (level 1, per level) |
|---|---|---|---|
| stone_totem | Neutral, Common, 1, 1 | taunt | enemies attack it first; the most HP |
| thorn_totem | Earth, Common, 1, 1 | thorns | attackers take {damage} Earth damage |
| bomb_totem | Fire, Uncommon, 1, 1 | bomb | explodes when it falls: {damage} Fire damage within {radius} cells |
| ember / tide / grove / storm / dawn / dusk _totem | Fire / Water / Earth / Lightning / Light / Dark, Rare, 2, 2 | attune | spells of its element hit a {area}% wider area and deal {power}% more damage |
| echo_totem | Neutral, Epic, 2, 2 | echo | the first {count} spells of each fight are cast twice |
| prism_totem | Light, Legendary, 2, 3 | prism | damage spells also hit with the opposite element for {power}% of the damage |

## Status 2026-12-23 18:00 UTC
Built and tested: fight, run flow, unlock, totems with art, spell merging, screens, and Davy's own Mage cards (Dark Strike, Light Strike,
Light Ray, Dark Energy Ball, Water Repel; Chain, 1 energy, no use limit) in the starting deck.
To do:
- A half of a merged spell keeps its element in the fight, but its text is colored like the first half.
- No unique text yet on the result screen when the Mage is unlocked (`RunState.last_unlocked_class`).
- `bond_card()` does not work for the Mage; totems are not listed on the Heroes tab.
- Merged spells: one level above the highest, both effects, the dearest cost, the pair's combo at once, same element +50% (not confirmed by Davy). One merge per fight, none before the first; her own cards (`CardInstance.unlimited`) never merge (Davy 2026-12-24).
- Merging works like heroes since 2026-12-24: `MergePopup` with who leads, 1 of 3 perks and Chain or Detonate (`merge_of(a, b, true)`, id ends in "!"), also in the fight preparation.
