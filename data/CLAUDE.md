# Content (data/)

All content is Resources (`.tres`); numbers live in `data/rules.tres` (`GameRules`). Edit `.tres` files directly.

- Card: `CardData` in `data/cards/<kind>` (kind HERO / SPELL / ITEM / PLAYER / CURSE / SKILL; cost, element, rarity). Hero: set `unit`. Spell: effects + `max_uses`. Skill: active = effects + `skill_mana`; passive = no effects, only the bonuses (attack, HP, speed, crit, magic, on-hit in the card's element). The old ITEM kind still works but has no content. Curse: `in_reward_pool` off, effects with ALL_ALLIES / SELF targets.
- Unit: `UnitData` in `data/units/heroes` or `data/units/enemies` (stats, combat stats, range, zone, on-hit effects, ability name/mana/effects, optional `sprite_frames`).
- Encounter: `EncounterData` in `data/encounters` (slots with unit, level, cell in rows 0-4; kind; `min_floor`, `min_act`).
- Relic: `RelicData` + `RelicEffect`s in `data/relics`, each with its own 32x32 icon `art/relics/<id>.png` (`TriggerRelicEffect`: effects on fight start, first attack, first seconds, a time, an enemy death, half HP or a played card, +1 level per world; `YouRelicEffect`: your attack, HP, slots, solo attack, lifesteal); afflictions in `data/afflictions`; blessings in `data/blessings`.
- Class: `PlayerClassData` in `data/classes`. Perk: `PerkData` in `data/perks` (`for_heroes`, `for_items` = skills, `for_spells` = spell upgrades with `cast_effects`). Combo: `SkillComboData` in `data/combos`.
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.
- Hit-count passive skill: `every_n_attacks` (N-th attack; 11 = "after every 10, the next one") with `nth_attack_damage` (x level) and/or `nth_attack_stun` + `_per_level` seconds. Examples: `fire_attack`, `concussion`.
