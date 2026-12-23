# Heroes talk at the campfire

Davy approved this on 2026-12-23 ("Bouwen, met liefde en skills"). Proposal with a playable demo:
https://claude.ai/artifact/C3yBzZb4zMP4XLxD7SP2YV

## Rules
- Talking is free and comes besides Rest and the other options: one hero per campfire, the player picks who.
- Fitting answer (index 0 in the data, shown in a shuffled order) +1 heart, other answers nothing. An elite or boss won with the hero
  still standing on the board: +1/2 heart. Hearts are never lost. No luck.
- `CardInstance.bond` counts HALF hearts: Trust 2, Close 4, Love 6 (`BondData`). Talk and fights stop at Close; the third heart only
  comes from the love scene: talk to a hero at Close while nobody is loved. Answers: love / "Friends for life." / "Not yet."
  The first two do the same. One love per run.
- Trust: starts every fight with half a mana bar. Close: once per fight this hero catches a heavy hit meant for You; also when it has
  fallen, because enemies mostly reach You when no hero is left. Love: a bond card, once per fight, while the hero is alive.
- Merge: the kept hero gets the highest `bond`; the love of the other half comes along with `bond_unit`.
- Fallen heroes keep their hearts, removed heroes are gone. Hearts reset each run. Chats never seen before come first (SaveManager).
- 9 heroes have `data/bonds/<unit id>.tres`; the other 11 follow when they have art.

## Contract
- `BondData.of(unit)`, `BondData.by_id(id)`, `CardInstance.bond_skill() -> BondData` (null without love).
- RunState: `can_talk(hero) -> bool`; `start_talk(hero) -> Dictionary` {love: bool, line, answers: Array[String] in shown order};
  `answer_talk(hero, shown_index) -> Dictionary` {reply, gain: half hearts, love: bool}; `beloved() -> CardInstance`;
  `bond_card() -> CardInstance` (null unless the beloved is on the board): a castable card built in code, kind PLAYER, id `bond_<unit>`,
  cost `rules.bond_card_cost`, `max_uses` 0, never in the deck or any pool, one `BondEffect`.
- `BondEffect` (scripts/data/effects/bond_effect.gd): `bond_id: StringName`; `apply` calls `sim.bond_rules.cast(sim, bond_id)`.
- Fight: `scripts/battle/bond_rules.gd` (`BondRules`, one per sim, null without hearts, like `FusionRules`), created from `unit.card.bond`.
  `sim.bond_ready() -> bool` = the bond card may be played now.
- Events: `bond_catch` {unit, amount}, `bond` {unit, id, name, element, targets: [ids], cells, seconds}, `bond_hit` {unit, id, targets: [ids], cells}
  for later hits (crash, beam, strike, fireball, jump), `bond_end` {unit, id}. Damage, heal, block and status use the existing events.
- Art: detailed campfire, portraits and dialogue frame come in January 2027. Keep each of them in one constant or function.

## Known limit
The Mage still places heroes in the current game, so the rules are the same for both classes. When the Mage plays without heroes, hearts must
work on skill cards: Trust = starts half loaded, Close = loads faster, half heart = that card was played in the elite or boss fight.

## Status
Built and tested; pull request open. To do: the other 11 heroes once they have art, the detailed art (January 2027), skill cards for the Mage.
Close catches a hit in only about 5% of fights, because enemies reach You only when no hero is left; look again when enemies walk to the Player figure.
