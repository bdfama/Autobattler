# Battle (BattleSim)

`BattleSim` is pure logic: 10 ticks per second, seeded RNG, `step()` returns events that
`scripts/screens/battle_playback.gd` animates. Spells go through `play_spell()`. `run_to_end()` runs a fight headless.
Battle changes: run the sim with a fixed seed and compare results; keep `tests/run_tests.gd` green.

## Details (`docs/areas/`, read only the one the job is about)
| File | Read it when the job is about |
|---|---|
| `battle-flow.md` | board, layouts, floor spots, turns, charge, attack speed, walking, pace, WISPHALO, growth |
| `battle-combat.md` | damage, Block, statuses, effects, stat mods (keys and caps), reactions, stun, fight stats |
| `battle-cards.md` | aimed cards, clicks, card-set effects and statuses, Legendary cards |
| `battle-heroes.md` | hero skills, shapes, cast range, assassins, skill cards, lingering spells, fusion, perks, CARD kits |
| `battle-mult.md` | Mult, combos, own skills and ultimates, secret recipes |
| `battle-enemies.md` | bans, tricks, hunters, boss rules and boss skills, enemy plans |
| `battle-relics.md` | relic rules, fight deck, gear stats, Spirits, fight gold |

## Always
- Keep it frame-independent and seeded. Data and texts count in turns, never seconds (`ticks(turns)`, 1 turn = 50).
- Commands work only while `planning`; `step()` then only hands out events. A fight replays by turn (`command_log`).
- A rules object that is not in use is null (`relic_rules`, `boss_rules`, `fusion_rules`, ...): check before use.
- A new rule gets its own file; `battle_sim.gd` does not grow (`TEAMS.md`).
- Every new or changed fight effect is a dummy (root `CLAUDE.md`).

## Easy to break
- A new call site that casts wraps itself in `begin_skill()` / `end_skill(previous)`, else Block misses it. Basic attacks never meet Block.
- A new call site of `Effect.apply` sets `_caster` and `_source`, else fight stats are wrong.
- `_aim` and `_chosen` are saved and restored like `_spell_focus`; reactions, relic effects and perks are not limited by an aim.
- Mods: deltas only; `speed` is never written to `attack_ticks`. Roll dice only when a chance is > 0.
- A boss or Elite never dies in one blow (`blow_limit.gd`): a new way to deal damage with several hits opens a blow. Never shown.
- The Mult applies once, in `deal_damage` / `lose_hp`. New damage hooks get the amounts before the Mult.
- `DamagePreview` and dry runs (`outlook`, `EnemyPlans`, `preview`) must match the real hit and change nothing.
- Something new an enemy skill can do to your side must ask `mirrors()` (or `stops_skill()`).
- Shield stops only basic attacks, Block only skills. A protecting effect overrides `Effect.covers_player()`, so a card
  for all heroes covers You too.
- Ask `card_refusal` / `skill_refusal` / `own_skill_refusal` / `slot_refusal`, never the ban or trick rules themselves.
- Ask `ordered_target(unit)` wherever a hero picks its own foe; `sim.is_own_skill(card)`, not `player_skills.has(card)`.
- Put units on cells only through `layout.has_cell`. Never nest follow-up hits: put them off to `on_tick`.
- `relic_damage` never marks and `add_mana` never casts. `flags["wake"]` = untouchable and passive.
- Never hard-code an ultimate's element. The sim never touches the run's gold.
- A new boss skill that hits needs a line in `BossSkills.planned_hits`.
- `rules.hero_element_pairs` is off (Davy, 25 Dec): no gear combos, fusing or hero pair skills.
- David's card breaks and Bridges set off no pair skill (`_element_pairs`); Gwyn's do.

## Balance
- Changing stats or pace levers: re-measure over whole runs (targets in `battle-flow.md`). Raising enemy HP means
  raising `card_power_per_act` and `HeroSkill.DAMAGE_FACTOR` too.

## Where things are
- `scripts/battle/`: `battle_sim.gd` (fight), `battle_unit.gd`, `battle_bot.gd` (headless player), `fight_deck.gd`,
  `board_layout.gd`, `damage_preview.gd`, `enemy_plans.gd`, `fight_counts.gd`, `fight_sources.gd`, `flat_hits.gd` (hit/hurt), `gear_stats.gd` (item numbers).
- Damage and picking live outside the sim, which keeps thin calls to them: `hit_rules.gd` (hits, HP loss, basic attack), `block_rules.gd`,
  `reaction_rules.gd` (marks, reactions), `target_rules.gd` (effect and unit targets), `aim_rules.gd` (card aim and click picks).
- Also outside the sim, same thin calls: cards `spell_play.gd`, `card_order.gd` (combo, pair skill), `card_refusals.gd`, `own_skills.gd`;
  `skill_hand.gd` (charge, skill cards, queue, walk to cast), `cast_aim.gd`, `skill_casting.gd` (`cast_all`, `cast_hero_skill`);
  `status_rules.gd` (heal, Block, statuses, mods, stun), `move_rules.gd` (tick of a unit, hunters, spots), `death_rules.gd`,
  `fight_setup.gd` (building units), `fight_booking.gd` (fight stats).
- Rules, one file each (`*_rules.gd`, e.g. `round_rules.gd`): `team_mult.gd`, recipe, ultimate, player_skill,
  round (two rounds), relic (+`relic_setup`, `relic_stats`, `relic_turns`, `relic_hits`, `relic_deaths`, `relic_casts`, `element_relics`, `relic_points`), boss (+`boss_skills`), ban, trick, linger, totem, perk, mark, wisphalo,
  gold, shield (+`world_growth`: enemy Thorns/Burn damage and card Shield x`card_power`), bench (`set_bench`, only before the first End turn), hero (+`hero_moves`: fight state; casts without it in `fire_moves`, `tide_moves`, `dusk_moves`, `storm_moves`, `skill_moves`, shared `move_book`), fusion (+`fusion_set`, `fusion_nature`, `fusion_mech`).
- `legend_cards.gd` (`sim.legends`: `stolen_hour`, `deja_vu`, `prism_night`, `army_of_the_fallen`, `reckoning`, `shared`; `legend_effect.gd`). A new gain of Block, Shield,
  Thorns, Regen or heal that bypasses `StatusRules` / `ShieldRules` calls `sim.legends.shared`.
- `wisp_cards.gd` (HaloWisp Legendaries, `sim.wisp_cards`, always there; effect `halowisp_effect.gd`; `summons(sim)` runs
  summoned units also without `fusion_rules`).
- `david_target.gd` (cards for one hero that wait for a click, David included).
- `skill_lines.gd` (element line of a damaging SKILL), `skill_cards.gd` (a SKILL counts as a card, first cast only), `live_damage.gd`,
  `element_surges.gd` (one big effect per element, once per fight, David only; thresholds are never shown).
- `scripts/data/effects/` card and skill effects; `scripts/data/relics/` relic effects; `scripts/data/terms.gd` words.
