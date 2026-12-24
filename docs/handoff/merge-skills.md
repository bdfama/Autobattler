# Merge skills

Davy approved this on 2026-12-22 ("build it, choose 1 skill"). Since 2026-12-24 (his F1 notes) you get all skills of the other hero and click away what you don't want, plus a Detonate of choice (1 of 3) at every merge and at level 3. Proposal: https://claude.ai/artifact/8fXaFfrZMAvVZuzEUTGA2h

## Rules
- A merged hero has 5 skills instead of 6: its own 3, 1 of the 3 (Lv3+: 5) of the other hero, picked by the player, and
  1 fusion skill that belongs to the hero you keep. The fusion skill is cast FIRST in each fight, then it takes its turn like the others.
- A damaging fusion skill hits with the element of BOTH halves (one after the other), so different elements set off their reaction once per cast.
- No perk pick at a merge when the kept hero has a fusion skill (the others keep the pick until theirs is built).
- Bosses resist: control on a boss lasts at most 1 s, no execute, no takeover, no pull.
- Everything deterministic (sim rng only) and headless. Amounts scale with the hero's `_merged_power` like other skills.

## Contract
- `FusionSkillData` (`scripts/data/fusion_skill_data.gd`): `id: StringName`, `display_name`, `description` with `{placeholders}`
  filled by `describe(unit: UnitData, level: int, power: float) -> String`. Files: `data/fusion_skills/<hero unit id>.tres`.
  `CardDB.fusion_of(unit: UnitData) -> FusionSkillData` (null when not built yet).
- Rules: `scripts/battle/fusion_rules.gd` (`FusionRules`, one per sim, null without fusion heroes; same idea as `BuffTileRules`).
- `CardInstance.active_skills(true)` returns all skills of the level for class heroes; `pick_skill(index, true)` turns one off or on.
- `RunState.merge_heroes(keep, other, dropped := [], detonate := -1)`: HeroSkill indexes of the new level, -1 = the default.
- Sim events for the UI: `fusion` {unit, id, name, element, part_element, targets: [ids], cells: [Vector2i], seconds},
  `fusion_end` {unit, id}, `zone` {id, kind, cells, seconds, team}, `zone_end` {id}. Damage, heal, block and status use the existing events.
- Perks with a fight rule: `PerkData.rule: StringName`, handled in `scripts/battle/perk_rules.gd` (`PerkRules`); event `perk` {unit, rule}.

## First 9 (heroes with their own art)
| Hero | Skill | What it does |
|---|---|---|
| Briarwyn | Thornline | An arrow through a whole row; the row stays covered in thorns (6 s): enemies in it take damage each second and get Root once. |
| Emberroot | Wildfire Seed | Damage and a seed in an enemy. When that enemy dies (within the fight) it explodes on adjacent enemies and the seed jumps to 2 others (each seed jumps at most 2 generations). |
| Solpetal | Second Dawn | For 4 s no hero of the team can drop below 1 HP (You not included). At the end everyone is healed a little. |
| Mosswarden | Living Fortress | 5 s: all enemies target it, it takes less damage; 80% of the damage it took heals the team at the end. |
| Wildspark | Phoenix Rush | Charges in a line through the enemies, damage and burning cells (4 s). If that kills, it charges once more. Ends on a free cell. |
| Raincaller | Monsoon | 5 s of rain: all enemies count as marked with Water again every second, so every other element reacts (keep reactions limited to one per enemy per 3 s). Small water damage each second. |
| Aegis-01 | Bastion Protocol | A wall of light: the next 5 hits on the team (attacks or skills) deal no damage. Ends after 8 s. |
| Pyroclast | Siege Mode | 8 s it stands still; every attack becomes a mortar shot that hits a 3x3 area. |
| Nullwing | Void Twin | 14 s a shadow copy next to it repeats every skill it casts at 100% strength and attacks for 100%. The copy cannot be hit (an effect, not a unit on a cell). |

