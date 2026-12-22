# Handoff: 100 relics (Nature + Mech set)
Goal: Davy's 100 relics in the game, balanced, with his icons. His file held only X placeholders; all numbers are ours.

## Done
- All 100 as data with icons (`data/relics/set/`, `art/relics/set/`), fight rules in `RelicRules`, `RuleRelicEffect`.
- One test puts every relic in six fights and checks that it changes something (`_test_rule_relics`).
- Slots, bag, growth, scars, offers and previews in `RunState` (step 1), also passed on by the battle screen. Details in
  `scripts/autoload/CLAUDE.md`. Offers skip relics that no hero of yours can use; `RelicData.needs_heroes` marks the 35 that do
  nothing for a player without heroes (measured in solo fights).
- Rarity `EPIC`; Rush/Stall timing bonus of the hero classes (from Davy's v2 file; the relics in that file are ignored).

## Still to do (one agent each, in this order)
1. **ui**: until this is done a relic that goes to the bag can't be seen or equipped in the game, so do this before playing.
   - Relic popup (`RelicList`) with slots and bag, rarity border and name colour, stacks on the icon, 64x64 icons, slot count
     in the header. Mark relics that take 2 slots. Check with screenshots that long texts fit.
   - Use `RunState`: `relics`, `relic_bag`, `relic_stacks`, `relic_slots()`, `relic_slots_used()`, `relic_size()`,
     `equip_problem()` (dry run, text for the player), `equip_relic(relic, replaces)`, `unequip_relic()`, `relics_locked`.
     Unequipping the Anvil can send other relics to the bag too. All of them emit `changed`.
   - `add_relic()` returns false when the relic went to the bag: say so clearly on the reward and shop screens.
   - A new act opens a slot but equips nothing: point it out when a slot is free and the bag is not empty.
   - Swapping a relic that gives You gear slots (Spare Belt) can drop your last piece of gear into the bag and frees its lock.
2. **balance**: effect of each relic with a fitting team, then whole runs. No relic may be useless or decide a run by itself.
   Before slots and growth: warrior 16% and mage 25% of runs cleared (12 runs each, so rough). `tests/balance/runs.gd` never
   swaps relics; it only fills free slots. Look at Tax Collector's Drone: a win within 10s is rare at the current pace.

## Decisions by Claude, not confirmed by Davy
Keep the 22 older relics next to the set; 3 slots +1 per act; Eclipse Battery, Light's Verdict and Umbral Mercy have a general
"takes more damage" drawback because there are no Light enemies; Anchor Vine and Photosynthesis Plate work differently for the
same reason (no enemy Assassins or Light enemies); Underdog's Trophy grows after a won fight with a fallen hero, since losing ends the run.
Step 1: Relic Forger's Anvil gives 3 slots instead of 2 (it takes 2 itself, so 2 gave nothing). Common and Uncommon share one
offer chance of 45%. Growth only counts while a relic is equipped; its stacks stay when it is in the bag. The first fight of a run
gives Nomad's Compass no stack. A merged hero keeps the higher number of scars.
