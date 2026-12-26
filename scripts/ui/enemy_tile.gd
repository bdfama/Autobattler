class_name EnemyTile
extends Control
## One enemy of the EnemyList: face, name, HP bar, what it has (statuses) and does this turn
## (IntentTag parts), and a red tag when it goes for David. While a card for an enemy is held
## it is a target: it glows, and under the pointer its bar shows the damage that would be done.

signal clicked

const WIDTH := 262.0
const BRASS := Color("7d5b2c")
const HP := Color("c9302f")
const HP_LIGHT := Color("ff7b6b")
const LOSS := Color("ffe08a")
const VALID := Color("7dffc0")
const OVER := Color("ffe95c")
const ICON := 15.0
## The faces of whom it hits: side in a full and a compact tile.
const AIM := 19.0
const AIM_SMALL := 16.0
## Lower than this, a tile has two lines: name and plan, HP and its bar.
const COMPACT := 54.0

var unit: BattleUnit
var hp: int = 0
var max_hp: int = 1
## The red tag: it hits or runs to David this turn.
var marked: bool = false
## IntentTag parts of this turn.
var plan: Array[Dictionary] = []
var statuses: Dictionary = {}
## Details of it are open.
var selected: bool = false
var valid: bool = false
var over: bool = false
## A DamagePreview entry, {} for none.
var preview: Dictionary = {}

var _face: Control
## Ids of whom it takes HP from this turn (TurnForecast), most first.
var aims: Array[String] = []
var _aim_faces: Array[Control] = []
var _aim_you: int = -1 ## Which of the faces is David's.
var _hover: bool = false
var _state: Array = []
var _textures: Dictionary = {} ## icon id -> Texture2D, kept so drawing works.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## The face of `shown` in a square of `side`: its face.png, else its portrait, else `sprite`.
static func face_of(shown: BattleUnit, sprite: Texture2D, side: float) -> Control:
	var art: Texture2D = shown.data.art if shown.data != null else null
	var path := art.resource_path.get_base_dir().path_join("face.png") if art != null and art.resource_path != "" else ""
	var box := Control.new()
	box.name = "Face"
	box.clip_contents = true
	box.size = Vector2(side, side)
	box.custom_minimum_size = box.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if path != "" and ResourceLoader.exists(path):
		var picture := _picture(load(path), side * 1.3)
		picture.position = Vector2(-side * 0.18, -side * 0.12).round()
		box.add_child(picture)
		return box
	var portrait := PortraitView.create(shown.data, box.size) if shown.data != null else null
	if portrait != null:
		box.add_child(portrait)
	elif sprite != null:
		var picture := _picture(sprite, side)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		box.add_child(picture)
	return box


