class_name PlayerSkillTiles
extends Control
## The two skills of the Player beside their figure (keys Q and W): tiles "PlayerSkill_<index>"
## that fill bottom up. Built for the rows of BattleSim.skill_cards() with a "player_skill"
## index; nothing shows while there are none.

signal pressed(index: int, at: Vector2)

const AT := Vector2(138, 484)
const TILE := Vector2(70, 92)
const GAP := 9.0
const KEYS: Array[String] = ["Q", "W"]

var _tiles: Dictionary = {} ## index -> Button


func _init() -> void:
	name = "PlayerSkills"
	position = AT
	size = Vector2(TILE.x * 2 + GAP, TILE.y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh(rows: Array[Dictionary]) -> void:
	var seen: Array = []
	for row in rows:
		var index: int = row["player_skill"]
		seen.append(index)
		var tile: Button = _tiles.get(index)
		if tile == null:
			tile = _make(index)
		var picture := tile.get_node("Picture") as TextureRect
		if tile.get_meta(&"skill", "") != row["name"]:
			tile.set_meta(&"skill", row["name"])
			picture.texture = FightCards.picture_of(row["unit"], row)
			tile.tooltip_text = row["name"]
		var ready: bool = row["ready"]
		var charge := 1.0 if ready else clampf(row["charge"], 0.0, 1.0)
		tile.set_meta(&"charge", charge)
		var text := tile.get_node("State") as Label
		var unit: BattleUnit = row["unit"]
		if ready:
			text.text = "Ready"
		else:
			var seconds := FightCards.charge_seconds(unit, 0, 0.0)
			text.text = "%ds" % seconds if seconds > 0 else "%d%%" % floori(charge * 100.0)
		(tile.get_node("Uncharged") as ColorRect).size.y = roundf(TILE.y * (1.0 - charge))
	for index: int in _tiles.keys():
		if not seen.has(index):
			var old: Button = _tiles[index]
			remove_child(old)
			old.queue_free()
			_tiles.erase(index)


func _make(index: int) -> Button:
	var tile := Button.new()
	tile.name = "PlayerSkill_%d" % index
	tile.position = Vector2(index * (TILE.x + GAP), 0)
	tile.size = TILE
	tile.focus_mode = Control.FOCUS_NONE
	var style := UiKit.panel_style(Color("0c1418"), UiKit.TRIM_LIGHT, 2)
	for state: String in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(state, style)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.position = Vector2(2, 2)
	picture.size = TILE - Vector2(4, 4)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(picture)
	var cover := ColorRect.new()
	cover.name = "Uncharged"
	cover.color = Color(0.05, 0.07, 0.09, 0.72)
	cover.size = Vector2(TILE.x, 0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(cover)
	for part: Array in [["State", "", Vector2(0, TILE.y - 28), Vector2(TILE.x, 26), 24], ["Key", KEYS[index % 2], Vector2(TILE.x - 18, 2), Vector2(16, 16), 16]]:
		var label := HandCard._pixel_label(part[4])
		label.name = part[0]
		label.text = part[1]
		label.position = part[2]
		label.size = part[3]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
		label.add_theme_constant_override("outline_size", 5)
		tile.add_child(label)
	tile.button_down.connect(func() -> void: pressed.emit(index, tile.get_global_mouse_position()))
	add_child(tile)
	_tiles[index] = tile
	return tile


func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and _tiles.values().any(
		func(t: Button) -> bool: return t.get_global_rect().has_point(point))
