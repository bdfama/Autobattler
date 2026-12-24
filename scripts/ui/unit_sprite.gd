class_name UnitSprite
extends Control
## The body picture of a unit with art in art/units/<name>/: one picture per direction
## (<direction>.png) and optional attack.png / cast.png / walk.png sheets (a row per direction in
## the order of DIRECTIONS, FRAMES columns, cells centered on the picture). The same set in
## level2/ - level4/ (higher levels), hybrid/ (merged) or hybrid/<hero id>/ (merged with that hero)
## is another look. Any file may be missing.
## A folder whose only direction picture is south-west.png is single-facing: that picture and its
## one-row sheets serve every direction, mirrored for the eastern ones. An idle.png loops while
## nothing else plays; hurt.png plays on a heavy hit (hurt()).
## The control covers the direction picture; animation cells stick out evenly around it.

## Clockwise on screen, also the row order of the sheets.
const DIRECTIONS: Array[String] = ["south", "south-east", "east", "north-east", "north",
	"north-west", "west", "south-west"]
const FRAMES := 8
const WIND_UP_FRAMES := 4
const WIND_UP_TIME := 0.03
const FRAME_TIME := 0.05
const WALK_FRAME_TIME := 0.07
const IDLE_FRAME_TIME := 0.14
## Seconds from one hurt animation to the next.
const HURT_PAUSE := 1.5
const SINGLE_FACING := "south-west"
const MIRRORED: Array[String] = ["east", "south-east", "north-east"]
const HYBRID_DIR := "hybrid"
const LEVEL_DIR := "level%d"
const PORTRAIT_FILE := "portrait.png"

var direction: String = "south"
## Screen pixels per art pixel.
var factor: float = 2.0:
	set(value):
		factor = value
		_refresh()
## The art column (x) a mirrored picture turns around, so the feet stay put; negative: the middle.
var mirror_axis: float = -1.0:
	set(value):
		mirror_axis = value
		_refresh()
## The running animation (&"attack", &"cast", &"hurt" or the looping &"walk" and &"idle"), or empty.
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
var _hurt_wait: float = 0.0
## Flipped copies for drawers that take a texture.
static var _flipped: Dictionary = {} ## Texture2D -> Texture2D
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


## The merged look of a hero, for the functions below: "" when not merged, else "hybrid/<unit id of
## the hero it merged with>" (or "hybrid"). Units without that folder show hybrid/ itself.
static func merged_look(hero: CardInstance) -> String:
	if hero == null or hero.origin != CardInstance.Origin.HYBRID:
		return ""
	if hero.part == null or hero.part.unit == null:
		return HYBRID_DIR
	return HYBRID_DIR.path_join(hero.part.unit.id)


## The folder of a unit's look: the one of `merged` (see merged_look()) or hybrid/ for a hybrid that
## has one, else the highest levelN/ up to its level, else the unit's own folder.
static func look_dir(base_dir: String, level: int, merged: String) -> String:
	if merged != "":
		for dir: String in [base_dir.path_join(merged), base_dir.path_join(HYBRID_DIR)]:
			if _has_pictures(dir):
				return dir
	for n in range(level, 1, -1):
		if _has_pictures(base_dir.path_join(LEVEL_DIR % n)):
			return base_dir.path_join(LEVEL_DIR % n)
	return base_dir


## The version of a still picture in the unit's look, else the picture itself.
static func look_art(art: Texture2D, level: int, merged: String) -> Texture2D:
	if art == null or art.resource_path == "":
		return art
	return _in_dir(look_dir(art.resource_path.get_base_dir(), level, merged), art)


## portrait.png next to the unit's art (a merged hero's own one first), or null.
static func portrait_of(art: Texture2D, merged: String = "") -> Texture2D:
	if art == null or art.resource_path == "":
		return null
	var dir := art.resource_path.get_base_dir()
	if merged != "":
		for look: String in [merged, HYBRID_DIR]:
			var own := dir.path_join(look).path_join(PORTRAIT_FILE)
			if ResourceLoader.exists(own):
				return load(own)
	var path := dir.path_join(PORTRAIT_FILE)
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
	_stop()
	return self


## Switches to the look of this level, or the merged look.
func set_look(level: int, merged: String) -> void:
	_dir = look_dir(_base_dir, level, merged)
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


