# Fights in two rounds (Davy, 26 Dec)

Goal: a run stays 2 worlds x 3 fights, but fights 2 and 3 have two rounds, so there is time to save up for an ultimate.
- Davy's answer: 1.1 mobs. 1.2 mobs, then the Epic with its mobs. 1.3 mobs, then the boss.
  2.1 mobs. 2.2 mobs, then the Epic with its mobs. 2.3 an Epic with its mobs, then the boss. Eternal: like world 2.

Rules:
- One `BattleSim`. Everything on your side carries over: hand, energy, Mult, HP, statuses, charge, ultimate, gold earned.
- The sim is built with the FIRST round's encounter; `sim.use_next_round(encounter)` before `start()` registers the next.
  Fights without it behave exactly as now, event for event (same seed, same result).
- All enemies of round 1 dead: the fight is not won. Killed while planning: round 2 comes at once. Killed while the
  turn runs: at the end of that turn, before the next planning. A trick of round 1 ends there (gold back, bomb and locks gone).
- Round 2 enemies are built like at a start: kind factors, reinforcements, boss mark, BossRules, BossSkills, bans (`use_bans`
  waits until the boss is there), hunters jump, marks, plans, start block, unique ids. They stand on their cells, or the nearest free one.
- Turn counts that belong to the boss (first extra skill, boss rule turns) and WISPHALO count from the start of the round.
- Losing works as now at any moment. Event `round_start` {round, rounds, units: [ids]}; `sim.round`, `sim.rounds()`, `sim.next_encounter()`.
- `rules.first_round_hp` / `first_round_attack`: factors on enemies of a round that has another after it (start 0.6 / 0.8).

Teams:
1. battle: the rules above in a new `scripts/battle/round_rules.gd`; small hooks elsewhere. Tests `tests/round_tests.gd`, group `rounds`.
2. run: `MapNode.opening` (EncounterData, first round, null = none), filled by RunMap, saved, old saves get one; `RunState.first_encounter()`
   for whoever builds the sim; `prepare_sim` calls `use_next_round`. Par turns and fast-win turns grow for two rounds.
3. ui: round 2 enemies appear with a "ROUND 2" banner (dummy effect), "Round 1/2" in the fight, both rounds on the destination card and in the preparation.
4. balance: rough bot numbers only, first_round factors. One big round comes later, after other threads land.
