# Battle: damage, statuses, effects, aiming and stats

## Words, statuses, items and curses
- Words: `scripts/data/terms.gd`. `BattleUnit.strength` + status Strength = +1 damage per point once per hit (`FlatHits`, not Burn/Thorns); a hit that did damage still does at least 1. Card Strength grows with `card_power` (`FlatHits.GROWS`, `WorldGrowth.strength`); relic, perk, passive and item Strength are per world or per hero level. Block stops skills: everything between `begin_skill()` and `end_skill(previous)` is one skill, the first hit or debuff on a unit uses 1 Block (`use_block`) and the rest of it on that unit is stopped too (`_stopped`, `is_stopped`). A new call site that casts must wrap itself in them; a non-basic hit outside a cast is a skill of its own. Basic attacks (`basic_attack`) never meet Block. `pierce` % goes through, 100 or true damage uses none; `lose_hp` ignores it. `gain_block(target)` always gives 1, at most `rules.max_block` for everyone. `BattleUnit.start_block` / `UnitData.block` / `HeroClassData.block` is Block at `start()`. No armor or resists; same element hits x`element_same`. `skill_magic` / `skill_armor` are hidden inputs of the skill power. Damage events carry `crit`.
- Statuses (`BattleUnit.Status`, numbers are stored in data): Burn, Poison, Regen, Strength (points), Weak (`weak_factor`), Thorns, Shock (takes `shock_factor`), Silence (its bar gets nothing; on heroes from enemies it becomes Weak), Stun. Poison = no HP from anything (`StatusRules.heal`), turns, at most `rules.max_poison`, a cleanse removes it like any debuff, enemy heals pick another ally. Doubling Burn stops at `BURN_DOUBLE_CAP` (`StatusRules.double_burn`). Poison, Weak, Shock and Silence are whole turns and count down in `_next_turn` after charging (`status_rules.gd`); Stun is ticks inside, half turns in `add_status`.
- Blow limit (`blow_limit.gd`, `rules.blow_limit_boss` / `_elite`, up to the last world, never shown): one card, SKILL, own skill or recipe takes at most that share of the max HP of a boss / Elite; every other hit is its own blow. Damage numbers stay whole, `_hp_floor` stops the HP loss. The first time a blow reaches the limit: one `perfect` event (`target`), not after a recipe in the right order. Outside of a blow, the basic attacks of one unit of your side plus the Burn credited to it that reach the share on one enemy in one turn are PERFECT too (`turn_blow.gd`, show only). An enemy shows one `perfect` per turn at most.
- `big_play` event (`kills`; BlowLimit `open`/`close`): a blow of your side that killed 2 or more enemies (summoned ones don't count) without its own `perfect`; emitted when the outermost blow closes, once per fight (both rounds), never from a preview or an enemy blow.
- Items add attack/HP/speed (`item_on_hit`). Skills (`CardInstance.skills`) are cast with the ability; each pair of skills of different elements fuses into a `SkillComboData` combo (static `BattleSim.combos`), emitted as a "skill" event with an `fx` name. SWITCHED OFF (`rules.hero_element_pairs`, static `BattleSim.hero_pairs`; Davy 25 Dec): no gear combos, no fusing, and a hero's skill card sets off no pair skill.
- A hero's `died` event has `by` (who, "" = nobody on the other side) and `cause` (skill, status, curse card, floor or "Attack"), from `DeathRules.note_blow`; a new way to take HP from a hero calls it.
- Enemy abilities can add curse cards (`AddCurseCardEffect` -> `add_curse` event), at most `max_curses_per_fight` per fight. From act 2, fights get `reinforcements_per_act` extra enemies per act; `enemy_hp_curve()` / `enemy_attack_curve()` (`fight_setup.gd`) give the factor of a floor: per world start to end (geometric), after the last world `eternal_*_growth` per floor.

## Effects and relic hooks
- Relic hooks (`RelicEffect.on_second/on_attack/on_enemy_died/on_half_hp/on_card_played`, `first_attack_crit`, `cheat_death_percent`) run through `_relic_hook`; a relic that did something emits a "relic" event. Relic effects go through `apply_relic_effects`, which restores the state of an effect it interrupts.
- Effects (`scripts/data/effects/`): Damage, Block, Heal, ApplyStatus, DrawCards, GainEnergy, AddCurseCard, StatMod, Mana, Cleanse, Revive, Pull, Corrupt, HpCost, CountDamage, KillBonus, MultiplyStatus, Mult. `per_level` is the bonus per level. Effects get targets through `effect_targets` (`target_count`); card text goes through `describe_in(level, circle)`.
- Build cards: `FightCounts` (`sim.counts`) keeps what happened so far; `CountDamageEffect` adds damage per `step` of one `Kind` through `amount_against()`, which the damage preview uses too. A new kind = one enum value, its `WORDS` and a line in `of()`. `KillBonusEffect` goes after the damage of its card.
- Stat mods (`add_mod`, `BattleUnit.mods/mod/mod_applied`) are separate from relic `bonus`: fields change by deltas only, `speed` is applied in `hits_per_turn()` (never written to `attack_ticks`). Stat keys (no attack %: use `strength`) and caps: `StatModEffect`, `_refresh_mods`. Flat keys: `hit` / `hit:N` (points on every hit, N = element) and `hurt` (points on every hit taken, negative = less) are added by `FlatHits` once per hit after all factors and before the Mult, a damaging hit does at least 1; `mend` = HP healed at the end of each turn. Card keys: `hurt`, `hit*` and `reaction_hit` (points on reaction damage) grow with card level and `card_power` (`FlatHits.grow`; texts show them without); `leech` = HP per hit that takes HP, `extra_heal` = HP on every heal received, `no_heal` = can't be healed (healing never grows with the world). `FlatHits` also adds mark points, Rising Tide (`_spell["tide"]`), Slow Burn, Lone Hunter and the Ember Shell SKILL. PASSIVE and SKILL numbers are per hero level (`PerkRules`, `HeroRules`, `HeroMoves`); execute, low-HP heal, HP cost and revive are points. Item numbers per hero level: `GearStats`; `gear:` mods cannot be cleansed and survive a revive. Same key renews. Roll dice only when a chance is > 0.
- Spell level bonuses (`CardData.spell_group`) read `_spell`, set only while the card's own effects resolve; reactions, relic effects and perks clear it. Lifesteal from mods: You get `YOU_STEAL` of it.
- Events for the screen: `buff` {target, text}, `miss` {source, target}, `cleanse` {target, count}, `revived` {unit, cell, hp} (a fallen hero is back).

## Fight stats
- Fight stats: `BattleUnit.stats` and `team_stats(team)` (sorted by damage; player side includes "You"). damage/taken = HP + block removed, no overkill. Credit follows `status_sources` (latest applier) and `_caster` (set around every `Effect.apply`; a new call site must set it). Uncredited damage to enemies goes to "You". `by_type` splits damage over `DAMAGE_TYPES`: attacks are physical, magic goes by element, Burn is fire.
- Run log counters: `biggest_hit`, `cards_played`, `mult.broken_combos`; Ember floor damage to enemies has its own source row (other / ember, You).
- Source stats: `source_stats()` totals per attack, skill, hero ability, spell, reaction, relic and "other" of the player's side (`FightSources`), same booking as `team_stats` (`fight_booking.gd`). `_source` is saved and restored with `_caster` (a new call site must set it); statuses and mods remember it (`status_rows`, mod "source"); `RelicRules` wraps damage, heals and block in `_as(sim, rule)`.

## Elements, reactions and You
- Six elements (`CardData.ELEMENTS`; NEUTRAL is only for plain hits). `element_factor` (`ElementWheel`): `element_strong` along Water > Fire > Earth > Lightning > Water and between Light and Dark, `element_weak` against the wheel, the same element `element_same`, everything else 1. Merged heroes are neutral as target, on basic attacks and as "a hero of an element" (`defense_element()`); their skills keep `element`. Damage events carry `effect` 1/0/-1.
- Reactions: only from You (cards) and totems, `mixes_elements()`; heroes only with `rules.hero_element_pairs` (off, Davy 25 Dec). Elemental damage sets `BattleUnit.mark` (`CardData.Element`, 0 = none; event `mark`). Another element consumes it: that combo's effects at `reaction_power`, source level, focused on the enemy (event `reaction`). Reaction damage never marks; `reaction_cooldown` per enemy.
- Player HP is counted in points here (1.4 = 1 HP, `PlayerHp`). Card text about the Player shows HP: `Target.YOU` or a SELF effect with `player_text`.
- You: last constructor argument `you`. Null = no You rules. Gear makes You attack, gain mana and cast (id "player"). Nothing depends on the number of heroes: Eclipse Form of the Mage chooses between two (`lone_wolf_light` = Sun Form, `lone_wolf_dark` = Moon Form). `commander.hp/max_hp` are fight scale; `battle_end.player_hp` is run scale.

## Aimed cards, clicks, hit counts and stun
- Aimed cards (`CardData.aim_radius` > 0, cell units): `play_spell(card, focus, aim)`; NO_AIM means `best_aim` (no rng), so headless runs play the same. While the card's own effects resolve, the commander's targets on the aimed side (enemies if any effect targets them, else allies) are limited to the circle; empty = nothing. Perk `cast_effects`, reactions and relic effects are not limited (save/restore `_aim` like `_spell_focus`). A solo player is in every ally circle. `aim_targets` previews who is really hit, not everyone inside. `aim_shape` ROW / COLUMN makes it a full-width / full-length line, `aim_radius` half its thickness (`_in_area`).
- The clicked unit: `play_spell(card, focus, aim)`, `play_skill(unit, aim, focus)` and `play_player_skill(index, aim, focus)` keep it in `_chosen` while the card resolves; `effect_targets` takes it first for every target but RANDOM and ALL (inside the area if aimed), also gear skills, `FusionRules.PICKS` (`chosen_foe()`) and the skill of a break. Null = the old automatic pick, so bots play the same. `card_picks` / `skill_picks` list who can be clicked when there is no area. Save and restore `_chosen` like `_aim`.
- `play_spell`: SELF effects go to `focus`. With no living heroes, the player side's ALL_ALLIES / WEAKEST_ALLY mean You (curses too).
- Hit-count passives: `CardData.every_n_attacks` + `nth_attack_damage` / `nth_attack_stun(_per_level)`; counted per basic attack.
- Stun: no moving, attacking or mana, cooldowns frozen; bosses (`is_boss`) half duration; `STUN_IMMUNITY_TICKS` afterwards so there is no permanent lock.

## Rage, Slow, Blind, cross, clicked heroes (card set, 26 Dec)
- Rage (+5 attacks, +1 Strength, SKILL can't be cast), Slow (-2 attacks, boss -1), Blind (half of its attacks miss):
  whole turns, never add up (the longest stays). Slow and Blind are debuffs.
- `AimShape.CROSS`: the aimed cell and its row and column up to `aim_radius`.
- `DavidTarget`: a card for one hero without an area waits for a click; David is listed when an effect can work on him
  (not with `CardData.not_on_player`), hero-only effects are skipped on him. A non-heal `WEAKEST_ALLY` picks by itself.
- Card heals: N HP on David (`HealRules.card_heal`, no world growth), x`card_power` on heroes. Card Shield on David
  through a clicked or team effect is in HP too; `YOU` and `player_text` amounts already are points.
- Block, Shield, Thorns, heals and `mend` for all heroes reach David; `CardData` names him in the text.

## Card set, part B (26 Dec)
- `CardData.once_per_battle` (FightDeck.put_away keeps it out; no replay). `you_effects`: played with focus = David they
  replace `effects` and `linger_effects` (`SpellPlay.plays_on_you`); `DavidTarget.takes` is then true.
- `RemoveBlockEffect` resolves before the card's other effects (`SpellPlay.effect_order`), in the preview too.
- `DamageEffect.double_if` / `jumps`, `HealEffect.missing_percent`, `ManaEffect.turns_sooner` / `ready`,
  `ApplyStatusEffect.opening_turns` / `dark_adds` / `max_turns` (flag `dark_silence`), `RiseEffect` (flag `rise_hp`,
  goes before Sunrise and relic saves).
- Stat keys: `burn_hits` (basic attacks), `leech_both` (hit given or taken that takes HP or Shield); `crit` 100+
  ignores the crit cap and, like `dodge` 50+, does not grow.
- `FightCounts.Kind.FIGHTERS` (no totems), `OPEN_PLACES` (`rules.slots_after(world - 1)` minus heroes placed).
- Tipping Point (`DoubleHighestEffect`, rule in `TippingPoint.find(sim)`): doubles the highest Burn, Thorns, Regen, Shield or Strength of any living unit as shown (all Strength in one, David's Shield in HP), tie to the enemy. Never scaled, Block and relic bonuses don't touch it; Burn through `double_burn`. Empty find = `card_refusal`; `aim_targets` returns the unit; the bot only plays it when it helps your side. Event `tipping_point` {target, kind, name, amount, after}.

## Legendary cards (`LegendEffect`, `legend_cards.gd`, `sim.legends`)
- `stolen_hour.gd`: from the card to the next turn start enemies miss their turn (`can_act`, `MoveRules._act`,
  charge, Moth growth, thief/bomb, `EnemyPlans`); statuses, Burn, Regen and `BossRules.on_tick` go on, and a
  boss skill of that turn is lost as when stunned. Passives hook into `StolenHour.never_misses_turn`.
- Deck events go through `FightDeck.wisp_event`: `end_turn_request` (hand to discard; the caller ends the
  turn) and `recall_cards` (`deja_vu.gd`: the real cards of last turn, never ones that left the fight).
- `prism_night.gd` sets `TeamMult.prism` (nothing breaks, same-element gain, no pair skill, every death
  counts for Soul Rush). `army_of_the_fallen.gd` counts both rounds; called enemies do not count.
- Drunk and Saint HaloWisp never cast or give these four.
