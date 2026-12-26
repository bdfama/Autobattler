# Battle: Mult, ultimates and recipes

## Mult (`TeamMult` = `sim.mult`; numbers `rules` group "Mult")
- All damage of your side to enemies is multiplied once, in `deal_damage` / `lose_hp` (also uncredited Burn/Thorns). Not: healing, block, `NO_MULT_CAUSES` (Execute, Ember, Giant Slayer), damage by the target's max HP (`lose_hp(..., false)`).
- Everything derived from a hit (lifesteal, reflect, relic `after_hit`) gets the amounts before the Mult, so it is never multiplied twice. New damage hooks must keep that.
- One running value from x1: cards add their gain. A break or a Detonate sets it back to 1 and raises `mult.combo`. `rows()` = {id, op "add"/"times", amount, count} since then. Reactions, crits and kills add nothing.
- Card types (`CardData.combo_type`; hero skills by slot: `HeroSkill.combo_type`; fusion skills and abilities are Chain). **Chain**: `fits()` = first card, same element, `OPPOSITES` pair, an open Bridge; gains `mult_same` (first card too), `mult_opposite`, `mult_bridge` (over a Bridge). **Bridge**: never breaks, gains `mult_bridge_card` (0 when muted; the most with Halo Bridge), sets `bridged` until the next Chain card. **Detonate**: never breaks, `hit_value()` = Mult x `detonate_factor()` while it resolves, then `end_detonate()` sets the Mult back to 1. In content: buffs and shields are Bridges, the heaviest hits are Detonates.
- Pair skills (`link_of`, `_cast_pair`, cast by You at level `_pair_level()`, no marks; `card_order.gd`): a break casts the `combos` entry of the two elements, a Bridge the `data/bridges` entry (12, help for your side; opposites have none). Event `skill` with `kind` break / bridge.
- Own skills of the player: `use_player_skills(cards, ultimate_charge)` before `start()` (level = the act), `player_skill_cards()` rows ("turns", "charge_turns"), `play_player_skill(index, aim)`, `outlook(player_skills[i], aim)`. They cost nothing, have no uses, and emit `player_skill_ready`; see "Ultimate and signature". They are not in `skill_cards()`.
- `outlook(card, aim)` / `outlook_skill(unit, aim)`: dry run {gain, mult, after, breaks, kind, skill, skill_name, skill_text}. `ready_skills()`, `skill_cards()` and `next_cast()` rows carry `combo_type`.
- Break: only a Chain card of a wrong element (`breaks()`), starting a new combo at gain 0; a boss rule can keep a share (`break_keeps`). Event `mult` {value, gain, id, index}; a break has id `TeamMult.BREAK` and a negative gain.
- `mult_gain` / `mult_gain_skill` are dry runs.

## Ultimate and signature
- Events: `ultimate` {id, stage, name}, then per blow `ultimate_hit` {step, kind, targets, source} followed by its damage events (blow, hero, execute, rise, meteor, moon, oath), `ultimate_end` {id}; `ultimate_charge` {value, gain}, `undying` {unit}, `banner` {cell, cells}, `mirror` {step: armed / returned, caster}, `taunt_you` {on}, `form` {id, turns}.
- An ultimate's element is always `card.data.element`: later an unlocked element may replace it, so never hard-code one.
- All own skills with a rule are one `PlayerSkillEffect` (`mode`, `text`, numbers in `values`, `<name>_per_level` per level above 1). Ask `sim.is_own_skill(card)`, never `player_skills.has(card)`: a chosen form counts too.
- `UltimateRules` = `sim.ultimates`: the meter (`gain(sim, what)` with the cap of the turn, `fill()` without), `resolve()` and `preview()` run the same code (`dry` = the hits of `DamagePreview`). Stage = level - 1. While it plays nothing fills the meter; `end()` runs before `battle_end`, so HP comes back in time. An enemy whose Block stopped the card is skipped for meteors and strikes.
- `undying()` counts in `_hp_floor`; every loss of HP goes through `_drop_hp`, which tells who was saved. The last step of WISPHALO ignores it.
- `PlayerSkillRules` = `sim.skill_rules`: Come at Me (`draws(unit)`: enemies strike You from where they stand; `aimed_at` sends their harmful skills and boss skills to You, once each; `EnemyPlans` knows), Dragon Banner (mod `banner`, looked up every tick; once per fight: `is_spent`, may stand on the enemy half), Totality (`wide`, `_total`), Second Moon, War Horn (`callable_heroes`).
- Mirror Moon: a caster asks `begin_mirror()` only for a skill that harms your side and ends with `end_mirror()`. In between `deal_damage`, `lose_hp`, `stun`, `add_status`, `add_mod`, `drain_mana` and `corrupt` ask `mirrors()`; something new an enemy skill can do to your side must too (or `stops_skill()`).
- Measure the meter with `python3 tests/balance/meter.py` (~40 s).

