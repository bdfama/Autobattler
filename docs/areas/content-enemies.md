# Content: Enemies, encounters, bosses, WISPHALO and their art

- Enemy art: set `art` to `art/units/<id>/south.png` (format: `UnitSprite` in `docs/areas/ui-board.md`). Without it the board shows an initials standee.
- Encounter: `EncounterData` in `data/encounters` (slots with unit, level, cell in rows 0-4; kind; `min_floor`, `min_act`). Normal fights: `fight` 1 = only
  enemies that attack what is nearest, 2 = with a hunter (`UnitData.hunt`: Sparkmite back row, Seraph Archer and Bog Witch weakest hero, Fire Imp and Storm Harpy the Player), 0 = either.
  Epic fights: `trick` (`TrickData`, `data/tricks`), done by the first enemy, with at least one hunter beside it.
- Enemies with attack range 3 or more start in rows 0-1 (`FightSetup.last_row`, tested for every encounter); row 4 is the front.
- Bans of bosses: `BanData` in `data/bans` (`mild` = also in world 1). Prices, HP of the trick leader and Epic gold: `rules` group "Bans and tricks".
- Lightning enemies: `sparkmite`, `storm_harpy`, `voltfang`, `coil_golem` and the elite `stormhorn` (from world 2). A fight counts as Lightning when most of its enemies are; it then gets the storm island, sky and music.
- Light enemies: `seraph_archer`, `dawn_lion`, `marble_sentinel` and the elite `ophan` (from world 2, `champion = true`); their fights are in the Light Arena with their own music.
- Cleric and Mage enemies (heal, cleanse, shield, burn, weak, shock; heals use `grows`): `goblin_shaman`, `tide_cleric`, `sun_cleric`, `grave_cleric` (Clerics); `ember_mage`, `frost_mage`, `void_mage` (Mages); melee `tide_guard`, `dusk_stalker`; elites `archmage`, `storm_warden`. Fights: `goblin_camp`, `blessed_pool`, `bone_chapel`, `ember_circle`, `frost_circle`, `dawn_chapel`, `void_circle`, `cooling_forge`, `marble_choir`, `mage_council`, `dusk_raid`, `tide_wall`, and the elite champions `storm_warden`, `archmage`. Numbers are rough, for the balance round.
- DUMMY art, to be replaced: `tide_cleric` and the six `elite_healer_<element>` use `tidebloom`; recoloured copies of `goblin_shaman` and `void_mage` (bog_witch), `grave_cleric`, `ember_mage` and `frost_mage` (void_lich), `archmage` and `sun_cleric` (raincaller), `tide_guard` and `storm_warden` (marble_sentinel), `dusk_stalker` (gloomorchid), `grave_caller` (void_lich), `boneling` (skeleton).
- Bosses (one per world, any world): `hollow_queen`, `worldeater`, `first_champion`, `moth_empress` in `data/units/enemies` and `data/encounters`; boss is the first slot, `final_boss = true`, board_scale 1.5. Their `rule` (`BossRuleData`, `data/boss_rules`) has texts, values and HP/attack factors per world; the unit's own stats are the base, for all worlds.
- Elite Healer (`elite_healer_<element>`, six elements, Cleric, `champion = true`): two skills in turns (Absolution cleanses all debuffs and heals; Strip Blessings removes buffs from the heroes and the Player); `HealerSpots` in `scripts/autoload` decides where it stands.
- Callers: the elite `grave_caller` (Mage, `champion = true`, encounter `grave_caller`) casts Rise and calls a `boneling` (Warrior, 30 HP) next to itself, at most 3 alive (`CallEffect`).
- Former bosses (`shade_knight`, `ember_tyrant`, `tide_leviathan`, `elder_treant`, `void_lich`, `stormhorn`) are elites with `champion = true`: the first slot keeps its skill and HP and does the trick of the fight.

## Enemy strength and WISPHALO
- Enemy HP and attack: one start and end factor per world in `data/run_plans/worlds_N.tres` (`enemy_hp_start/_end`, `enemy_attack_start/_end`, `enemy_skill_start/_end` for the damage in enemy skills), a straight line over the floors; `eternal_hp_growth` / `eternal_attack_growth` per floor after the last world. Attack never drops from a world into the next.
- WISPHALO: `world_end_turn`, `world_end_steps`. Boss rules: `hp_factors`, `attack_factors` (attack stat), `skill_factors` (flat skill damage) per form.

## Final bosses
- Art: `art/units/<id>/south-west.png` (192x192, feet at y 176) plus one-row `idle` / `attack` / `cast` / `hurt.png` (8 frames). A folder with only
  `south-west.png` is single-facing (`UnitSprite.is_single_facing`): the eastern directions are mirrored. Art of 160 px and up is drawn at exactly 2x with
  `board_scale` 1.5, takes clicks only on its own pixels and stands lower in its cell near the top bar (`UnitToken.stand_drop`).
- `hurt.png` plays on a hit of 8% max HP or more. The rotation between runs is in `docs/areas/run-map.md`.
