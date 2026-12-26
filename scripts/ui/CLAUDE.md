# UI and screens

`scenes/main.tscn` swaps the screens in `scenes/screens/`. UI is built in code. Scripts: `scripts/ui/` (parts), `scripts/ui/fx/` (effects), `scripts/screens/` (screens).

## Read when the job is about it (`docs/areas/`)
| File | Read when you change |
|---|---|
| `ui-style.md` | style, fonts, icons, numbers, run header, relics, rarity, skies |
| `ui-team.md` | TeamScreen, TeamPanel, merge/fuse, hero skill popups, kit texts |
| `ui-board.md` | board, islands, unit tokens, sprites, portraits |
| `ui-fight.md` | turns, preparation, your plate and You, own skills, enemy plans |
| `ui-cards.md` | cards, hand, aiming, hover, Mage |
| `ui-fx.md` | any fight effect, projectiles, boss attacks, effect list |
| `ui-mult-recipes.md` | Mult, secret recipes |
| `ui-run.md` | map, shop, rewards, chest, boss rules, threats, pickers |
| `ui-menus.md` | main menu, player setup/selection, deck builder, pause, music, sound, DevChat |
| `ui-results.md` | damage monitor, victory panel, run end |
| `ui-testing.md` | screenshots, input tests, screen tests |

New details go in the matching file; only rules that prevent mistakes go here. Keep this guide under 7.5 KB.

## Look
- Colors are `UiKit` constants (kinds: `UiKit.KIND_COLORS`); theme `TealTheme`, frames `PixelFrame`.
- Font: VT323 (pixel, one weight) everywhere, chosen by Davy; the unsmoothed copy only for large titles (`UiKit.title`). `UiKit.label` min 15; narrow text `UiKit.fit_label`, never cut off a name.
- Descriptions always through `RulesText.create` / `set_text` (`rich_text.gd`), never a plain Label.
- New screen: `ScreenBackdrop.add_to(self)`, then `UiKit.run_header` + `screen_panel(..., true)`, or `centered_column` + `below_header` + `group()`. Popups: `popup_column`, as direct children.
- One `UiKit.primary_button` per screen, all others `UiKit.button`. Big values through `UiKit.number`.
- Little text: numbers get an icon (`UiKit.stat`, `icon`), words go in the tooltip.
- Only combat cards have a card frame; heroes, items and skills are frameless.

## Fight
- `battle_screen.gd` keeps the state, the loop and input; its parts in `scripts/screens/` (`screen._play` etc.): `battle_playback` (sim events, shots), `battle_stage` (units, spells), `battle_threat_show` (gold, bans, tricks), `battle_preparation`, `battle_rounds`, `battle_slot`, `battle_hand_show`, `battle_previews` (hover, intents, enemy panel), `battle_finish`. New code goes in a part. A part starts a timer with `screen._after`, never a lambda on `get_tree()` (it outlives the screen).
- Effects run on the clock `BattleScreen._process` advances: no tweens or particle nodes in fusion and boss effects. New effects are dummies (root CLAUDE.md).
- Board geometry only through `BoardView`'s static functions.
- Legendary card shows and passive words: `LegendShow`; passive names and texts: `PassiveLines`.
- Panels over the board must be listed in `_ui_covers`, popups and shows also in `WispStage._interrupted`. `BattlePreparation._sync_prep_ui` alone decides what shows while preparing.
- Every sim of the battle screen goes through `RunState.prepare_sim`. Ask `_refusal(card)` and `deck.cost_of(card)`, never `get_cost()` alone.
- `RunState.you` is a `CardInstance` with null `data`: check `is_you` first. Its HP is in points: convert sim values (`PlayerHp`) before showing them; damage You deal stays. Never write "You" next to a picture, or Block/status as words over the field.
- SKILL texts of a known hero go through `SkillText` (adds the `SkillLines` line), never `kit_rows()` text or `perk.text_for` alone. A growing card's damage in the hand is a `LiveNumber` (`FightHand.sim`, `HandCard.set_live_glow`).
- An element surge is shown by `fx/surge_fx.gd`, its nearness only by light (`ElementGlow`): never a threshold, number or hint in text.
- Own skills are in `CardDB.library.player_skills`, not `CardDB.get_card`.
- A new status needs `UnitToken.STATUS_ICONS` and `STATUS_COLORS`. A new clickable unit needs `set_hover` and a case in `hover_target`. A unit also shows as a `UnitTile` left of the field (`AllyTile`, `EnemyTile`); details of any unit go in the one `DetailsPanel`, never a second panel.
- World count comes from `RunStats.worlds()` / `eternal()`, never a fixed number. No element icons beside the Mult.
- Hero stats only through `HeroStatBlock` (order, names); strong/weak before a fight through `Matchup`; a merged hero shows no element (`defense_element()`).
- Anything that uses Esc itself must mark the event handled (else `PauseMenu` opens).
- A texture loaded inside `_draw` turns white: keep it in a member.

## Testing and screenshots
- Screenshot: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s <script>`. If llvmpipe crashes with "Illegal instruction": `GALLIUM_OVERRIDE_CPU_CAPS=avx`. `-s` scripts reach autoloads via `root.get_node("/root/RunState")`.
- Input tests with real events need `xvfb-run` and `root.warp_mouse` (headless drops report a wrong position); drags need `relative` on motion events.
- Screen tests load scripts that need autoloads with `load()`, not by class name.

## Effect scripts (`tests/fx_list_tests.gd` needs every `*_fx.gd` named here)
- `scripts/ui/`: `fusion_fx.gd` `recipe_fx.gd`
- `scripts/ui/fx/`: `battle_fx.gd` `boss_fx.gd` `cheer_fx.gd` `detonate_say_fx.gd` `legend_fx.gd` `perfect_fx.gd` `shot_fx.gd` `surge_fx.gd` `wisp_card_fx.gd` `world_end_fx.gd`
