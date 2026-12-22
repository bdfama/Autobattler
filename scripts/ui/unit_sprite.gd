class_name UnitSprite
extends Control
## The body picture of a unit with art in art/units/<name>/: one picture per direction
## (<direction>.png) and optional attack.png / cast.png / walk.png sheets (a row per direction in
## the order of DIRECTIONS, FRAMES columns, cells centered on the picture). The same set in
## level2/ - level4/ (higher levels) or hybrid/ (merged) is another look. Any file may be missing.
## The control covers the direction picture; animation cells stick out evenly around it.

## Clockwise on screen, also the row order of the sheets.
const DIRECTIONS: Array[String] = ["south", "south-east", "east", "north-east", "north",
	"north-west", "west", "south-west"]
const FRAMES := 8
const WIND_UP_FRAMES := 4
const WIND_UP_TIME := 0.03
const FRAME_TIME := 0.05
const WALK_FRAME_TIME := 0.07
const HYBRID_DIR := "hybrid"
const LEVEL_DIR := "level%d"
const PORTRAIT_FILE := "portrait.png"

var direction: String = "south"
## Screen pixels per art pixel.
var factor: float = 2.0:
	set(value):
		factor = value
		_refresh()
## The running animation (&"attack", &"cast" or the looping &"walk"), or empty.
var animation: StringName = &""
var _art: Texture2D
var _base_dir: String
var _dir: String
var _default_direction: String
var _rect: TextureRect
var _sheet: Texture2D
var _frame: int = 0
var _time: float = 0.0
var _speed: float = 1.0
## Walk again when the attack or cast is over.
var _walk_next: bool = false


## The direction on screen from one board cell to another. The iso board squashes the
## view, so the angle is taken before the squash: (1, 1) is south, (1, -1) east.
static func direction_for(from: Vector2i, to: Vector2i) -> String:
	var delta := to - from
	var angle := atan2(delta.x + delta.y, delta.x - delta.y)
	var octant := posmod(roundi(angle / (PI / 4.0)), 8) # 0 = east, clockwise.
	# Octants go east, south-east, south; the rows go south, south-east, east.
	return DIRECTIONS[posmod(2 - octant, 8)]


## The folder of a unit's look: hybrid/ for a hybrid that has one, else the highest levelN/
## up to its level, else the unit's own folder.
static func look_dir(base_dir: String, level: int, hybrid: bool) -> String:
	if hybrid and _has_pictures(base_dir.path_join(HYBRID_DIR)):
		return base_dir.path_join(HYBRID_DIR)
	for n in range(level, 1, -1):
		if _has_pictures(base_dir.path_join(LEVEL_DIR % n)):
			return base_dir.path_join(LEVEL_DIR % n)
	return base_dir


## The version of a still picture in the unit's look, else the picture itself.
static func look_art(art: Texture2D, level: int, hybrid: bool) -> Texture2D:
	if art == null or art.resource_path == "":
		return art
	return _in_dir(look_dir(art.resource_path.get_base_dir(), level, hybrid), art)


## portrait.png next to the unit's art, or null.
static func portrait_of(art: Texture2D) -> Texture2D:
	if art == null or art.resource_path == "":
		return null
	var path := art.resource_path.get_base_dir().path_join(PORTRAIT_FILE)
	return load(path) if ResourceLoader.exists(path) else null


static func _in_dir(dir: String, art: Texture2D) -> Texture2D:
	var path := dir.path_join(art.resource_path.get_file())
	return load(path) if ResourceLoader.exists(path) else art


## Whether the folder of this picture holds direction pictures.
static func has_directions(art: Texture2D) -> bool:
	return art != null and art.resource_path != "" and _has_pictures(art.resource_path.get_base_dir())


static func _has_pictures(dir: String) -> bool:
	return DIRECTIONS.any(func(d: String) -> bool: return ResourceLoader.exists(dir.path_join(d + ".png")))


func setup(art: Texture2D, default_direction: String) -> UnitSprite:
	_art = art
	_base_dir = art.resource_path.get_base_dir()
	_dir = _base_dir
	_default_direction = default_direction
	direction = default_direction
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect = TextureRect.new()
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_refresh()
	return self


## Switches to the look of this level, or the merged look.
func set_look(level: int, hybrid: bool) -> void:
	_dir = look_dir(_base_dir, level, hybrid)
	_walk_next = false
	_stop()


## The picture of the default facing; the placement on the board is based on it.
func default_picture() -> Texture2D:
	return _picture(_default_direction)


## The picture of the current facing.
func picture() -> Texture2D:
	return _picture(direction)


## The texture on screen right now: the picture or an animation cell.
func shown_texture() -> Texture2D:
	return _rect.texture


func has_sheet(anim: StringName) -> bool:
	return ResourceLoader.exists(_dir.path_join("%s.png" % anim))


func face(new_direction: String) -> void:
	direction = new_direction
	_refresh()


## Plays a sheet once. An attack restarts an attack but never cuts off a cast.
func play(anim: StringName, speed: float = 1.0) -> void:
	if not has_sheet(anim) or (anim == &"attack" and animation == &"cast"):
		return
	_walk_next = false
	_speed = maxf(speed, 0.01)
	_begin(anim)


## Loops the walk sheet. Walking on keeps the frame count; during an attack or cast the walk
## starts when that is over.
func start_walk(speed: float = 1.0) -> void:
	if not has_sheet(&"walk"):
		return
	if animation == &"attack" or animation == &"cast":
		_walk_next = true
		return
	_speed = maxf(speed, 0.01)
	if animation != &"walk":
		_begin(&"walk")


func stop_walk() -> void:
	_walk_next = false
	if animation == &"walk":
		_stop()


func advance(delta: float) -> void:
	if animation == &"":
		return
	_time += delta
	while _time >= _frame_time():
		_time -= _frame_time()
		_frame += 1
		if _frame >= FRAMES:
			if animation == &"walk":
				_frame = 0
				continue
			_stop()
			if _walk_next:
				_walk_next = false
				start_walk(_speed)
			return
	_refresh()


func _process(delta: float) -> void:
	advance(delta)


func _frame_time() -> float:
	if animation == &"walk":
		return WALK_FRAME_TIME / _speed
	return (WIND_UP_TIME if _frame < WIND_UP_FRAMES else FRAME_TIME) / _speed


func _begin(anim: StringName) -> void:
	_sheet = load(_dir.path_join("%s.png" % anim))
	animation = anim
	_frame = 0
	_time = 0.0
	_refresh()


func _stop() -> void:
	animation = &""
	_sheet = null
	_refresh()


func _picture(wanted: String) -> Texture2D:
	for name: String in [wanted, _default_direction]:
		var path := _dir.path_join(name + ".png")
		if ResourceLoader.exists(path):
			return load(path)
	return _in_dir(_dir, _art)


func _refresh() -> void:
	if _rect == null:
		return
	var still := picture()
	size = still.get_size() * factor
	if animation == &"":
		_rect.texture = still
		_rect.size = size
		_rect.position = Vector2.ZERO
		return
	var cell := Vector2(_sheet.get_width() / float(FRAMES), _sheet.get_height() / float(DIRECTIONS.size()))
	var atlas := AtlasTexture.new()
	atlas.atlas = _sheet
	atlas.region = Rect2(Vector2(_frame, DIRECTIONS.find(direction)) * cell, cell)
	_rect.texture = atlas
	_rect.size = cell * factor
	_rect.position = (size - _rect.size) / 2.0
