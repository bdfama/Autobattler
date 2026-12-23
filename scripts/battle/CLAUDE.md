# Battle (BattleSim)

`BattleSim` is pure logic: 10 ticks per second, seeded RNG, `step()` returns events that
`scenes/screens/battle_screen.gd` animates. Spells go through `play_spell()`. `run_to_end()` runs a fight headless.
Battle changes: run the sim with a fixed seed and compare results; keep `tests/run_tests.gd` green.

## Rules
- Board 7 x 10: rows 0-4 enemies, rows 5-9 player (5-6 front, 7 middle, 8-9 back). Heroes in their preferred zone get `rules.zone_bonus`.
- Battlefields (`BoardLayout`, last `BattleSim.new` argument, null = full board): `gone` cells don't exist (walking is breadth-first only then; ranged attacks cross gaps; units placed there move to `nearest_free`). Put units on cells only through `layout.has_cell`. `for_fight(act, floor)` picks one.
- Floor spots (`BoardLayout.Spot`, debuffs only, numbers `rules.spot_*_percent`) lie in `LAYOUTS` on the enemy half (world 1: none, 2: one, 3: two), work while standing on them on both teams, never on You; event `spot` {unit, spot, on}.
- Buff tiles (`layout.tiles`, `BuffTileData`, `BuffTileRules`, `sim.tile_rules` null without one) work the whole fight for the hero that starts on them; event `tile` {unit, tile}. One `cast_all` = one skill. Mods keyed `tile*` can't be stripped.
- Energy: `energy_per_round` at the start, +1 every `energy_regen_seconds`, max `max_energy`.
- Mana: units with an ability gain `mana_per_attack` / `mana_per_hit`; a full bar casts it. Elite "Curser" (toughest elite enemy) curses the player when its `elite_curse_mana` bar is full (once per fight).
- Combat stats (`UnitData` "Combat stats", copied into `BattleUnit`): crit chance (basic attacks only, `rules.crit_multiplier`), magic power (% bonus while an ability, skill or spell resolves: `_magic`), armor (damage resist vs attacks and on-hit), magic resist, per-element resists (negative = weakness; own element +`rules.own_element_resist`, capped at `max_resist`). Damage events carry `crit`.
- Statuses (`BattleUnit.Status`): Burn, Poison, Regen, Strength, Weak, Thorns, Silence (no mana; units without a bar lose `silence_attack_loss`), Disarm (no item attack / item on-hit; without items `disarm_attack_loss`), Root (no walking, attacks a third slower), Shock (takes `shock_factor`).
- Items add attack/HP/speed (`item_attack`, `item_on_hit`). Skills (`CardInstance.skills`) are cast with the ability; each pair of skills of different elements fuses into a `SkillComboData` combo (static `BattleSim.combos`), emitted as a "skill" event with an `fx` name.
- Enemy abilities can add curse cards (`AddCurseCardEffect` -> `add_curse` event), at most `max_curses_per_fight` per fight. From act 2, fights get `reinforcements_per_act` extra enemies per act; `enemy_scaling()` scales stats per floor/act, Eternal by `eternal_scaling`.
- Pace: `attack_tempo` / `move_tempo` slow all units; enemies get `enemy_/elite_/boss_hp_factor` and `_attack_factor` per encounter kind. Burn/Poison/Regen still tick once per second.
- Fury: from `fury_seconds` on every hit of both sides grows by `fury_per_second` (`fury()` in `deal_damage`, event `fury`), so a stalemate ends.
- Target median fight at 1x with spells (bot, instant play): normal 18-25 s, elite 25-35 s, boss 35-50 s, normal p90 under 60 s; overbuilt teams win normals under 6 s. Re-measure after changing stats or these levers, over whole runs: wounds carry over, so numbers that look fine per fight can still kill a run.
- Relic hooks (`RelicEffect.on_second/on_attack/on_enemy_died/on_half_hp/on_card_played`, `first_attack_crit`, `cheat_death_percent`) run through `_relic_hook`; a relic that did something emits a "relic" event. Relic effects go through `apply_relic_effects`, which restores the state of an effect it interrupts.
- Wounds: heroes start with `CardInstance.wound` (fraction of HP missing), applied after relics.
- Player HP: with no heroes left enemies walk to You at `PLAYER_CELL` (0, 10), off the board, and hit from attack range, or from where they stand if they cannot get closer (`player_damage_factor`); overtime after `overtime_seconds`.
- Nothing left to do (`nothing_left_to_do(hand)`: no heroes, no gear on You, no castable card): the screen calls `skip_to_end()`, which steps to the real result at once and pauses on a card draw.
- Effects (`scripts/data/effects/`): Damage, Block, Heal, ApplyStatus, DrawCards, GainEnergy, AddCurseCard, StatMod, Mana, Cleanse, Revive, Pull, Corrupt, HpCost. `per_level` is the bonus per level. Effects get targets through `effect_targets` (`target_count`); card text goes through `describe_in(level, circle)`.
- Stat mods (`add_mod`, `BattleUnit.mods/mod/mod_applied`) are separate from relic `bonus`: fields change by deltas only, `speed` is applied in `attack_interval_ticks()` (never written to `attack_ticks`). Stat keys and caps: `StatModEffect`, `_refresh_mods`. Same key renews. Roll dice only when a chance is > 0.
- Spell level bonuses (`CardData.spell_group`) read `_spell`, set only while the card's own effects resolve; reactions, relic effects and perks clear it. Lifesteal from mods: You get `YOU_STEAL` of it.
- Events for the screen: `buff` {target, text}, `miss` {source, target}, `cleanse` {target, count}, `revived` {unit, cell, hp} (a fallen hero is back).
- Fight stats: `BattleUnit.stats` and `team_stats(team)` (sorted by damage; player side includes "You"). damage/taken = HP + block removed, no overkill. Credit follows `status_sources` (latest applier) and `_caster` (set around every `Effect.apply`; a new call site must set it). Uncredited damage to enemies goes to "You". `by_type` splits damage over `DAMAGE_TYPES`: attacks are physical, magic goes by element, Burn is fire.
- Source stats: `source_stats()` totals per attack, skill, hero ability, spell, reaction, relic and "other" of the player's side (`FightSources`), same booking as `team_stats`. `_source` is saved and restored with `_caster` (a new call site must set it); statuses and mods remember it (`status_rows`, mod "source"); `RelicRules` wraps damage, heals and block in `_as(sim, rule)`.
- Six elements (`CardData.ELEMENTS`; NEUTRAL is only for plain hits). Wheel (`WHEEL`, `element_factor`): Fire > Earth > Lightning > Water > Fire (`element_strong`/`element_weak`), Light and Dark `element_strong` against each other, everything else 1. Damage events carry `effect` 1/0/-1.
- Reactions: player-side elemental damage sets `BattleUnit.mark` (`CardData.Element`, 0 = none; event `mark`). Another element consumes it: that combo's effects at `reaction_power`, source level, focused on the enemy (event `reaction`). Reaction damage never marks; `reaction_cooldown` per enemy.
- You: last constructor argument `you`. Null = no You rules. Gear makes You attack, gain mana and cast (id "player"). Lone Wolf HP/magic apply with or without gear, attack only with gear (`you_bonus()`). `commander.hp/max_hp` are fight scale; `battle_end.player_hp` is run scale.
- Class heroes (`UnitData.hero_class`): stats and growth from `HeroClassData`, skills from `HeroSkill.TEMPLATES`. Each full mana bar casts the next of `hero_skills` (3 picks of the current level; a hybrid alternates 3 own + 3 merged-in, each in its own element, power from `_merged_power`). `cast_hero_skill`: one reaction per cast; damaging skills hit a shape (below), `reach_targets` finds support targets; Poison/Burn use share², control time uses share, because skills that reach many stack fast. Buffs (`add_buff`) last 8 s and don't stack. Assassins placed in the middle row jump behind the enemies.
- Aimed skills: every damaging hero skill has a shape (`HeroClassData.shapes` in turn, `HeroSkill.shape_of`; radius and share in `HeroSkill.SHAPE_STATS`, `circle_scale`). `skill_aim` / `skill_aim_targets` / `best_skill_aim` (no rng) / `play_skill(unit, aim)`; NO_AIM, expired cards and repeats use the best aim; an aim that hits nobody is refused. CONE starts at the caster, `CONE_HALF_ANGLE` to each side, and is made long enough to pass the nearest enemy (`CONE_PAST`). The "skill" event carries `area`.
- Balance check for heroes: random teams of 4 at one level, compare the mean result per class/element/hero, then whole runs.
- Hybrids (`card.part` = hero) add `hybrid_stat_share` of stats plus `part_on_hit` / `part_ability`; fused skills (gear with `part`) apply both and only combo with each other.
- Aimed cards (`CardData.aim_radius` > 0, cell units): `play_spell(card, focus, aim)`; NO_AIM means `best_aim` (no rng), so headless runs play the same. While the card's own effects resolve, the commander's targets on the aimed side (enemies if any effect targets them, else allies) are limited to the circle; empty = nothing. Perk `cast_effects`, reactions and relic effects are not limited (save/restore `_aim` like `_spell_focus`). A solo player is in every ally circle. `aim_shape` ROW / COLUMN makes it a full-width / full-length line, `aim_radius` half its thickness (`_in_area`).
- `play_spell`: SELF effects go to `focus`. With no living heroes, the player side's ALL_ALLIES / WEAKEST_ALLY mean You (curses too).
- Hit-count passives: `CardData.every_n_attacks` + `nth_attack_damage` / `nth_attack_stun(_per_level)`; counted per basic attack, no bonus while disarmed.
- Stun: no moving, attacking or mana, cooldowns frozen; bosses (`is_boss`) half duration; `STUN_IMMUNITY_TICKS` afterwards so there is no permanent lock.

