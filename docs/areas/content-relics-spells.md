# Content: Relics and spells

## Relics
- `RelicData` + `RelicEffect`s. `TriggerRelicEffect`: effects on fight start, first attack, first turns, a time, an enemy death, half HP or a played card, +1 level per world; `YouRelicEffect`: your attack, HP, slots, solo attack, lifesteal.
- `data/relics/` = older relics, mostly for You; `data/relics/set/` = the Nature + Mech set (`RuleRelicEffect`, see `battle-relics.md`).
- Icons: each relic its own, `art/relics/<id>.png` (32x32) and `art/relics/set/<id>.png` (64x64), only the icon on a transparent background: the game draws the rest. Some borrow the icon of another one until an art batch.
- `needs`: "element:3|cards:3" = a hero of that element or three cards of it.
- Budgets and flat numbers: `data/CLAUDE.md`. The budgets are the worth of a percentage for a level 2 hero halfway through the world; texts show one world.
- Measure with `tests/balance/` (see its README).

## Spells
- `data/cards/spells/` = older spells, `spells/set/` = the Nature + Mech set, `spells/builds/` = cards for the example builds (payoffs and helpers; measure with `tests/balance/builds.gd`, decks in `builds.json`).
- Icons in `art/cards/spells/` (square, only the icon on a transparent background; `CardFace.back_of(element)` draws the glow behind it). Some cards borrow one.
- The card text is generated from the effects; `flavor_text` is Davy's sentence (hover text). `spell_group` gives the bonuses of levels 2-4.
- Offers: `spell_offer_share`, `card_rarity_weights` and `known_spell_share` in `GameRules`. A low `known_spell_share` costs the Mage wins: spells you own then hardly level up. Measure spells with `tests/balance/spells.py`.
- HaloWisp Legendaries (`HaloWispEffect`, rules in `scripts/battle/wisp_cards.gd`): Bridges with `fixed_level` (no level-ups, no merges); the charm is `once_per_battle`. Their pool is every spell of the class (`RunMap.prepare_sim`).

## Card pattern of David (Davy, 26 Dec)
- One clear thing per card, a named status instead of loose numbers, small round numbers. One target = you click it; otherwise a row, circle, cross or everybody.
- Rarity follows the text (Hearthstone): the harder the text, the higher the rarity. Energy is separate; most cards cost 1, a Detonate 2. No Uncommon.
- Shock only on Lightning, Thorns only on Earth. Every element has a plain damage card and a plain heal; heal or damage plus something extra is Epic.
- `Effect.from_level` gives a card without a growing number something at level 2.
