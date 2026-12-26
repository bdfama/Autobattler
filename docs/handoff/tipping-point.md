# Handoff: Tipping Point and the growing Moth Empress

Goal (Davy approved, 26 Dec): one new Legendary and a boss that can win through it.

## Tipping Point (Legendary, Fire, Bridge, 1 energy, David only, once per deck by its rarity, `fixed_level`)
"Double the highest number on the field: Burn, Thorns, Regen, Shield or Strength, on whoever has it. Even if it is theirs. Burn stops at 50."
- Every living unit on both sides counts, David included. The numbers are compared as the screen shows them.
- One stack on one unit is doubled. A tie goes to the enemy's side.
- Burn follows `BURN_DOUBLE_CAP` and can set off Firestorm. Burn already at 50 or more can't grow: it is still the highest number, the card does nothing more to it.
- Nothing on the field: the card can't be played and says why.
- Before you play it the screen shows whose number will double.

## Moth Empress
- Each turn she gains Thorns, Regen and Strength (values per form in `data/boss_rules/dizzying_dust.tres`), so one of them is the highest number after a few turns, unless your own stack is higher.
- Her Prism Dust also puts Burn on David. The rule text says both.
- She is the fixed boss of the tutorial (world 1): keep that form mild.

## Status
- [x] battle  - [ ] ui  - [ ] content (card, fx list)  - [ ] whole suite, PR, merge, tell the balance thread
Numbers are Claude's; the balance thread measures them.
