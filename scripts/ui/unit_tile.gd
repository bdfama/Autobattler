class_name UnitTile
extends Control
## One unit in the column left of the field: face, name, HP bar and number, statuses. While a
## card that can go on it is held it is a target: it glows, and under the pointer its bar shows
## the damage that would be done. EnemyTile and AllyTile add what only their side has.

signal clicked

const WIDTH := 262.0
const BRASS := Color("7d5b2c")
const LOSS := Color("ffe08a")
const VALID := Color("7dffc0")
const OVER := Color("ffe95c")
const ICON := 15.0
## A tile this high has the pixel frame and three lines.
const FULL := 54.0
## Lower than this it has one line and its bar along the bottom; in between two lines.
const SLIM := 36.0
## Lower than this (only a huge crowd) the words are smaller too.
const TINY := 21.0

var unit: BattleUnit
var hp: int = 0
var max_hp: int = 1
var statuses: Dictionary = {}
## Details of it are open.
var selected: bool = false
var valid: bool = false
var over: bool = false
## A DamagePreview entry, {} for none.
var preview: Dictionary = {}

var _face: Control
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


func _place_face(shown: BattleUnit, sprite: Texture2D, tall: float) -> void:
	unit = shown
	size = Vector2(WIDTH, tall)
	custom_minimum_size = size
	var side := minf(50.0, tall - (10.0 if tall >= FULL else (6.0 if tall >= TINY else 4.0)))
	_face = face_of(shown, sprite, side)
	_face.position = Vector2(8 if tall >= SLIM else 4, (tall - side) / 2.0).round()
	add_child(_face)


func is_full() -> bool:
	return size.y >= FULL


func is_slim() -> bool:
	return size.y < SLIM


## The line of a one-line tile.
func slim_at() -> float:
	return roundf((size.y - 4.0) / 2.0) + 1.0


func _slim_font() -> int:
	return 13 if size.y < TINY else 15


## Where the words start and end.
func text_left() -> float:
	return _face.position.x + _face.size.x + (9.0 if size.y >= SLIM else 6.0)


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


func _texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = UiKit.icon_texture(id, int(ICON))
	return _textures[id]


## The bar along the bottom of a one-line tile.
func _slim_bar() -> Rect2:
	return Rect2(text_left(), size.y - 4.0, size.x - 6.0 - text_left(), 2.0)


## The box: the pixel frame on a full tile, a thin edge on a lower one (the frame is too thick).
## `edge` colors the thin edge and, when not clear, lines a full tile too.
func _draw_box(lit: bool, edge: Color) -> void:
	var box := Rect2(Vector2.ZERO, size)
	if is_full():
		draw_style_box(UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 2).picture("bar_gold" if lit else "bar"), box)
		if edge.a > 0.0:
			draw_rect(box.grow(-1), edge, false, 2.0)
	else:
		draw_rect(box, Color(UiKit.INSET, 0.95))
		draw_rect(box.grow(-1), UiKit.GOLD if lit else (edge if edge.a > 0.0 else BRASS), false, 2.0)
	if over or valid:
		var color := OVER if over else VALID
		draw_rect(box.grow(1), Color(color, 0.35), false, 4.0)
		draw_rect(box.grow(-1), color, false, 3.0 if over else 2.0)
	if _face != null:
		var face := Rect2(_face.position, _face.size)
		draw_rect(face.grow(2 if is_full() else 1), BRASS)
		draw_rect(face, UiKit.OUTLINE)


## The HP bar; `lost` HP blink at its end with `blink` opacity (the loss of this turn).
func _draw_bar(bar: Rect2, fill_color: Color, light: Color, lost: int = 0, blink: float = 0.0) -> void:
	if bar.size.y >= 5.0:
		draw_rect(bar.grow(2), BRASS)
	draw_rect(bar, UiKit.OUTLINE)
	var share := clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)
	var fill := Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y))
	draw_rect(fill, fill_color)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y / 2.0)), light)
	if lost > 0:
		var cut := bar.size.x * clampf(float(lost) / maxf(max_hp, 1), 0.0, share)
		draw_rect(Rect2(fill.end.x - cut, bar.position.y, cut, bar.size.y), Color(LOSS, blink))
	if not preview.is_empty():
		var hit := bar.size.x * clampf(float(preview.get("lost", 0)) / maxf(max_hp, 1), 0.0, share)
		draw_rect(Rect2(fill.end.x - hit, bar.position.y, hit, bar.size.y), LOSS)


## The heart with the HP, and the damage a held card would do; returns where it ends.
func _draw_hp(left: float, at: float) -> float:
	_icon("heart", left, at)
	var number := UiKit.number(hp)
	var font_size := 14 if size.y < TINY else 16
	_text(Vector2(left + ICON + 3.0, at + 5.0), number, UiKit.INK, font_size)
	var after := left + ICON + 3.0 + _width(number, font_size) + 6.0
	if not preview.is_empty():
		var hit := "Kills" if preview["kills"] else "-%s" % UiKit.number(preview["damage"])
		_text(Vector2(after, at + 5.0), hit, LOSS, 17)
		after += _width(hit, 17) + 6.0
	return after


## The statuses between `left` and `right`, "+n" for those that don't fit.
func _draw_statuses(left: float, right: float, at: float) -> void:
	var spot := left
	var keys := statuses.keys()
	for i in keys.size():
		var stacks := str(UnitToken.status_amount(keys[i], statuses[keys[i]]))
		var wide := ICON + 1.0 + _width(stacks, 15) + 5.0
		if spot + wide > right or (i < keys.size() - 1 and spot + wide + 18.0 > right):
			if spot + 16.0 <= right:
				_text(Vector2(spot, at + 5.0), "+%d" % (keys.size() - i), UiKit.GOLD, 15)
			return
		_icon(_status_icon(keys[i]), spot, at)
		_text(Vector2(spot + ICON + 1.0, at + 5.0), stacks, UiKit.INK, 15)
		spot += wide


## The name from `left` at line `at`, made smaller to fit in `room`; returns its width.
func _draw_name(text: String, left: float, at: float, room: float, font_size: int, color: Color = UiKit.INK) -> float:
	while font_size > 12 and _width(text, font_size) > room:
		font_size -= 1
	draw_string(UiKit.heading_font(), Vector2(left, at + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, room, font_size, color)
	return minf(_width(text, font_size), room)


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
