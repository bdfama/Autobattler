# Battle: bans, tricks, hunters, bosses and enemy plans

## Bans, tricks, hunters and purse
- `BanRules` = `sim.ban_rules` (`use_bans(bans, off_turns)` before `start()`, boss fights) and `TrickRules` = `sim.trick_rules` (`encounter.trick`, Epics); null when unused. Both belong to `sim.leader`, the first enemy, and stop when it dies (a trick also while it is taken over). The texts in `data/bans` / `data/tricks` are the rule.
- Ask `card_refusal` / `skill_refusal` / `own_skill_refusal` / `slot_refusal` ("" = fine) and `extra_cost(card)`, never the rules themselves. `FightDeck.bind(sim)` makes `pay`, `cost_of`, `is_spent` and the size of a hand follow them; after each draw the owner of the hand calls `trick_rules.freeze(hand)`.
- Element lock: `ban_rules.damage_factor` in `deal_damage` and `DamagePreview` (not basic attacks, relics, recipes, totems, DoT), `mult.muted_element` for the Mult. One Bang: `next_cast()` hands out the changed `combo_type`. Hostage: `flags["wake"]`; `_stands_alone()` = You are the target and your own ally.
- Tricks work in `on_turn` (after `turn_start`), the thief and the blast in `on_turn_end`. A bomb is an enemy with `flags["bomb"]`: `_enemies_left()` does not count it, it pays no gold. Its curses (`add_curse` with `fight_only`) go in the draw pile, not in the run's deck.
- Purse: `use_purse(gold)`, `gold_lost()`, `spend_purse(n)`; the sim never touches the run's gold.
- Hunters (`UnitData.hunt`): `hunt_target(unit)` is the one choice, also for `EnemyPlans`; looked up when a turn starts to run (`_aim_hunters`). BACKLINE jumps with the code of the Assassins, PLAYER uses `_advance_on_player` while its skill still hits heroes. Taunts, then any totem, draw them all.

## Boss rules
- `BossRules` (`sim.boss_rules`, null without `EncounterData.rule`): one rule per boss, in the form of the act (`hp_factors`, `attack_factors`, `skill_factors` for the flat skill damage). No rng. Hooks: `on_tick` (bite, strike), `on_card` (from `_count_card`, before the card's effects), `on_cast`, `damage_factor` (his damage; also scales the flat damage of his skill), `incoming` (damage to the boss). `status(sim)` is for the screen, event `boss_rule` {id, step, unit}.
- The Mult side is in `TeamMult`: `chain_limit`, `break_keeps`, `broke`, `order_gain()` (Mult of the card order only) and `eat()`.
- Such a boss takes no harm from floor spots (`spot_of`); its company has at most the level of the world.

## Boss skills (`BossSkills` = `sim.boss_skills`, null without a boss with skills; data `data/boss_skills/`, spec `docs/boss-skills.md`)
- 1/2/3 extra skills by form, one per odd turn (form 1 from turn 3), 1 s into the fighting, fixed rotation, no rng; a boss that cannot act loses it. `next()` is announced while planning. Each skill is a function `_<id>`; numbers in its `values`.
- Damage is `power`% of `boss.attack` through `deal_damage`; `casting` keeps `BossRules.damage_factor` from applying the form's attack factor twice. Events `boss_skill` (before its effects) and `boss_skill_end`.
- They touch the player's tools: `TeamMult.shatter()` / `sealed_element`, `RecipeRules.known` (set by the screen) / `eaten` (back on the worldeater's choke, `recipes_back`).
- Balance (2026-12-24, 2 x 48 runs): the fights before the final boss barely change the win rate; the final boss is where skill damage costs runs.

## Enemy plans
- Enemy plans (`EnemyPlans`): `all(sim)` = per enemy whom it attacks, how often and how hard, and the skill that goes off when this turn runs (dry run, changes nothing); `skills_on(plans)` = what comes for each of your units. Random targets are drawn when planning starts (`unit.skill_aims`), so the plan is what happens. `head_start` staggers the bars of a group. Skill damage of enemies = text amount x `skill_factor` (`rules.enemy_skill_start/_end`), basic attacks follow `enemy_attack_start/_end`; the extra skills of a boss (`BossSkills`) count in % of its attack. A new boss skill that hits needs a line in `BossSkills.planned_hits`.
- Enemy heals and Shield: `grows` on `HealEffect` / `ShieldEffect` makes the amount of an enemy x `max_hp / data.max_hp` of the caster (`HealRules.growth`), shown so by `ability_text`, which also words both sides for the player (`OWN_WORDS`, order matters).

## Marks (`MarkRules` = `sim.marks`, `use_marks(count)` before `start()`, null when unused; David only)
- Drawn when a turn starts to be planned, before `EnemyPlans.draw_targets`, no rng: a boss on even turns, then `Hunt.PLAYER` hunters, then who was marked least. Nobody twice in a row except those hunters. Never summons, bombs, `wake` or enemies stunned for the whole turn.
- `goes_for_you(unit)`: marked and not drawn away by a taunt or totem (Come at Me wins). It strikes You from where it stands; its own skill goes to You (all heroes: heroes and You). Of several random hits (`hits` > 1 or `target_count` > 1) only the 1st, 4th, 7th... go to You, the rest stay on the drawn heroes; with no hero left all go to You. Extra boss skills do not change.
- Its attacks and own skill on You x `rules.mark_damage[world - 1]`, in `deal_damage` and `EnemyPlans.hit`.
- Random skill targets are stored unredirected (`marks.drawing`), so a totem placed while planning keeps plan and hit alike.
- `EnemyPlans.on_you(plans, sim)`: what comes for You (`attackers`, `attacks`, `skills`, `shield`, `loss`, `deadly`).