## Secret recipes (`RecipeRules` = `sim.recipes`, off until `use_recipes`; data `data/recipes`)
- The recipe is a special built up over the run (Davy, 26 Dec). `slot_card` / `slot_skill` fill 4 places, at most one entry per turn (also after a brew; `slot_wait()`). Entries hold "turn" (0 = carried over).
- While `can_change()` (planning, no plan) `move(from, to)` always works; `take_back` only for the card of this turn (`can_take_back`), which frees the turn. Older entries are locked in.
- A full slot waits: End turn does not brew. `can_brew()` = full, `can_change()` and no slot refusal (Closed Book). `seal()` fixes `pending()` (only rng: the wheel part); `brew()` seals first and carries it out.
- The end of a fight drops only the plan. `carried()` copies the slot, `load_slot(entries)` puts it back before `start()` and recomputes the worth of cards. A card in the slot is not in the fight deck.
- PERFECT (`plan["perfect"]`, also on the `recipe` event): right order and `plan["mult"]` >= `recipe_perfect_mult`; `brew()` emits `perfect` once (`BlowLimit.say_perfect`), else the blow limit decides as for any card.
- `nothing_left_to_do`: only a full slot that can be brewed (or a sealed one) is something to do.
- A card or skill without damage is worth `recipe_card_worth` + `recipe_card_worth_per_level` per level above 1. Recipe hits times `recipe_act_power` of the act (last value later), a miss not.
- No curse goes in the slot; removing one is for the shop.
- `RecipeData.matches(elements)` per card: 2 right place, 1 in the recipe, 0 not. `RecipeBook.note_brew(elements)` hints only when the first three are right and the last is wrong (`near`, `new_hint`).
- A recipe hits through `deal_damage` with the pre-Mult amount and `_mult_override` (Mult + `recipe_mult`), element = most common of its order, `_no_marks`; then `mult.end_brew(next_mult)`, then help for your side, `charge_heroes` last.
- Right elements in the wrong order: `recipe_wrong_order` of the damage (`plan["order"]`), effects stay. Everything else is a miss (`recipe_miss_share`, event id "").
- No levels or upgrade pages: every recipe has one fixed strength, its `power` times `RecipeRules.STRENGTH` (2.0); every recipe heals You `YOU_HEAL` of your max HP.
- A recipe is always a Detonate: what the four cards are worth together x the Detonate factor x the Mult (+ `recipe_mult`) x a wheel that never goes below x1 (`recipe_wheels`, by Mult), x its `power`; then the Mult and the combo start over. A `RecipeData` with `dummy` borrows the picture and effects of its `combo`.
- A miss hits the enemy with most HP and keeps Mult and combo. Events `recipe`; source kind `recipe`. The bot brews in `BattleBot.play_skills` only from `DETONATE_FROM` Mult on or when a boss wants a Detonate; `pick_slot` chooses one card per turn, which goes to the discard after the brew.
