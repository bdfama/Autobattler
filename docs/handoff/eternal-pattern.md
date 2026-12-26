# Eternal pattern (Davy, 26 Dec)
Goal: Eternal is built in blocks of 3 fights (a block = one Eternal "world", shop after each). "f" = Eternal fight = `eternal_score() + 1`.

| Fight | Round 1 | Round 2 | node type |
|---|---|---|---|
| 1 | mobs | - | FIGHT |
| 2 | mobs | 1 Elite (2 passives) | ELITE |
| 3 | 2 Elites (1 passive each) | boss + 1 Elite (1 passive) | BOSS |
| 4 | 1 Elite | - | ELITE |
| 5 | 1 Elite + mobs | 2 Elites + mobs | ELITE |
| 6 | 2 Elites + boss | - | BOSS |

- 7-9, 10-12... repeat 4-6. In block b >= 2 every Elite has b passives, the boss its fixed one + b. Block 1 boss: fixed + 1.
- Every mob in Eternal is level 3. "Elite" without "+ mobs" stands alone: no company, no reinforcements.
- After fight 10, relics go off for good, spread evenly: after winning f-1, the number off is ceil(owned * (f - 10) / 10), so all at f = 20. Items (kind ITEM, worn and in the bag) the same from f = 21, all at 30. Random from the run's seed. Owned = on + off. From f = 20 the shop sells no relics, from 30 no items.
- They go off the moment fight f-1 is won, so map and shop show it before the fight. On the field they are shown as extra passives of the first Elite of the next fight.

## Shared interface
- `EncounterSlot.elite`, `EncounterData.parts`, `EncounterData.with_mobs` exist already (added with this file).
- `EternalSquad.compose(parts: Array[EncounterData], with_mobs: bool) -> EncounterData` (`scripts/data/eternal_squad.gd`, team run): NORMAL part = all its slots at level 3; ELITE part = its first slot with `elite = true` (own level), + its company at level 3 with `with_mobs`; BOSS part = its first slot only, always first. Kind, id, rule, trick, champion, final_boss of the first part (boss first; no trick beside a boss); names joined with " & "; gold = the highest. Cells never overlap, two leads stand apart. Never edits the data files (duplicate slots).

## battle
A round can hold several `elite` slots, also beside a boss. Elite treatment per unit (`BattleUnit.is_elite`), not only for `sim.leader`: gold bounty, `WispCards._is_big`, no reinforcement copies. `is_boss` only the first enemy when the encounter has a `rule`, even if a former boss beside it has more HP. A composed encounter without mobs gets no reinforcements. The trick stays with the leader. Both in FightSetup and RoundRules. BlowLimit stays off in Eternal. Own tests.

## run
New `eternal_squad.gd` (above) and `eternal_pattern.gd` (`EternalPattern`, autoload folder: which node types, squads and passive counts; `elite_passives(block, place)`, `boss_passives(block)`), called from `RunMap` (generate_map, add_opening, ensure_openings, is_line). Two Elites are always different units and tricks. Save and load composed encounters (`RunSave`, by parts). `EternalFade` (`eternal_fade.gd`): moves relics from `relics` to `relics_off` and items to `items_off` (both saved), `last_off` = what the last win switched off. Offers never sell what is off. Old Eternal saves go on: unfought nodes of the old shape get the new pattern in place. Existing tests that describe the old Eternal shape change with it.

## ui (after battle and run)
Map cards name both Elites and the rounds; the hint of the map says what goes off next (`last_off`: "Switched off for good: X"); relic bar greys what is off; two Elites on the field are both recognisable as Elite. Only when the passives thread is on main: each Elite's passives and the switched-off relics on it.

## Then
Hook up passives (thread "Alle nieuwe kaarten in game bouwen", pool of 14), full suite, bot measurement: fight reached in Eternal per build with full level heroes and some relics.
