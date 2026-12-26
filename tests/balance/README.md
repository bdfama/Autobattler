# Balance scripts
- `N=40 bash tests/balance/runs.sh`: whole simulated runs (warrior/mage, with heroes, alone, both). Shows the
  share that clears each act, median floor and per act the win rate, fight length and cards played (~15 s).
- `python3 tests/balance/teams.py hero 2 1 6 400`: random teams of level 2 in act 1, floor 6. Shows how much
  each class (c), element (e) and hero (h) adds to the margin. `pair` does the same for merged heroes.
- Try a rule without editing files: `SET=enemy_hp_factor=1.2 bash ...` or as the last argument of `teams.py`.
- `python3 tests/balance/builds.py [N] [seed] [SET]`: whole runs per build style (`BUILD=<style>` in `runs.gd`, choices in `build_plan.gd`),
  good and weak bot, with win share, HP at the final boss, where runs die and what they end with (48 runs per style and bot, ~3 min).
- Targets: runs with heroes about 40%, the mage alone 15-20% (high risk, high reward; the warrior is not meant to win without heroes, Davy 2026-12-23); classes within 0.05 margin.
- `python3 tests/balance/relics.py 150 [relic,relic] [solo]`: every relic in the same fights with and without it, with a team
  that fits it (`solo` = You without heroes). Shows the change in margin (~75 s for all). Aim for +0.02 to +0.15; growth relics
  count at half their stacks. Not measured here: relics about cards, energy or slots.
- `RELIC=blood_pact N=100 CLS=mage SOLO=1 YOU=1 REF=1 godot --headless --path . -s tests/balance/runs.gd`: whole runs that start
  with a relic. No relic should lift the share of cleared runs far above the rest.
- 2026-12-22, after balancing the relics (200 runs): warrior 39%, mage 43% with heroes; alone warrior 21%, mage 11%.
- `python3 tests/balance/spells.py 150 [spell,spell] [level]`: every spell (and the older combat cards) in the same fights with
  and without one cast; margin change per energy, by `spell_group` and rarity (~2 min for all). Aim per rarity C/R/E/L = 1/1.2/1.3/1.5
  times the group's base (about damage and debuff 0.019, buff 0.024, healing 0.052). AoE elemental damage also sets marks for
  reactions, so it stays high however small the amount.
- `PLAIN=1 ... runs.sh` plays every fight on the full board without floor spots. 2026-12-22 (100 runs per build), plain -> with
  shapes, debuff spots and earned buff spots: mage 70 -> 75%, warrior 48 -> 58% with heroes; alone mage 28 -> 28%, warrior 25 -> 25%.
  Runs with heroes were already above the 40% target before the spots.
- `ONLY="warrior_0_0 mage_0_0" N=100 ... runs.sh` plays only those builds.
- 2026-12-22, 20 heroes (the others shelved), all with a fusion skill: mage 62%, warrior 57% (seeds 0 and 5000, 100 each). `enemy_scaling_per_act`
  3.0 -> 3.5 brings that to mage 47%, warrior 42%; alone mage 10%, warrior 19%.
- 2026-12-22, enemies made stronger for Davy (`enemy_scaling_per_act` 2.3 -> 3.0) with unlimited relics, shop 2.0 and buff tiles in;
  Lone Wolf raised with it. 200 runs per build (seeds 1-100 and `SEED=5000`): mage 75 -> 47%, warrior 69 -> 39% with heroes; alone mage 15%,
  warrior 25%. `SEED` shifts the seeds, so a tuned set can be checked on runs it was not tuned on. With the evened-out
  tiles: mage 46%, warrior 38%.