static func _picture(texture: Texture2D, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.texture_filter = UiKit.picture_filter(texture, side)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size = Vector2(side, side)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func setup(shown: BattleUnit, sprite: Texture2D, tall: float) -> EnemyTile:
	unit = shown
	name = "Foe_%s" % shown.id
	size = Vector2(WIDTH, tall)
	custom_minimum_size = size
	var side := minf(50.0, tall - 10.0)
	_face = face_of(shown, sprite, side)
	_face.position = Vector2(8, (tall - side) / 2.0).round()
	add_child(_face)
	return self


## What the list found out about it; draws again only when something changed.
func show_state(p_hp: int, p_max_hp: int, p_marked: bool, p_plan: Array[Dictionary], p_statuses: Dictionary,
		p_selected: bool, p_valid: bool, p_over: bool) -> void:
	var now := [p_hp, p_max_hp, p_marked, p_plan, p_statuses, p_selected, p_valid, p_over]
	if now == _state:
		return
	_state = now.duplicate(true)
	hp = p_hp
	max_hp = p_max_hp
	marked = p_marked
	plan = p_plan
	statuses = p_statuses
	selected = p_selected
	valid = p_valid
	over = p_over
	queue_redraw()


## `build` gives the face of one of yours: func(unit id, side) -> Control with meta "name".
func set_aims(ids: Array[String], build: Callable) -> void:
	if ids == aims:
		return
	aims = ids
	for face in _aim_faces:
		remove_child(face)
		face.queue_free()
	_aim_faces.clear()
	_aim_you = -1
	var compact := size.y < COMPACT
	var side := AIM_SMALL if compact else AIM
	for i in mini(ids.size(), 1 if compact else 2):
		var face: Control = build.call(ids[i], side)
		if ids[i] == "player":
			_aim_you = i
		_aim_faces.append(face)
		add_child(face)
	queue_redraw()


## The faces that show, left to right.
func aim_faces() -> Array[Control]:
	return _aim_faces


## In a compact tile David's face stands for the red tag: there is no room for both.
func _tag_shows() -> bool:
	return marked and not (size.y < COMPACT and _aim_you >= 0)


## The faces at the right of the plan's line, ending at `right`; returns where the plan ends.
func _draw_aims(right: float, at: float) -> float:
	if _aim_faces.is_empty():
		return right
	var x := right
	var rest := aims.size() - _aim_faces.size()
	if rest > 0:
		var more := "+%d" % rest
		x -= _width(more, 14)
		_text(Vector2(x, at + 5.0), more, UiKit.INK, 14)
		x -= 1.0
	for i in range(_aim_faces.size() - 1, -1, -1):
		var face := _aim_faces[i]
		var side := face.size.x
		x -= side + 1.0
		face.position = Vector2(x, at - side / 2.0).round()
		draw_rect(Rect2(face.position, face.size).grow(1.5), Color("ff5b4d") if i == _aim_you else BRASS)
		draw_rect(Rect2(face.position, face.size), UiKit.OUTLINE)
		x -= 3.0
	return x - 2.0


func set_preview(entry: Dictionary) -> void:
	if entry != preview:
		preview = entry
		queue_redraw()


func set_hover(on: bool) -> void:
	if on != _hover:
		_hover = on
		queue_redraw()


func is_hovered() -> bool:
	return _hover


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		clicked.emit()


func _get_tooltip(_at_position: Vector2) -> String:
	if valid:
		return ""
	var lines: PackedStringArray = ["%s: %s/%s HP" % [unit.display_name, UiKit.number(hp), UiKit.number(max_hp)]]
	for status: int in statuses:
		lines.append(UnitToken.status_label(status, statuses[status]))
	if not _aim_faces.is_empty():
		lines.append("Hits %s%s" % [", ".join(_aim_faces.map(func(face: Control) -> String: return face.get_meta(&"name"))),
			"" if aims.size() == _aim_faces.size() else " and more"])
	return "\n".join(lines)


func _texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = UiKit.icon_texture(id, int(ICON))
	return _textures[id]


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var lit := selected or _hover or over
	draw_style_box(UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 2).picture("bar_gold" if lit else "bar"), box)
	if over or valid:
		var color := OVER if over else VALID
		draw_rect(box.grow(1), Color(color, 0.35), false, 4.0)
		draw_rect(box.grow(-1), color, false, 3.0 if over else 2.0)
	var face := Rect2(_face.position, _face.size)
	draw_rect(face.grow(2), BRASS)
	draw_rect(face, UiKit.OUTLINE)
	var left := face.end.x + 9.0
	var right := size.x - 10.0
	var tall := size.y
	var compact := tall < COMPACT
	var name_at := roundf(tall * (0.34 if compact else 0.23))
	var tag_width := 0.0
	if _tag_shows():
		var who := PlayerClassData.you_name()
		tag_width = _width(who, 15) + 18.0
		var tag := Rect2(right - tag_width + 3.0, name_at - 10.0, tag_width, 20)
		draw_style_box(UiKit.panel_style().picture("tag"), tag)
		_text(Vector2(tag.position.x + 9, tag.position.y + 14), who, Color("ffe9dd"), 15)
	var font_size := 17
	var room := right - left - tag_width - 2.0
	if compact: # Name and plan share the first line.
		room = minf(room, maxf(_width(unit.display_name, 15), 60.0))
		room = minf(room, 100.0)
		font_size = 15
	while font_size > 12 and _width(unit.display_name, font_size) > room:
		font_size -= 1
	draw_string(UiKit.heading_font(), Vector2(left, name_at + 5.0), unit.display_name,
		HORIZONTAL_ALIGNMENT_LEFT, room, font_size, UiKit.INK)
	if compact:
		var row := roundf(tall * 0.70)
		var after := _draw_hp(left, row)
		_draw_bar(Rect2(after, row - 3.0, right - after, 6.0))
		_draw_extras(left + room + 6.0, _draw_aims(right - tag_width - (2.0 if tag_width > 0.0 else 0.0), name_at), name_at)
	else:
		_draw_bar(Rect2(left, roundf(tall * 0.40), right - left, clampf(roundf(tall * 0.15), 5.0, 10.0)))
		var row := roundf(tall * 0.75)
		var after := _draw_hp(left, row)
		_draw_extras(after, _draw_aims(right, row), row)


