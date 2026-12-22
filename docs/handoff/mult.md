# Mult and charms (Davy, 2026-12-22)

Goal: Davy felt the player has too little influence on the multiplier on screen (the old chain counter only
counted events and did nothing). One number now, with a rule you can read and choices that raise it.

## The rule (Davy, 23:04: hero skills are cards too, and the ORDER you play cards in builds the Mult)
- Every fight starts at x1. It never drops during a fight.
- **A card fits** the last element played when it is: the same element, its opposite (Fire/Water, Shadow/Light),
  or Shadow / Light. After Shadow or Light everything fits. The first card always fits.
  Nature has no opposite yet. Davy wants a new element Lightning for it (other thread), so opposites live in ONE table
  (`TeamMult.OPPOSITES`): adding Nature/Lightning must be one line.
- **Streak**: the first fitting card gives +0.1, the next +0.2, ... up to +0.5 per card. A card that does not fit gives
  nothing and starts the streak over with itself (the next fitting card gives +0.1); the Mult stays.
- Neutral cards give nothing and change nothing (last element and streak stay).
- Reactions give no Mult by themselves (they happen on their own); only through the Spark Charm.
- **Skill cards**: when the mana of a hero (or You with gear) is full, the skill becomes a free card next to the hand. The
  unit keeps fighting but gains no mana meanwhile. Not played within `skill_card_seconds` (6 s of fight time): it casts by
  itself, without Mult and without touching the order. Stunned/silenced units can't be played and their time stands still;
  a dead unit loses the card.
- All damage of your side to enemies (hits, reactions, Burn/Poison/Thorns, relic damage) is multiplied by it once.
  Healing, lifesteal and block are NOT multiplied, and percent-of-max-HP or execute effects neither.
- Charms: five seats, normal relics stay unlimited. Applied left to right after the base, so adding first and
  multiplying later gives more. They can be reordered freely outside a fight.

## Contract
`CharmData` (Resource, `scripts/data/charm_data.gd`, content in `data/charms/*.tres`, art `art/charms/<id>.png`):
`id, display_name, art, rarity, op (ADD | TIMES | COPY), rule: StringName, amount: float, need: int, needs_heroes: bool,
text` ({amount} and {need} filled in by `build_description()`).

| id | name | for | rarity | op | rule | need | amount | effect |
|---|---|---|---|---|---|---|---|---|
| spark | Spark Charm | all | Common | ADD | reaction | | 0.05 | every reaction |
| scroll | Scroll Charm | all | Common | ADD | card | | 0.05 | every card you play |
| echo | Echo Charm | all | Common | ADD | same | | 0.1 | a card of the same element as the one before it |
| prism | Prism Charm | all | Common | ADD | opposite | | 0.15 | a card of the opposite element of the one before it |
| eclipse | Eclipse Charm | all | Rare | ADD | dusk | | 0.15 | every Shadow or Light card |
| coin | Greedy Charm | all | Rare | ADD | gold | 50 | 0.1 | per 50 gold you hold at the start |
| trophy | Trophy Charm | all | Epic | ADD | bosses | | 0.3 | per boss beaten this run, no maximum |
| mirror | Mirror Charm | all | Legendary | COPY | mirror | | | copies the charm to its right |
| keen_eye | Keen Eye | warrior | Common | ADD | crit | | 0.04 | every crit |
| rainbow | Rainbow Charm | warrior | Rare | ADD | elements | | 0.2 | per different element among your heroes |
| purity | Purity Charm | warrior | Epic | TIMES | mono | 2 | 1.6 | 2+ heroes, all of one element |
| vanguard | Vanguard Charm | warrior | Rare | TIMES | front | 3 | 1.4 | 3+ heroes in the front rows |
| alloy | Alloy Charm | warrior | Epic | TIMES | merged | 2 | 1.5 | 2+ merged heroes |
| purebred | Purebred Charm | warrior | Epic | TIMES | unmerged | 3 | 1.8 | 3+ heroes, none merged |
| candle | Grand Candle | mage | Rare | ADD | big_card | 2 | 0.35 | a card that costs 2+ energy |
| storm | Storm Charm | mage | Epic | TIMES | cards | 6 | 1.6 | once you played 6 cards this fight |

Davy (22:59): the Mage will play without heroes and needs different ones. "Totem" is now the word for dummy heroes the Mage
places on the board (later, other thread), so these are **charms**. All crit/rainbow/purity/vanguard/alloy/purebred charms
have `needs_heroes`. `for_class` = PlayerClassData id.

`TeamMult` (`scripts/battle/team_mult.gd`, pure logic, owned by the sim as `sim.mult`, never null):
- `sim.use_charms(charms: Array[CharmData], context: Dictionary)` before `start()`; context = {"gold", "bosses"}.
  Board conditions are fixed at the start of the fight (a hero that falls does not lower the Mult).
- `value() -> float`, `best`, `active(index) -> bool` (condition met / will count),
  `rows() -> Array[Dictionary]` = breakdown in order: {"id": &"reactions" | &"cards" | charm id, "op", "amount", "count"}.
- Skill cards: `sim.hold_skills: bool` (default false = units cast at once as before, no Mult; the battle screen and the bots
  set it true). `sim.ready_skills() -> Array[Dictionary]` {"unit", "id", "name", "element", "time_left" 0..1, "playable"};
  `sim.play_skill(unit) -> bool`; events `skill_ready` {"unit"} and `skill_gone` {"unit", "played"}.
- `sim.skill_cards()` = one entry per living unit with a skill, also while charging ("charge" 0..1, "ready"). Davy (23:07): the
  card is grey and slowly fills with color until it can be used, with a clear counter. The UI card takes only a charge, so the
  Mage can later fill it by a timer instead of a hero on the board (other thread).
- Order: `sim.mult.last_element`, `sim.mult.streak`, `sim.mult.fits(element) -> bool`.
- event `mult` {"value", "gain", "id", "index"} each time it changes (index = charm seat, -1 for the base); one at the start.
- `sim.mult_gain(card, aim) -> float`: what playing this card right now adds to the Mult: order, streak and charms (Spark:
  the reactions its direct damage would set off), without changing the sim or its rng. `sim.mult_gain_skill(unit)` for a skill card.
- Rules numbers: `mult_step` 0.1, `mult_step_max` 0.5, `skill_card_seconds` 6, `mult_hp_per_act: Array[float]` (extra enemy HP factor per act, to be
  tuned; Eternal continues from the last entry by `mult_hp_eternal`). Enemy attack does not change.

Run: `RunState.charms` (max `rules.charm_seats` = 5), `add_charm(charm, replace_index := -1)`, `move_charm(from, to)`,
`random_charms(count)`, `start_mult()` (preview for the current board), `bosses_beaten`. A run starts with 1 of 3 Commons;
elites and bosses offer 1 of 3 (skippable). Saved with the run. Shop pack: after the shop branch is in main.

UI: the big number of ChainView becomes the Mult ("x1.4") with the element last played and the streak; a floating "+0.2" names
its cause; hover = breakdown. Leave x 0-150, y 360-580 free (Player figure, other thread). Skill cards stand next to the hand with the hero's portrait, skill name, element and a time bar;
click = play. Cards that fit light up with a chip "+0.3"; cards that don't are normal without a chip. CharmBar with five seats
(battle and map), lit when active, flash when it fires, drag or click-click to reorder. Victory screen: highest Mult and what
built it. The longest chain disappears.
