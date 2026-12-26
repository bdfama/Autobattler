class_name PlayerPortrait
extends Control
## David on the plate bottom left: his face in the arch, with another face while he attacks or
## casts, right after a hit and below 30% HP. Numbers, notes, projectiles, boss attacks and
## danger arrows go here. A click or a drop counts as one on the YouBar. A class without the
## extra faces keeps its one portrait. `light_up` lights the arch.

## Face files next to PlayerClassData.portrait.
const FACES: Array[StringName] = [&"attack", &"hurt", &"low"]
## The window of the arch in plate.png, and the picture inside it.
const WINDOW := Rect2(31, 27, 80, 114)
const PICTURE := Rect2(-14, 1, 113, 113)
const RISE := 40.0
const ACT_SECONDS := 0.45
const HURT_SECONDS := 0.5
const HURT_GAP := 0.34
const SHAKE := 3.0
const DEATH_SECONDS := 0.7
const GOLD_LIGHT := Color("ffe08a")
const GLOW := Color("ffd21f")
## The top of the gem above the arch: arrows to him end here.
const GEM := PlateArt.AT + Vector2(70, 0)
## The label shown while he is lit, from the top of the window.
const LABEL := "Drop here"
const LABEL_UP := 45.0
## The glow starts this far outside the window (past the brass of the arch).
const GLOW_FROM := 13.0
const PULSE_SECONDS := 1.0

## The running move (&"attack", &"cast", &"hurt") or empty.
var animation: StringName = &""
var dead: bool = false
var _bar: YouBar
var _faces: Dictionary = {} ## name -> Texture2D
var _picture: TextureRect
var _rim: Control
var _act: StringName = &"" ## &"attack" or &"cast"
var _act_left: float = 0.0
var _hurt_left: float = 0.0
var _hurt_wait: float = 0.0
var _speed: float = 1.0
var _death: float = 0.0
var _low: bool = false
var _light: float = 0.0
## A weaker or second light: a hovered card, the tutorial.
var _soft: float = 0.0
var _soft_words: bool = true ## "Drop here" with the soft light.
var _time: float = 0.0
var _label: Label
var _hover: bool = false
var _notes: int = 0


func setup(bar: YouBar) -> PlayerPortrait:
	name = "Portrait"
	_bar = bar
	bar.twin = self
	bar.highlight_changed.connect(set_highlight)
	position = PlateArt.AT + WINDOW.position
	size = WINDOW.size
	pivot_offset = size / 2.0
	tooltip_text = bar.tooltip_text
	var normal := PlayerClassData.you_portrait()
	if normal != null:
		_faces[&"normal"] = normal
		var dir := normal.resource_path.get_base_dir()
		for id in FACES:
			var path := dir.path_join("portrait_%s.png" % id)
			if ResourceLoader.exists(path):
				_faces[id] = load(path)
	var window := Control.new() # Its shape cuts the picture to the arch.
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	window.draw.connect(func() -> void:
		window.draw_colored_polygon(PlateArt.arch(Rect2(Vector2.ZERO, WINDOW.size), RISE), PlateArt.WOOD_DARK))
	add_child(window)
	_picture = TextureRect.new()
	_picture.name = "Face"
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.position = PICTURE.position
	_picture.size = PICTURE.size
	window.add_child(_picture)
	_rim = Control.new()
	_rim.name = "Light"
	_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rim.draw.connect(_draw_rim)
	add_child(_rim)
	_label = UiKit.heading(LABEL, 15, Color("fff3c4"))
	_label.name = "DropHere"
	_label.z_index = 4 # Over the hint and the plate.
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("1a1206")
	plate.border_color = GOLD_LIGHT
	plate.set_border_width_all(2)
	plate.set_content_margin_all(0)
	_label.add_theme_stylebox_override("normal", plate)
	_label.size = Vector2(84, 19)
	_label.position = Vector2(WINDOW.size.x / 2.0 - 42.0, -LABEL_UP)
	_label.visible = false
	add_child(_label)
	_refresh()
	return self


## The face on show: &"normal", &"attack", &"hurt" or &"low".
func face() -> StringName:
	for entry: Array in [[&"attack", _act_left > 0.0], [&"hurt", _hurt_left > 0.0], [&"low", _low]]:
		if entry[1] and _faces.has(entry[0]):
			return entry[0]
	return &"normal"


func has_face(id: StringName) -> bool:
	return _faces.has(id)


## Screen position projectiles start from and land on.
func chest() -> Vector2:
	return get_global_transform() * Vector2(size.x / 2.0, size.y * 0.55)


## Over the arch, where marks on the floor lead to.
func feet() -> Vector2:
	return Vector2(size.x / 2.0, 0)


func attack(speed: float = 1.0) -> void:
	if _act != &"cast" or _act_left <= 0.0:
		_move(&"attack", speed)


func cast(speed: float = 1.0) -> void:
	_move(&"cast", speed)


## Not more than about three times a second.
func hurt(speed: float = 1.0) -> void:
	if dead or _hurt_wait > 0.0:
		return
	_hurt_wait = HURT_GAP
	_hurt_left = HURT_SECONDS
	_speed = maxf(speed, 0.01)
	_refresh()


func die(speed: float = 1.0) -> void:
	dead = true
	_act_left = 0.0
	_speed = maxf(speed, 0.01)
	_refresh()


## Below 30% HP the worn face is the resting one.
func set_low(low: bool) -> void:
	if low != _low:
		_low = low
		_refresh()


