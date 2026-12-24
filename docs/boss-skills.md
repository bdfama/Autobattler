# Boss skills (2026-12-24)

Goal (Davy, F1 notes): the four bosses are boring with one skill. They need several, also ones that touch
the player's tools (break the Mult, take a recipe). More exciting, not longer.

The numbers in the table are the first idea; `data/boss_skills/` has the real ones.

## Rules
- The signature (ability of the unit, full bar) stays as it is.
- Extra skills: form 1 has 1, form 2 has 2, form 3 has 3 (`BossRuleData.form_of(act)`), so 2/3/4 skills with the signature.
- One extra skill on every odd turn (from turn 3 in form 1, from turn 1 in forms 2 and 3), in a fixed rotation,
  1 second after the fighting of that turn starts. If the boss cannot act it waits; when the turn ends unused it is lost.
- No rng. The next extra skill is announced during the planning, so you can answer it.
- Damage = `power`% of `boss.attack` (already scaled by the form: no attack factor of the form twice), through `deal_damage`.
- "Strongest hero" = highest attack, first in `units` when equal. Without heroes damage hits You and the rest is skipped
  (stun on You never).

| Boss | id | Name | Does |
|---|---|---|---|
| first_champion | shatter_chain | Shatter Chain | Breaks your combo: the Mult goes to x1. At x1.5 or lower he stumbles instead: +30% damage taken for 1 turn. |
| | duel | Challenge | Hits your strongest hero for 250% attack and makes it Weak for 1 turn. |
| | burning_wings | Burning Wings | He burns 6% of his max HP (never dies of it) and gets +20% attack for the fight. |
| worldeater | eat_recipe | Tear Out a Page | Eats a recipe of your book for this fight: the last brewed one, else the first known one. When he chokes he spits all back. Without known recipes: 100% attack to every hero. |
| | magma_breath | Magma Breath | 120% attack and Burn 2 on every hero in the front row that is nearest to him. |
| | molten_shell | Molten Shell | Fire bursts out: 90% attack to every hero, he takes +25% damage for 2 turns. |
| hollow_queen | seal_element | Silent Bell | Seals the element you played most this fight for 1 turn: its cards add no Mult. |
| | cold_grip | Cold Grip | Stuns your strongest hero for 1 turn and hits it for 120% attack. |
| | last_toll | Last Toll | Every hero loses 40% attack for each closed hand (nothing when all are open). |
| moth_empress | kaleidoscope | Kaleidoscope | Your combo turns into the next element (Fire, Water, Earth, Lightning, Light, Dark, Fire), the Mult stays. |
| | toxic_bloom | Toxic Bloom | All Poison on your side bursts: 60% attack per stack (max 5 stacks) and the Poison is gone. |
| | metamorphosis | Metamorphosis | +1 attack per turn and +25% damage taken for the fight. Once per fight, later turns take the next one. |

## Interface between battle and ui
- `BossSkillData` (`scripts/data/boss_skill_data.gd`, files in `data/boss_skills/<boss>_<n>`): id, boss, display_name, text with `{key}`, values, order.
- `sim.boss_skills: BossSkills` (`scripts/battle/boss_skills.gd`), null without a boss with skills:
  - `list() -> Array[BossSkillData]` the extra skills of this form
  - `next() -> BossSkillData` the one coming in this turn's fighting, null when none
  - `text(skill) -> String`
- Static `BossSkills.of(boss_id: StringName, act: int) -> Array[BossSkillData]` for screens without a sim.
- Event `boss_skill` {unit, id, name, targets: Array[String], result: StringName (&"" or &"stumble" / &"none"), extra keys:
  `recipe` id and `recipe_name` for eat_recipe, `element` for seal_element and kaleidoscope}; it comes BEFORE the events of its effects,
  in the same batch, followed by a `boss_skill_end` {unit} after them.
- Event `recipes_back` {names} when he spits them out.
- `sim.mult.sealed_element` (NEUTRAL = none), `sim.recipes.eaten: Array[StringName]`.
- `SaveManager.seen_boss_skills`, `has_seen_boss_skill(id)`, `mark_boss_skill_seen(id)`; the signature counts as id `<unit id>_signature`.
- `sim.recipes.known: Array[StringName]`: found recipes, set by the battle screen from `SaveManager.recipe_book(class).` (the bot: all).
