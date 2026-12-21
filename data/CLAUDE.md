# Content (data/)

All content is Resources (`.tres`); numbers live in `data/rules.tres` (`GameRules`). Edit `.tres` files directly.

- Card: `CardData` in `data/cards/<kind>` (kind HERO / SPELL / ITEM / PLAYER / CURSE / SKILL; cost, element, rarity). Hero: set `unit`. Spell: effects + `max_uses`. Item: bonuses. Skill: effects + `skill_mana`. Curse: `in_reward_pool` off, effects with ALL_ALLIES / SELF targets.
- Unit: `UnitData` in `data/units/heroes` or `data/units/enemies` (stats, combat stats, range, zone, on-hit effects, ability name/mana/effects, optional `sprite_frames`).
- Encounter: `EncounterData` in `data/encounters` (slots with unit, level, cell in rows 0-4; kind; `min_floor`, `min_act`).
- Relic: `RelicData` + `RelicEffect`s in `data/relics`; afflictions in `data/afflictions`; blessings in `data/blessings`.
- Class: `PlayerClassData` in `data/classes`. Perk: `PerkData` in `data/perks`. Combo: `SkillComboData` in `data/combos`.
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.
