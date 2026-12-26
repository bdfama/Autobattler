class_name PlayerFigure
extends Control
## The player (You) as a figure on a small floating rock outside the board's left corner,
## above the YouBar. It attacks, casts and gets hit; a click or drop counts as one on the bar.
## Pictures next to PlayerClassData.figure (east.png): optional idle.png, attack.png,
## cast.png and hurt.png, FRAMES cells in one row, each centered on the still picture.
## The control covers the figure and its rock.

const DEFAULT_ART := "res://art/units/player_mage/east.png"
const ROCK := preload("res://art/battlefields/player_rock.png")
## The middle of the rock's top, in art pixels.
const ROCK_STAND := Vector2(30, 8)
## Screen position of the feet.
const FEET := Vector2(60, 540)
const FACTOR := 2.0
## Art rows from the bottom that count as the feet.
const SOLE_ROWS := 4
const FRAMES := 8
const FRAME_TIME := 0.06
const IDLE_FRAME_TIME := 0.16
## Without a sheet: how long the movement takes.
const MOVE_TIME := 0.3
const BREATH_TIME := 1.8
const HURT_GAP := 0.34
const LUNGE := 16.0
const HOP := 10.0
const SHAKE := 4.0
const DEATH_TIME := 0.7
const SINK := 24.0

## The running animation (&"attack", &"cast", &"hurt") or empty (idle).
var animation: StringName = &""
var dead: bool = false
var _bar: YouBar
var _dir: String
var _still: Texture2D
var _body: TextureRect
var _sheets: Dictionary = {} ## animation -> Texture2D
var _time: float = 0.0
var _speed: float = 1.0
var _idle_time: float = 0.0
var _hurt_wait: float = 0.0
var _death: float = 0.0
var _highlight: bool = false
var _outline: HoverOutline
var _notes: int = 0


func setup(art: Texture2D, bar: YouBar) -> PlayerFigure:
	_still = art if art != null else load(DEFAULT_ART)
	_dir = _still.resource_path.get_base_dir()
	for anim: StringName in [&"idle", &"attack", &"cast", &"hurt"]:
		var path := _dir.path_join("%s.png" % anim)
		if _dir != "" and ResourceLoader.exists(path):
			_sheets[anim] = load(path)
	_bar = bar
	bar.twin = self
	bar.highlight_changed.connect(set_highlight)
	tooltip_text = bar.tooltip_text
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The visible pixels decide the size.
	var image := _still.get_image()
	var used := Rect2(image.get_used_rect())
	var stand := stand_of(_still).x
	var body_size := used.size * FACTOR
	var rock := Rect2(-ROCK_STAND * FACTOR, ROCK.get_size() * FACTOR)
	var area := Rect2(Vector2((used.position.x - stand) * FACTOR, -body_size.y), body_size).merge(rock)
	position = FEET + area.position
	size = area.size
	_body = TextureRect.new()
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.set_meta(&"home", feet() - Vector2(stand, used.end.y) * FACTOR)
	add_child(_body)
	_refresh()
	return self


## The soles in art pixels: the middle of the lowest rows, so a sword held out does not push
## the body aside.
static func stand_of(art: Texture2D) -> Vector2:
	var image := art.get_image()
	var bottom := image.get_used_rect().end.y
	var soles := Rect2i(0, bottom - SOLE_ROWS, image.get_width(), SOLE_ROWS)
	return Vector2(Rect2(image.get_region(soles).get_used_rect()).get_center().x, bottom)


## Where the soles are, in local coordinates.
func feet() -> Vector2:
	return FEET - position


## Screen position projectiles start from and land on.
func chest() -> Vector2:
	return get_global_transform() * (feet() + Vector2(0, -_still.get_image().get_used_rect().size.y * FACTOR * 0.55))


func has_sheet(anim: StringName) -> bool:
	return _sheets.has(anim)


func attack(speed: float = 1.0) -> void:
	if animation != &"cast":
		_play(&"attack", speed)


func cast(speed: float = 1.0) -> void:
	_play(&"cast", speed)


## Not over an attack or cast, and not more than about three times a second.
func hurt(speed: float = 1.0) -> void:
	if _hurt_wait > 0.0 or animation == &"attack" or animation == &"cast":
		return
	_hurt_wait = HURT_GAP
	_play(&"hurt", speed)


func die(speed: float = 1.0) -> void:
	dead = true
	animation = &""
	_speed = maxf(speed, 0.01)
	_refresh()


func set_highlight(on: bool) -> void:
	_highlight = on
	queue_redraw()


## The outline of the sprite while a click would go to You.
func set_hover(on: bool) -> void:
	if _outline == null:
		if not on:
			return
		_outline = HoverOutline.new()
		_outline.source = func() -> Dictionary:
			return {"texture": _body.texture, "rect": Rect2(_body.position, _body.size)}
		add_child(_outline)
		move_child(_outline, 0) # Behind the body.
	_outline.set_on(on)