- Shop in the bot: offers with val >= 2, relics, one surprise pack per shop, a reroll while it still has 120 for a relic after it.
  `REROLL=0`, `PACK=0`, `SET=interest_max=0` turn parts off. 2026-12-22 (200 runs, seeds 1-100 and `SEED=5000`), off / interest /
  reroll / pack / all, full clears: warrior 38/41/38/36/39%, mage 46/49/46/56/54%; alone off -> all: warrior 25 -> 28%, mage 16 -> 19%.
  Gold left at the end with all on: ~200-330; per run 0.4-0.5 packs and under 0.05 rerolls. With `KEEP=40` (rerolls down to 40 gold
  left) it is 39 / 53%, still only 0.1 reroll per run: the bot spends its gold first, so the reroll is barely measured. No enemy or price change.
- `N=500 PART=0 PARTS=4 godot --headless --path . -s tests/balance/fusion.gd` (four parts in parallel, ~2 min): what each fusion
  skill (in the cycle of a merged hero, against the same hero without it) and each rule perk adds. `ONLY=id,id` for some.
  2026-12-22 after evening out: skills +0.025 (Void Twin) to +0.058 (Thornline), median +0.040; perks median +0.022, at most
  +0.035; Reaper +0.004 and Guardian +0.000 have no number to tune (Guardian fires in 4% of fights).
- 2026-12-22, merge skills, 400 runs per build (seeds from 0, 5000, 10000, 15000), before the change -> after evening out:
  mage 44 -> 54%, warrior 35 -> 41%. Mage is above the target; fusion skills and rule perks both add to it.
- 2026-12-23, Mult (card order, skill cards, charms; `mult_hp_per_act` 1.4 / 2.8 / 8, Eternal x1.25 per act; shop and 20 heroes in): the bot
  plays the order that raises the Mult most (`BattleBot`), `ORDER=0` ignores it and never plays a skill card. 80 runs: warrior 42%, mage 67% clear. With `ORDER=0`
  0% / 0% and alone 12% / 12% (32 runs each). Best Mult per fight, median: x2-3 in act 1, x6-7 in act 2, x16-18 in act 3.
  A person plays the order worse than the bot, so its share may lie above the old 40% target. `SET=hp=1.4/2.8/8` tries other HP factors,
  `MAXACT=6` plays on into Eternal.
- 2026-12-22, shop and merge skills together (200 runs, seeds from 0 and 5000): warrior 41%, mage 67%. Mage is far above the target.
- 2026-12-23, enemies walk up to the Player instead of hitting from afar: `solo_damage_factor` 0.3 -> 0.4 makes up for the free
  seconds. With the new shop and merge skills, 200 runs, before -> after: alone mage 11 -> 14%, warrior 20 -> 16%.
- 2026-12-23, Mult together with the walking enemies: alone with 0.5 only warrior 3%, mage 21% (60 runs), so `solo_damage_factor` is back
  to 0.3: warrior 14%, mage 25% (48 runs, `SOLO=1`).
- `for p in 0 1 2; do LOVE=1 N=300 PART=$p PARTS=3 godot --headless --path . -s tests/balance/bonds.gd & done; wait` (~1 min): what each
  love skill adds (without `LOVE=1` also Trust and Close). `TALK=70` in `runs.gd` lets the bot talk at campfires (% fitting answers).
  2026-12-23: love skills +0.04 (Climb On, 3 hits for 8 s, tuned after the whole runs) to +0.07, median +0.047; Trust +0.01 or less, Close catches a hit in ~5% of fights.
  201 runs per class with heroes, TALK=0 -> 70: warrior 44 -> 48%, mage 63 -> 67%; love in 63 / 70% of runs, mostly in act 2.
- 2026-12-23, talking together with Mult, charms and walking enemies (60 runs, `TALK=70`): warrior 56%, mage 68% (Mult alone: 42 / 67%).
- 2026-12-23, a wrong element breaks the combo; same +0.2, Shadow/Light +0.4, opposite +0.5; `mult_hp_per_act` 1.6 / 3.8 / 13 (60 runs,
  `TALK=70`): perfect order (`ORDER=1`) warrior 45%, mage 46%; half right (`ORDER=0.5`) 20 / 35%; everything played at once without
  looking (`ORDER=0.001`) 13 / 35%. Before the break rule all three were the same (48-50 / 60-70%). `PARTS=1` prints what built the Mult.
  Alone (24 runs): 8 / 16%, as good as unchanged by `solo_damage_factor` 0.25.
