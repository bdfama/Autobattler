class_name BattlePanels
extends RefCounted
## The column of your heroes left of the field and the panels that move and close (PanelDock):
## where each stands by itself. Part of BattleScreen, which keeps the state.

## The boss rule, the bans and the damage monitor by themselves.
const RIGHT := 1268.0
const TOP := 56.0
const STATS_AT := Vector2(584, 56)
const LOG_AT := Vector2(626, 320)
const LOG_BOTTOM := 540.0
## Room the row of closed panels takes at the top right.
const ROW_ROOM := 34.0

var screen: BattleScreen
var dock: PanelDock
var allies: AllyList


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


func add_allies() -> void:
	allies = AllyList.new()
	allies.visible = false
	allies.clicked.connect(_on_clicked)
	allies.zoom_requested.connect(_on_zoom)
	allies.hover_changed.connect(func(unit: BattleUnit) -> void:
		screen._hover_unit = unit
		screen._sync_range())
	screen.add_child(allies)


## Once the panels of the screen exist.
func add_dock() -> void:
	dock = PanelDock.new().setup(SaveManager.panel_places, SaveManager.set_panel_place)
	dock.locked = RunState.tutorial.on
	screen.add_child(dock)
	if screen._boss_rule != null:
		dock.add(&"boss", screen._boss_rule, boss_home, "boss", "the boss rule")
	dock.add(&"threats", screen._threats, threats_home, "ban", "the bans and tricks", Callable(),
		func() -> bool: return not screen._threats.is_empty())
	dock.add(&"damage", screen._stats, func() -> Vector2: return STATS_AT + Vector2(0, _row()), "", "",
		func() -> void: screen._stats.visible = false)
	dock.add(&"log", screen._log, _log_home, "", "", func() -> void: screen._log.visible = false)
	dock.add(&"details", screen._team.details, func() -> Vector2: return DetailsPanel.AT, "", "", Callable(),
		func() -> bool: return not screen._team.equipping())


## The recipe slot is made when the fight starts.
func add_slot(slot: RecipeSlot) -> void:
	dock.add(&"recipe", slot, func() -> Vector2: return screen.SLOT_AT, "recipe", "the recipe slot")


func _row() -> float:
	return ROW_ROOM if dock != null and dock.row_shows() else 0.0


func peek_bottom() -> float:
	var peek := screen._rounds.peek
	return peek.position.y + peek.get_combined_minimum_size().y + 4.0 if peek != null and peek.visible else TOP + _row()


func boss_home() -> Vector2:
	return Vector2(RIGHT - screen._boss_rule.get_combined_minimum_size().x, peek_bottom())


## Where the lowest of the panels of the rounds and the boss ends by itself; 0 without any.
func right_bottom() -> float:
	var peek := screen._rounds.peek
	var low := peek_bottom() - 4.0 if peek != null and peek.visible else 0.0
	var rule := screen._boss_rule
	if rule != null and rule.visible:
		low = maxf(low, peek_bottom() + rule.get_combined_minimum_size().y)
	return low


func threats_home() -> Vector2:
	return Vector2(RIGHT - screen._threats.get_combined_minimum_size().x, screen._threats.top)


func _log_home() -> Vector2:
	var y := LOG_AT.y
	if screen._stats.visible:
		y = maxf(y, STATS_AT.y + _row() + screen._stats.size.y + 6.0)
	screen._log.size.y = minf(215.0, LOG_BOTTOM - y)
	return Vector2(LOG_AT.x, y)


## Every frame: no crosses under a popup, and the details only hide what they lie over.
func sync() -> void:
	if dock == null:
		return
	dock.paused = screen.phase == BattleScreen.Phase.DONE or screen._popup_open()
	dock.sync()
	var details := screen._team.details
	var area := details.get_global_rect()
	for panel: Control in [screen._boss_rule, screen._threats, screen._rounds.peek, screen._foes]:
		if panel != null:
			panel.modulate.a = 0.0 if details.visible and area.intersects(panel.get_global_rect()) else 1.0


