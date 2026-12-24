# Twelve terms (Davy, 2026-12-24): how the old rules were converted

Later that day Power was removed (Davy: "zegt me niks kan weg").
Goal: every text AND rule uses only 12 terms, one meaning, one way of counting: `scripts/data/terms.gd` (spec of the words).
Remove Armor, Magic resist, all element resists, Magic damage, Silence, Disarm, Root. Never the word "charge" (say turns).
Chain, Bridge, Detonate, recipes, marks, reactions, healing, lifesteal, dodge, attacks per turn stay, in plain words.
Not ours: enemy HP and attack factors in `data/rules.tres` / `GameRules` and enemy `max_hp` / `attack` (other thread).

## Rules
- **Strength**: points, 1 point = +1% on every hit (attacks, skills, spells). One number per unit (may be below 0). Replaces: status
  Strength of 5 damage per stack (1 old stack = 5 points), +% attack, +% magic, both, and "dealt" (+% damage, all elements).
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
  Strength 24, Crit 20 stay 2 turns. Regen, Block and Thorns scale with skill power (about what 15% less damage for 2 turns saved; Thorns 1-2 points at level 1).
- Relic mods: `atk`, `mag`, `dealt` -> `str`; `arm`, `mr`, `res` -> `block` (% of max HP as Block, given once per fight when it starts to count: always = start, late = after 2 turns, grow = x stacks at the start).
  `res:N` / negative armor as a cost -> `taken` / `taken:N`. "reflects damage" -> Thorns where it fits, else "returns".
- HP over time in % -> "heals X% of max HP each turn" (not the word regen).
- No two cards, relics or tiles may become identical. Keep each about as strong as it was. Note every real choice in "Choices" below, one line each.
- Text style: "Gain 20 Strength for 2 turns", "Gain 60 Block", "Weak for 1 turn", "+15% Crit". Terms with a capital.

## Choices
Battle side (done):
- Lone Wolf: +50 Strength per empty spot (`lone_wolf_strength`); the +30% attack per spot (`lone_wolf_attack`) is gone.
- A Strength status point is 1 Strength (old stack x5). Recipes now get Strength like every hit.
- Hero skills: Stun always 1 s; "sap" = Weak for 10 s; Block buff = 0.5 x skill power, Regen = stacks worth the same, Thorns = power / 60 (timed, 2 turns).
- True damage now only ignores the element wheel (armor is gone); Block still takes it.
- Fusion skills Rootquake etc: Stun 1 s (their `root` value is unused).
- Hero twists: Mech +2, Light +5 `block_percent` (their old armor bonus still feeds skill power).
- You relics: Duelist's Vow 60% attack alone -> 30 Strength, Lone Fang 30% -> 20 Strength (Strength also raises spells).
- Warrior Spirit 25 Strength and +5 per burst; Blessing of Fury and Mage passive 30 Strength.
- Muscle Brain Swap: each hero gains Strength = 100% of its attack (old effect was mostly skill damage).
- Bunker Magnet: Block 15% of max HP (was 60% of the Sentinel's resists). Scrap Reclaimer: other Mechs gain Block 15%.
- Sunset Protocol: after 2 turns Block = crit chance % of max HP. Singularity: 40% of max HP per attack per turn as Block.
- Thorn Armor Converter: returns 120% of what Block stops. Status Mirror: returns Weak/Shock/Stun; Block 12% at the start.
- Solar Flare: Light damage ignores 60% of Block. Elemental Thief: take 3% more damage (was -5% own resist).
- Veteran's Scar: +4% Block per scar. Arcane Reservoir: +14 Strength, take 8% more damage (the -20% attack would cancel the Strength).
- Flanking: take 25% more for 1 turn. Last Stand: Block 25%. Karma: Weak 5 s (was Weak + Disarm 3 s). Tethered Souls: Weak 3 s.
- Tiles: Triple Shot = 50% of skill damage ignores Block; Iron Tile = Block 15% of max HP; Void Blade = attacks ignore Block and elements.
- Weak is 35% less damage (`weak_factor`, was 25%): Disarm took 40% and Silence held back boss skills, both are Weak now. World 3 enemy attack 1.0 -> 0.8.
- Solar Flare: extra damage counts only what Block stops of that hit. Block relics were raised after measuring (Bastion 40%, Second Wind 45%, Monochrome 40%, Purist 25%, Singularity 100%, Adaptive 6% per win, Sunset 30% per 10% Crit).
- 60 bot runs per Player with the terms: see tests/balance/README.md.