- 2026-12-23, all 21 heroes talk, combo break in: love skills +0.03 (Sunrise Vow, Catch!, Climb On) to +0.08 (Spare Parts, Last Waltz), median +0.056;
  the test plays no hand, so Catch! counts too low. 80 runs, TALK=0 -> 70: warrior 30 -> 40%, mage 51 -> 48% (about 5 points of noise each).
- Final bosses: `ORDER=0.5 N=64 NSOLO=48 bash tests/balance/final_boss.sh snap /tmp/fb <seed>` saves every team that reaches the
  last boss (~2 min; repeat with seeds 100 apart), `REPS=2 bash tests/balance/final_boss.sh play /tmp/fb` plays them against the
  four final and three old act 3 bosses (~3 min; `VS=worldeater` for one). Aim: final bosses within ~6 points, 5-12 under the old ones.
  2026-12-23, tuned on seeds 0-400, checked on 5000-5400 (~80 teams per class, 49 alone), warrior/mage/alone, before -> after:
  queen 94/99/100 -> 89/91/95, worldeater 99/100/100 -> 94/89/88, champion 97/97/95 -> 94/91/91, moth 99/98/100 -> 90/89/90;
  old bosses 99/100/100. Median fight 25 -> 35 s (alone 14 -> 26 s), overtime 1 -> 6%. `ORDER=1` (seeds 6000-6200): 92-98 / 86-98 / 85-98.
- 2026-12-23, slower fights for Davy (enemy HP up, attack down, `skill_card_seconds` 10, overtime 100 / max 300 s; 100 runs per class,
  `TALK=70 REF=1`, seeds 60000-90000, before -> after): median normal fight mage 5/12/17 -> 12/21/28 s per act, warrior 13/16/21 -> 28/24/28 s;
  bosses 6-23 -> 23-39 (mage), 11-26 -> 25-39 s (warrior); full clears mage 51 -> 51%, warrior 38 -> 39%; alone mage 23 -> 20%, warrior 6 -> 5%.
- 2026-12-23, after that: act 1 of `mult_hp_per_act` 2.8 -> 1.8 (2.8 killed 30% of warrior runs on floors 1-4, now 11%, before the slower fights
  7%) and fury (`fury_seconds` 45, +4% damage per second for both sides). 70 runs per class, seeds 100000 and 110000: median normal fight
  mage 8/18/22 s, warrior 19/25/28 s (p90 12-55); bosses 16-35 and 19-39 s; full clears mage 54%, warrior 44%.
- 2026-12-23, Chain / Bridge / Detonate: Dark and Light no longer fit everything, so the Mult grows slower (best per fight, median 2.6 / 4 / 8) and
  `mult_hp_per_act` went 1.8 / 4.4 / 13 -> 1.8 / 2.8 / 7. The bot plays a Bridge when nothing fits and a Detonate from x2.5 (`BattleBot.worth`).
- `python3 tests/balance/charms.py [FIGHTS] [charm,charm] [long]`: every timed charm in the same bot fights (with cards) with and
  without it, acts 1-3, next to two plain +0.2 charms (~1.5 min at 8 fights; tune with 40, ~8 min). `long` = first fight about 40 s
  (enemy HP x2.6, lower attack). `runs.gd` takes `CHARMS=0` (no charms) and `CHARM=<id>` (starts with it).
- 2026-12-23, timed charms evened out (40 fights per act, +/-0.015), long fights C/U/R/E/L +0.01/+0.03/+0.02/+0.05/+0.01, current
  fights +0.04/+0.06/+0.04/+0.08/+0.02. Low for the bot: echo, prism, fuse (it waits for no window), jolt (the 15 s lap eats the hurry),
  firecracker. Whole runs (60 each, current rules), all clears no charms / before / after (target 40%): warrior 3 / 6 / 11%, mage 6 / 6 / 13%.
