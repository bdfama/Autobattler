# 100 spells (Nature + Mech set)

Goal: every spell of Davy's file (`nature_mech_spells_100.json` + icon sheet, 2026-12-22) is a playable card with its own icon,
name, rarity, element, his description and an effect that does what the description says. The 13 older combat cards stay.

## Decisions
- All spells are aimed: a circle, or a row / column line (`CardData.aim_shape`, `aim_radius` = half thickness). File targets become a radius: single 0.8, 2 adjacent 1.2, 3x3 / cross / column 1.6, row 2.0,
  front and mid row 2.6, "all" 3.7 (covers a whole side when aimed at its middle). "Lowest HP", "highest ATK" and so on pick inside the circle.
- Mana cost becomes energy (Common/Rare 1, Epic 2, Legendary 3), cooldown becomes the number of uses.
- The four "bonus effects" per level of the file come from `CardData.spell_group`, not from each card.
- The card shows generated rules text with real numbers; Davy's sentence is `flavor_text`, shown in the big hover text.
- All 100 are unlocked. Random offers are weighted by rarity so skills are not crowded out.

## Building blocks (battle area; exact field names, `data/cards/spells/set/*.tres` use them)
`CardData`: `flavor_text: String`, `spell_group: SpellGroup {NONE, DAMAGE, HEALING, BUFF, DEBUFF}`.

`Effect.Target`, appended after WEAKEST_ALLY (=5): WEAKEST_ENEMY=6 (lowest HP share), STRONGEST_ENEMY=7 (highest attack),
FULLEST_ENEMY=8 (most mana share), STRONGEST_ALLY=9 (highest attack), ALLY=10 (hero nearest the center of the circle).
`Effect.target_count: int = 1`: how many units for ENEMY (nearest first), RANDOM_ENEMY (distinct), WEAKEST_*, STRONGEST_*, ALLY.
Every new target has circle/plain text, follows the solo rule (You are your own ally) and works when an enemy or hero is the source.

- `DamageEffect` +: `pierce: int` (% of armor/magic resist/element resist ignored), `true_damage: bool` (ignores resists, armor and
  the wheel), `strip_block: bool` (removes the block first), `execute_below: int` (% HP) with `execute_bonus: int` (% extra damage below it).
- `HealEffect` +: `missing_percent: int` (+ % of the HP each target misses), `low_bonus: int` (% extra below 40% HP).
- `BlockEffect` +: `per_armor: float` (extra block per point of the target's armor).
- `StatModEffect` (new): `stats: Dictionary` (String -> float), `seconds: float`, `seconds_per_level: float = 1.0`,
  `growth: float = 0.27` (each level adds this share of the amounts), `when: When {ALWAYS, OPENING, LATE}` (only works before / after
  `OPENING_SECONDS` of the fight). Negative amounts are debuffs. `seconds = 0` = rest of the fight. Playing the same card again
  renews its mod instead of stacking; different cards add up. Keys:
  - percent of attack: `attack`; points: `magic`, `armor`, `magic_resist`, `crit`, `resist` (all elements), `resist:N` (element N)
  - percent: `speed` (attack speed), `mana` (all mana gained), `dealt`, `dealt:N`, `taken`, `crit_damage`, `healed` (healing received),
    `lifesteal`, `dodge` (chance an attack misses this unit), `miss` (chance this unit's attack misses), `reaction` (damage of reactions this unit sets off)
  - `regen` (% max HP per second), `burn_attackers` (Burn stacks for whoever hits this unit)
  - flags (1): `undying` (cannot drop below 1 HP), `unstoppable` (immune to Stun, Root, Silence, Disarm), `rootproof`, `endless_burn` (Burn does not wear off)
  Caps: dodge/miss 60, speed +-60, lifesteal 60, `taken` not below -60. Works on heroes, enemies and You, with and without relic rules.
- `ManaEffect`: `amount: int` points per level 1, `per_level: int`, `empty: bool`. Positive gives (never casts at once), negative drains.
- `CleanseEffect`: `count: int` (0 = all), `per_level: int`, `only: Array[int]` (statuses; empty = every debuff status and negative mod).
- `ReviveEffect`: `hp_percent`, `per_level`: brings back the first fallen hero of this fight, on its cell or the nearest free one
  (event `revived` {unit, cell, hp}); with nobody fallen heals the weakest hero in the circle for `fallback_heal` + `fallback_per_level`.
- `PullEffect`: moves enemies in the circle one after the other to the free cells nearest its center (event `move`; bosses don't move).
- `CorruptEffect`: removes Strength, Regen, Thorns, block and positive mods from the targets; each removed kind gives `weak_seconds` Weak.
- `HpCostEffect`: `percent` of current HP lost by the target, never deadly.

Level bonuses by `spell_group` (applied by `play_spell` from the card's own level, added to the description of that level):
- DAMAGE: Lv2+ marks left by the spell react 15% stronger (Lv4 30%); Lv3+ +15 pierce; Lv4 each hit 20% chance to crit.
- HEALING: Lv2+ 10% more healing below half HP; Lv3+ `regen` 1% for 4 s to whom it heals; Lv4 cleanses 1 debuff and healing above full becomes block.
- BUFF: Lv3+ targets get 10 mana; Lv4 a kill by a buffed unit renews the buffs of this card.
- DEBUFF: Lv3+ targets `healed` -20 as long as the debuff; Lv4 when a target dies with it, the card's debuffs move to the nearest enemy (once).

## Status
See the checkboxes: [x] effects, [x] offers, [x] cards and icons, [ ] screens, [ ] measured.
