# Battle: bans, tricks, hunters, bosses and enemy plans

## Bans, tricks, hunters and purse
- `BanRules` = `sim.ban_rules` (`use_bans(bans, off_turns)` before `start()`, boss fights) and `TrickRules` = `sim.trick_rules` (`encounter.trick`, Epics); null when unused. Both belong to `sim.leader`, the first enemy, and stop when it dies (a trick also while it is taken over). The texts in `data/bans` / `data/tricks` are the rule.
- Ask `card_refusal` / `skill_refusal` / `own_skill_refusal` / `slot_refusal` ("" = fine) and `extra_cost(card)`, never the rules themselves. `FightDeck.bind(sim)` makes `pay`, `cost_of`, `is_spent` and the size of a hand follow them; after each draw the owner of the hand calls `trick_rules.freeze(hand)`.
- Element lock: `ban_rules.damage_factor` in `deal_damage` and `DamagePreview` (not basic attacks, relics, recipes, totems, DoT), `mult.muted_element` for the Mult. One Bang: `next_cast()` hands out the changed `combo_type`. Hostage: `flags["wake"]`; `_stands_alone()` = You are the target and your own ally.
- Tricks work in `on_turn` (after `turn_start`), the thief and the blast in `on_turn_end`. A bomb is an enemy with `flags["bomb"]`: `_enemies_left()` does not count it, it pays no gold. Its curses (`add_curse` with `fight_only`) go in the draw pile, not in the run's deck.
- Purse: `use_purse(gold)`, `gold_lost()`, `spend_purse(n)`; the sim never touches the run's gold.
- Hunters (`UnitData.hunt`): `hunt_target(unit)` is the one choice, also for `EnemyPlans`; looked up when a turn starts to run (`_aim_hunters`). BACKLINE jumps with the code of the Assassins, PLAYER uses `_advance_on_player` while its skill still hits heroes. Taunts, then any totem, draw them all. A living Elder Spirit (`HeroMoves.DRAWS_ALL`) is a taunt on every enemy, renewed each turn, the newest one wins.

- Called enemies (`CallEffect`, `CallRules`, flag `called` = caller id, event `called`): skill of an enemy only, free enemy cells nearest it, at most `most` alive per caller; beaten like any enemy and stay when it dies, but no gold, never marked, never the leader.
- Composed Eternal fights (`EncounterSlot.elite`): every such unit is `BattleUnit.is_elite` (gold bounty, no charm, Giant Slayer, never copied); Elites without `with_mobs` get no reinforcements; with a `rule` only the first enemy is `is_boss`.

## Boss rules
- `BossRules` (`sim.boss_rules`, null without `EncounterData.rule`): one rule per boss, in the form of the act (`hp_factors`, `attack_factors`, `skill_factors` for the flat skill damage). No rng. Hooks: `on_tick` (bite, strike), `on_card` (from `_count_card`, before the card's effects), `on_cast`, `damage_factor` (his damage; also scales the flat damage of his skill), `incoming` (damage to the boss). `status(sim)` is for the screen, event `boss_rule` {id, step, unit}.
- The Mult side is in `TeamMult`: `chain_limit`, `break_keeps`, `broke`, `order_gain()` (Mult of the card order only) and `eat()`.
- Such a boss takes no harm from floor spots (`spot_of`); its company has at most the level of the world.

- Growth (`BossGrowth`, values `thorns` / `regen` / `strength` / `burn`, Moth Empress): the gains come when a turn starts to be planned, from turn 2 of the round (hook `on_turn`, step `grow` {gains}; `status()` has `next` and `burn`). Her skill puts `burn` Burn on David, as part of that skill (Block stops it). The plan's David row has `burn`, `on_you` has `burn` and counts its HP in `loss`. Forms: world 1 = first, last world and Eternal = third; the middle one needs 3 worlds.

## Passives (`UnitPassives`, data `data/passives/`, `PassiveData`)
- `BattleUnit.passives` = fixed ones (`UnitData.passives`) + given ones: `use_passives(given, round)` before `start()`, index in `EncounterData.enemies` -> ids. `UnitPassives.draw()` picks, `rows()` words them, event `passive` {id, unit}.
- A refused status is stopped before Block, in `add_status` / `stun` (`_immune` for dry runs). The worldeater's own choke ignores Timeless.
- Anything new that moves or pulls an enemy asks `has(unit, &"rooted")`; a new way to deal Thorns damage uses cause "Thorns".

## Boss skills (`BossSkills` = `sim.boss_skills`, null without a boss with skills; data `data/boss_skills/`, spec `docs/boss-skills.md`)
- 1/2/3 extra skills by form, one per odd turn (form 1 from turn 3), 1 s into the fighting, fixed rotation, no rng; a boss that cannot act loses it. `next()` is announced while planning. Each skill is a function `_<id>`; numbers in its `values`.
- Damage is `power`% of `boss.attack` through `deal_damage`; `casting` keeps `BossRules.damage_factor` from applying the form's attack factor twice. Events `boss_skill` (before its effects) and `boss_skill_end`.
- They touch the player's tools: `TeamMult.shatter()` / `sealed_element` (also refuses cards of that element, `card_refusal` "<Element> is sealed": merged spells only when both halves are; own skills, hero SKILLs and the recipe slot stay), `RecipeRules.known` (set by the screen) / `eaten` (back on the worldeater's choke, `recipes_back`).
- Balance (2026-12-24, 2 x 48 runs): the fights before the final boss barely change the win rate; the final boss is where skill damage costs runs.