func covers(point: Vector2) -> bool:
	return allies.covers(point) or (dock != null and dock.covers(point))


# ---------------------------------------------------------------- your heroes


## Who has a tile: your heroes that stand and those that just fell, in the order of the fight;
## summons only when every tile stays full beside `foes` enemies.
func ally_units(foes: int) -> Array[BattleUnit]:
	var units: Array[BattleUnit] = []
	var summons: Array[BattleUnit] = []
	if screen.sim == null or screen.phase != BattleScreen.Phase.FIGHT:
		return units
	for unit in screen.sim.units:
		if unit.team != BattleSim.Team.PLAYER:
			continue
		var token: UnitToken = screen._tokens.get(unit.id)
		var fell := screen._play.fallen_words(unit.id) != ""
		if not fell and (token == null or token.shown_hp() <= 0 or (not unit.is_alive() and screen._shots.is_empty())):
			continue
		if unit.summoned:
			if not fell:
				summons.append(unit)
		else:
			units.append(unit)
	var all: Array[BattleUnit] = []
	all.assign(screen.sim.units.filter(func(u: BattleUnit) -> bool: return units.has(u) or summons.has(u)))
	return all if TileList.share(all.size(), foes)["tall"] >= UnitTile.FULL else units


## The tiles of `units`, from the top of the column.
func show_allies(units: Array[BattleUnit], layout: Dictionary, loss: HeroLoss) -> void:
	allies.visible = screen.sim != null and screen.phase == BattleScreen.Phase.FIGHT
	if not allies.visible:
		return
	allies.place(units, func(unit: BattleUnit) -> Texture2D:
		var token: UnitToken = screen._tokens.get(unit.id)
		return token.body_picture().get("texture") if token != null else null, layout, TileList.TOP)
	var rows := {}
	for row: Dictionary in screen._skill_rows:
		rows[row["unit"]] = row
	var aim := screen._aim
	var details := screen._team.details
	var focus := aim.focus() if aim.active() else null
	for tile: AllyTile in allies.tiles():
		var unit := tile.unit
		var words: String = screen._play.fallen_words(unit.id)
		if words != "":
			tile.show_fallen(words)
			continue
		var token: UnitToken = screen._tokens[unit.id]
		var row: Dictionary = rows.get(unit, {})
		tile.quiet = aim.active()
		var badges := UnitToken.badges_of(unit)
		if unit.block > 0:
			badges[AllyTile.BLOCK] = unit.block
		tile.show_state(token.shown_hp(), unit.max_hp, badges, row, _blocked(unit, row),
			FightCards.skill_info(unit, row) if not row.is_empty() else {}, loss.of(unit.id),
			details.shown() == &"hero" and screen._shown_unit == unit,
			(1 if aim.tile_valid(unit) else -1) if aim.active() else 0, aim.active() and focus == unit)


## Why the SKILL of `row` can't be used now, "" when nothing is against it.
func _blocked(unit: BattleUnit, row: Dictionary) -> String:
	if row.is_empty():
		return ""
	var sim := screen.sim
	if sim.skill_refusal(unit) != "":
		if sim.trick_rules != null and sim.trick_rules.jailed == unit:
			return "Locked"
		if CardRefusals.is_enraged(unit):
			return sim.skill_refusal(unit)
		return "Held"
	if row["ready"] and not row["playable"]:
		return "Stun" if unit.stun_ticks > 0 else "Silent"
	return ""


## A click opens the details; with something aimed, a ready SKILL is picked up instead.
func _on_clicked(tile: UnitTile) -> void:
	var unit := tile.unit
	if screen.phase != BattleScreen.Phase.FIGHT or (tile as AllyTile).fallen != "":
		return
	if screen._aim.active():
		if screen._aim.can_play_skill.call(unit):
			screen.play_skill(unit)
		return
	screen._select_unit(unit)


func _on_zoom(unit: BattleUnit, event: InputEvent) -> void:
	for row: Dictionary in screen._skill_rows:
		if row["unit"] == unit and CardZoom.wants(event):
			CardZoom.open_face(screen, FightCards.skill_face(unit, row))
