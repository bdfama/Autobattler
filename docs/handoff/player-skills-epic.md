# Epic own skills for David and Gwyn

Goal (Davy, 25 Dec): David and Gwyn fight gods, so their skills must feel mighty. Each takes 1 **ultimate** (a Detonate)
and 1 **signature skill**. Numbers below are first choices; one balance round comes later. No new pixel art (effects are dummies).
Order: battle + data, then run, then screens. Ids stay as they were (saves, unlock goals); only names change.

## Ultimate meter
- `CardData.ultimate: bool`. An ultimate costs 0 energy and has no turns of charge: it needs a full meter (0..100).
- `sim.use_player_skills(cards, ultimate_charge := 0.0)`; `sim.ultimate_charge: float` is what is left, also after the fight.
  `RunState.ultimate_charge` keeps it between fights and worlds. Playing it sets it to 0; a refused one keeps it.
- David (`PlayerClassData.ultimate_gains`, Dictionary): `hero_skill` (a hero's skill card played), `kill` (an enemy died).
  Gwyn: `card` (a hand card), `detonate` (any Detonate of cards or hero skills, on top). What the ultimate itself does adds nothing.
  Recipe `charge_own_skills` gives an ultimate `rules.ultimate_recipe_charge` (25).
  Set: David 4 / 14, Gwyn 5 / 5, cap 18 (normal fights to fill, worlds 1-4: David 3.1 / 1.8 / 1.5 / 1.5, Gwyn 2.7 / 1.8 / 1.5 / 1.5).
  Aim: full about once per 2 normal fights, measured with the bot (`tests/balance/meter.py`); `rules.ultimate_turn_cap` limits the gain per turn so big late teams don't fill it every fight.
- Rows of `player_skill_cards()`: also `ultimate`, `awakening` (0..3); `charge` = meter / 100, `turns` 0 for an ultimate.
- Its element is `card.data.element` everywhere (damage, combo, marks): later an unlocked element may replace it. Never hard-code one.

## Awakenings
Stage = bosses beaten, 0..3 = `clampi(act - 1, 0, 3)`: `CardInstance.level` is already the act (max 4), so stage = level - 1.
Each stage adds an effect and keeps the earlier ones. The card text shows the effects that are active; `CardData.awakenings: Array[String]`
(3 texts with {placeholders} of the effect's `values`) feeds the setup screen and the popup: `awakening_text(stage)`.

| Ultimate | Base | Boss 1 | Boss 2 | Boss 3 |
|---|---|---|---|---|
| Dragonfall (`commanders_strike`, David, Fire) | blow on all enemies 70 +24 per level; then every living hero strikes one enemy (the one with the most HP left) for its attack | enemies at or under 20% HP after the blow die at once, never bosses | each kill of it readies the skill of a hero without one | the whole thing strikes twice |
| Rise, My Legion (`last_order`, David, Fire) | all fallen heroes rise with 50% HP and stay; no hero and not You can die until the end of the turn (HP stops at 1); all enemies take 40 +12 | the risen have their skill ready | all heroes +1 attack per turn for the rest of the fight | nobody can die the turn after either |
| Starfall (`meteor`, Gwyn, Fire) | one meteor per card played this fight (at least 3, at most 20), 14 +5 each, spread over the living enemies one by one | each meteor leaves 1 Burn | a meteor that kills brings 2 more | the last one is the moon: hits all enemies for 5 meteors |
| Abyssal Oath (`blood_magic`, Gwyn, Dark) | pay half your current HP (never dying of it), one chosen enemy takes 4 (+1 per level) times what you paid (in shown HP) | you can't die until the end of the turn | if it kills, you get the HP back | damage left over after a kill goes on to the next enemy, until it is used up |

## Signatures (0 energy, 2 turns unless said; `CardData.charge_turns` overrides)
- War Horn (`rally`, David, Bridge): the skill of a chosen hero is ready at once. Nothing else.
- Come at Me (`iron_thorns`, David, Chain): this turn all enemies attack You (also hunters; not their skills), from where they stand: they lunge, nobody walks. You take 60% less of
  those hits and each is returned in full, +25% per level, to who struck.
- Dragon Banner (`shield_wall`, David, Bridge): plant a banner on a cell of your half for the whole fight (an occupied cell is fine, it
  lies on the floor). Heroes on or next to it (3x3): +1 attack per turn and never Stunned. One banner; planting again moves it.
- Mirror Moon (`arcane_barrier`, Gwyn, Bridge): waits until the next enemy skill: it does nothing to your side and hits its caster for 300% (+50% per level). Its debuffs land on the caster too.
  "Its damage" = all its hits together, as on a hero; a skill without damage counts as one attack. Skills that only help the enemy don't use it up.
- Second Moon (`echo`, Gwyn, Bridge): the next card from your hand goes off twice (as Echo now).
- Totality (`attunement`, Gwyn, Chain, 3 turns): this turn ALL cards from your hand hit the whole field: aimed ones have no edge, single-target damage hits every enemy.
- Eclipse Form (new id `eclipse_form`, Gwyn): `CardData.choices: Array[CardData]` = the two Lone Wolf cards, renamed Sun Form (`lone_wolf_light`,
  Light: 50% less damage taken, 2 turns) and Moon Form (`lone_wolf_dark`, Dark: +80% Strength, 2 turns). Both leave the pool.
  `play_player_skill(index, aim, focus, choice)`: the chosen card is what is played (its element counts in the combo). Bots choose sun under 45% HP.
  `sim.own_skill_choices(index)` = the two cards (for `outlook`), order sun, moon; `sim.is_own_skill(card)` instead of `player_skills.has(card)`.

## Bans and tricks
One Bang counts the ultimate as the one Detonate; Broken Bridges stops Bridge signatures; element lock halves and mutes by element;
a jailed skill can't be played but the meter still fills. Refused = the meter stays. Hostage: a hidden hero does not strike along and is no target of War Horn.
`own_skill_refusal` also says when a signature would do nothing: War Horn without a hero to call, Mirror Moon that already waits.
Aiming: War Horn and Abyssal Oath have `card_picks`; Dragon Banner is an aimed card (cell of your half, else `play_player_skill` is false and nothing is lost).

## Events for the screen
`ultimate` {id, stage, name} before anything of it; `ultimate_hit` {step, kind, targets, source} before each blow (kinds: blow, hero, execute, rise, meteor, moon, oath);
`ultimate_end` {id}; `ultimate_charge` {value, gain} when the meter grows; `undying` {unit} when it saves someone; `banner` {cell, cells};
`mirror` {step: armed / returned, caster}; `taunt_you` {on}; `form` {id, turns}.
`ultimate_hit` `source` and `targets` are unit ids. `boss_skill` has `result` `mirrored` when Mirror Moon stopped one that hits nobody (combo, recipes).

## Screens
Meter ring on the ultimate's medallion with the percentage, a clear glow when full; free, so no crystal. Setup screen: Ultimate and Signature apart, with the three
awakenings. After a boss a popup "<name> awakens" with the new effect. Playing an ultimate: time stops, the field goes dark, a big name, hits land one by one
(skippable with the fight speed). Eclipse Form asks sun or moon.

## Status
- [x] battle + data
- [x] run
- [ ] screens
