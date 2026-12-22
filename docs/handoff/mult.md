# Mult and charms (Davy, 2026-12-22)

Goal: Davy felt the player has too little influence on the multiplier on screen (the old chain counter only
counted events and did nothing). One number now, with a rule you can read and choices that raise it.

## The rule
- Every fight starts at x1. **Every reaction and every card you play: +0.1 Mult.** It never drops during a fight.
- All damage of your side to enemies (hits, reactions, Burn/Poison/Thorns, relic damage) is multiplied by it once.
  Healing, lifesteal and block are NOT multiplied, and percent-of-max-HP or execute effects neither.
- Charms: five seats, normal relics stay unlimited. Applied left to right after the base, so adding first and
  multiplying later gives more. They can be reordered freely outside a fight.

## Contract
`CharmData` (Resource, `scripts/data/charm_data.gd`, content in `data/charms/*.tres`, art `art/charms/<id>.png`):
`id, display_name, art, rarity, op (ADD | TIMES | COPY), rule: StringName, amount: float, need: int, needs_heroes: bool,
text` ({amount} and {need} filled in by `build_description()`).

| id | name | for | rarity | op | rule | effect |
|---|---|---|---|---|---|---|
| spark | Spark Charm | all | Common | ADD | reaction | every reaction +0.1 extra |
| skull | Skull Charm | all | Common | ADD | kill | every kill +0.15 |
| scroll | Scroll Charm | all | Common | ADD | card | every card you play +0.15 extra |
| coin | Greedy Charm | all | Rare | ADD | gold | +0.1 per 50 gold you hold |
| trophy | Trophy Charm | all | Epic | ADD | bosses | +0.3 per boss beaten this run, no maximum |
| mirror | Mirror Charm | all | Legendary | COPY | mirror | copies the charm to its right |
| keen_eye | Keen Eye | warrior | Common | ADD | crit | every crit +0.04 |
| crowd | Crowd Charm | warrior | Common | ADD | heroes | +0.12 per hero on the board |
| rainbow | Rainbow Charm | warrior | Rare | ADD | elements | +0.2 per different element among your heroes |
| purity | Purity Charm | warrior | Epic | TIMES | mono | need 2: all heroes share one element: x1.6 |
| vanguard | Vanguard | warrior | Rare | TIMES | front | need 3: 3+ heroes in the front rows: x1.4 |
| alloy | Alloy Charm | warrior | Epic | TIMES | merged | need 2: 2+ merged heroes: x1.5 |
| purebred | Purebred Charm | warrior | Epic | TIMES | unmerged | need 3: 3+ heroes and none merged: x1.8 |
| prism | Prism Charm | mage | Common | ADD | alternate | a card of another element than the one before it: +0.2 |
| candle | Grand Candle | mage | Rare | ADD | big_card | need 2: a card that costs 2+ energy: +0.35 |
| storm | Storm Charm | mage | Epic | TIMES | cards | need 4: once you played 4 cards this fight: x1.6 |

Davy (22:59): the Mage will play without heroes and needs different ones. "Totem" is now the word for dummy heroes the Mage
places on the board (later, other thread), so these are **charms**. All crit/crowd/rainbow/purity/vanguard/alloy/purebred charms
have `needs_heroes`. `for_class` = PlayerClassData id.

`TeamMult` (`scripts/battle/team_mult.gd`, pure logic, owned by the sim as `sim.mult`, never null):
- `sim.use_charms(charms: Array[CharmData], context: Dictionary)` before `start()`; context = {"gold", "bosses"}.
  Board conditions are fixed at the start of the fight (a hero that falls does not lower the Mult).
- `value() -> float`, `best`, `active(index) -> bool` (condition met / will count),
  `rows() -> Array[Dictionary]` = breakdown in order: {"id": &"reactions" | &"cards" | charm id, "op", "amount", "count"}.
- event `mult` {"value", "gain", "id", "index"} each time it changes (index = charm seat, -1 for the base); one at the start.
- `sim.mult_gain(card, aim) -> float`: what playing this card right now adds to the Mult: its card gain plus the
  reactions its direct damage would set off (marks, cooldown, element), without changing the sim or its rng.
- Rules numbers: `mult_per_reaction`, `mult_per_card`, `mult_hp_per_act: Array[float]` (extra enemy HP factor per act, to be
  tuned; Eternal continues from the last entry by `mult_hp_eternal`). Enemy attack does not change.

Run: `RunState.charms` (max `rules.charm_seats` = 5), `add_charm(charm, replace_index := -1)`, `move_charm(from, to)`,
`random_charms(count)`, `start_mult()` (preview for the current board), `bosses_beaten`. A run starts with 1 of 3 Commons;
elites and bosses offer 1 of 3 (skippable). Saved with the run. Shop pack: after the shop branch is in main.

UI: the big number of ChainView becomes the Mult ("x1.4"), with a floating "+0.1" and its cause; hover = breakdown.
CharmBar with five seats (battle and map), lit when active, flash when it fires, drag or click-click to reorder.
Hand cards carry a chip "+0.1 x" from `mult_gain`, stronger when it sets off a reaction. Victory screen: highest Mult and what
built it. Longest chain disappears from the screen.
