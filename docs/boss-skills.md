# Boss skills

Davy: a boss with one skill is boring. They get several, also ones that touch the player's tools (break the Mult, take a recipe). More exciting, not longer.
Which skill does what: `text` and `values` of `data/boss_skills/<boss>_<n>.tres`.

## Rules
- The signature (ability of the unit, full bar) stays as it is.
- Extra skills: form 1 has 1, form 2 has 2, form 3 has 3 (`BossRuleData.form_of(act)`), the first ones of the list by `order`.
- One extra skill on every odd turn of the round (from turn 3 in form 1, else from turn 1), in a fixed rotation, 1 second after the fighting starts. A boss that cannot act loses it. No rng.
- The next one is announced during the planning, so you can answer it.
- Damage is `power`% of `boss.attack` through `deal_damage`; `casting` keeps `BossRules.damage_factor` from applying the attack factor of the form twice.
- "Strongest hero" = highest attack. Without heroes damage hits You and the rest is skipped (stun on You never).
- A sealed element also refuses its cards (`card_refusal` "<Element> is sealed": merged spells only when both halves are; own skills, hero SKILLs and the recipe slot stay).

## Interface between battle and ui
- `BossSkillData` (`scripts/data/boss_skill_data.gd`): id, boss, display_name, text with `{key}`, values, order. Each skill is a function `_<id>` in `scripts/battle/boss_skills.gd`; one that hits needs a line in `BossSkills.planned_hits`.
- `sim.boss_skills`: `list()`, `next()` (the one coming in this turn's fighting, null when none). Static `BossSkills.of(boss_id, act)` and `text(skill)` for screens without a sim.
- Event `boss_skill` {unit, id, name, targets, result (&"", &"stumble", &"none" or &"mirrored"), extra keys: `recipe` and `recipe_name`, `element`} comes before the events of its effects, `boss_skill_end` {unit} after them. `recipes_back` {names} when the worldeater spits recipes out again.
- They use `TeamMult.shatter()` / `sealed_element` and `RecipeRules.known` (set by the screen; the bot: all) / `eaten`.
- `SaveManager.seen_boss_skills`, `has_seen_boss_skill(id)`, `mark_boss_skill_seen(id)`; the signature counts as id `<unit id>_signature`.