## Mult and charms (`TeamMult`, `sim.mult`; `CharmData`; numbers `rules` group "Mult")
- All damage of your side to enemies is multiplied once, in `deal_damage` / `lose_hp` (also uncredited Burn/Poison/Thorns). Not: healing, block, `NO_MULT_CAUSES` (Execute, Ember, Giant Slayer), damage by the target's max HP (`lose_hp(..., false)`).
- Everything derived from a hit (lifesteal, reflect, relic and tile `after_hit`/`after_dot`) gets the amounts before the Mult, so it is never multiplied twice. New damage hooks must keep that.
- One base row "cards" (the order), then charm seats left to right. Every played card (spells, skill cards, neutral ones too) counts for `card`/`cards`; reactions add nothing without a charm. A card counts before its own damage; so does a hero's `cast_all` (skill charm). Crit and kill count after the hit. No rng.
- Order (the combo): `fits()` = first card, same element, `OPPOSITES` pair, Dark/Light before or now, or a `link` charm. Fixed gains: `mult_same` (first card too), `mult_dusk` (through Dark/Light or a link), `mult_opposite`. Neutral changes nothing.
- Break: a wrong element (`breaks()`) takes all Mult won in the fight: the order and the counts of `LOST_RULES` charms; board charms, `time` and `cards` stay. It starts a new combo at gain 0. `forgive` charms stop it, `soften` keeps a share. Event `mult` with id `TeamMult.BREAK` and a negative gain; a saved combo has gain 0 and the charm's id. A hero's own cast (card ran out) never breaks. The base row's `amount` is what the combo gave (`count` 1). `same`/`opposite` look at `last_element`, `dusk` is any Dark/Light card.
- `use_charms` before `start()` fixes the board conditions. Event `mult` {value, gain, id, index}, kept by `skip_to_end`.
- `mult_gain` / `mult_gain_skill` are dry runs without crits or random targets; reactions are estimates (fusion casts count none).

