class_name ChargeRail
extends Control
## The hero skills charging, on the right edge: one RailTile ("Rail_<unit id>") per unit of
## BattleSim.skill_cards(), plus a plain one for every other hero while something is aimed
## (the tiles are targets then). They start below the boss rule panel (set_top), shrink when
## there are many and take two columns when they get too low.

## The button went down on the tile of a skill that is in the hand.
signal pressed(unit: BattleUnit, at: Vector2)
## The pointer is on the tile of `unit` (null = on none).
signal hover_changed(unit: BattleUnit)

const X := 1148.0
const TOP := 60.0
const STEP := 63.0
const BOTTOM := 406.0
const BOTTOM_FOLDED := 520.0
const RIGHT := X + 124.0
const COLUMN_WIDTH := 76.0
const COLUMN_GAP := 6.0
## A single column gets no tighter than this.
const MIN_STEP := 40.0

var units: Array[BattleUnit] = []
var top: float = TOP
## No skill readout over the field while something is aimed.
var quiet: bool = false
var _folded: bool = false
var _tiles: Dictionary = {} ## BattleUnit -> RailTile


func _init() -> void:
	name = "Rail"
	position = Vector2(X, TOP)
	size = Vector2(RailTile.SIZE.x, BOTTOM - TOP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## `others` are heroes without a row: they get a portrait tile.
func refresh(sim: BattleSim, rows: Array[Dictionary], folded: bool, others: Array[BattleUnit] = []) -> void:
	var now: Array[BattleUnit] = []
	for row in rows:
		now.append(row["unit"])
	now.append_array(others)
	for unit: BattleUnit in _tiles.keys():
		if not now.has(unit):
			var old: RailTile = _tiles[unit]
			CardReadout.hide_for(old)
			remove_child(old)
			old.queue_free()
			_tiles.erase(unit)
	units = now
	_folded = folded
	for unit: BattleUnit in others:
		var tile := _tile(unit)
		tile.set_meta(&"row", {})
		tile.set_plain(FightCards.portrait_of(unit), unit.element)
	for row in rows:
		var unit: BattleUnit = row["unit"]
		var tile := _tile(unit)
		tile.set_meta(&"row", row)
		if tile.skill_name != row["name"]:
			tile.set_skill(row["name"], FightCards.picture_of(unit, row), FightCards.portrait_of(unit),
				row["element"], row["combo_type"], FightCards.skill_info(unit, row))
		var blocked := ""
		if row["ready"] and not row["playable"]:
			blocked = "Stun" if unit.stun_ticks > 0 else "Silent"
		if sim.skill_refusal(unit) != "":
			blocked = "Locked" if sim.trick_rules != null and sim.trick_rules.jailed == unit else "Held"
			if blocked == "Held" and CardRefusals.is_enraged(unit):
				blocked = sim.skill_refusal(unit).replace("In a ", "In a\n")
		tile.set_state(row["charge"], row["ready"], row.get("walking", false), blocked,
			0 if row["ready"] else row["turns"], maxi(roundi(float(unit.max_mana) / GameRules.CHARGE_PER_TURN), 1),
			row.get("queued", false))
	_lay_out()


## The first tile starts at `y`, e.g. below the boss rule panel.
func set_top(y: float) -> void:
	var value := maxf(TOP, roundf(y))
	if value != top:
		top = value
		_lay_out()


## {"columns", "width", "step", "height"} for `count` tiles in `room` pixels of height.
static func layout(count: int, room: float) -> Dictionary:
	var columns := 1
	var step := minf(STEP, floorf((room + 7.0) / maxi(count, 1)))
	if step < MIN_STEP:
		columns = 2
		step = minf(STEP, floorf((room + 7.0) / ceili(count / 2.0)))
	return {"columns": columns, "width": COLUMN_WIDTH if columns == 2 else RailTile.SIZE.x,
		"step": step, "height": minf(RailTile.SIZE.y, step - mini(7, int(step / 8.0)))}


func _lay_out() -> void:
	var room := (BOTTOM_FOLDED if _folded else BOTTOM) - top
	var plan := layout(units.size(), room)
	var columns: int = plan["columns"]
	var width: float = plan["width"]
	var total := width * columns + COLUMN_GAP * (columns - 1)
	position = Vector2(RIGHT - total, top)
	size = Vector2(total, room)
	for i in units.size():
		var tile: RailTile = _tiles[units[i]]
		tile.position = Vector2((i % columns) * (width + COLUMN_GAP), (i / columns) * plan["step"])
		tile.fit(plan["height"], width)


func _tile(unit: BattleUnit) -> RailTile:
	var tile: RailTile = _tiles.get(unit)
	if tile != null:
		return tile
	tile = RailTile.new()
	tile.name = "Rail_%s" % unit.id
	tile.unit = unit
	tile.pressed_down.connect(func(at: Vector2) -> void:
		if tile.in_hand:
			pressed.emit(unit, at))
	tile.mouse_entered.connect(func() -> void:
		if not quiet and not tile.info.is_empty():
			SkillInfo.show_for(tile, tile.info)
		hover_changed.emit(unit))
	tile.mouse_exited.connect(func() -> void:
		CardReadout.hide_for(tile)
		hover_changed.emit(null))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		var row: Dictionary = tile.get_meta(&"row", {})
		if not row.is_empty() and CardZoom.wants(event):
			tile.accept_event()
			CardZoom.open_face(self, FightCards.skill_face(unit, row)))
	add_child(tile)
	_tiles[unit] = tile
	return tile


## The hero whose tile is at `point` (screen), or null.
func unit_at(point: Vector2) -> BattleUnit:
	if not is_visible_in_tree():
		return null
	for unit: BattleUnit in _tiles:
		if (_tiles[unit] as RailTile).get_global_rect().has_point(point):
			return unit
	return null


func tile_of(unit: BattleUnit) -> RailTile:
	return _tiles.get(unit)


func covers(point: Vector2) -> bool:
	return unit_at(point) != null


func clear() -> void:
	for tile: RailTile in _tiles.values():
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	units.clear()
