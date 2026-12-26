# Battle: relics, hearts, gold and the fight deck

## Hearts (bond)
- `BondRules` (`sim.bond_rules`, null without hearts) reads `CardInstance.bond`: Trust = half mana bar, Close = one catch per hero of a heavy hit on You (12% of max HP or lethal, after block; never below 1 HP), Love = the bond card (`BondEffect`) casts the skill of `data/bonds/`; check `sim.bond_ready()` first.
- Hits on your side pass `incoming` (in `deal_damage`) and `loss` (in `lose_hp`): immunity, redirect, shared shield, catch. No rng. Raincaller and Nullwing use `flags["wake"]`.
- Events: `bond_catch`, `bond`, `bond_hit`, `bond_end`, plus `zone` / `zone_end` (ids `bond_zone_*`) for Wildspark's fire; source kind `bond`.
- Skills of the second batch are static functions in `BondMore` (bond_more.gd), state stays in `BondRules`: `entranced` (Two Minds, no acting or mana), `crits`, High Tide's `record` (only with that bond at Love). Fox Fire strikes a tick after the hit. Last Waltz hides with `flags["wake"]` (half as long with a boss).

## Relic rules (Nature + Mech set)
- "Second Spin" (rule `respin`): `sim.recipes.respin_cost()` / `respin()` roll a sealed recipe's wheel once more; the screen takes the gold (`RunState.spend_gold`) first.
- `RuleRelicEffect` = `mods` (plain stat changes: who/when/stat/value key), `rule` (special behaviour) and `values`
  (all numbers; the text shows them as `{key}`; names starting with `cost_` are the drawback).
- Relic numbers are flat, not percentages: `values` named in `RuleRelicEffect.per_world` count times `sim.world`
  (`grow` mods also times the stacks). `RelicPoints` (relic_points.gd) adds them: `hurt` / `hit:N` / `hit_basic` /
  `reaction_hit` and rule points per hit (through `FlatHits`), `extra_heal` / `heal_out`, max HP (`hp`, a penalty
  takes at most 60%) and Blood Pact's leech. A leech (`RelicRules.leeching`) takes no heal penalty.
- `RelicRules` holds the words of `mods` in its header and one hook per moment; `BattleSim.relic_rules` is null when no
  such relic is active, so always check. Stat changes land in `BattleUnit.bonus`, refreshed every second.
- `flags["wake"]` = asleep/sealed: untouchable and passive. `relic_damage` never marks. `add_mana` never casts (it can only make a card ready).
- The opening is the first `OPENING_TURNS` (2). Rush classes get `rules.timing_bonus` skill power in it, Stall classes after it.
- You get a third (`YOU_STEAL`) of lifesteal from these relics: alone you deal so much damage that full lifesteal decides a run.
- Player skills that wait or raise (`PlayerSkillEffect`, state in `PlayerSkillRules`, `sim.skill_rules`): Last Order, Iron Thorns, Shield Wall, Echo, Attunement. `sim.unlock_facts()` gives the facts of a fight to `RunState.note_fight` for the unlock goals.
- `FightDeck`: hand, pile, discard and energy of a fight, shared by the battle screen and the bot. The hand stays. A curse with effects strikes when drawn (caller: `sim.trigger_curse()`, then `put_curse_away()`, to the discard); one without (Dead Weight) stays and takes a place, at most `rules.max_idle_curses` (3), one drawn above that is discarded for another card. `new_hand()` at `turn_start` draws `hand_size` more up to `hand_limit` deck cards (`RunState.hand_limit()`, default `rules.max_hand_size`); `last_drawn` = its new cards (only those curses strike). Cards leave for the recipe slot with `take()` at any time in planning, for free; `give_back` always fits. `kept` = cards outside the deck (bond card). The bot plays poor cards when the next draw would not fit.

## Fight deck and gear stats
- Gear stats: `CardData.bonus_*`; `bonus_stats` = StatMod keys for the whole fight (mod `gear:<id>`), `bonus_block` / `bonus_thorns` at the start. `BattleUnit.total_skill_power()` is the "Skill power" on the hero panel.

## Fight gold (`GoldRules` = `sim.gold_rules`, always there; no rng, never changes a fight)
- Bounty / Plunder numbers in `HeroClassData` (`gold_text`), a merged hero has both classes; boss and champion kills x`gold_boss_factor`, Plunder at most `gold_attack_payouts` per hero. Summoned and taken-over units neither pay nor earn.
- `use_gold(recipe_gold, per_right)` (PlayerClassData) pays whole recipes; `CardData.gold_in_recipe` pays in the slot when the brew is a recipe, in any order, `gold_on_kill` for kills by the card's own effects (not zones or DoT).
- Event `gold` {unit, at, amount, kind: kill / attacks / recipe / card}; `gold_earned()`, `gold_rows()`, `unlock_facts()["gold"]`. The run does not add it to its gold here.
- Strong relics (Epic and Legendary, shop and bosses; `tests/start_relic_tests.gd`): the element ones act on every card from your hand in `ElementRelics.before_card` / `after_card` (hero SKILLs don't count); `TeamMult.wild` / `detonate_keeps` (Wild Deck's price is points in `RelicPoints`) carry Wild Deck and Endless Fuse, Weightless Deck is a negative `extra_cost`.
- Relics for builds that miss something (`BuildRelics`, static, state in `RelicRules.build_state`): Shield made while a turn ends waits until
  the old Shield is gone; Cold Iron's Slow counts one turn more because statuses count down at the turn end. Thin Ice and Grave Dust are in
  `RelicPoints.hit`. Blank Page: `RecipeRules.elements()` gives `RecipeData.ANY` for `strike`; `recipe_of()` picks the recipe (a known one first).
- Also in `BuildRelics`: Encore (points in `RelicPoints.hit`), Avalanche (noted at a death, `flush()` later), Frozen Assets and Sticky Fingers
  (gold through `GoldRules.pay_relic`, own cap; a stolen item is only counted, `RunSteal` gives it after a won fight), Wellspring.
- Cards that make a Spirit use `SpiritEffect` (`WispCards.ensure_summons`); per-turn counts of cards are in `FightCounts.on_turn_start()`.
- Spirits (`SpiritRules`): at most 3 at once, +2 per Spirit relic (Spirit Bell, Restless Soil, Last Whisper), never above 8; enemies back through Spirit Kin only count for the 8. The oldest one makes room, never an Elder Spirit. Restless Soil and Last Whisper wait in `BuildRelics.flush()`; a Spirit reports once that it left (`on_spirit_gone`). Haunted Grove lives in `FightCounts.grove_turn`.
