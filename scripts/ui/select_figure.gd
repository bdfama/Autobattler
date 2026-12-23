class_name SelectFigure
extends Button
## A player on a plinth in the player selection: a shadow, or lit and breathing. Coming into
## the light it attacks or casts once. Sheets are those of PlayerFigure.

const FACTOR := 3.0
const SHADOW := Color(0.2, 0.2, 0.22)
const HOVER := Color(0.48, 0.48, 0.5)

var lit: bool = false
var _still: Texture2D
var _idle: Texture2D
var _entrance: Texture2D
var _body: TextureRect
var _part := AtlasTexture.new()
var _home: Vector2
var _time: float = 0.0
var _entering: bool = false


## `feet`: where the soles stand on the screen. The art looks right; `mirrored` looks left.
func setup(player_class: PlayerClassData, feet: Vector2, mirrored: bool) -> SelectFigure:
	_still = player_class.figure if player_class.figure != null else load(PlayerFigure.DEFAULT_ART)
	var dir := _still.resource_path.get_base_dir()
	_idle = _sheet(dir, "idle")
	_entrance = _sheet(dir, "cast" if player_class.id == &"mage" else "attack")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = player_class.display_name
	position = feet - Vector2(150, 440)
	size = Vector2(300, 470)
	var stand := PlayerFigure.stand_of(_still)
	if mirrored:
		stand.x = _still.get_width() - stand.x
	_home = feet - position - stand * FACTOR
	_body = TextureRect.new()
	_body.flip_h = mirrored
	_body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	mouse_entered.connect(_tint)
	mouse_exited.connect(_tint)
	_refresh()
	return self


func set_lit(on: bool, moving: bool) -> void:
	_entering = on and moving and _entrance != null
	lit = on
	_time = 0.0
	if moving:
		create_tween().tween_property(_body, "modulate", Color.WHITE if on else SHADOW, 0.28)
	else:
		_body.modulate = Color.WHITE if on else SHADOW
	_refresh()


func _process(delta: float) -> void:
	if not lit:
		return
	_time += delta
	if _entering and _time >= PlayerFigure.FRAMES * PlayerFigure.FRAME_TIME:
		_entering = false
		_time = 0.0
	_refresh()


func _tint() -> void:
	if not lit:
		_body.modulate = HOVER if is_hovered() else SHADOW


static func _sheet(dir: String, anim: String) -> Texture2D:
	var path := dir.path_join(anim + ".png")
	return load(path) if ResourceLoader.exists(path) else null


func _refresh() -> void:
	var sheet := (_entrance if _entering else _idle) if lit else null
	if sheet == null:
		_body.texture = _still
	else:
		var cell := Vector2(sheet.get_width() / float(PlayerFigure.FRAMES), sheet.get_height())
		var frame := int(_time / (PlayerFigure.FRAME_TIME if _entering else PlayerFigure.IDLE_FRAME_TIME)) % PlayerFigure.FRAMES
		_part.atlas = sheet
		_part.region = Rect2(Vector2(frame * cell.x, 0), cell)
		_body.texture = _part
	var drawn := _body.texture.get_size()
	_body.size = drawn * FACTOR
	_body.position = _home - (drawn - _still.get_size()) / 2.0 * FACTOR