- 2026-12-23, longer fights with big numbers: all flat numbers x10, `mult_hp_per_act` 3.4 / 3.8 / 10, enemy attack factors 0.33 / 0.35 / 0.3, fury from
  75 s, overtime from 140 s, the player's own skills in. Damage spells do 22% less at level 1, the same at level 2 and more after that (the mage won act 1 too fast).
  28 runs per class on seeds that were not tuned on (from 700000): warrior 46%, mage 46% clear. First fight, median: warrior 43 s, mage 20 s
  (the warrior starts with one hero on the board, the mage with two). Alone (24 runs): warrior 4%, mage 37%, not tuned yet.
  The bot uses its own Detonate from x2.5 or when only a short combo is lost. Rows show the median of the biggest hit per fight.
- 2026-12-23, Lightning enemies in (27 runs, seeds from 200 and 300): act 1 fights 100% won in ~27 s (Static Swarm 26 s, Storm Nest 28 s, Coil Works 30 s),
  act 2 Storm Pack 89% in 68 s, Stormhorn 93% in 65 s (Tide Leviathan 92%, Ember Tyrant 87%), act 3 Thunder Patrol 100% in 72 s: the same as the other fights.
- 2026-12-23, after timed charms (60 runs, seeds 800000, `REF=1`): `mult_hp_per_act` 4.4 / 3.3 / 4.9, boss HP 2.8, attack 0.35 / 0.37 / 0.33,
  `solo_damage_factor` 0.25, Battle Hardened +5% HP, +0% attack (was 15 / 10): clear warrior 50%, mage 41%; normal fights 24-54 s,
  bosses 46-77 s; seeds 900000: warrior 38%, mage 46%. Without charms (30 runs) 36 / 23%; alone (30 runs) 20 / 56% (mage alone too strong). Seed sets differ by up to 20
  points per class, so compare on two. `RAW=1` prints one line per fight (seed act kind floor won seconds hit).
- 2026-12-23, final bosses after the big numbers and longer fights (`ORDER=0.5`, 115 teams with heroes from seeds 0 and 5000, 2 fights each): the plain x10
  gave 97% wins with 81-93 s for the queen, so she has half the HP and all four hit harder. Now warrior/mage: queen 98/90%, worldeater 98/90%,
  champion 98/90%, moth 95/85%; old bosses 100%. Median 44 s, the queen 58-71 s. Alone (37 teams) 66%.
