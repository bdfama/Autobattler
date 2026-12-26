# Content: Relics and spells

- Relic: `RelicData` + `RelicEffect`s in `data/relics`, each with its own 32x32 icon `art/relics/<id>.png` (`TriggerRelicEffect`: effects on fight start, first attack, first seconds, a time, an enemy death, half HP or a played card, +1 level per world; `YouRelicEffect`: your attack, HP, slots, solo attack, lifesteal); afflictions in `data/afflictions`; blessings in `data/blessings`.
- Relic `needs`: "element:3|cards:3" = a hero of that element or three cards of it.

## Relics
- `data/relics/` = 23 older relics (mostly for You), `data/relics/set/` = the 100 of the Nature + Mech set (`RuleRelicEffect`, see
  `scripts/battle/CLAUDE.md`). Icons in `art/relics/` and `art/relics/set/` (64x64, only the icon on a transparent background: the game draws the rest).
- 22 of `set/` (rules in `BuildRelics` or plain `mods`, 26 Dec) and 10 cards of `spells/builds/` borrow the icon of another one until an art batch.
- Tune a relic by changing `values` only; the text follows. Numbers are flat (keys in `per_world` count times the world,
  texts show one world). Budgets as the worth of a percentage for a level 2 hero halfway through the world:
  Common +15/-8, Rare +22/-10, Epic +30/-15, Legendary +45/-20.
- Measure with `tests/balance/` (see its README).

## Spells
- `data/cards/spells/` = 9 older spells, `data/cards/spells/set/` = the 100 of the Nature + Mech set, icons in `art/cards/spells/` (square, only the icon on a transparent background; `CardFace.back_of(element)` draws the glow behind it).
- `data/cards/spells/builds/` = 17 cards for the example builds: 11 payoffs (Detonates that grow with attacks, Burn, Block, Thorns, kills...) and 6 helpers. They borrow the icons of similar cards. Measure with `tests/balance/builds.gd` (decks in `builds.json`).
- The card text is generated from the effects; `flavor_text` is Davy's sentence (hover text). `spell_group` gives the bonuses of levels 2-4.
- Common / Rare cost 1 energy, Epic 2, Legendary 3. Cards have no number of uses. `aim_shape` circle, row or column; radius: one unit 0.8,
  3x3 1.6, "all" 3.7 (a whole side when aimed at its middle), row or column 0.9 = two lines.
- Offers: `spell_offer_share`, `card_rarity_weights` and `known_spell_share` in `GameRules`. A low `known_spell_share` costs the Mage wins:
  spells you own then hardly level up. Measure spells with `tests/balance/spells.py`.
- HaloWisp Legendaries (`HaloWispEffect`, rules in `scripts/battle/wisp_cards.gd`): Bridges with `fixed_level` (no level-ups,
  no merges); `once_per_run` cards leave the deck when played. Their pool is every spell of the class (`RunMap.prepare_sim`).

## Card pattern of David (Davy, 26 Dec)
- One clear thing per card, a named status instead of loose numbers, small round numbers. One target = you click it; otherwise a row, circle, cross or everybody.
- Rarity follows the text (Hearthstone): the harder the text, the higher the rarity. Energy is separate; most cards cost 1, a Detonate 2. No Uncommon.
- Shock only on Lightning, Thorns only on Earth. Every element has a plain damage card and a plain heal; heal or damage plus something extra is Epic.
- `Effect.from_level` gives a card without a growing number something at level 2.