## New level-up choices for heroes (replace the plain stat ones; the economy ones stay: spark, tactician, treasure_hunter)
Echo: every 2nd skill is repeated for free. Last Stand: the first time it would die it fights on for 3 s, twice as fast, then dies (heals can't save it).
Executioner: enemies it hits that end under 16% HP die (no bosses). Ricochet: attacks bounce to a second enemy for 50%.
Reaper: a kill gives full mana and heals 20%. Giant Slayer: attacks on elites and bosses also deal 1.5% of their max HP. Slow Burn: +3% damage every second of the fight.
First Blood: its first attack always crits and stuns 2 s. Phase Step: every 9 s it dodges 1 hit and steps behind the attacker.
Guardian: once per fight it takes the killing blow for another hero, then gains block (40% of its max HP). Mana Thief: attacks steal mana from the target. Unstable Core: explodes on death for 70% of its max HP.
None is stackable. They are heroes only; gear and spells keep their own perks.

## The other 31 (approved with the same proposal)
Batch A, Nature heroes. The first 9 are in PR 42.
| Hero (`data/units/heroes/`) | Skill | What it does |
|---|---|---|
| tidebloom | Tide of Life | Once per fight a wave brings back 1 fallen hero with 30% HP (on a free cell near its place). If nobody fell, or after that, the wave heals every hero. |
| vesperthorn | Strangler's Shadow | Pulls the rearmost enemy to the front row of the enemies and roots it 3 s, with damage. |
| frostfern | Glass Garden | Freezes 3 enemies (3 s). The first hit on each breaks the ice: shards damage every enemy around it. |
| gloomorchid | Orchid's Kiss | Marks the strongest enemy. After 4 s it takes 40% of all damage it took in that time again. |
| dawnseeder | Sunseed Turrets | Plants 3 light flowers on free cells of your half that shoot for 6 s (effects, not units; can't be hit). |
| rootquake | Faultline | Splits the ground in a column: everyone on it takes damage and is stunned 2 s. |
| cinderbark | Ember Shell | Absorbs hits for 5 s (takes less damage), then explodes around itself for half of what it took. |
| nightivy | Thousand Eyes | 5 arrows, each at the enemy with the least HP. Every kill gives 1 arrow more (at most 5 extra). |
| lumenleaf | Prism Split | The next skill of every other hero is cast twice (the repeat does not count again, no chain with Echo). |
| sporeveil | Mushroom Kin | Enemies that die within 8 s come back as a mushroom that fights for you (small unit, at most 3, never a boss, not a hero for relics or wins). |
| thornmaw | Devour | Eats an enemy below 20% HP (no bosses): heals itself and stays stronger for the fight. Nobody that low: a bite for damage. |
| ashblossom | Ash Rebirth | 2 s as ashes, can't be targeted or hit. Returns with an explosion behind the weakest enemy. |
| moonwillow | Moon Bond | For 5 s takes all damage of the weakest other hero (it can't die from it below 1 HP). Then both are healed. |
| prismroot | Rainbow Shot | A shot that bounces along 5 enemies (may repeat with fewer), each time with another element. |

Batch B, Mech heroes.
| Hero | Skill | What it does |
|---|---|---|
| voltstrider | Chain Blink | Flashes along 4 enemies, hits them all, returns to its cell with block. |
| hydra_drive | Three-Headed Flood | 3 water beams on 3 enemies for 3 s. When a target dies the other beams get stronger. |
| gravemind_unit | Hostile Takeover | The weakest enemy fights for you for 5 s. A boss is stunned 1 s instead. The fight still ends when only taken-over enemies are left. |
| bloom_engine | Repair Swarm | For 5 s healing on the team is doubled and what goes above max HP becomes block. Starts with a small heal. |
| railthorn | Overcharged Rail | Charges 2 s, then shoots through a whole column. Every enemy hit makes the shot stronger for the next. |
| nightforge | Soulforged Blade | For the rest of the fight its attack grows with every enemy that dies, by whoever, and its attacks also hit the enemies next to the target. Casting again adds a hit. |
| sunlance | Orbital Lance | A beam from the sky follows the strongest enemy for 3 s and burns everything on its path. |
| cryo_frame | Absolute Zero | All enemies are frozen 2 s, bosses 1 s. |
| dynamo_wisp | Overload | Every other hero gets full mana; it can't cast itself for 4 s. Must not loop between two of them. |
| magma_core_mkii | Meltdown | A lava field around it grows every second. When it dies the field explodes. |
| tidebreaker | Depth Charge | A wave pushes the front enemies 2 rows back, with damage. Who hits the edge or another unit is stunned 1.5 s. |
| circuit_sage | Rewind | The HP of the team goes back to that of 4 s ago, only when that is more (no revival). |
| razor_dronekeeper | Drone Hive | 4 drones each attack another enemy, and each takes 1 hit for it. |
| verdant_gear | Overgrow | Twice as big, a huge block, all enemies target it. When the block breaks thorns fly at all enemies around it. |
| stormpiercer | Eye of the Storm | A whirlpool pulls all enemies to one point (bosses stay), with damage. |
| hellcoil | Overheat | 4 s attacks 3x as fast but loses HP (never dies from it). A kill heals it back. |
| titan_relay | Titanfall | Jumps up and lands where most enemies stand: damage, and everyone around is knocked away from the crater. |

Events for these: `fusion` / `fusion_end` / `zone` / `zone_end` as above, plus `fusion_step` {unit, id, step: String, targets: [ids], cells: [Vector2i]} for
every later visible moment (a shot of a turret, a shard burst, a beam moving, a landing).

## The 20 heroes that stay (Davy, 2026-12-22 23:18)
Raincaller, Tidebloom, Cryo-Frame, Stormpiercer, Mosswarden, Briarwyn, Bloom Engine, Titan Relay, Emberroot, Wildspark, Pyroclast, Hellcoil,
Nightivy, Gloomorchid, Nullwing, Gravemind Unit, Solpetal, Lumenleaf, Aegis-01, Voltstrider. The other 20 are shelved: off, nothing deleted,
maybe locked characters later. Their finished fusion rules stay; batch B only gets the 7 Mech heroes of this list now.
Stormpiercer, Voltstrider and Wildspark may move to a new Lightning element: always read the element from the unit, never write it in a rule or effect.

`fusion_step` names of batch B: voltstrider `blink` (one per target, cells [from, to]) and `home`; gravemind_unit `takeover` (target) and `release`
(target), or `stun` for a boss; bloom_engine `overheal` (target; at most 1 per second per hero); cryo_frame `thaw` (targets); stormpiercer `pull`
(targets, cells [point]); hellcoil `cooldown` (at the end) and `refuel` (after a kill); titan_relay `launch` and `land` (targets, cells [crater]).
A unit that changes place uses the existing move event of the sim, so tokens follow by themselves.

## Status
Done: all 20 active heroes (rules, effects, balance). Shelved: `shelved = true` in `data/cards/heroes/<id>.tres`; remove it to bring a hero back.

## To do when shelved heroes come back
- Rules ready, effects missing in `scripts/ui/fusion_fx_nature.gd`: Vesperthorn, Frostfern, Dawnseeder, Rootquake, Cinderbark, Thornmaw, Ashblossom, Moonwillow, Prismroot.
- Nothing built: Hydra-Drive, Railthorn, Nightforge, Sunlance, Dynamo Wisp, Magma Core MkII, Tidebreaker, Circuit Sage, Razor Dronekeeper, Verdant Gear.