- 2026-12-23, one boss per world with rules (20 runs per class, seeds 9000, rough, before Davy's new run setup): clear warrior 20%, mage 15%.
  Bosses won in world 1 / 2 / 3: warrior 88 / 100 / 57%, mage 63 / 63 / 100% (3 fights); 45-60 s, 60-84 s and about 110 s. Tune once the new run setup is in.
- 2026-12-23, Light enemies in (90 warrior runs, seeds from 0, 400 and 800, rough): act 1 Halo Choir 100% in 33 s, Dawn Watch 94% in 27 s, Marble Gate 100% in 36 s;
  act 2 Sun Pride 90% in 50 s (Storm Pack 85%, 63 s); act 3 Radiant Host 86% in 99 s (Thunder Patrol 80%, 93 s). The Ophan was met 7 times only: 133 s in act 2, with heal 120 -> 60 still 116 s (Stormhorn 93 s), so HP went from 3500 to 3000 (not measured again).
- 2026-12-24, whole game after the new run rules and the recipes (80 runs per class, seeds 801000-804000, 20 per final boss, `REF=1`, the bot knows
  every recipe; `RECIPES=0` = none): clear warrior 45%, mage 59% (chosen target 50%; before: 54 / 100%). First fight 27 / 25 s (was 9 / 5 s).
  Changed: `mult_hp_per_act` 12 / 4.5 / 6, `boss_attack_factor` 0.3, `solo_damage_factor` 1.1, `enemy_hp_per_act` of the Mage 4.2 / 3 / 2.8, Arcane Flow
  without energy, weaker bosses in world 1, a weaker Moth Empress. `SET=class=4/3/2` tries other values of `enemy_hp_per_act`. Without recipes and with
  `ORDER=0.6` 50 / 70% (20 runs). The Moth Empress is still the hardest boss, for the Mage in world 1 and in the final.
- 2026-12-24, low start and strong end for Davy (Power, card damage x0.25, hero attack x1.6 with the same skill power, `STACK_POWER` 5, fallen
  heroes gone for good). `DMG=1` prints one line per fight: act, floor, kind, won, seconds, damage of You, damage of heroes, enemy HP, biggest
  hit, best Mult, hero levels, fallen. 32 runs per class (seeds from 900), before -> after: biggest hit of the first fight warrior
  6,557 -> 780, mage 8,668 -> 2,207; of the last boss 7,380 -> 33,032 and 55,598 -> 232,822; share of the warrior's heroes in the first
  fight 8 -> 32%. Clear: warrior 37% (50% on 20 other seeds), mage 43%.
- 2026-12-24, early fights for Davy (first card 10-20% of an enemy, an early Detonate kills): `early_hp` cuts enemy HP on floors 1-9 of world 1,
  basic strikes 35 -> 110 (+60 per level), Commander's Strike 140 -> 230, a third goblin and slime, `solo_damage_factor` 1.1 -> 1.8 against a
  Mage that got too strong. With flat attacks per turn, 48 runs per class (seeds from 950000): clear warrior 60%, mage 52%. The first four
  fights take the bot 1-2 turns, world 1 bosses 5. `SET=early=0.3/0.25/...` tries other shares.
- 2026-12-24, fight length in turns for Davy (normal 3-5, elite 5-7, boss 7-10, no HP jump into world 2): `mult_hp_per_act` 2.2 / 5 / 8.5 -> 2.2 / 2.1 / 3.7,
  higher `early_hp`, new `enemy_attack_per_act` and `enemy_attack_per_floor`, HP and attack per class, former bosses 30-55% less HP, Bog Witch poison 3 -> 1.
  96 runs per class (seeds from 970000 and 1010000): clear warrior 54%, mage 47%; 48 runs on top of PR 102 (seeds from 1020000): 62 / 58%. Median turns normal / elite / boss, world 1: warrior 3 / 5 / 6,
  mage 3 / 4 / 5; world 2: 4 / 6 / 8 and 4 / 5 / 7; world 3: 5 / 6 / 8 and 5 / 5 / 7. World 1 bosses are short on purpose (Davy found his too long).
  The first fight stays 1-2 turns: the first card must take 10-20% of an enemy. `SET=attack=1.7/0.4/1` and `SET=class_attack=0.9/1.3/1.3` try other attacks;
  attack in world 3 is the knob for the win rate (0.1 is about 10 points). `RUNLOG=1` also gives the wounds, the levels of the heroes lost and the best level.
- 2026-12-24, two worlds, limit of 14 turns, overtime from turn 6 (boss 8), with recipes, spell merges and full hero merges of main in. Measured with two
  players: good (`ORDER=1`) and weak (`MERGE=0 ORDER=0.6`; it needed 13 turns for the last boss where Davy needed 14). Before: a card of the Warrior took 1% of an
  enemy in world 2, a hero skill 2%, HP loss of the Player 0. After, 40 runs each (seeds from 2800000), warrior / mage: clear good 75 / 90%, weak 32 / 10%. Median turns
  good / weak: normal 2-3 / 3-4, last boss 6-7 / 6-8, longest fight 13; HP lost in the last boss fight 6-18 / 48-77%. Aim: the middle of good and weak about 50%.
  `RUNLOG=1` has `bites` (share of an enemy bar per card). New `SET` keys: `cards=1.3/6`, `bosshp=1/0.85`, `bossattack=`.

# Spreadsheet for other AI models
Davy lets several AI models test the balance. They get one spreadsheet and `docs/ai_balance_prompt.md`, and each writes a report with a csv of changes.
- `python3 tests/balance/ai_measure.py /tmp/meas 120 40` (~10 min): whole runs with `RUNLOG=1`, plus the same seeds with one group of rules changed (`TESTS`).
- `python3 tests/balance/ai_workbook.py /tmp/meas out.xlsx "<version>"`: all content, rules, formulas and results. Recalculate the file afterwards.
- The words are in `docs/ai_balance_text.json`: change them together with the rules. `docs/content_guide.json` is older than the turns, so it is not used here.
- `spells.py` and `relics.py` are left out: their fights have no Power and no other cards, so with the enemy HP of now every fight is lost.
- 2026-12-24, hand that stays, steps cost attacks, spells that stay (96 runs, `MAXHAND`): old rules warrior 73%, mage 63%; maximum hand 6: 80 / 64%,
  7: 81 / 68%, 8: 85 / 75%, 9: 82 / 81%. Below 8 the hand gets stuck on cards that don't fit and mage bosses take 1-3 turns more, above it little
  is gained. Chosen: 8. Last bosses take 1-2 turns more than before because walking costs attacks.
- 2026-12-24, twelve terms (`docs/twelve-terms.md`), 60 runs per class (seeds from 990000 and 1100000), on top of PR 112: clear warrior 70%, mage 70%
  (main before it, 30 runs: 80 / 63%). Alone, the terms cost about 20-40 points, because Weak was weaker than the old Disarm and Silence: Weak is 35% now and the
  mage's enemies in world 3 attack 1.3 -> 1.15. The newer merges (PR 109-112) lifted both classes above the 50% target.
- 2026-12-24, cards without a number of uses (60 good and 50 weak runs per class, seeds from 3200000 and 3300000, against main with the same seeds): no real
  change. Last boss won, before -> after: good warrior 71 -> 66%, mage 91 -> 90%; weak 65 -> 52%, 31 -> 29%.
- 2026-12-24, Power removed (Davy). Enemy HP went down by what Power gave on that floor (`mult_hp_per_act` 2.7 / 4.2 / 7 -> 2.7 / 1.93 / 1.5, `enemy_hp_per_floor`
  0.12 -> 0.067, `mult_hp_eternal` 2 -> 1), so fights stay as long. 60 good runs per class, seeds from 3400000, last boss won before -> after: warrior 80 -> 85%,
  mage 95 -> 96%; the same median turns. The biggest hit of the last boss fight is about 3.5x lower (57k -> 16k, 91k -> 27k).
- `GOLD=1` prints a line per fight: seed, act, kind, won, reward, interest, gold earned in the fight; `CARDS=id,id` starts a run with those
  cards. 2026-12-24 (32 to 48 runs, two worlds), reward + interest per cleared world: before fight gold about 290 / 340 for both Players; with it
  Warrior 335 / 525, Mage 400 / 435, Mage with four gold cards 395 / 520 (the bot does not aim for gold).
- 2026-12-24, Davy's choices on the formulas (opposite elements x1.5, Lone Wolf as a skill, 4 / 3 / 2 attacks per turn, wrong order = half damage, no partial
  recipes), good bot (`ORDER=1`), same seeds before -> after on two worlds: 16 runs from 3400000 warrior 87 -> 100%, mage 100 -> 100%; mage without heroes
  (`SOLO=1`, 24 runs from 3500000 and 3600000) 75 -> 67%. Bosses of world 1 take about one turn more. Earlier, before cards without uses, 24 runs from 3100000:
  warrior 75 -> 62%, mage 91 -> 95%. Gold of the mage per cleared world stays about 500. Too easy for a good player: tune last, after World End and the division by 5.