## Where the shown texture is, in this control's coordinates.
func shown_rect() -> Rect2:
	return Rect2(_rect.position, _rect.size)


## Whether the picture is shown flipped (a single-facing unit looking east).
func is_mirrored() -> bool:
	return direction in MIRRORED and is_single_facing(_dir)


## The still picture of the current facing as it looks on screen, for drawn copies.
func mirrored_picture() -> Texture2D:
	var still := picture()
	if not _flipped.has(still):
		var image := still.get_image()
		image.flip_x()
		_flipped[still] = ImageTexture.create_from_image(image)
	return _flipped[still]


func has_sheet(anim: StringName) -> bool:
	return ResourceLoader.exists(_dir.path_join("%s.png" % anim))


func face(new_direction: String) -> void:
	direction = new_direction
	_refresh()


## A heavy hit: plays hurt.png, never over an attack or cast and not again within HURT_PAUSE.
func hurt(speed: float = 1.0) -> void:
	if _hurt_wait > 0.0 or animation == &"attack" or animation == &"cast" or not has_sheet(&"hurt"):
		return
	_hurt_wait = HURT_PAUSE
	var walking := animation == &"walk"
	play(&"hurt", speed)
	_walk_next = walking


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
	if animation == &"attack" or animation == &"cast" or animation == &"hurt":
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
	_hurt_wait = maxf(_hurt_wait - delta, 0.0)
	if animation == &"":
		return
	var before := _frame
	_time += delta
	while _time >= _frame_time():
		_time -= _frame_time()
		_frame += 1
		if _frame >= FRAMES:
			if animation == &"walk" or animation == &"idle":
				_frame = 0
				continue
			_stop()
			if _walk_next:
				_walk_next = false
				start_walk(_speed)
			return
	if _frame != before:
		_refresh()


func _process(delta: float) -> void:
	advance(delta)


func _frame_time() -> float:
	if animation == &"idle":
		return IDLE_FRAME_TIME
	if animation == &"walk":
		return WALK_FRAME_TIME / _speed
	return (WIND_UP_TIME if _frame < WIND_UP_FRAMES else FRAME_TIME) / _speed


func _begin(anim: StringName) -> void:
	_sheet = load(_dir.path_join("%s.png" % anim))
	animation = anim
	_frame = 0
	_time = 0.0
	_refresh()


## Back to rest: the idle loop if there is one, else the still picture.
func _stop() -> void:
	if has_sheet(&"idle"):
		_begin(&"idle")
		return
	animation = &""
	_sheet = null
	_refresh()


func _picture(wanted: String) -> Texture2D:
	for name: String in [wanted, _default_direction, SINGLE_FACING]:
		var path := _dir.path_join(name + ".png")
		if ResourceLoader.exists(path):
			return load(path)
	return _in_dir(_dir, _art)


## Whether a folder holds only the one picture that serves every direction.
static func is_single_facing(dir: String) -> bool:
	return ResourceLoader.exists(dir.path_join(SINGLE_FACING + ".png")) and DIRECTIONS.all(
		func(d: String) -> bool: return d == SINGLE_FACING or not ResourceLoader.exists(dir.path_join(d + ".png")))


func _refresh() -> void:
	if _rect == null:
		return
	var still := picture()
	size = still.get_size() * factor
	var mirrored := is_mirrored()
	_rect.flip_h = mirrored
	var shift := Vector2.ZERO
	if mirrored and mirror_axis >= 0.0:
		shift.x = (2.0 * mirror_axis - still.get_width()) * factor
	if animation == &"":
		_rect.texture = still
		_rect.size = size
		_rect.position = shift
		return
	var rows := 1 if _sheet.get_height() * FRAMES == _sheet.get_width() else DIRECTIONS.size()
	var row := 0 if rows == 1 else DIRECTIONS.find(direction)
	var cell := Vector2(_sheet.get_width() / float(FRAMES), _sheet.get_height() / float(rows))
	var atlas := AtlasTexture.new()
	atlas.atlas = _sheet
	atlas.region = Rect2(Vector2(_frame, row) * cell, cell)
	_rect.texture = atlas
	_rect.size = cell * factor
	_rect.position = (size - _rect.size) / 2.0 + shift