func is_hovered() -> bool:
	return _outline != null and _outline.visible


## A number over the head.
func pop(text: String, color: Color, font_size: int = 18) -> void:
	var number := _words(text, color, font_size)
	number.position = Vector2(feet().x + randf_range(-28.0, 4.0), _head() - 22.0)
	var tween := create_tween()
	tween.tween_property(number, "position:y", number.position.y - 34.0, 0.6)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.6)
	tween.tween_callback(number.queue_free)


## Damage that block took: a number with a shield, above the damage number.
func pop_blocked(text: String) -> void:
	var note := UiKit.blocked_note(text)
	note.position = Vector2(maxf(feet().x - 40.0, 4.0 - position.x), _head() - 52.0)
	add_child(note)
	UiKit.float_away(note)


## A word over the head, one after the other.
func pop_note(text: String, color: Color) -> void:
	var note := _words(text, color, 14)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.size = note.get_minimum_size()
	# Kept on the screen: the figure stands near its left edge.
	note.position = Vector2(maxf(feet().x - note.size.x / 2.0, 4.0 - position.x), _head() - 4.0 - note.size.y)
	note.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(_notes * 0.8)
	_notes += 1
	tween.tween_property(note, "modulate:a", 1.0, 0.08)
	tween.tween_property(note, "position:y", note.position.y - 20.0, 0.9)
	tween.parallel().tween_property(note, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(func() -> void:
		_notes -= 1
		note.queue_free())


func advance(delta: float) -> void:
	_hurt_wait = maxf(_hurt_wait - delta, 0.0)
	if dead:
		_death = minf(_death + delta * _speed / DEATH_TIME, 1.0)
	elif animation == &"":
		_idle_time += delta
	else:
		_time += delta * _speed
		if _time >= (FRAMES * FRAME_TIME if has_sheet(animation) else MOVE_TIME):
			animation = &""
	_refresh()


func _process(delta: float) -> void:
	advance(delta)


func _play(anim: StringName, speed: float) -> void:
	if dead:
		return
	animation = anim
	_time = 0.0
	_speed = maxf(speed, 0.01)
	_refresh()


func _head() -> float:
	return feet().y - _still.get_image().get_used_rect().size.y * FACTOR


func _words(text: String, color: Color, font_size: int) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.z_index = 20
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	return label


func _refresh() -> void:
	var anim := animation
	if anim == &"" and not dead:
		anim = &"idle"
	var sheet: Texture2D = _sheets.get(anim)
	var offset := Vector2.ZERO
	var tint := Color.WHITE
	if sheet != null:
		var cell := Vector2(sheet.get_width() / float(FRAMES), sheet.get_height())
		var frame := int(_idle_time / IDLE_FRAME_TIME) % FRAMES if anim == &"idle" \
			else mini(int(_time / FRAME_TIME), FRAMES - 1)
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(Vector2(frame * cell.x, 0), cell)
		_body.texture = atlas
		_body.size = cell * FACTOR
		offset = ((_still.get_size() - cell) * FACTOR / 2.0)
	else:
		_body.texture = _still
		_body.size = _still.get_size() * FACTOR
		var swing := sin(PI * clampf(_time / MOVE_TIME, 0.0, 1.0))
		match anim:
			&"attack":
				offset.x = LUNGE * swing
			&"cast":
				offset.y = -HOP * swing
			&"hurt":
				offset.x = SHAKE if int(_time / 0.05) % 2 == 0 else -SHAKE
				tint = Color(1.0, 0.4, 0.4)
			&"idle":
				offset.y = -FACTOR if fmod(_idle_time, BREATH_TIME) > BREATH_TIME / 2.0 else 0.0
	if dead:
		offset.y += SINK * _death
		tint.a = 1.0 - _death
	_body.position = (_body.get_meta(&"home") as Vector2) + offset.snapped(Vector2(FACTOR, FACTOR))
	_body.modulate = tint


func _draw() -> void:
	draw_texture_rect(ROCK, Rect2(feet() - ROCK_STAND * FACTOR, ROCK.get_size() * FACTOR), false)
	draw_set_transform(feet(), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 32.0, Color(0, 0, 0, 0.22))
	draw_circle(Vector2.ZERO, 24.0, Color(0, 0, 0, 0.3))
	if _highlight:
		draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 40, Color.BLACK, 10.0, true)
		draw_arc(Vector2.ZERO, 42.0, 0.0, TAU, 40, Color("ffe08a"), 6.0, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		_bar.clicked.emit()


## No tooltip over the figure or plate while a held card can go on You.
func _get_tooltip(_at_position: Vector2) -> String:
	return "" if _highlight else tooltip_text


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	return _bar._can_drop_data(at_position, data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_bar._drop_data(at_position, data)