- 2026-12-24, World End (from turn 10, 25/50/75/100% of max HP) replaced fury, overtime and the turn limit; one enemy HP and attack
  list per world (`enemy_hp_start/_end`, `enemy_attack_start/_end`, `eternal_hp_growth`, `eternal_attack_growth`) replaced all per-floor
  and per-act knobs, so `SET=hp=`, `early=` and `attack=` above are gone: use `SET=hp_start=0.9/18.9`, `hp_end=`, `attack_start=`, `attack_end=`
  (and `SET=world_end_turn=12`, `eternal_hp_growth=`). World 1 enemy attack now ends where world 2 starts (much lower than before), bosses
  keep their numbers through `data/boss_rules`. Linear from start to end within a world.
- 2026-12-25, the one measurement after PR 129-132 (Block per hit, Detonate costs energy, cards per rating). Before: every bot cleared 93-100%, because Block piled up
  (20-200 points in a fight) and even 5x boss attack did nothing. Now `max_block` 3, `elite_hp_factor` 2.6, world 2 attack ends at 36, and new factors per boss.
  Good / weak bot (`MERGE=0 ORDER=0.6`), 16 runs each per final boss (`BOSS=`, seeds from 8600000 and 8700000), last boss won and run cleared: Warrior worldeater 87 / 50%,
  moth_empress 68 / 43%, first_champion 56 / 18%, hollow_queen 93 / 50%; Mage 81 / 37%, 68 / 56%, 56 / 37%, 100 / 56% (attack of hollow_queen raised after that).
  Turns, median: floors 1-3 1-3, normal 2-4 (weak up to 5), elite 3-5, boss 4-7 (weak up to 8), 90% within 11. Chest class of the good bot mostly A, S 13-44%; weak bot B or C.
