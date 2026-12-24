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
- All 21 active heroes have `data/bonds/<unit id>.tres`.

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
Switched off (`GameRules.hearts_enabled` = false, too much work for now); true brings everything back.
First nine in main (PR 47); all 21 active heroes built and tested after that. To do: the detailed art (January 2027), skill cards for the Mage.
Close catches a hit in only about 5% of fights, because enemies reach You only when no hero is left (they now walk to the Player figure first).

## Second batch (12 more heroes, 2026-12-23)
Chats and texts are in `data/bonds/`. Bloom Engine looks young, so it has `romance = false`: a friendship scene, never a love scene. Warbanner (`wildspark`)
and Sunlion (`solpetal`) got new chats for their new look. New skills, all with the same cast/credit/event rules as the first nine:
| Hero | Skill | Rule |
|---|---|---|
| bloom_engine | Spare Parts | `shield` block for every living hero and You. After `seconds`: what is left of that block (at most the amount given) is removed and heals the holder. |
| cryo_frame | Cold Front | For `seconds`: an enemy that hits You or a hero (basic attack or skill) is stunned `freeze` s, once per enemy, bosses half. |
| gloomorchid | Last Waltz | Hero and the strongest enemy are out of the fight for `seconds` (like Out of the Dark, `flags["wake"]`; a boss joins for half the time), then it takes `damage`. |
| gravemind_unit | Two Minds | The two strongest enemies (one: it hits itself) don't attack your side for `seconds` (bosses half); each second each takes `percent`% of the other's attack. Credited to the caster, through the Mult once. |
| hellcoil | Full Throttle | For `seconds`: every basic attack that hits makes the next one `step`% faster, adding up (sane cap). |
| lumenleaf | Standing Ovation | Other living heroes gain `mana`% of their max mana (never casts by itself; the skill cards become ready). |
| nightivy | One Breath | All enemies stunned `seconds` (bosses half); meanwhile `arrows` arrows spread over it, each at the enemy with least HP. |
| sporeveil | Fox Fire | `count` charges for at most `seconds`: an enemy hitting You or a hero takes `damage`, one charge per hit, at most one per enemy per second. |
| stormpiercer | Cover My Blind Side | For `seconds`: its basic attacks always crit and also hit the nearest other enemy for `share`%. |
| tidebloom | High Tide | Each living hero and You go back to the most HP they had in the last `seconds` (keep a per-second record only in fights with this bond at Love). Heals, never revives. |
| titan_relay | Stand Tall | For `seconds`: `more`% attack, and every basic attack also hits the enemies next to the target for the same damage. |
| voltstrider | Catch! | Draw `cards` cards and get `energy` energy, through the existing draw and energy events. |
