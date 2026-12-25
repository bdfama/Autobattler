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

## Job 2 (cards, PASSIVEs, SKILLs): done, PR 166.

## Job 3: relics, blessings, player classes, per world. The data is already changed.
World = the number of the world of the fight (1, 2, 3, 4, on in Eternal); the sim needs it before the relics start
(`sim.world`, default 1), set wherever `card_power` is set, and earlier if the relics need it.
- `RuleRelicEffect.per_world: Array[String]` = keys of `values` that count x the world. Texts show the number for one
  world ("+15 HP per world"), so nothing on screen depends on the run. Values of a `grow` mod count x the stacks.
- Stat words of `mods`: `hp` is points now. Renamed, all points: `taken(:N)` -> `hurt(:N)`, `dealt:N` -> `hit:N`,
  `basic` -> `hit_basic` (basic attacks only), `steal` -> `leech` (HP per hit, You a third), `healed` -> `extra_heal` (every heal
  received, a heal never below 0), `regen` -> `mend` (HP at the end of each turn), `react` -> `reaction_hit`, `status:N` = extra
  points of Burn or Poison each time. `heal` stays a factor only for Pacifist's Vow (200 = 3 x), Sanctuary Coil uses `heal_out`
  (points added to every heal it gives). `regenp` stays a factor. Same rules as `FlatHits`: once per hit, after all factors,
  before the Mult, at least 1.
- Rules that read a changed value follow its text in `data/relics/set/*.tres` (see the git diff of the commit before you);
  explosions, revives and heals are points now. A penalty on max HP never takes more than 60% (as now).
- New keys with their own name in `values`: bio_overclock, forced_fusion_core, lonely_wolf_chip, monochrome_engine,
  nomads_compass `hp`; stasis_pod and ironmans_oath `heal`; blooming_victory `mend`.
- Fields: `ClassStatRelicEffect.hp_per_world` (Bulwark Banner 23), `YouRelicEffect.hp_per_world` and `leech_per_world` (Blood
  Pact), `CheatDeathRelicEffect.hp_per_world` = 30 (Angel's Wing).
- Remove every percent key and constant that nothing uses any more, also in StatModEffect.
