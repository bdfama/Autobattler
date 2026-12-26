# HaloWisp Legendaries (Davy, 26 Dec)
Four new Legendary SPELL cards for David: combo_type BRIDGE, element Light, never level. (R) = our reading, not confirmed.
| id | name | cost | effect |
|---|---|---|---|
| drunk_halowisp | Drunk HaloWisp | 2 | 3 turns: a random spell now and at the start of your next 2 turns (R) |
| adhd_halowisp | ADHD HaloWisp | 1 | Cards in hand get another cost this turn, spread at random: three 0, next two 1, a sixth 2, more 0-2 |
| saint_halowisp | Saint HaloWisp | 3 | No spell twice in your deck: fill the hand with random cards that are all Bridges, Mult x2 |
| charming_halowisp | Sexy HaloWisp | 2 | Pick one mob (no Elite, no boss): it fights on your side for the rest of the fight. Once per run |

## battle: `wisp_cards.gd` (WispCards, RefCounted, `sim.wisp_cards`, always there) + `effects/halowisp_effect.gd` (@export kind, description)
- `pool: Array[CardData]` (spells to pick from) and `has_doubles: bool` are set from outside (run). Random only through sim.rng / deck.rng.
- Event `halowisp` {"kind": &"drunk"/&"adhd"/&"saint"/&"sexy", "stage": &"arrive"/&"cast"/&"leave", "target": unit id or "", "turns": left}. Every
  card emits `arrive`; drunk also `cast` for each spell, `leave` after the last.
- Drunk: the spell is free, resolves with `resolve_again`-like code, never moves the Mult or combo and is no played card. Random valid
  target: any living enemy, or a hero / David for a helping spell. Never a HaloWisp card, never one that costs HP or adds curses. Goes on in round 2.
  Casting twice at once: turns add up. A win by such a spell while planning must end the fight / bring round 2.
- ADHD: event `hand_costs` {}; `FightDeck.shuffle_costs()` rolls and writes to WispCards; `extra_cost` returns the difference, so every
  caller of cost_of / extra_cost follows. Gone at the end of the turn, cards drawn later keep their cost. Not on own skills.
- Saint: `card_refusal` "A card is in your deck twice" when has_doubles. Mult x2 (`mult.multiply`), event `fill_bridges` {"cards": [ids]} up to
  the hand limit; `FightDeck.add_bridges(event)` makes loose copies (CardData duplicate, combo_type BRIDGE, cost 0, same id): gone when
  played or at the end of the turn, never in discard or pile. (R)
- Sexy: use FusionRules.take_over (works without a fusion skill, share 1.0, never given back until it dies). An Elite, the leader of an Epic,
  a boss, a bomb or a summoned unit can't be picked; no mob: card_refusal "No mob to charm". It stays in round 2. CardData `once_per_run`:
  `FightDeck.put_away` drops the card, event `card_gone` {"card": uid}.
- BattleBot and tests/balance event loops handle the new deck events through one function `FightDeck.wisp_event(event) -> bool`.
## ui
- `scripts/ui/fx/wisp_card_fx.gd` (dummy): the four shows with HaloWispFigure + props; the props of each look sit in one replaceable PNG.
- battle_playback: `halowisp`, and deck events through `deck.wisp_event`; charmed mob keeps a heart over its token. Never holds the fight.
## run + content (main session)
- CardData `fixed_level`: max_level_of = 1, not in upgradable_spells / CardRaise / spell merges. prepare_sim fills pool and has_doubles
  (own cards of the class don't count). `card_gone` removes the card from the run deck. Four .tres, ready deck "HaloWisp Party".
## Check: ONLY=wisp_cards, ONLY=wisp_card_fx, then the whole suite.
