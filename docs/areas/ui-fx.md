# UI: Fight effects, projectiles, boss attacks, effect list

- Fusion skill (merged heroes): `SkillInfo.of_fusion` / `fusion_box` (`UiKit.FUSION_*`), first in `SkillInfo.of_card`. In a fight `FusionFx` draws it from the sim events (call-out, effect per id, zones, perk words, mortar shots); everything is a function of its own clock that `BattleScreen._process` advances, so add new effects there without tweens or particles. Later batches are a `FusionFxSet` each (`fusion_fx_nature.gd`, `fusion_fx_mech.gd`): `cast`, `step` (`fusion_step`), `draw*`, and `clear` gives hidden or recolored tokens back. Colors come from `fx._tint` (the element of the cast), never per hero (exception: the turquoise of Spirit Kin, `SpiritArt.GLOW`). Summoned spirits get their token from `BattlePlayback._add_summons` on step "sprout" (`SpiritArt`, drawn in code); they stay until "died".
- `BattleFx` (`ui/fx`): sprite sheets from `art/fx/` (SpriteFrames `.tres` built from Aseprite sheets + JSON frame durations; combo sheets `<combo>_sheet.png`), glow and heat-haze shaders, particles, light flashes, shake. Fire spells pause the sim until the fireball lands (`_fx_hold`, `_time_scale`).
- Projectiles of basic attacks: `ShotFx` (`ui/fx/shot_fx.gd`), pictures `art/fx/shots/` (48x48, pointing right): `<element>_arrow` for Rangers, `<element>_orb` for others, `ShotFx.OWN` for units with their own. `BattlePlayback._fire_shot` holds the attack's hit events (`SHOT_EVENTS`) and a death it causes until `_land_shot`; the sim does not wait. Skipped fights fire none.
- Final boss attacks (`ui/fx/boss_fx.gd`, `BossFx`, looks only): a skill is a cinematic (`BossSkillAct`, one file per boss); `BattlePlayback._boss_cast` holds the rest of the event batch until `IMPACT` (`holding()` is part of `_busy()`), after landing the shots in the air. Basic attacks and `boss_rule` steps are `BossSmallAct` and hold nothing.
- Everything there is drawn from the clock `BattleScreen._process` advances (times fight speed): no tweens or particle nodes, at most `MAX_PARTS`, its own rng. Skipped fights (`with_shots` off) show nothing.
- Pictures `art/fx/boss/` (sizes are read from the textures). Tests: `tests/boss_fx_tests.gd`.
- Extra boss skills (event `boss_skill`, rules `BossSkills`): `BossFx.skill` plays a `BossExtraAct` (`boss_<boss>_extra.gd`, impact 1.0 s + 0.5 s) with the signature's dressing and hold; `log_line` / `note_of` give the words. Seen ids go to `SaveManager` when performed; `EnemyInfo` and `BossRulePanel.show_next` show "?" until then.
- Sealed element: `MultView.show_sealed`, a padlock on its hand cards (`HandCard.padlocked`, from the refusal "<Element> is sealed"); Devour's panel says "Bite at the end of this turn / next turn / in N turns"; `RecipeBookView` crosses out `sim.recipes.eaten` (read from its host's `sim`). Tests: `tests/boss_fx_tests.gd`.
- List of all fight effects (`data/effects.json`, `FxList`): `status` dummy / final, `look` now (none / ugly / plain / good), `made` with, `priority` 1-4,
  `cost` in PixelLab generations, `need`. Real art done: set `status` final, `made` pixellab, `look` good, `cost` 0 and run
  `scripts/dev/fx_list_cli.gd`. Effects that no content names (`other/`, `zone/`) are added by hand. A merge conflict in
  `docs/effects.md`: run the CLI again. Pictures of the effects, for before and after: `scripts/dev/fx_film.gd`.

## When HaloWisp comes in a fight
`ui/wisp_stage.gd` (`WispStage`): PERFECT, cheer and Detonate line wait for an empty screen, one per fight, he leaves when a popup, panel or show opens (group `wisp_show` for Legendary cards); Elite and boss fights only PERFECT; none in the tutorial; WISPHALO is not bound by it. Tests `tests/wisp_stage_tests.gd`.

## PERFECT
`fx/perfect_fx.gd` (dummy, event `perfect`): HaloWisp says PERFECT!, one of seven looks (`perfect_looks.gd`, pixels in `perfect_letters.gd`) with a line from `ui/perfect_lines.gd`, never the same twice in a row; a dead target gets none that says it still stands (`PerfectLines.fitting`). Real time, holds nothing, none in skipped fights; tests `tests/perfect_fx_tests.gd`.

## Cheer
`fx/cheer_fx.gd` (dummy, event `big_play`): HaloWisp flies by with a kind line (`ui/cheer_lines.gd`, David's own only for the warrior); the line leaves like one of PERFECT's (`fx/pixel_line.gd` draws both).
Real time, holds nothing, none in skipped fights; after an ultimate it waits for the end; tests `tests/cheer_fx_tests.gd`.
`fx/detonate_say_fx.gd` (dummy): HaloWisp says what a Detonate did (in full until shown 3 times in a run, then a shout for the first of a fight or a new best), texts in `ui/detonate_lines.gd`, facts in `ui/detonate_facts.gd`; shares flight and line with the cheer (`fx/wisp_line.gd`).
Heard from the sim events (`hear`), with Endless Fuse from its relic flash; silent in ultimates, recipes and skipped fights; tests `tests/detonate_say_tests.gd`.

## HaloWisp Legendary cards
`fx/wisp_card_fx.gd` (dummy, event `halowisp`): the four shows; `screens/battle_wisp.gd` (`BattleWisp`) queues them until the stage is clear (`WispStage` when it exists), drops one that waited 6 s, keeps the small drunk one beside David while turns are left and puts the heart (`UnitToken.set_charmed`) on the charmed mob. Big shows are in group `wisp_show`; `wisp_speaks` waits for them. Nothing in the fight waits, none in skipped fights. Deck events `hand_costs` / `fill_bridges` go through `FightDeck.wisp_event`. Tests `tests/wisp_card_fx_tests.gd`.

## Element surges
`fx/surge_fx.gd` (dummy): banner and one drawing per element on every target of the `surge` event; nothing waits for it. `ElementGlow` turns `sim.surges.closeness()` into the glow of live numbers and the pulse of Burn, Thorns and Block on the field. The threshold is never shown; a deck with Lightning cards shows only the count, "Cards this turn: n" (`TurnControl.show_cards`).
