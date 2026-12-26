# Battle: aiming, clicks, card rules and Legendary cards

## Aimed cards and clicks
- Aimed cards (`CardData.aim_radius` > 0, cell units): `play_spell(card, focus, aim)`; NO_AIM means `best_aim` (no rng), so headless runs play the same. While the card's own effects resolve, the commander's targets on the aimed side (enemies if any effect targets them, else allies) are limited to the circle; empty = nothing. Perk `cast_effects`, reactions and relic effects are not limited (save/restore `_aim` like `_spell_focus`). A solo player is in every ally circle. `aim_targets` previews who is really hit, not everyone inside. `aim_shape` ROW / COLUMN makes it a full-width / full-length line, `aim_radius` half its thickness (`_in_area`).
- The clicked unit: `play_spell(card, focus, aim)`, `play_skill(unit, aim, focus)` and `play_player_skill(index, aim, focus)` keep it in `_chosen` while the card resolves; `effect_targets` takes it first for every target but RANDOM and ALL (inside the area if aimed), also gear skills, `FusionRules.PICKS` (`chosen_foe()`) and the skill of a break. Null = the old automatic pick, so bots play the same. `card_picks` / `skill_picks` list who can be clicked when there is no area. Save and restore `_chosen` like `_aim`.
- `play_spell`: SELF effects go to `focus`. With no living heroes, the player side's ALL_ALLIES / WEAKEST_ALLY mean You (curses too).

## Rage, Slow, Blind, cross, clicked heroes
- Rage (+5 attacks, +1 Strength, SKILL can't be cast), Slow (-2 attacks, boss -1), Blind (half of its attacks miss):
  whole turns, never add up (the longest stays). Slow and Blind are debuffs.
- `AimShape.CROSS`: the aimed cell and its row and column up to `aim_radius`.
- `DavidTarget`: a card for one hero without an area waits for a click; David is listed when an effect can work on him
  (not with `CardData.not_on_player`), hero-only effects are skipped on him. A non-heal `WEAKEST_ALLY` picks by itself.
- Card heals: N HP on David (`HealRules.card_heal`, no world growth), x`card_power` on heroes. Card Shield on David
  through a clicked or team effect is in HP too; `YOU` and `player_text` amounts already are points.
- Block, Shield, Thorns, heals and `mend` for all heroes reach David; `CardData` names him in the text.

## Other card rules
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
