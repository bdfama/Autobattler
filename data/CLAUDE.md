# Content (data/)

All content is Resources (`.tres`); numbers live in `data/rules.tres` (`GameRules`). Edit `.tres` files directly.

- Card: `CardData` in `data/cards/<kind>` (kind HERO / SPELL / ITEM / PLAYER / CURSE / SKILL; cost, element, rarity). Hero: set `unit`. Spell: effects + `max_uses`. Skill: active = effects + `skill_mana`; passive = no effects, only the bonuses (attack, HP, speed, crit, magic, on-hit in the card's element). The old ITEM kind still works but has no content. Curse: `in_reward_pool` off, effects with ALL_ALLIES / SELF targets.
- Unit: `UnitData` in `data/units/heroes` or `data/units/enemies` (stats, combat stats, range, zone, on-hit effects, ability name/mana/effects, optional `sprite_frames`).
- Heroes: 40 (20 Nature, 20 Mech). Their numbers are in `data/hero_classes/*.tres` (6 classes: stats, growth, reach, `power_factor`) and `HeroSkill.TEMPLATES`; the unit only has type, element, 16 `skill_names`, `skill_statuses` (`BattleUnit.Status`, -1 = none) and `skill_buffs` (`HeroSkill.Buff`). `UnitData.use_class()` adds a small twist per type and element. Old heroes with fixed numbers live in `tests/fixtures` for the rule tests only.
- Enemy art: set `art` to `art/units/<id>/south.png` (format: `UnitSprite` in `scripts/ui/CLAUDE.md`). Without it the board shows an initials standee.
- Encounter: `EncounterData` in `data/encounters` (slots with unit, level, cell in rows 0-4; kind; `min_floor`, `min_act`).
- Relic: `RelicData` + `RelicEffect`s in `data/relics`, each with its own 32x32 icon `art/relics/<id>.png` (`TriggerRelicEffect`: effects on fight start, first attack, first seconds, a time, an enemy death, half HP or a played card, +1 level per world; `YouRelicEffect`: your attack, HP, slots, solo attack, lifesteal); afflictions in `data/afflictions`; blessings in `data/blessings`.
- Class: `PlayerClassData` in `data/classes`. Perk: `PerkData` in `data/perks` (`for_heroes`, `for_items` = skills, `for_spells` = spell upgrades with `cast_effects`). Combo: `SkillComboData` in `data/combos`.
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.
- Hit-count passive skill: `every_n_attacks` (N-th attack; 11 = "after every 10, the next one") with `nth_attack_damage` (x level) and/or `nth_attack_stun` + `_per_level` seconds. Examples: `fire_attack`, `concussion`.

## Relics
- `data/relics/` = 22 older relics (mostly for You), `data/relics/set/` = the 100 of the Nature + Mech set (`RuleRelicEffect`, see
  `scripts/battle/CLAUDE.md`). Icons in `art/relics/` and `art/relics/set/` (64x64, no border: the game draws the rarity border).
- Tune a relic by changing `values` only; the text follows. Budgets: Common +15/-8, Rare +22/-10, Epic +30/-15, Legendary +45/-20.
- Measure with `tests/balance/` (see its README).