## Skill cards (`hold_skills`, default false = cast at once)
- A full bar of your side (not the curse) holds: mana stays full, `gain_mana`/`add_mana` save up for the next bar (`_save_mana`, less than a full one), `is_holding(unit)`. `ready_skills()` rows carry the `BattleUnit` in "unit" and `play_skill(unit)` takes it; events `skill_ready` {unit id} and `skill_gone` {unit id, played}.
- The card's name and element come from `next_cast()`, which shares `_hero_entry` with `cast_all`.
- `skill_card_seconds` only run while playable (not stunned, silenced, asleep); then `cast_all` without card Mult. Drained mana or death removes the card. Repeats (echo, twin) and relics calling `cast_all` never make cards. Skill cards don't fire relic `on_card_played`. `skip_to_end` casts waiting cards at once.
- Headless player: `BattleBot.play_skills(sim)` after each step, `BattleBot.pick_card(sim, cards, energy)`.

## Fusion skills and rule perks
- A merged hero whose kept half has `data/fusion_skills/<unit id>.tres` (`FusionSkillData`, numbers in `values`, `*_power` = skill power factor) casts it first: `hero_skills[0]` = {"unit", "index": -1, "fusion"}, so check `has("fusion")` before using `index`. Rules in `FusionRules` (`sim.fusion_rules`, null without one). Damage goes through `isolated_hit`: both elements, one reaction per cast; ticks own element, no marks.
- Events: `fusion`, `fusion_end`, `zone` (kind thorns / fire / rain / flowers, `team` = the caster's), `zone_end`, `fusion_step` {unit, id, step, targets, cells} for later moments; source kind `fusion`.
- More skills come as a `FusionSet` per batch (`FusionNature`, `FusionMech`), listed in `FusionRules._sets`. Shared helpers in `FusionRules`: `_last` (extra keys `less`, `taken`, `victim`, `friend`, `dies_with`), `hide_unit`/`reveal` (ashes), `move_near`, `summon`, `step`. Put follow-up hits off to `on_tick`, never nest them.
- `BattleUnit.summoned` (mushrooms): in `sim.units` and `unit_at` but not in `living()`/`team_stats`; enemies still target them; `deal_damage`/`lose_hp` go to `hurt_summon` (no hero rules).
- Taken over (Hostile Takeover, `flags["taken"]`): `team` PLAYER + `summoned` until `give_back`, so it is no living enemy (the fight can end) and gets no hero rules; its attacks and kill are the caster's, no mana. Dying gives it back first, so it counts as a dead enemy.
- `PerkData.rule` -> `BattleUnit.perk_rules` -> `PerkRules` (`sim.perk_rules`, null without one); event `perk`, source kind `perk`. Deaths and full bars they cause resolve on the next tick, so nothing chains inside one hit.

## Hearts (bond)
- `BondRules` (`sim.bond_rules`, null without hearts) reads `CardInstance.bond`: Trust = half mana bar, Close = one catch per hero of a heavy hit on You (12% of max HP or lethal, after block; never below 1 HP), Love = the bond card (`BondEffect`) casts the skill of `data/bonds/`; check `sim.bond_ready()` first.
- Hits on your side pass `incoming` (in `deal_damage`) and `loss` (in `lose_hp`): immunity, redirect, shared shield, catch. No rng. Raincaller and Nullwing use `flags["wake"]`.
- Events: `bond_catch`, `bond`, `bond_hit`, `bond_end`, plus `zone` / `zone_end` (ids `bond_zone_*`) for Wildspark's fire; source kind `bond`.
- Skills of the second batch are static functions in `BondMore` (bond_more.gd), state stays in `BondRules`: `entranced` (Two Minds, no acting or mana), `crits`, High Tide's `record` (only with that bond at Love). Fox Fire strikes a tick after the hit. Last Waltz hides with `flags["wake"]` (half as long with a boss).

## Relic rules (Nature + Mech set)
- `RuleRelicEffect` = `mods` (plain stat changes: who/when/stat/value key), `rule` (special behaviour) and `values`
  (all numbers; the text shows them as `{key}`; names starting with `cost_` are the drawback).
- `RelicRules` holds the words of `mods` in its header and one hook per moment; `BattleSim.relic_rules` is null when no
  such relic is active, so always check. Stat changes land in `BattleUnit.bonus`, refreshed every second.
- `flags["wake"]` = asleep/sealed: untouchable and passive. `relic_damage` never marks. `add_mana` never casts.
- The opening is the first `OPENING_SECONDS` (10). Rush classes get `rules.timing_bonus` skill power in it, Stall classes after it.
- You get a third (`YOU_STEAL`) of lifesteal from these relics: alone you deal so much damage that full lifesteal decides a run.