- `tests/balance/builds.gd` (`ACT=1|2`, `N=24`, `BUILD=<id>`): the 12 example builds, without relics and recipes, each with its payoff card ("own") and with a basic
  attack in its place ("strike"), so only the difference between the two counts. 2026-12-25: one payoff takes 30-80% of an enemy bar in world 2 and wins as often or more
  than the attack in every build. The bot of `runs.gd` only takes spells it already owns, so new cards need `CARDS=`: 16 runs with 4-5 build cards / with as many
  ordinary cards, won: Warrior good 13 / 11, weak 9 / 10, Mage good 16 / 16, weak 10 / 8 (error 10-20 points, so no clear difference).
- 2026-12-25, Strike (Bridge, no element, 4x) as the Warrior's only fixed card, before -> after, 16 runs from the same seeds: good 10 -> 14, weak 12 -> 7 won, turns about the same or one more (error 10-20 points).
- 2026-12-25, shop after every fight (60 runs per Player; about 13.5 shops and as many fights per run, was 12.6 fights). The bot now
  spends all its gold (about 30 left, was 350) and wins more: warrior 69 -> 100%, mage 90 -> 100%. Card prices x1.5 (60 / 90 / 125 / 150 / 175)
  and packs 80: warrior 94%, mage 100%; double prices: 87 / 100%. After PR 137 and 138 (heroes no longer mix elements): 82 / 100%. Enemies not changed. The bot locks the shop for a relic it can't pay (`LOCK=0`: never).
  With the reward as free offers in the shop (same content): 78 / 95%, the same within the noise.
- 2026-12-25, Block stops only skills, smaller attacks, big skills (24 runs per bot, `HITS=1` prints the size of enemy hits in % of max HP).
  Median basic attack on Warrior heroes 4-5% in world 1, 5-10% in world 2; skills 30-37% in world 1, 30-70% in world 2, last boss 60-90%. The Mage takes about half.
  Before: attacks 30% late in world 2, skills 6-12%. Won: warrior 100% good / 92% weak, mage 100 / 67%. Too easy, the one balance round comes later.
  World 2 starts low because a level 4 hero must survive its first fights alone.
- 2026-12-25, runs of 4 worlds x 4 fights, rough check only (24 runs per bot, good / weak = `MERGE=0 ORDER=0.6`): Warrior clears 88 / 54%,
  Mage 100 / 67%. Turns, median: normal 2-6, Epic 3-7, boss 4-10.