## Enemy plans
- Enemy plans (`EnemyPlans`): `all(sim)` = per enemy whom it attacks, how often and how hard, and the skill that goes off when this turn runs (dry run, changes nothing); `skills_on(plans)` = what comes for each of your units. Random targets are drawn when planning starts (`unit.skill_aims`), so the plan is what happens. `head_start` staggers the bars of a group. Skill damage of enemies = text amount x `skill_factor` (`rules.enemy_skill_start/_end`), basic attacks follow `enemy_attack_start/_end`; the extra skills of a boss (`BossSkills`) count in % of its attack. A new boss skill that hits needs a line in `BossSkills.planned_hits`; one that hits all heroes or a row takes the Spirits along (`SpiritRules.reached`).
- Spirits (`SpiritRules`): an area skill of a boss (extra skill or its own cast) kills an ordinary Spirit, an Elder Spirit and a returned enemy take it like a hero. Random hits can land on one too. Skills on one hero, mirrored and drawn ones leave Spirits alone.
- Enemy heals and Shield: `grows` on `HealEffect` / `ShieldEffect` makes the amount of an enemy x `max_hp / data.max_hp` of the caster (`HealRules.growth`), shown so by `ability_text`, which also words both sides for the player (`OWN_WORDS`, order matters).

## Marks (`MarkRules` = `sim.marks`, `use_marks(count)` before `start()`, null when unused; David only)
- Drawn when a turn starts to be planned, before `EnemyPlans.draw_targets`, no rng. Order: boss (even turns only), ranged (`attack_range` >= 3), flyers (`UnitData.flies`), walkers on their way (marked the turn before, within reach, or `Hunt.PLAYER`), other melee, tanks (`SENTINEL`) last; within one, `Hunt.PLAYER` first, then who was marked least. The same enemy may be marked turn after turn. Never summons, bombs, `wake`, enemies stunned for the whole turn or ones held in melee.
- Held in melee (`held_by()`): a walker or flyer (marked, or `Hunt.PLAYER`) 1 cell from a hero (no totem, summon or `wake`) that targets it or that it targets fights that hero and no longer goes for You; taunts, totems and Come at Me go first. Bosses and ranged enemies are never held.
- `goes_for_you(unit)`: marked, not held in melee and not drawn away by a taunt or totem (Come at Me wins: everyone strikes from where it stands). How it gets there (`kind_of`, `act()`):
  - boss and ranged strike You from where they stand;
  - a flyer jumps (event `jump`, target = commander) to the free cell nearest `PLAYER_CELL` and strikes from there;
  - a walker runs over the floor (a step costs `RUN` = a third of a normal one) and strikes You only within `REACH` = 2 cells of `PLAYER_CELL`. With its way closed it attacks a hero in reach, never You from afar. `is_running(unit)` = not there yet.
- Its harmful skill goes to You (all heroes: heroes and You); a walker's only if it is within `REACH` when the skill goes off. Of several random hits (`hits` > 1 or `target_count` > 1) only the 1st, 4th, 7th... go to You, the rest stay on the drawn heroes; with no hero left all go to You. Extra boss skills do not change.
- Its attacks and own skill on You x `rules.mark_damage[world - 1]`, in `deal_damage` and `EnemyPlans.hit`.
- `EnemyPlans` for a runner: target You, `hits` = attacks left after the run (0 is fine; `hits_after_run`); a closed-in one shows the hero it hits.
- Plan and fight agree: a hero holds already when it will pick that enemy (`MoveRules.next_target`), an enemy without a target takes the announced one before heroes move (`_aim_hunters`), and a skill set off while planning gets its targets at once (`BossRules.strikes_now`, `EnemyPlans.draw_targets_of`).
- Random skill targets are stored unredirected (`marks.drawing`), so a totem placed while planning keeps plan and hit alike.
- `EnemyPlans.on_you(plans, sim)`: what comes for You (`attackers`, `attacks`, `skills`, `shield`, `loss`, `deadly`, `running` = runners that do not hit this turn).
- David as target (`DavidTarget`, rules in `battle-combat.md`): a card for one hero can be played with `focus` = commander; `DavidTarget.can(sim, card)` tells the screen; `aim_targets(card, aim, sim.commander)` lights him. Without a choice it picks as before. `BattleBot` heals and protects him below half HP when his share is the lowest.

## Turn forecast (`TurnForecast.of(sim)`, only while planning)
- Unit id (heroes, totems, `player`) -> `{"total", "falls", "sources": [{"unit", "name", "kind" (attack / skill / status / world_end), "hits", "damage"}]}`, sim points, Block and Shield taken off. Use it for every "what can I lose" number; `EnemyPlans` only says what an enemy intends now (heroes walk, a later skill moves on when an earlier one fells its target, Thorns, Burn, World End).
- It plays the turn on the sim itself without crits or enemy misses (`sim.forecasting`, own rng) and `SimSnapshot` puts everything back; queued skill cards count. About 7 ms, up to 70 ms late in big fights: call when the plan changes, never per frame. New fight state must live in scripted objects, arrays or dictionaries on the sim (not in a Resource or a static var), or the snapshot misses it.
- Without crits it matches the real turn (99.8% of hero turns, passive player, 26 Dec); enemy crits are what can still fell a hero unannounced.
- `died` of your side (David too) carries `by`, `cause`, `amount` of the killing blow; `damage` events carry `cause`, `lose_hp` events `source`.
