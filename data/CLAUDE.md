# Content (data/)

All content is Resources (`.tres`); numbers live in `data/rules.tres` (`GameRules`), per world in `data/run_plans/worlds_N.tres`. Edit `.tres` files directly.

## Where things are
- Cards `data/cards/<kind>`, units `data/units/{heroes,enemies,totems}`, hero numbers `data/hero_classes`, `data/hero_moves`, `data/perks`, `data/combos`.
- `data/encounters`, `data/tricks`, `data/bans`, `data/boss_rules`; `data/relics` (and `relics/set`), `data/passives`, `data/boss_skills`, `data/unlock_goals`, `data/recipes`.
- `data/classes`, `data/player_skills`, `data/fusion_skills`, `data/bridges`.

## Adding content
- Card: `CardData` in `data/cards/<kind>` (kind HERO / SPELL / ITEM / PLAYER / CURSE / SKILL; cost, element, rarity). Hero: set `unit`. Spell: effects. Skill: active = effects + `skill_mana`; passive = no effects, only the bonuses (`bonus_*`: attack, HP, APT, Crit, Strength, Block, Thorns, `bonus_stats`; on-hit in the card's element). Attack skills and defense skills are not labelled: the stats say whom they suit. The old ITEM kind still works but has no content. Curse: `in_reward_pool` off, effects with ALL_ALLIES / SELF targets.
- Unit: `UnitData` in `data/units/heroes` or `data/units/enemies` (stats, combat stats, range, zone, on-hit effects, ability name/mana/effects, optional `sprite_frames`).
- Totem (Mage): `UnitData` with `totem` in `data/units/totems` plus a HERO card with `for_class = &"mage"` in `data/cards/totems` (`min_act` = first world). Tune `totem_values`, the text follows.
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.

## Rules that prevent mistakes
- Tune `values` of relics, totems, fusion skills: the text follows.
- Card wording: where the text is about the figure (its HP, Block, Shield, healing, hits, dying) write `{you}` in the text: it becomes DAVID or GWYN in capitals (`PlayerClassData.card_name()`; the deck builder tab outside a run, else the last class, else David). Texts to the reader keep "you" ("your next card", "you draw"). Generated texts use the name already. Recipe texts are shown raw by the UI: pass them through `PlayerClassData.fill_you()`.
- Tune a relic by changing `values` only; the text follows. Flat numbers, no percentages: `per_world` keys count x the world. Budgets (worth in %): Common +15/-8, Rare +22/-10, Epic +30/-15, Legendary +45/-20.
- Common / Rare cost 1 energy, Epic 2, Legendary 3. Cards have no number of uses. `aim_shape` circle, row or column; radius: one unit 0.8,
- Everything has an element except relics: Earth (was Nature), Lightning, Fire, Water, Light, Dark (was Shadow). The number in a `.tres` is the enum value: 1 Water, 2 Earth, 3 Fire, 4 Dark, 5 Light, 6 Lightning (saves and old files keep working).
- "Nature" now only means the hero type (Nature or Mech). A JSON file with the old element names still imports (`ContentJson.OLD_ELEMENTS`).
- Block: a source always gives 1 (`BlockEffect` has no amount), a unit holds at most `rules.max_block` (3). Let an upgrade give something else. Every encounter needs an enemy with a skill (tested).
- Scale of flat numbers: a hero has about 80-200 HP, a spell does 20-80 damage at level 1. A point of Burn,
  Regen or Thorns is worth `BattleUnit.BURN_POWER` 3, `REGEN_POWER` 2, `THORNS_POWER` 1. Poison is turns without healing (at most 5), never damage. Block is a number of skills stopped, always 1 per source; enemies only with a hard shell. Keep that scale in new content; effect amounts may have one decimal, texts show whole numbers.
- Never rename a card id without `REPLACED_CARDS`.
- Every enemy attack number lives in `data/run_plans/` per world; attack never drops from a world into the next.
- After adding a hero move run `scripts/dev/fx_list_cli.gd`; a SKILL also needs `data/perks/skill_<id>.tres`.

## Details (read only when the job is about that topic)
- `docs/areas/content-heroes.md`: changing heroes, hero moves, perks, items, combos or fusion skills.
- `docs/areas/content-enemies.md`: changing enemies, encounters, bosses, bans, enemy strength or enemy art.
- `docs/areas/content-relics-spells.md`: changing relics or spells, their budgets, offers or icons.
- `docs/areas/content-elements-players.md`: changing elements, combo types, player skills, Player classes or own cards.
- `docs/areas/content-json.md`: exporting or importing content as JSON, or adding a content folder or field.
