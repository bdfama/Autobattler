# Percentages become flat numbers that grow per level

Davy, 25 Dec: "alle procent omzetten naar flat wat groeit per level". Three jobs, one PR each.
Stays a percentage: Crit chance, Crit damage, dodge, miss and other chances, Mult, the element rule, thresholds
("below 50% HP"), skill speed and skill bar, shares of one hit (reflect, bounce, repeat), WISPHALO. Gwyn-only content too.
Strength and DEFENSE keep their rule (1 point = 1%). Balance round comes later: numbers match the old
percentage for a level 2 hero, or halfway through that world.

Growth: item, PASSIVE and bench numbers x the level of the hero (the item's wearer, the hero on the bench).
Cards x card level, and `card_power` per world as Shield does. Relics per world.

## Shared rule (battle)
StatMod keys `hit` / `hit:N` (points added to every hit of the unit, N = element) and `hurt` (points added to
every hit it takes, negative = less). Added in `deal_damage` once per hit after all factors and before the Mult;
a hit that did damage always does at least 1. `DamagePreview` must match. `mend` = HP healed at the end of each turn.

## Job 1 (items, bench): done, PR 164. `FlatHits`, `GearStats`.

## Job 2: cards, PASSIVEs, SKILLs. Data in `data/` and `PerkData.hp_per_level` are already changed; battle follows.
- StatMod keys: `hurt` and `hit*` of a card grow with card level and `sim.card_power` (like Shield; the text shows them
  without, like Shield). New: `leech` = HP healed for each hit that takes HP (You a third), `extra_heal` = HP added to every
  heal received, `reaction_hit` = points added to reaction damage (x card_power), flag `no_heal` = "can't be healed".
  Healing never grows with the world.
- `HealEffect.low_bonus` / `low_bonus_per_level` and `DamageEffect.execute_bonus` / `execute_bonus_per_level` are points
  ("+50 below 35% HP"); `missing_percent` goes. The execute points are card damage: same factors as the rest of the hit.
- `HpCostEffect.amount` (points, never deadly) replaces `percent`. `ReviveEffect.hp` (+`per_level`) replaces `hp_percent`,
  at most max HP. `MultiplyStatusEffect` keeps its rule, text "x2 Burn on ..." (percent 100), "x2.5", "x3".
- Level bonuses of spells (texts in `CardData.level_bonus_text`): marks react +6 / +12 damage (x card_power) instead of
  15 / 30%; +8 below half HP instead of 10%; heals 8 HP over 1 turn (`mend`) instead of 5%; enemies get 10 less from heals.
- PASSIVEs per hero level: lone_hunter +9 on every hit alone; reaper heals 18; rising_tide +6 for each Water card played
  before (every hit of a Water card, x nothing else); slow_burn +3 on every hit per passed turn; unstable_core 65 damage;
  giant_slayer = 1.5% of the max HP of a world 2 boss / 2, rounded nicely.
- SKILLs per hero level: cinderbark 8 less from every hit, then 1.5 x the damage taken; blood_fuel costs 14 HP, overdrive 9.
- The percent keys `taken`, `lifesteal`, `healed`, `regen`, `dealt:N`, `reaction` go when nothing uses them any more
  (buff tiles, boss skills and Gwyn's lone_wolf_light still use some).

## Job 3: relics, blessings, player classes, per world.