- 2026-12-25, boss bans, Epic tricks, hunters and no Epic relic (16 runs per row, not tuned): cleared warrior good 50%, weak 19%; mage good 94%, weak 44%.
- `python3 tests/balance/meter.py 40` (~40 s): how fast the meter of the ultimate fills per world and kind of fight; `KEEP_LOG=file` keeps the fights and
  `TRY="card:5,detonate:5;18"` tries other gains and another cap on them. 2026-12-25: David 4 per hero skill, 14 per kill, Gwyn 5 per card, 5 more per
  Detonate, cap 18 per turn: normal fights to fill in worlds 1-4 David 3.1 / 1.8 / 1.5 / 1.5, Gwyn 2.7 / 1.8 / 1.5 / 1.5 (world 1 fights last 2.5 turns, later 4-5).
- `DECK="Glacier" CLS=warrior ...` plays a ready deck of `data/ready_decks.json`. `GOLD=1` also prints fast win and chest gold, and `S seed act spent` per shop.
- `DANGER=1` in `runs.gd` prints per fight how You are doing (hits, lowest HP, hardest turn; see `note_danger`), `GUARD=1` lets the bot play Shield and
  Block when enemies go for You, `SET=mark_damage=1.8/1.4/1/0.7,marks=1/2/2` tries other marks. 2026-12-25, David, 48 runs, before -> after marks (`MarkRules`):
  fights in which nobody hits him 84 -> 7%, good bot clears 56 -> 50%, weak bot 53 -> 23%; HP lost per Epic 3 -> 23%, per boss 18 -> 43%.
- 2026-12-25, runs of 2 worlds (`data/run_plans/worlds_2.tres`), a third less gold (`gold_factor` 1.5 -> 1.0, `fast_win_gold` 10 -> 7, chest 0/15/25/50, Epic +30)
  and one upgrade per world boss. David, 144 runs per bot, seeds from 5000, `GOLD=1 GUARD=1`: 4 worlds before 46 / 33% (good / weak); PR 177 (no perks on David's
  spells) alone made that 15 / 13%; now 42 / 27%. The finale stops about half of the good runs that reach him. Gold per world (good) 518 / 522 -> 366 / 258, of it
  earned by heroes and cards 4 / 41 -> 4 / 25. The plan for 3 worlds (`worlds_3.tres`) gives 38 / 22%.
- `builds.py` / `BUILD=`: the final boss is set by seed (seed % 4, `BOSS=` wins) and `builds.py` prints the clear share per boss.
  `NOMONEY=1`: build_plan.gd takes no money PASSIVE. Diagnosis of a run: `HAND=1` (energy and cards left per turn), `PERK=card|skill`
  (level-ups of the plain bot), `KIT=first|never` (hero CARDs first on ties / not played).
- 2026-12-26, balance round for David (`builds.py 48 9000`, seeds not tuned on, 4 final bosses in turn), good bot before -> after: water 52 -> 79, earth 21 -> 48, fire 6 -> 29,
  dark 8 -> 40, light 33 -> 77, lightning 21 -> 44, duo 23 -> 58, mixed 35 -> 63, heroes 23 -> 44, spells 19 -> 23, gold 13 -> 38, merge 15 -> 38% (about 14 points of noise per
  cell). Causes: First Champion sent all 6 random hits to David, and Tidal Guard was the only common Block for him (same deck 25% without, 60% with it). Winners of the final keep
  about 35-90 HP, not the 25 Davy wants: more boss attack costs the weak builds first. The bot picks cards by Mult, so it can't judge buff cards.
- 2026-12-26, second round (192 good runs per style, seeds from 21000, before -> after): light 73 -> 55, water 69 -> 66, fire 28 -> 32, spells 25 -> 19, merge 41 -> 37, gold 40 -> 36%;
  noise about 7 points, so only Light really moved. It had Block for David on a common of a pool of only 5 (often 2 copies); that Block is now on the Rare Shielded Patch. Damage of cards
  (+20 to 30%) and `card_power_per_act` (+13%) did not move Fire or the one-hero spell build; Block and healing for David do.
