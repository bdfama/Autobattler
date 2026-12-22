# UI and screens

`scenes/main.tscn` swaps the screens in `scenes/screens/`. UI is built in code. Style "Teal Grove": `TealTheme` (shared theme) and `PixelFrame` (dark outline, brass trim, `roomy()` = 10 px to the text, `sunken()` = empty slot); colors are the constants in `UiKit`, card kinds in `UiKit.KIND_COLORS`.
- Fonts: Jersey 10 (text) and 15 (headings), crisp at 20/30/40 only; `UiKit.label` snaps. Text that doesn't fit: `UiKit.smooth_font` / `fit_label`, never cut off a name.
- New screen: `ScreenBackdrop.add_to(self)`, then `UiKit.run_header` + `screen_panel(..., true)`, or `centered_column` + `below_header` + `group()` per block. Popups: `popup_column`.
- One main action per screen is `UiKit.primary_button`, all others `UiKit.button`.

- Only combat cards have a card frame. Heroes, items and skills are drawn frameless: `CardView._build_piece` (shop, rewards, lists) and `PieceIcon` (bench, bag, gear slots).
- `TeamPanel` = bench + bag (`PieceArea`) + `HeroPanel` (stats from `RunState.preview_unit()` or the live unit, and gear slots). Click-to-hold or drag moves gear. On the map through `TeamScreen` (You is listed with the heroes). Battle screen uses it `docked`: `HeroSummary` top left ("Details" toggles the HeroPanel), bench/bag/hand as dock tabs bottom right.
- Board: `BoardView` fills the screen; isometric 7x10, cells 120x60, floor top corner at (730,124). All geometry in its static functions (`cell_top`, `cell_center`, `point_to_cell`); island per world in `BoardView.WORLDS` (`art/battlefields/`, floor-corner pixel each). `BattleBackdrop` draws the sky.
- `UnitToken`: sprite at 2x, feet on the cell center, bars above the head, sorted by depth. Art in `art/units/<name>/` faces north-east (heroes) or south-west (enemies). Drops on a body go through `BoardView.drop_target`.
- Battle layout: UI only in the corners (hero top left, You/energy/hint bottom left, dock and Start bottom right, enemy names or damage monitor and log top right). Panels over the board must be listed in `_ui_covers`.
- You: `YouBar` bottom left (HP, block, mana, popups). Click selects `RunState.you` in the HeroPanel (Lone Wolf text from `BattleSim.you_bonus()`); gear can be clicked or dragged onto it. `you` is a `CardInstance` with null `data`: check `is_you` before reading `data`.
- Relics: `UiKit.relic_icon`, `relic_card` (reward, shop; `BagNote` warns it goes to the bag), `UiKit.rarity_color`.
- `RelicBar` (header): used/slots, icons "Relic_<id>" (flash on "relic" events), gold "!" when a bag relic fits; follows `RunState.changed`.
- `RelicList` (popup): slots, relic bag, detail. Click selects, second click or button equips/unequips; a non-fitting bag relic lights up swap slots. Read-only in a fight. `map_screen` points at it at the start of a new act; `battle_screen` adjusts energy after swaps in preparation.
- Merge/fuse: hero on hero (bench, board or map list) or bag skill on bag skill, by drag or click-hold then click, opens `MergePopup` (`TeamPanel.request_merge`; reasons go out as `notice`). Two mergeable heroes on the board: the popup also offers "Swap places".
- `SkillPicker` (button "Skills" in `HeroPanel`): all skills of the level, from level 3 pick 3 of 5 (`CardInstance.pick_skill`). Read-only during a fight.
- Marks on heroes and gear: origin badge (`UiKit.origin_badge`, N/M), second small icon on fused skills, padlock on locked gear (`UiKit.LOCK_REASON`).
- Card targets: during the fight a clicked card with `needs_target()` waits for a click on a hero or the You bar while the fight stands still (`_targeting`); without living heroes it goes to You.
- Campfire buttons come from `RunState.rest_options()`. `ElementsHelp` popup (battle and map).
- `CardView`: draws the 96x144 Aseprite template slices (`art/cards`, `SLICES`), text auto-fits (`_place_fitted`), clicks fire on release. Hero front = what the ability and passive do; right click flips to the back with all combat stats (`flipped`, `stat_rows()`). `CardReadout` shows big text on hover or touch hold.
- Battle screen: TFT pick-up (click a hero on the bench or gear in the bag, it follows the pointer, valid cells light up, click a cell; drag also works; right click / Esc cancels). Drag a hero back to the bench for a refund of the energy paid this turn. Click a hero on the board for its stats, also during the fight. Crits show as gold numbers, strong element hits are bigger with "!", weak ones small and grey; element marks are dots on enemy tokens, reactions play the combo effect with its name.
- `BattleFx` (`ui/fx`): sprite sheets from `art/fx/` (SpriteFrames `.tres` built from Aseprite sheets + JSON frame durations; combo sheets `<combo>_sheet.png`), glow and heat-haze shaders, particles, light flashes, shake. Fire spells pause the sim until the fireball lands (`_fx_hold`, `_time_scale`).
- `MapView`: run-map art in `art/map/` at 2x, node icons (+ visited variants), pulsing glow on available nodes, element pips, dotted paths. Fixed 88 px floors; `map_screen` scrolls it vertically.
- Main menu background `art/backgrounds/main_menu.png`, static (no drift or zoom: it shook), with fireflies.
- Deck builder: click a collection card to add, click a deck row or its "−" to remove; Back with unsaved changes asks first.
- DevChat: F1 overlay, `InboxChatBackend` appends to `feedback/inbox.jsonl` with a screenshot and run context. Setting `autobattler/dev/dev_chat_enabled`; off in non-debug exports.
- Screenshots in the cloud: `xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s <script>`; `-s` scripts reach autoloads via `root.get_node("/root/RunState")`.
- `FightStatsPanel`: damage, taken, healed and kills per unit, from `BattleSim.team_stats()`; compact (name, stacked bar per damage type, number) in the battle screen, full behind "Fight stats" on the reward screen (`RunState.last_fight_stats`).
- Music: `MusicPlayer` autoload picks `audio/music/<track>.ogg` per screen, world and fight kind (`track_for`); `MusicButton` or M toggles `SaveManager.music_on`.
