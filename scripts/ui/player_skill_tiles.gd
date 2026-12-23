class_name PlayerSkillTiles
extends Control
## The two skills of the Player beside their figure (keys Q and W): tiles "PlayerSkill_<index>"
## that fill bottom up, one per row of BattleSim.player_skill_cards(). A ready one says above it
## what it does to the Mult ("badge" and "strip" of the row, as on a hand card).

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
	for index: int in _tiles.keys():
		if index >= rows.size():
			var old: Button = _tiles[index]
			remove_child(old)
			old.queue_free()
			_tiles.erase(index)
	for row in rows:
		var index: int = row["index"]
		var card: CardInstance = row["card"]
		var tile: Button = _tiles.get(index)
		if tile == null:
			tile = _make(index)
		if not tile.has_meta(&"skill") or tile.get_meta(&"skill") != card:
			tile.set_meta(&"skill", card)
			(tile.get_node("Picture") as TextureRect).texture = card.data.art
			(tile.get_node("Element") as TextureRect).texture = MultView.element_icon(card.data.element, 18).texture
			(tile.get_node("Type") as TextureRect).texture = CardFace.combo_icon(card.data.combo_type, 22).texture
		var ready: bool = row["ready"]
		tile.set_meta(&"ready", ready)
		(tile.get_node("State") as Label).text = "" if ready else "%ds" % maxi(ceili(row["seconds"]), 1)
		(tile.get_node("Uncharged") as ColorRect).size.y = 0.0 if ready else roundf(TILE.y * (1.0 - row["charge"]))
		var element: CardData.Element = card.data.element
		var rim := Color.WHITE if row.get("aiming", false) else (UiKit.element_color(element).lightened(0.3) if ready else UiKit.DISABLED_TRIM)
		if tile.get_meta(&"rim", Color.TRANSPARENT) != rim:
			tile.set_meta(&"rim", rim)
			var style := UiKit.panel_style(Color("0c1418"), rim, 3 if ready else 2)
			for state: String in ["normal", "hover", "pressed"]:
				tile.add_theme_stylebox_override(state, style)
		_show_badge(tile, row.get("badge", ["", ""]), row.get("strip", ["", "", Color.WHITE]))


func is_ready(index: int) -> bool:
	return _tiles.has(index) and (_tiles[index] as Button).get_meta(&"ready", false)


func count() -> int:
	return _tiles.size()


## The badge above a tile and, over its lower half, the skill it sets off.
func _show_badge(tile: Button, badge: Array, strip: Array) -> void:
	var value := tile.get_node("Badge") as Label
	value.visible = badge[0] != ""
	if value.visible:
		value.text = badge[1] if badge[1] != "" else "keep"
		value.add_theme_stylebox_override("normal", HandCard.badge_style(badge[0]))
		value.add_theme_color_override("font_color", HandCard.badge_ink(badge[0]))
		value.reset_size()
		value.position = Vector2(roundf((TILE.x - value.get_combined_minimum_size().x) / 2.0), -30)
	var note := tile.get_node("Strip") as Label
	note.visible = strip[1] != ""
	if note.visible:
		note.text = strip[1]
		note.add_theme_stylebox_override("normal", UiKit.panel_style(strip[2], UiKit.OUTLINE, 1))


func _make(index: int) -> Button:
	var tile := Button.new()
	tile.name = "PlayerSkill_%d" % index
	tile.position = Vector2(index * (TILE.x + GAP), 0)
	tile.size = TILE
	tile.focus_mode = Control.FOCUS_NONE
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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
	for part: Array in [["Element", Vector2(3, 3), 18.0], ["Type", Vector2(2, 23), 20.0]]:
		var icon := TextureRect.new()
		icon.name = part[0]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = part[1]
		icon.size = Vector2.ONE * part[2]
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(icon)
	var badge := HandCard._pixel_label(22)
	badge.name = "Badge"
	badge.visible = false
	tile.add_child(badge)
	var strip := UiKit.small_label("", 11, Color.WHITE)
	strip.name = "Strip"
	strip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	strip.position = Vector2(-2, 30)
	strip.size = Vector2(TILE.x + 4, 34)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.visible = false
	tile.add_child(strip)
	tile.mouse_entered.connect(func() -> void: SkillInfo.show_for(tile, SkillInfo.of_player(tile.get_meta(&"skill"))))
	tile.mouse_exited.connect(func() -> void: CardReadout.hide_for(tile))
	tile.tree_exiting.connect(func() -> void: CardReadout.hide_for(tile))
	tile.button_down.connect(func() -> void: pressed.emit(index, tile.get_global_mouse_position()))
	add_child(tile)
	_tiles[index] = tile
	return tile


func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and _tiles.values().any(
		func(t: Button) -> bool: return t.get_global_rect().has_point(point))
