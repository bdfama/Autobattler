# Content (data/)

All content is Resources (`.tres`); numbers live in `data/rules.tres` (`GameRules`). Edit `.tres` files directly.

- Card: `CardData` in `data/cards/<kind>` (kind HERO / SPELL / ITEM / PLAYER / CURSE / SKILL; cost, element, rarity). Hero: set `unit`. Spell: effects. Skill: active = effects + `skill_mana`; passive = no effects, only the bonuses (`bonus_*`: attack, HP, APT, Crit, Strength, Block, Thorns, `bonus_stats`; on-hit in the card's element). Attack skills and defense skills are not labelled: the stats say whom they suit. The old ITEM kind still works but has no content. Curse: `in_reward_pool` off, effects with ALL_ALLIES / SELF targets.
- Unit: `UnitData` in `data/units/heroes` or `data/units/enemies` (stats, combat stats, range, zone, on-hit effects, ability name/mana/effects, optional `sprite_frames`).
- Totem (Mage): `UnitData` with `totem` in `data/units/totems` plus a HERO card with `for_class = &"mage"` in `data/cards/totems` (`min_act` = first world). Tune `totem_values`, the text follows.
- Heroes: 40 (20 Nature, 20 Mech). Their numbers are in `data/hero_classes/*.tres` (6 classes: stats, growth, reach, `power_factor`) and `HeroSkill.TEMPLATES`; the unit only has type, element, 16 `skill_names`, `skill_statuses` (`BattleUnit.Status`, -1 = none) and `skill_buffs` (`HeroSkill.Buff`). `UnitData.use_class()` adds a small twist per type and element. Old heroes with fixed numbers live in `tests/fixtures` for the rule tests only.
- Enemy art: set `art` to `art/units/<id>/south.png` (format: `UnitSprite` in `scripts/ui/CLAUDE.md`). Without it the board shows an initials standee.
- Encounter: `EncounterData` in `data/encounters` (slots with unit, level, cell in rows 0-4; kind; `min_floor`, `min_act`). Normal fights: `fight` 1 = only
  enemies that attack what is nearest, 2 = with a hunter (`UnitData.hunt`: Sparkmite back row, Seraph Archer and Bog Witch weakest hero, Fire Imp and Storm Harpy the Player), 0 = either.
  Epic fights: `trick` (`TrickData`, `data/tricks`), done by the first enemy, with at least one hunter beside it.
- Bans of bosses: `BanData` in `data/bans` (`mild` = also in world 1). Prices, HP of the trick leader and Epic gold: `rules` group "Bans and tricks".
- Lightning enemies: `sparkmite`, `storm_harpy`, `voltfang`, `coil_golem` and the elite `stormhorn` (from world 2). A fight counts as Lightning when most of its enemies are; it then gets the storm island, sky and music.
- Light enemies: `seraph_archer`, `dawn_lion`, `marble_sentinel` and the elite `ophan` (from world 2, `champion = true`); their fights are in the Light Arena with their own music.
- Bosses (one per world, any world): `hollow_queen`, `worldeater`, `first_champion`, `moth_empress` in `data/units/enemies` and `data/encounters`; boss is the first slot, `final_boss = true`, board_scale 1.5. Their `rule` (`BossRuleData`, `data/boss_rules`) has texts, values and HP/attack factors per world; the unit's own stats are the base, for all worlds.
- Former bosses (`shade_knight`, `ember_tyrant`, `tide_leviathan`, `elder_treant`, `void_lich`, `stormhorn`) are elites with `champion = true`: the first slot keeps its skill and HP and does the trick of the fight.
- Relic: `RelicData` + `RelicEffect`s in `data/relics`, each with its own 32x32 icon `art/relics/<id>.png` (`TriggerRelicEffect`: effects on fight start, first attack, first seconds, a time, an enemy death, half HP or a played card, +1 level per world; `YouRelicEffect`: your attack, HP, slots, solo attack, lifesteal); afflictions in `data/afflictions`; blessings in `data/blessings`.
- Buff tile: `BuffTileData` in `data/buff_tiles/<zone>` (tier 1-3, `mods` = StatMod key -> key in `values`, `rule` in `BuffTileRules`), icon 96x96 without frame in `art/buff_tiles/`. Numbers are Davy's; tune `values` only, the text follows. Measure with `tests/balance/tiles.gd`.
- Class: `PlayerClassData` in `data/classes` (`enemy_hp_per_act`: enemy HP factor per world against this class, `enemy_attack_per_act` the same for attack). Perk: `PerkData` in `data/perks` (`for_heroes`, `for_items` = skills, `for_spells` = spell upgrades with `cast_effects`). Combo: `SkillComboData` in `data/combos`.
- Heroes in play: 21 of the 40 (ids wildspark, solpetal and sporeveil are shown as Warbanner, Sunlion and Spiritmask). The rest have `shelved = true` in their card (`data/cards/heroes`); remove that line to turn one back on (the test counting 21 / 19 then needs the new number).
- Ready decks: `data/ready_decks.json` (class, name, text, 11 card ids: 7 cards, 1 hero, 3 skills; unlocked cards only). Export presets must include `*.json`.
- Locked card: untick `unlocked_by_default`, set `unlock_cost_gems`.
- Hit-count passive skill: `every_n_attacks` (N-th attack; 11 = "after every 10, the next one") with `nth_attack_damage` (x level) and/or `nth_attack_stun` + `_per_level`, in turns. Examples: `fire_attack`, `concussion`.

- Fusion skill: `FusionSkillData` in `data/fusion_skills/<hero unit id>.tres` (tune `values`, the text follows). Hero perks are the 12 with a `rule` (fight code in `PerkRules`) plus spark, tactician and treasure_hunter; the plain stat perks are for skills only.

## Enemy strength and World End
- Enemy HP and attack: one start and end factor per world in `rules.tres` (`enemy_hp_start/_end`, `enemy_attack_start/_end`, `enemy_skill_start/_end` for the damage in enemy skills), a straight line over the floors; `eternal_hp_growth` / `eternal_attack_growth` per floor after the last world. Attack never drops from a world into the next.
- World End: `world_end_turn`, `world_end_steps`. Boss rules: `hp_factors`, `attack_factors` (attack stat), `skill_factors` (flat skill damage) per form.

## Relics
- `data/relics/` = 22 older relics (mostly for You), `data/relics/set/` = the 100 of the Nature + Mech set (`RuleRelicEffect`, see
  `scripts/battle/CLAUDE.md`). Icons in `art/relics/` and `art/relics/set/` (64x64, only the icon on a transparent background: the game draws the rest).
- Tune a relic by changing `values` only; the text follows. Budgets: Common +15/-8, Rare +22/-10, Epic +30/-15, Legendary +45/-20.
- Measure with `tests/balance/` (see its README).

## Spells
- `data/cards/spells/` = 9 older spells, `data/cards/spells/set/` = the 100 of the Nature + Mech set, icons in `art/cards/spells/` (square, only the icon on a transparent background; `CardFace.back_of(element)` draws the glow behind it).
- `data/cards/spells/builds/` = 17 cards for the example builds: 11 payoffs (Detonates that grow with attacks, Burn, Block, Thorns, kills...) and 6 helpers. They borrow the icons of similar cards. Measure with `tests/balance/builds.gd` (decks in `builds.json`).
- The card text is generated from the effects; `flavor_text` is Davy's sentence (hover text). `spell_group` gives the bonuses of levels 2-4.
- Common / Rare cost 1 energy, Epic 2, Legendary 3. Cards have no number of uses. `aim_shape` circle, row or column; radius: one unit 0.8,
  3x3 1.6, "all" 3.7 (a whole side when aimed at its middle), row or column 0.9 = two lines.
- Offers: `spell_offer_share`, `card_rarity_weights` and `known_spell_share` in `GameRules`. A low `known_spell_share` costs the Mage wins:
  spells you own then hardly level up. Measure spells with `tests/balance/spells.py`.

## Final bosses
- Art: `art/units/<id>/south-west.png` (192x192, feet at y 176) plus one-row `idle` / `attack` / `cast` / `hurt.png` (8 frames). A folder with only
  `south-west.png` is single-facing (`UnitSprite.is_single_facing`): the eastern directions are mirrored. Art of 160 px and up is drawn at exactly 2x with
  `board_scale` 1.5, takes clicks only on its own pixels and stands lower in its cell near the top bar (`UnitToken.stand_drop`).
- `hurt.png` plays on a hit of 8% max HP or more. The rotation between runs is in `scripts/autoload/CLAUDE.md`.
## All content as JSON (Davy edits it, we import it)
- `scripts/dev/content_json_cli.gd -- export <folder>` writes `wisphalo_content.json` and `wisphalo_guide.json` (rules, how to edit, every
  field; prose in `docs/content_guide.json`, `{name}` = a number of `GameRules`). Keep the original next to the file Davy gets.
- `... -- import <edited> --base=<original>` lists the changes, his notes and mistakes; add `--apply` to write the `.tres` files. Do the notes
  and changed `_text` fields (the lines with `!`) by hand. Afterwards: tests, and look at tests that count entries.
- A new export field works by itself; a new content folder is one line in `ContentJson.SECTIONS`. Change `docs/content_guide.json` with the rules.

## Elements
- Everything has an element except relics and charms: Earth (was Nature), Lightning, Fire, Water, Light, Dark (was Shadow). The number in a `.tres` is the enum value: 1 Water, 2 Earth, 3 Fire, 4 Dark, 5 Light, 6 Lightning (saves and old files keep working).
- "Nature" now only means the hero type (Nature or Mech). A JSON file with the old element names still imports (`ContentJson.OLD_ELEMENTS`).
- Block: a source always gives 1 (`BlockEffect` has no amount), a unit holds at most `rules.max_block` (3). Let an upgrade give something else. Every encounter needs an enemy with a skill (tested).
- Scale of flat numbers (divided by 5 on 2026-12-24, Davy): a hero has about 80-200 HP, a spell does 20-80 damage at level 1. A point of Burn, Poison,
  Regen or Thorns is worth `BattleUnit.BURN_POWER` 3, `POISON_POWER` 1, `REGEN_POWER` 2, `THORNS_POWER` 1. Block is a number of skills stopped, always 1 per source; enemies only with a hard shell. Keep that scale in new content; effect amounts may have one decimal, texts show whole numbers.
  An exported JSON file without `"scale"` is older and is converted while importing (`ContentJson.FLAT_FIELDS`).
- `combo_type` of a card: 0 Chain, 1 Bridge (spell group Buff, War Cry, Focus, Barrier), 2 Detonate (9 heavy hits). `data/bridges/` = the extra effect of a Bridge between two elements, `data/combos/` = reactions, fused skills and the skill of a broken chain.
- `data/player_skills/`: spells (`kind` 3, `cost` 0, `in_reward_pool` false) that belong to a player; the starting two are listed in `skills` of `data/classes/*.tres`: one ultimate (`ultimate = true`, a Detonate, 3 `awakenings`) and one signature (Chain or Bridge, 2 turns or `charge_turns`), all pickable ones in `skill_pool`. Their numbers are in `values` of the effect, the texts use them as {placeholders}. What fills the meter: `ultimate_gains` of the class, `ultimate_turn_cap` in the rules. `lone_wolf_*` are the two `choices` of `eclipse_form`. They are not in `ContentLibrary.cards`.
- The Warrior's only fixed card is Strike (4x, Bridge, no element); Flame Strike, Tide Strike, Berserk and Tidal Guard are normal Warrior cards in the starter deck. Changing `own_cards`: `SaveManager._with_own_cards` fits saved decks, but deck codes of that class made before lose their fit (own cards are not in a code). Never rename a card id without `REPLACED_CARDS`.
- Own cards of a Player (`PlayerClassData.own_cards`): basic attacks and signature cards, 1 energy. A relic with `SwapCardRelicEffect` turns one basic attack into another element; cards that only exist that way are `shelved` (`earth_strike`, `thunder_strike`).

- Hero CARDs, SKILLs, ULTIMATEs: `HeroMoveData` in `data/hero_moves/<id>.tres` (`slot` 0 SKILL of `unit_class`, 1 and 2 CARD, 3 ULTIMATE of `owner`; amounts = `values` x `stat`; `{x_sum}` writes the sum). A SKILL also needs `data/perks/skill_<id>.tres`; a PASSIVE is a perk with `passive = true`. After adding one run `scripts/dev/fx_list_cli.gd`.
- Items (`data/cards/skills`): `bonus_attack_percent`, `bonus_magic_percent`, `bonus_defense_percent`, `bonus_hp_percent` (half as much again per level, `CardData.gear_percent`), `gear_rule` + `gear_text` (rule in `HeroRules`; heroes only, not You or Gwyn), `gear_skill` (a SKILL from `data/hero_moves` with `from_item`; counts for the two of a hero; You cast `effects` instead). On You the percents become Strength (`your_strength`).
- Relic `needs`: "element:3|cards:3" = a hero of that element or three cards of it.
