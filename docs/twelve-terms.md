# Twelve terms (Davy, 2026-12-24): how the old rules were converted

**Newer rules (Davy, 2026-12-24 evening) replace what is below where they differ:**
- **Block (Davy, 2026-12-25)**: 1 Block stops one whole skill or card for that unit: every hit and every debuff of it. Basic attacks go through and use none.
  Every source gives exactly 1, a unit (also an enemy) holds at most 3 (`rules.max_block`). Upgrades of Block cards give something else: Thorns, healing, Strength,
  less damage taken. Enemies: small basic attacks (about 5-10% of a hero), a skill is the big hit (about 40-70%), seen one planning turn ahead.
- Burn: 3 HP per point when the turn ends, then gone. Poison: 1 HP per point, then 1 point less; 3% more damage taken per point (at most 45%),
  because there is no DEF or MR to lower. Regen: 2 HP per point, then 1 less.
- Silence is a term again (Power is out): no skill progress for its turns. Water hero skills give it, Earth ones a Stun of half a turn or Weak, Dark ones Weak.
- Everything that lasts is counted in turns and works once when the turn ends; the totals per turn stayed the same.
- Choices: only hard shells keep Block among the enemies (marble sentinel, coil golem, lava golem, elder treant, first champion, void lich, shade knight, slime,
  hollow queen, worldeater); the others got more HP, and so did the hero classes. Sentinel, Warrior and Cleric start with 1. Bog Witch poisons with her skill only, not with every hit. Overheat is free when the hero makes a kill in that turn.

Later that day Power was removed (Davy: "zegt me niks kan weg").
Goal: every text AND rule uses only 12 terms, one meaning, one way of counting: `scripts/data/terms.gd` (spec of the words).
Remove Armor, Magic resist, all element resists, Magic damage, Silence, Disarm, Root. Never the word "charge" (say turns).
Chain, Bridge, Detonate, recipes, marks, reactions, healing, lifesteal, dodge, attacks per turn stay, in plain words.
Not ours: enemy HP and attack factors in `data/rules.tres` / `GameRules` and enemy `max_hp` / `attack` (other thread).

## Rules
- **Strength**: points, 1 point = +1 damage on every hit (attacks, skills, spells). One number per unit (may be below 0). Replaces: status
  Strength in points (flat since 25 Dec: 1% became about 0.2 per world on heroes, 0.45 on You), +% attack, +% magic, both, and "dealt" (+% damage, all elements).
  +X% attack and +X% magic together become X Strength; X% magic alone on heroes about 0.7 X, on You X. `dealt:N` (one element) stays: "+20% Fire damage".
  Timed (mod) or whole fight, same number. Not on Burn, Poison, Thorns. Hits: `x (1 + strength / 100)`, floor 0; replaces the magic_power and "dealt" factors.
- Hero `magic_power`, `armor` in `HeroClassData.skill_power`: keep the class numbers and growth as hidden inputs of the skill power of the level
  (not a unit stat, never shown), so skill numbers without buffs stay as they are. Attack buffs no longer change `attack`, so no double count.
  Enemy `magic_power`: fold into the amounts of its ability. Gear `bonus_magic` -> `bonus_strength`.
- **Weak / Shock / Stun**: counted in time, shown in turns ("Weak for 1 turn"), never "Apply 5 Weak". Weak -35% dealt, Shock +25% taken.
  Any "-X% attack / magic / damage" on enemies -> Weak with a duration of about the same strength. "-X armor / resist" on enemies, "+X% damage taken" on enemies -> Shock likewise.
  On your own side a cost in stats is "-X Strength" or "take X% more damage" (plain words).
- **Silence, Root -> Stun, short**. Statuses keep their numbers in data: STUN = 8, SHOCK = 10; 6, 7, 9 disappear. `unstoppable` = can't be Stunned; `rootproof` goes.
  Hero skills: Disarm -> Weak. Earth and Water: Root / Silence -> Stun, always 1 second (whatever the template says). Dark: Silence -> Weak. Enemies: Silence and Disarm -> Weak (never a new Stun on heroes).
