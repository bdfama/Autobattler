class_name ChargeRail
extends Control
## The hero skills charging, on the right edge: one RailTile ("Rail_<unit id>") per unit of
## BattleSim.skill_cards(). The tiles shrink when there are many, so they stay above the sort
## panel.

## The button went down on the tile of a skill that is in the hand.
signal pressed(unit: BattleUnit, at: Vector2)
## The pointer is on the tile of `unit` (null = on none).
signal hover_changed(unit: BattleUnit)

const X := 1148.0
const TOP := 60.0
const STEP := 63.0
const BOTTOM := 406.0
const BOTTOM_FOLDED := 520.0

var units: Array[BattleUnit] = []
var _tiles: Dictionary = {} ## BattleUnit -> RailTile


func _init() -> void:
	name = "Rail"
	position = Vector2(X, TOP)
	size = Vector2(RailTile.SIZE.x, BOTTOM - TOP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(sim: BattleSim, rows: Array[Dictionary], folded: bool) -> void:
	var now: Array[BattleUnit] = []
	for row in rows:
		now.append(row["unit"])
	for unit: BattleUnit in _tiles.keys():
		if not now.has(unit):
			var old: RailTile = _tiles[unit]
			remove_child(old)
			old.queue_free()
			_tiles.erase(unit)
	units = now
	var room := (BOTTOM_FOLDED if folded else BOTTOM) - TOP
	var step := minf(STEP, floorf((room + 7.0) / maxi(rows.size(), 1)))
	var height := minf(RailTile.SIZE.y, step - mini(7, int(step / 8.0)))
	for i in rows.size():
		var row := rows[i]
		var unit: BattleUnit = row["unit"]
		var tile: RailTile = _tiles.get(unit)
		if tile == null:
			tile = RailTile.new()
			tile.name = "Rail_%s" % unit.id
			tile.pressed_down.connect(func(at: Vector2) -> void:
				if tile.in_hand:
					pressed.emit(unit, at))
			tile.mouse_entered.connect(func() -> void:
				SkillInfo.show_for(tile, tile.info)
				hover_changed.emit(unit))
			tile.mouse_exited.connect(func() -> void:
				CardReadout.hide_for(tile)
				hover_changed.emit(null))
			tile.gui_input.connect(func(event: InputEvent) -> void:
				if CardZoom.wants(event):
					tile.accept_event()
					CardZoom.open_face(self, FightCards.skill_face(unit, tile.get_meta(&"row"))))
			add_child(tile)
			_tiles[unit] = tile
		tile.set_meta(&"row", row)
		tile.position = Vector2(0, i * step)
		tile.fit(height)
		if tile.skill_name != row["name"]:
			tile.set_skill(row["name"], FightCards.picture_of(unit, row), FightCards.portrait_of(unit),
				row["element"], row["combo_type"], FightCards.skill_info(unit, row))
		var blocked := ""
		if row["ready"] and not row["playable"]:
			blocked = "Stun" if unit.stun_ticks > 0 else "Silent"
		tile.set_state(row["charge"], row["ready"], row.get("walking", false), blocked,
			0 if row["ready"] else row["turns"], maxi(roundi(float(unit.max_mana) / GameRules.CHARGE_PER_TURN), 1),
			row.get("queued", false))


func tile_of(unit: BattleUnit) -> RailTile:
	return _tiles.get(unit)


func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and _tiles.values().any(
		func(t: RailTile) -> bool: return t.get_global_rect().has_point(point))


func clear() -> void:
	for tile: RailTile in _tiles.values():
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	units.clear()
