# Boss bans, Epic tricks and hunters (Davy, 25 Dec 2026)

Goal: a run in the style of Balatro. Every world shows from its first fight what its boss forbids; the Epic has a
nasty trick; the monsters of fight 2 and the Epic hunt your weak spots.
Content is done (first commit of the branch): `data/bans`, `data/tricks`, `BanData`, `TrickData`, `EncounterData.trick` / `.fight` /
`hunters()`, `UnitData.hunt` + `HUNT_TEXTS`, `data/units/enemies/bomb.tres`, `trap` curse, `GameRules` group "Bans and tricks".
Texts of bans and tricks live in the data and are the rule. Balance is NOT tuned now (one round at the end); only avoid absurd results.

A ban of a run = Dictionary `{"id": StringName, "element": int}` (element 0 when unused).

## Battle (`scripts/battle/`): `BanRules` = `sim.ban_rules`, `TrickRules` = `sim.trick_rules`, both null when unused
- `sim.use_bans(bans: Array[Dictionary], off_turns: int)` before `start()`, boss fights only. Off in turns 1..off_turns (Ban Breaker) and
  once the boss (first enemy of the encounter) is dead.
  - element_lock: cards, own skills and hero skills of that element: damage x(1-percent), Mult gain 0. They still play, fit, break and detonate as usual.
  - no_bridge: Bridge deck cards and own skills are refused. Hero skill cards are not.
  - closed_book: nothing goes in the recipe slot.
  - toll: a played deck card (not skills) takes gold from the purse, as far as there is any.
  - small_hand: `draw_less()` cards fewer per new hand. one_bang: after `count` played Detonates (deck, own, hero; not a recipe) Detonate cards and
    own skills are refused, a hero's Detonate counts and hits as a Chain (its `combo_type` says so everywhere: rows, outlook, bot).
  - hostage: the strongest hero (level, then attack; no totem) uses `flags["wake"]` until the turn after `turns`. Needs another living hero or You to stand; all its
    enemies must handle a side with only a hostage (they go for You).
- Tricks come from `encounter.trick` in an elite fight: leader = first enemy; name "%s the %s", max HP x `rules.trick_leader_hp` unless `champion`,
  reinforcements never copy it. This REPLACES the old Curser (`_make_curse_leader`, `casts_curse`, `elite_curse`, `elite_curse_turns`): remove that code,
  its event and rule. A trick stops when the leader dies. Works at the start of a planning phase, from turn 1 on, unless noted.
  - hexer / trapper: from turn 2, one `trick.curse` per turn, `max` per fight. Event `add_curse` gets `fight_only: true` (not counted in `max_curses_per_fight`): the card goes in the draw pile, not in the run's deck.
  - thief: at each turn end takes `gold` of this act from the purse. Dies at turn <= `turns`: all of it returns; later: it is lost.
  - freezer: each turn `cards` random cards of the hand can't be played or put in the slot this turn (never curses; prefer one that could be played).
    The sim does not know the hand: `sim.trick_rules.freeze(hand: Array[CardInstance], rng-free/seeded by the sim)` is called by the screen/bot after the draw; `frozen: Array[CardInstance]`.
  - jailer: the strongest hero's (or, without heroes, the first own skill's) bar does not charge and a ready card can't be played; if it dies the next strongest is locked.
  - taxer: `extra_cost()` for the next deck card: `energy` until the first deck card of the turn is played.
  - bomber: puts `trick.unit` (HP = `hp`% of the leader's max HP, never moves or attacks) on a free enemy cell, at once and again 1 turn after the last one is gone; after `turns` turns it
    explodes: every unit of your side (You if no hero stands) takes `percent`% of max HP as one skill (Block stops it), then the bomb is gone. Leader dead = bombs gone. A bomb is no reason for the fight to go on.
- Purse: `sim.use_purse(gold)`, `sim.purse`, `sim.gold_lost()` (tolls + stolen for good + still held by a living thief), `sim.spend_purse(n)` (recipe wheel). The run subtracts `gold_lost()` at the end.
- One question for the UI and the bot: `sim.card_refusal(card: CardInstance) -> String`, `sim.skill_refusal(unit) -> String`, `sim.own_skill_refusal(index) -> String`, `sim.slot_refusal(card_or_null) -> String` ("" = fine, else a short English reason
  such as "Broken Bridges", "Frozen this turn"). `play_*` refuse too. `sim.extra_cost(card) -> int`.
- `ban_rules.status() -> Array[Dictionary]` {id, element, name, text, off (bool), turns_left (until it starts), note}; `trick_rules.status()` {id, name, text, unit (leader id), active, note (e.g. "12 gold stolen, 2 turns left")}.
- Events: `ban` {id, step, ...}, `trick` {id, step, unit, target(s), amount} (steps: curse, steal, return, lost, freeze, lock, unlock, tax, bomb, explode, end). `gold_lost` changes are in `steal`/`return`/`ban toll`.
- Hunters (`UnitData.hunt`, enemies only): BACKLINE = opening jump behind the hero furthest back (like the hero Assassins, `_opening_jumps`), then the back row again after a kill;
  WEAKEST = target is the hero with the least HP, looked up again each turn; PLAYER = goes for You past the heroes (`_advance_on_player`), hitting from its range.
  Taunts and any standing totem draw all three (then: nearest totem). `EnemyPlans` shows the real target, also while planning turn 1.
- Bot (`BattleBot`): respects refusals and extra cost, kills a bomb/leader when convenient only if simple.

## Run (`scripts/autoload/`)
- `_pick_encounter`: normal fights take `encounter.fight` in [0, place in the world (1 or 2)]; of those prefer the highest `min_act` available for the world, else unused, then the different element rule.
  An Epic avoids tricks already met in this run (`used_tricks`) while others are left.
- `bans: Array[Dictionary]` for this world, rolled at the world's start from the seed (not `rng`): `rules.bans_per_world`, all different, world 1 only `mild`, `needs_heroes` only for classes that place heroes,
  element of an element ban = one your deck really uses (combat cards + heroes), never the same set twice in a row. Saved; old saves roll them on resume.
- `swap_boss() -> bool`, `boss_swap_price()` (50, +25 per swap this world, 0 while `free_boss_swaps` > 0), `can_swap_boss()` (in a shop, boss of this world still ahead): another of the four bosses
  (a later world's boss trades places; in the last world and Eternal any other), and new bans that differ from the old ones.
- `buy_ban_breaker()`, `has_ban_breaker`, once per world, used up by the boss fight (gone at the next world).
- Skip bonus `&"boss_swap"`: `free_boss_swaps += 1`, stays until used.
- Epic reward (Davy 25 Dec 10:43 local): gold incl. `rules.epic_bonus_gold` and the recipe page as now. NO relic any more. `choices_ahead` follows.
- `finish_battle` takes the gold lost in the fight (`sim.gold_lost()`), never below 0, own field `last_gold_lost`. `fight_setup`-like helper so screen and `tests/balance/runs.gd` set bans, breaker and purse the same way: `prepare_sim(sim)`.

## UI (`scripts/ui`, `scripts/screens`, `scenes`)
- Map: ban panel(s) on the boss card under the rule, trick panel on the Epic card, a hunter line on fight cards, skip text for the boss swap, Epic rewards.
- Shop: a boss corner with name, portrait, bans, "Swap boss" (price) and "Ban Breaker" (price / bought).
- Fight: ban and trick chips with tooltip and live note, refused cards greyed with the reason, frozen card look, locked hero, extra cost on the card, bomb countdown, live gold, leader marked, hunters readable in the enemy panel.
- New effects are dummies in `data/effects.json`.