func _draw_bar(bar: Rect2) -> void:
	draw_rect(bar.grow(2), BRASS)
	draw_rect(bar, UiKit.OUTLINE)
	var share := clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)
	var fill := Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y))
	draw_rect(fill, HP)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y / 2.0)), HP_LIGHT)
	if not preview.is_empty():
		var lost := bar.size.x * clampf(float(preview.get("lost", 0)) / maxf(max_hp, 1), 0.0, share)
		draw_rect(Rect2(fill.end.x - lost, bar.position.y, lost, bar.size.y), LOSS)


## The heart with the HP, and the damage a held card would do; returns where it ends.
func _draw_hp(left: float, at: float) -> float:
	_icon("heart", left, at)
	var number := UiKit.number(hp)
	_text(Vector2(left + ICON + 3.0, at + 5.0), number, UiKit.INK, 16)
	var after := left + ICON + 3.0 + _width(number, 16) + 6.0
	if not preview.is_empty():
		var hit := "Kills" if preview["kills"] else "-%s" % UiKit.number(preview["damage"])
		_text(Vector2(after, at + 5.0), hit, LOSS, 17)
		after += _width(hit, 17) + 6.0
	return after


## The plan at the right, the statuses between `left` and it.
func _draw_extras(left: float, right: float, at: float) -> void:
	var x := right
	for i in range(plan.size() - 1, -1, -1):
		var part: Dictionary = plan[i]
		var wide := _width(part["text"], 16)
		if x - wide - ICON - 2.0 < left:
			break
		x -= wide
		_text(Vector2(x, at + 5.0), part["text"], part["color"], 16)
		x -= ICON + 2.0
		_icon(part["icon"], x, at)
		x -= 6.0
	var spot := left
	var keys := statuses.keys()
	for i in keys.size():
		var stacks := str(UnitToken.status_amount(keys[i], statuses[keys[i]]))
		var wide := ICON + 1.0 + _width(stacks, 15) + 5.0
		if spot + wide > x or (i < keys.size() - 1 and spot + wide + 18.0 > x):
			if spot + 16.0 <= x:
				_text(Vector2(spot, at + 5.0), "+%d" % (keys.size() - i), UiKit.GOLD, 15)
			return
		_icon(_status_icon(keys[i]), spot, at)
		_text(Vector2(spot + ICON + 1.0, at + 5.0), stacks, UiKit.INK, 15)
		spot += wide


## The icons of UnitToken's chips.
static func _status_icon(status: int) -> String:
	match status:
		BattleUnit.Status.REGEN:
			return "heal"
		BattleUnit.Status.STRENGTH:
			return "up"
	return "status/%s" % UnitToken.STATUS_ICONS[status] if status >= 0 else "block"


func _icon(id: String, x: float, at: float) -> void:
	draw_texture_rect(_texture(id), Rect2(x, at - ICON / 2.0, ICON, ICON), false)


func _width(text: String, font_size: int) -> float:
	return UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _text(at: Vector2, text: String, color: Color, font_size: int) -> void:
	var font := UiKit.heading_font()
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, UiKit.OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
