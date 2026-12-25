# David in danger

Goal: David is hit far too little (measured: untouched in 88% of fights). Davy must feel stress that David dies, and
be able to do something about it. David only: `PlayerClassData.marks` is empty for Gwyn, so nothing changes there.

## Rules (`MarkRules`, new file `scripts/battle/mark_rules.gd`, `sim.marks`, null when unused)
- `sim.use_marks(count: int)` before `start()`; `RunState.prepare_sim` calls it with the entry for the kind of fight.
- When a turn starts to be planned (`start()` and every new turn, before `EnemyPlans.draw_targets`) up to `count` living
  enemies are marked: this turn they go for You. No rng. Never: summoned, bombs (`TrickRules.BOMB`), `flags["wake"]`,
  or enemies stunned for the whole turn.
- Order: 1. a boss, on even turns only; 2. hunters with `Hunt.PLAYER`; 3. who was marked least often, then order in `units`.
  Nobody is marked two turns in a row, except `Hunt.PLAYER`. A boss is never marked on an odd turn.
- A marked enemy strikes You from where it stands, like Come at Me (`skill_rules.draws`), all its attacks of the turn, no jumping.
- Its own skill reaches You as well: effects for one or some targets go to You instead, effects for all heroes hit the heroes
  and You. Extra boss skills (`BossSkills`) do not change.
- Counterplay: killing it (no replacement that turn), Stun, Shield, Block, and taunts / totems / Fortress, which draw it
  away from You (then it is simply no longer going for You, attacks and skill). Come at Me wins over all of it.
- Damage of its attacks and own skill on You x `rules.mark_damage[world - 1]` (new `Array[float]` in GameRules, default `[1.0]`, last entry
  for later worlds). In the real hit and in `EnemyPlans.hit` alike.
- `sim.marks.goes_for_you(unit) -> bool` for the screen. `EnemyPlans` must match what happens.
- `EnemyPlans.on_you(plans, sim) -> Dictionary` {"attackers", "attacks" (total damage), "skills" (after Block), "shield",
  "loss" (attacks - Shield + skills, at least 0), "deadly" (loss >= HP)}: counts every enemy that goes for You.

## Teams
1. `battle`: the above + tests in a new `tests/mark_tests.gd` (group `mark`), plus lines in `docs/areas/battle-enemies.md`.
2. `ui`: show it (below). 3. Main session: `prepare_sim`, class data, measuring.

## Screen (while planning)
- A marked enemy: red David badge at its token, always visible (no hover), and a red arrow from it to David's figure.
- David's plate: "2 enemies attack David: -24", and the part of the HP he is about to lose blinks in his HP drop. It follows
  Shield and Block as they are played. "loss >= HP": the line says "David dies this turn!".
- David below 30% HP: slow red pulse along the edges of the screen until he is above it.
- `EnemyInfo` says "Goes for David this turn." Everything drawn in code (dummies), no new art.