- **Armor / resists -> Block at the start of the fight**: `block_percent` (% of max HP) on `UnitData` and `HeroClassData` (+ `block_growth` per level).
  From old numbers: r = average of armor and magic resist, block = r / (1 - r). Classes, level 1 + per level: Sentinel 23+8, Cleric 19+6, Warrior 10+4, Mage 8+3, Ranger 5+2, Assassin 6+3.
  Own-element resist (20%) moves into the element wheel: same element x0.8 (`element_same`). Explicit element weaknesses of enemies go (the wheel covers it).
  Timed armor on a card, relic or tile -> an amount of Block once. Damage "pierce" -> "ignores Block" for that share of the hit.
- `HeroSkill.Buff` becomes STRENGTH 0, REGEN 1, BLOCK 2, THORNS 3, CRIT 4 (from MAGIC, MAGIC_RESIST, ELEMENT_RESIST, STRENGTH, ARMOR, CRIT: 0->0, 1->1, 2->2, 3->0, 4->3, 5->4).
  Strength 6 per level, Crit 20, stay 2 turns. Regen, Block and Thorns scale with skill power (about what 15% less damage for 2 turns saved; Thorns 1-2 points at level 1).
- Relic mods: `atk`, `mag`, `dealt` -> `str`; `arm`, `mr`, `res` -> `block` (% of max HP as Block, given once per fight when it starts to count: always = start, late = after 2 turns, grow = x stacks at the start).
  `res:N` / negative armor as a cost -> `taken` / `taken:N`. "reflects damage" -> Thorns where it fits, else "returns".
- HP over time in % -> "heals X% of max HP each turn" (not the word regen).
- No two cards, relics or tiles may become identical. Keep each about as strong as it was. Note every real choice in "Choices" below, one line each.
- Text style: "Gain 20 Strength for 2 turns", "Gain 60 Block", "Weak for 1 turn", "+15% Crit". Terms with a capital.

## Choices
Battle side (done):
- Lone Wolf: no automatic bonus any more, two skills of the Mage (Dark: Strength, Light: less damage).
- A Strength status point is 1 Strength (old stack x5). Recipes now get Strength like every hit.
- Hero skills: Stun always 1 s; "sap" = Weak for 10 s; Block buff = 0.5 x skill power, Regen = stacks worth the same, Thorns = power / 60 (timed, 2 turns).
- True damage now only ignores the element wheel (armor is gone); Block still takes it.
- Fusion skills Rootquake etc: Stun 1 s (their `root` value is unused).
- Hero twists: Mech +2, Light +5 `block_percent` (their old armor bonus still feeds skill power).
- You relics: Duelist's Vow alone -> 13 Strength per world, Lone Fang 9 per world (Strength also raises spells).
- Warrior Spirit 5 Strength per world and +2 per burst; Blessing of Fury and Mage passive 5 Strength per world.
- Muscle Brain Swap: each hero gains Strength = 100% of its attack (old effect was mostly skill damage).
- Bunker Magnet: Block 15% of max HP (was 60% of the Sentinel's resists). Scrap Reclaimer: other Mechs gain Block 15%.
- Sunset Protocol: after 2 turns Block = crit chance % of max HP. Singularity: 40% of max HP per attack per turn as Block.
- Thorn Armor Converter: returns 120% of what Block stops. Status Mirror: returns Weak/Shock/Stun; Block 12% at the start.
- Solar Flare: Light damage ignores 60% of Block. Elemental Thief: take 3% more damage (was -5% own resist).
- Veteran's Scar: +4% Block per scar. Arcane Reservoir: +3 Strength per world, take 8% more damage (the -20% attack would cancel the Strength).
- Flanking: take 25% more for 1 turn. Last Stand: Block 25%. Karma: Weak 5 s (was Weak + Disarm 3 s). Tethered Souls: Weak 3 s.
- Tiles: Triple Shot = 50% of skill damage ignores Block; Iron Tile = Block 15% of max HP; Void Blade = attacks ignore Block and elements.
- Weak is 35% less damage (`weak_factor`, was 25%): Disarm took 40% and Silence held back boss skills, both are Weak now. World 3 enemy attack 1.0 -> 0.8.
- Solar Flare: extra damage counts only what Block stops of that hit. Block relics were raised after measuring (Bastion 40%, Second Wind 45%, Monochrome 40%, Purist 25%, Singularity 100%, Adaptive 6% per win, Sunset 30% per 10% Crit).
- 60 bot runs per Player with the terms: see tests/balance/README.md.
