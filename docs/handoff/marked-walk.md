# Marked enemies walk or fly to David, merged range, heals on David, healer enemies

From Davy's F1 notes of 26 Dec. David only; Gwyn's tests keep passing. No tuning of numbers.

## 1. MarkRules: how a marked enemy gets to David (replaces "strikes from where it stands")
- Kinds: boss (`is_boss`): as now, from where it stands, even turns only. Ranged (`attack_range` >= 3): shoots from where it
  stands. Flyer (new `UnitData.flies`: dawn_lion, sparkmite, ophan): when the turn starts to run it flies to the free cell
  nearest `PLAYER_CELL` (event "jump" like the Assassins, target = the commander) and strikes all its attacks from there.
  Walker (the rest): runs to David over the floor; it strikes him only within 2 cells of `PLAYER_CELL`. A marked walker's step
  costs a third of a normal step (`MarkRules.RUN`). With its way closed it attacks a hero in reach instead, never David from afar.
- Order of marking: boss on even turns, ranged (`Hunt.PLAYER` first), flyers, walkers already on their way, other melee,
  tanks (`UnitClass.SENTINEL`) last; among equals who was marked least. The rule "nobody twice in a row" goes, also
  its text and tests; bosses stay on even turns. Count per fight is unchanged.
- Own skill: a marked boss, ranged or flying enemy as now. A walker's skill reaches David only if it stands within 2 cells of him
  when the skill goes off, else its normal targets.
- Come at Me is unchanged (everyone strikes from where it stands). Taunts and totems still draw marked enemies away.
- `EnemyPlans`: target David, `hits` = attacks left after the run (0 is fine), plan and result agree when nothing gets in the way.
  New `sim.marks.is_running(unit)`: marked walker that is not there yet; and `EnemyPlans.on_you` gets "running" (how many come
  but do not hit this turn).
## 2. `FightSetup`: a merged hero keeps the attack range of the kept hero (no `maxi` of both halves). Also what popups say.
## 3. Healing on David
- A card that heals one hero (`HealEffect` with ALLY or WEAKEST_ALLY, count 1) can be put on David as well: `focus` = commander.
  Then its whole effect for one hero goes to David (Regen, Block, Shield, cleanse too; what cannot work on him is skipped).
  Played without a choice it picks as now. `AimRules.card_picks` / `aim_targets` and `card_refusal` allow him; also with no
  wounded hero, or no hero at all. `BattleBot` heals David when his HP share is under 50% and lower than every hero's.
  The card's text gets "or David" ("Heal 30 to the weakest hero or David"), by `you_name()`.
## 4. Healer and cleanser enemies (`content`, existing art, existing effects)
- Slime: its skill also removes Burn from all monsters. Bog Witch: also removes Poison from all monsters.
  Marble Sentinel: also removes Burn and Poison from all monsters. Seraph Archer: also heals the weakest monster.
  The heal is about a quarter of a normal monster's HP at that level. Their skill text says it by itself.
## 5. Screen (`ui`)
- Badge "David" and arrow also for one that is running (`is_running`); it says "Runs to David" in `EnemyInfo`, and the line
  over the plate counts it: "1 enemy runs to David". A flyer visibly flies there (arc), a runner walks quicker.
- Healing cards for one hero can be dragged on or clicked at David's figure and plate; both light up as a target.
## Teams: battle 1-3, content 4, ui 5, main session measures once.
