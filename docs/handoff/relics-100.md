# Handoff: 100 relics (Nature + Mech set)
Goal: Davy's 100 relics in the game, balanced, with his icons. His file held only X placeholders; all numbers are ours.

## Done
- All 100 as data with icons (`data/relics/set/`, `art/relics/set/`), fight rules in `RelicRules`, `RuleRelicEffect`.
- One test puts every relic in six fights and checks that it changes something (`_test_rule_relics`).
- Rarity `EPIC`; Rush/Stall timing bonus of the hero classes (from Davy's v2 file; the relics in that file are ignored).

## Still to do (one agent each, in this order)
1. **run** (`RunState`): relic slots and growth.
   - `relics` = equipped (at work), new `relic_bag` = not equipped. `rules.relic_slots` 3, +1 per act, max 6. A Legendary of the
     set takes 2. The 22 older relics take 1; the class passive takes none. New relics equip themselves if there is room;
     swapping is free outside fights.
   - `relic_stacks: Dictionary` (relic id -> stacks), passed as the last argument of `BattleSim.new` in the battle screen,
     `preview_unit` and `tests/balance/runs.gd`. Update it in `finish_battle` following `RuleRelicEffect.Growth`; it needs the
     fight's seconds, the fallen heroes and a fingerprint of team and skills for `CHANGED`. `FAST_WIN` also pays `values.gold`.
   - Veteran's Scar: `CardInstance.scars` +1 (max `values.max`) for heroes that end a won fight below `values.limit` % HP.
   - Relic Forger's Anvil: +`values.slots` slots for Common/Rare only, no other Legendary.
   - Offers (`random_relics`, now leaves out relics that need growth or slots; remove that filter): weight by rarity (Common 45, Rare 35, Epic 15, Legendary 5) and only relics whose `needs`
     fits a hero you own (`RelicRules.fits`, alternatives split by `|`); with no heroes only relics that work for You.
   - `preview_unit`: for a hero on the board build the sim with the whole board, else "alone", "led" and "mono" show wrongly.
2. **ui**: relic popup (`RelicList`) with slots and bag, rarity border and name colour, stacks on the icon, 64x64 icons, slot count
   in the header, a clear message when a relic goes to the bag. Check with screenshots that long texts fit.
3. **balance**: effect of each relic with a fitting team, then whole runs. No relic may be useless or decide a run by itself.
   Before slots and growth: warrior 16% and mage 25% of runs cleared (12 runs each, so rough).

## Decisions by Claude, not confirmed by Davy
Keep the 22 older relics next to the set; 3 slots +1 per act; Eclipse Battery, Light's Verdict and Umbral Mercy have a general
"takes more damage" drawback because there are no Light enemies; Anchor Vine and Photosynthesis Plate work differently for the
same reason (no enemy Assassins or Light enemies); Underdog's Trophy grows after a won fight with a fallen hero, since losing ends the run.
