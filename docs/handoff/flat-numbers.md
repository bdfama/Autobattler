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

## Job 1: items and bench (points per hero level; item level still adds half per level)
`CardData.bonus_{attack,magic,defense,hp}_percent` are replaced by `bonus_*_per_level`; `gear_points(value, item_level, hero_level)`.
Text: "+4 ATTACK per hero level". `gear_values` (new dictionary) holds the numbers of gear rules, `{key}` in `gear_text`.
| item | per level | item | per level |
|---|---|---|---|
| arcane_mind | MAGIC 10 | living_roots | DEF 6, mend 6 |
| archmages_core | MAGIC 15, each SKILL +2 MAGIC | longwatch_rail | ATTACK 4 |
| colossus_plate | DEF 8 | mirror_bulwark | HP 27 |
| concussion | ATTACK 4 | reckless_blood | ATTACK 14, hurt 3 |
| crown_of_ash | HP 35 | shadow_bolt, holy_ray, frost_shard, frost_edge, fire_nova | MAGIC 5 |
| earth_spike, spiked_shell | DEF 3 | soul_chain | HP 23 |
| fire_attack | ATTACK 5, basic attacks +8 Fire | steady_aim | ATTACK 5 |
| flame_edge, venom_edge | ATTACK 2 | stone_skin | HP 14 |
| guardians_oath, thornheart | DEF 5 | storm_coil | MAGIC 6 |
| heart_of_the_team | HP 45 | trinity | ATTACK 4, MAGIC 5, DEF 3, next attack after a SKILL +30 |
| inferno_blade | ATTACK 4 | life_leech | HP 14, every hit heals 4 |
| iron_body | HP 27, DEF 4 | | |

Bench, per level of the benched hero: Ranger +3 ATTACK, Sentinel +2 DEFENSE, Warrior +10 HP, Mage +3 MAGIC for every hero;
Cleric heals the weakest 7 at the end of each turn. Assassin keeps +10 / 15 / 20% Crit.

## Job 2: cards, PASSIVEs, SKILLs, bridges, player skills. Job 3: relics, blessings, player classes, per world.
Numbers follow when job 1 is on main.
