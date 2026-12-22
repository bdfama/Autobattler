# Merge skills

Davy approved this on 2026-12-22 ("build it, choose 1 skill"). Proposal: https://claude.ai/artifact/8fXaFfrZMAvVZuzEUTGA2h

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
- `CardInstance.active_skills(true)` returns ONE index for class heroes (`HeroSkill.PART_PICKS = 1`), picked per level with `pick_skill(index, true)`.
- `RunState.merge_heroes(keep, other, part_pick := -1)`: `part_pick` is a HeroSkill index of the new level, -1 = the default.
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

## To do after the first 9
The other 31 heroes from the proposal document, in the same files.