## Lights the arch: 0 = off, 1 = full.
func light_up(strength: float) -> void:
	_light = clampf(strength, 0.0, 1.0)
	_show_light()


## A second source of light, next to the held one: the brighter of the two shows.
func light_softly(strength: float, words: bool = true) -> void:
	_soft = clampf(strength, 0.0, 1.0)
	_soft_words = words
	_show_light()


func light() -> float:
	return maxf(_light, _soft)


func _show_light() -> void:
	if _label != null:
		_label.visible = _light > 0.0 or (_soft > 0.0 and _soft_words)
		_label.modulate.a = 1.0 if light() >= 1.0 else 0.75
	if _rim != null:
		_rim.queue_redraw()


## A card or gear that is held can go on him.
func set_highlight(on: bool) -> void:
	light_up(1.0 if on else 0.0)


## A click here would open David.
func set_hover(on: bool) -> void:
	if on != _hover:
		_hover = on
		_rim.queue_redraw()


func is_hovered() -> bool:
	return _hover


## A number over the head.
func pop(text: String, color: Color, font_size: int = 18) -> void:
	var number := _words(text, color, font_size)
	number.position = Vector2(randf_range(8.0, 40.0), -12.0)
	var tween := create_tween()
	tween.tween_property(number, "position:y", -46.0, 0.6)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.6)
	tween.tween_callback(number.queue_free)


## Damage that block took: a number with a shield, above the damage number.
func pop_blocked(text: String) -> void:
	var note := UiKit.blocked_note(text)
	note.position = Vector2(0, -42)
	note.z_index = 20
	add_child(note)
	UiKit.float_away(note)


## A word over the head, one after the other.
func pop_note(text: String, color: Color) -> void:
	var note := _words(text, color, 15)
	note.size = note.get_minimum_size()
	# Kept on the screen: the portrait stands near its left edge.
	note.position = Vector2(maxf(size.x / 2.0 - note.size.x / 2.0, 4.0 - position.x), -8.0 - note.size.y)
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
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	_act_left = maxf(_act_left - delta * _speed, 0.0)
	if dead:
		_death = minf(_death + delta * _speed / DEATH_SECONDS, 1.0)
	_refresh()


func _process(delta: float) -> void:
	_time += delta
	if light() > 0.0:
		_rim.queue_redraw()
	advance(delta)


func _move(act: StringName, speed: float) -> void:
	if dead:
		return
	_act = act
	_act_left = ACT_SECONDS
	_speed = maxf(speed, 0.01)
	_refresh()


func _words(text: String, color: Color, font_size: int) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.z_index = 20
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	return label


func _refresh() -> void:
	animation = &""
	if not dead:
		animation = _act if _act_left > 0.0 else (&"hurt" if _hurt_left > 0.0 else &"")
	if _picture == null:
		return
	_picture.texture = _faces.get(face())
	var offset := Vector2.ZERO
	var tint := Color.WHITE
	if animation == &"hurt" or (_hurt_left > 0.0 and not dead):
		offset.x = SHAKE if int(_hurt_left / 0.05) % 2 == 0 else -SHAKE
		tint = Color(1.0, 0.55, 0.55)
	elif animation == &"attack" or animation == &"cast":
		offset.y = -SHAKE * sin(PI * clampf(1.0 - _act_left / ACT_SECONDS, 0.0, 1.0))
	if dead:
		tint = Color.WHITE.lerp(Color(0.3, 0.3, 0.35), _death)
		offset = Vector2(0, 8.0 * _death)
	_picture.position = PICTURE.position + offset.round()
	_picture.modulate = tint


func _draw_rim() -> void:
	var shape := PlateArt.arch(Rect2(Vector2.ZERO, WINDOW.size), RISE)
	shape.append(shape[0])
	var strength := light()
	if strength > 0.0:
		var pulse := 0.5 - 0.5 * cos(_time * TAU / PULSE_SECONDS)
		# Rings outside the brass, fading outwards, that breathe.
		var reach := (16.0 + 8.0 * pulse) * strength
		for i in 8:
			var out := GLOW_FROM + reach * i / 8.0
			var ring := _glow_arch(out)
			_rim.draw_polyline(ring, Color(GLOW, strength * (1.0 - i / 9.0) * (0.75 + 0.25 * pulse)), reach / 8.0 + 2.0)
		var edge := _glow_arch(GLOW_FROM)
		_rim.draw_polyline(edge, Color(1.0, 0.98, 0.8, strength), 3.0)
		_rim.draw_polyline(shape, Color(GOLD_LIGHT, 0.4 * strength), 14.0)
		_rim.draw_polyline(shape, Color(GOLD_LIGHT, strength), 5.0)
		_rim.draw_polyline(shape, Color(1, 1, 1, 0.8 * strength), 1.5)
	elif _hover:
		_rim.draw_polyline(shape, HoverOutline.COLOR, 4.0)


## The arch `out` wider on the sides and the top; open below, so your HP under it stays clear.
func _glow_arch(out: float) -> PackedVector2Array:
	return PlateArt.arch(Rect2(-out, -out, WINDOW.size.x + out * 2.0, WINDOW.size.y + out - 6.0), RISE + out)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		_bar.clicked.emit()


## No tooltip over the portrait while a held card can go on him.
func _get_tooltip(_at_position: Vector2) -> String:
	return "" if light() > 0.0 else tooltip_text


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	return _bar._can_drop_data(at_position, data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_bar._drop_data(at_position, data)
