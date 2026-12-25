# Block as a count, Burn / Poison / Silence, everything in turns (Davy, 2026-12-24 evening)

Davy decided: 1 Block turns 1 attack into 0 (3 Block = 3 free attacks); Burn is flat damage; Poison does less damage but also lowers defense;
Silence as on the formula page ("no skill progress for 1 turn"); every duration in turns, never seconds. Power is already gone.
Terms are now: Mult, Strength, Crit, Block, Regen, Thorns, Burn, Poison, Weak, Shock, Stun, Silence (12 again).
Another thread divides all HP, attack and damage numbers in `data/` by 5 at the same time: do NOT touch those amounts, only what is listed here.

## Block
- `unit.block` counts hits. A hit (`deal_damage`: attack, skill, spell, reaction, recipe) with damage > 0 on a unit with Block costs 1 Block and does 0 damage.
  Everything else of the hit still happens (statuses, marks, thorns, on-hit).
- "Ignores Block" p%: p% of the damage goes through, the Block point is still used. 100% (and true damage): full damage, no Block used. `strip_block` stays.
- `lose_hp` (Burn, Poison, Thorns, costs, overtime) ignores Block, as now. No Mult, Strength or max HP counts for Block.
- One function in BattleSim takes a hit off Block and is used everywhere (bonds, Moon Bond guard, fusion guard, damage_preview). `stats.blocked` = damage stopped;
  damage dealt counts only HP lost.
- Every source gives a small whole number, never a % of max HP or of skill power:
  - `BlockEffect`: `amount` int, `per_level` float (whole part counts), `max_hp_percent` goes.
  - `UnitData.block_percent`, `HeroClassData.block_percent` / `block_growth` -> `block` (int) and `block_growth` (float per level). Hero twists give none.
  - Hero skills: the shield templates give a fixed count (1 or 2, +1 from level 3), buff BLOCK 1 (2 from level 3).
  - Relic stat "block", perks, tiles, charms, bonds, fusion skills: counts. "+X% Block" rules -> "+1 Block each time".
  - Overheal that becomes Block: 1 Block, at most once per turn per unit. Block per second in an area: 1 Block at the end of the turn.
  - Shield to Sword: Strength per Block point. Bloom Engine bond: every Block left heals a share of max HP.
- Rough size (old points -> count): self or You 50-150 -> 2-3, one hero 100-300 -> 2-4, all heroes or an area -> 1-2; +1 per level or per 2 levels.
  Classes at level 1: Sentinel 2 (+0.5 per level), Warrior 1, Cleric 1, others 0. Relics with 10-20% -> 1, 25-45% -> 2, big ones 3.
- Enemies: only the hard shells keep it: marble_sentinel 2, coil_golem 2, lava_golem 2, elder_treant 2, first_champion 3, void_lich 2, shade_knight 1, slime 1,
  hollow_queen 2, worldeater 2. The rest 0, and those that lose it get `max_hp` x (1 + old percent / 100); the ones that keep it x (1 + half of it).

## Burn, Poison, Regen (points)
- They work once per turn, when the turn ends (`_next_turn`, before skills get ready), not every second. Kill checks and relic hooks as now.
- Burn: loses BURN_POWER (15) HP per point, then all of it is gone. (`endless_burn`: stays.)
- Poison: loses POISON_POWER (5) HP per point, then -1 point. While poisoned the unit takes 3% more damage per point (`poison_damage_taken`, at most 45%),
  in the same place as Shock, also in the preview.
- Regen: heals REGEN_POWER (10) HP per point, then -1 point. Thorns stays 5 per point (THORNS_POWER).
- HeroSkill.stacks() etc. follow: points that together deal about the wanted damage (Burn linear, Poison n(n+1)/2).

## Weak, Shock, Silence, Stun (turns)
- Weak, Shock, Silence are whole turns and count down when a turn ends. Never "a moment" or half a turn for these.
- Silence (status number 6 again): the unit's skill bar gets no progress (also not from effects) while it lasts; a skill that is ready still goes off.
  It counts down after skills got ready. Term text: "Its skill makes no progress." Heroes never get Silence from enemies (those stay Weak).
- Stun stays in ticks inside, but data says turns and the smallest is half a turn (bosses half as long, as now).
- `ApplyStatusEffect` gets `turns: float` for these four (not `stacks`), and `turns_per_level`.
- Water hero skills: Silence 1 turn (was Stun 1 s). Earth hero skills: Stun half a turn, only on the skills that hit one target; the others Weak 1 turn. Dark stays Weak.
- Cards and combos that were Silence before PR 114 are Silence again: frost_shard, abyssal_drown (card and combo), emp_zap, static_jammer, system_crash, black_thunder.

## Durations
- All data and exports in turns: `StatModEffect`, relic / tile / charm / bond / fusion / recipe values, lingering areas, player skills, charm windows and laps.
  Field and value names `seconds` -> `turns`, `every` counts turns; whole turns (round old seconds / 5, at least 1). Internally ticks are fine: turns x `turn_ticks()`.
- "X% of max HP five times per turn", "damage per second" -> one amount per turn, given at the end of the turn. Same total as before.
- Dead fields in seconds that nothing reads: delete them. `fury_seconds` and overtime belong to the other thread (World End): leave them.
- `GameRules.duration_text(turns)`: "1 turn", "half a turn", "2 turns". No text says second, moment or "short time"; `terms_tests` checks that.

## Status (2026-12-25, paused by Davy because of token use)
- Work in progress on this branch only, NOT on main and NOT tested as a whole. The battle agent stopped on the usage limit partway through the four steps:
  rules and data for Block, Burn / Poison / Silence and most durations are converted. `tests/block_turns_tests.gd` does not exist yet.
- Its conversion scripts for `data/` are in /mnt/project-files/block_turns/ (b* Block, c* and d* later steps, t* tests). Main is getting all numbers divided by 5
  (other thread, wait for its word): when merging, take main's numbers and run the conversion again instead of solving each data conflict.
- Scale after the division: STACK_POWER 1, so BURN_POWER 3, POISON_POWER 1, REGEN_POWER 2, THORNS_POWER 1; Block counts are never divided.
- PR 123 (main) added things to convert: `CardData.bonus_block_percent`, `HeroClassData.defense_factor` / `HeroSkill.shield_amount`, the two Lone Wolf
  player skills (seconds = 10). PR 126: World End, enemy HP and attack as one list per world.
- The Block drawing is little shields, one per hit (Davy): `scripts/ui/block_shields.gd` of the UI thread; set its `BLOCK_IS_HITS` to true when this lands.
- Still to do: merge main, tests green, the new test file, check single cards (`content`) and texts on the screens (`ui`), then tell the formulas thread.
  No win rate measurements (Davy: later, all at once).
