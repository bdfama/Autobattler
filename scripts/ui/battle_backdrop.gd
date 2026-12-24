class_name BattleBackdrop
extends Control
## The sky behind the floating island: the painted clouds of the world, darkened, and
## drifting motes. Some islands have their own sky: storm with distant lightning, light with angels
## that fly past, water, and the arena of every final boss (`ArenaLife` moves in it). Redrawn a few times per second.

const SCREEN := Vector2(1280, 720)
const TOP := Color("0f1c1e")
const STEP := 0.1
const SHADE := 0.55 ## Keeps the clouds behind the island and the texts.
const LIGHT_SHADE := 0.3 ## The Light Arena floats in bright clouds, a boss arena shows its own sky.
## Islands with an own sky (art/map/sky_<name>.png); the others: `sky_name`.
const OWN_SKIES: Array[StringName] = [&"storm", &"light", &"water",
	&"moth_empress", &"worldeater", &"hollow_queen", &"first_champion"]

## A distant bolt every so many seconds, for this long. Kept faint: no bright full-screen flashes.
const BOLT_EVERY := 6.0
const BOLT_SECONDS := 0.4
const BOLT := Color("8ff2e4")

## An angel crosses the sky every so many seconds, from the left and the right in turn.
const ANGEL_EVERY := 16.0
const ANGEL_FIRST := 3.0 ## Seconds before the first one.
const ANGEL_SPEED := 95.0
const ANGEL_FRAMES := 8
const ANGEL_FPS := 9.0
const ANGEL_STEP := 0.04 ## Redraws more often, so the flight is smooth.

## Set before adding to the tree: the island of the fight.
var island: StringName = &""
var _time: float = 0.0
var _sky: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _angel: Texture2D ## Flies to the right; ANGEL_FRAMES frames side by side.
var _wait: float = 0.0
var _motes: Array[Vector3] = [] ## x, y, speed


func _ready() -> void:
	_sky = load(RouteMinimap.ART + "sky_%s.png" % sky_name(island, RunState.act if RunState.active else 1))
	if island == &"light":
		_angel = load("res://art/battlefields/angel.png")
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		_motes.append(Vector3(rng.randf() * SCREEN.x, rng.randf() * SCREEN.y, rng.randf_range(2.0, 9.0)))
	var life := ArenaLife.create(island, false)
	if life != null:
		add_child(life)


## The sky an island floats in: its own, that of the world its art belongs to, or else that of
## the current world (the ice island).
static func sky_name(of_island: StringName, act: int) -> String:
	if OWN_SKIES.has(of_island):
		return of_island
	var family := String(of_island).get_slice("_", 0)
	return family if RouteMinimap.WORLD_ELEMENT.has(family) else RouteMinimap.world_of(act)


func _process(delta: float) -> void:
	_time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = STEP if _angel == null else ANGEL_STEP
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, SCREEN), false)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(TOP, LIGHT_SHADE if island == &"light" or ArenaLife.ARENAS.has(island) else SHADE))
	if island == &"storm":
		_draw_bolt()
	if _angel != null:
		_draw_angel()
	for i in _motes.size():
		var mote := _motes[i]
		var at := Vector2(mote.x, fposmod(mote.y - _time * mote.z, SCREEN.y)).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else Color("f0cf8e")
		color.a = 0.25 + 0.35 * absf(sin(_time * 0.8 + i))
		draw_rect(Rect2(at, Vector2(2, 2)), color)


## Where the angel is after `time` seconds, or Vector2.INF while none is in sight.
static func angel_at(time: float) -> Vector2:
	if time < ANGEL_FIRST:
		return Vector2.INF
	var since := fposmod(time - ANGEL_FIRST, ANGEL_EVERY)
	var turn := int((time - ANGEL_FIRST) / ANGEL_EVERY)
	var way := -100.0 + since * ANGEL_SPEED
	if way > SCREEN.x + 100.0:
		return Vector2.INF
	var height: float = [120.0, 210.0, 70.0, 160.0][turn % 4]
	return Vector2(way if turn % 2 == 0 else SCREEN.x - way, height + 18.0 * sin(since * 1.1))


## Behind the island, so it never hides a fighter.
func _draw_angel() -> void:
	var at := angel_at(_time)
	if at == Vector2.INF:
		return
	var frame := Vector2(_angel.get_width() / float(ANGEL_FRAMES), _angel.get_height())
	var to_left := int((_time - ANGEL_FIRST) / ANGEL_EVERY) % 2 == 1
	var target := Rect2((at - frame).snapped(Vector2(2, 2)), frame * 2.0)
	if to_left:
		target.size.x = -target.size.x # A negative size mirrors the picture.
	draw_texture_rect_region(_angel, target, Rect2(Vector2(frame.x * (int(_time * ANGEL_FPS) % ANGEL_FRAMES), 0), frame))


## One forked bolt beside the island, left and right in turn, that fades out.
func _draw_bolt() -> void:
	var since := fposmod(_time, BOLT_EVERY)
	if since > BOLT_SECONDS:
		return
	var turn := int(_time / BOLT_EVERY)
	var rng := RandomNumberGenerator.new()
	rng.seed = turn + 1
	var strength := 1.0 - since / BOLT_SECONDS
	var at := Vector2(rng.randf_range(40.0, 300.0) if turn % 2 == 0 else rng.randf_range(1000.0, 1240.0), 0.0)
	var points := PackedVector2Array([at])
	while at.y < 400.0:
		at += Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(24.0, 48.0))
		points.append(at.snapped(Vector2(2, 2)))
	var fork := PackedVector2Array([points[4]])
	for i in 3:
		fork.append((fork[i] + Vector2(rng.randf_range(10.0, 34.0) * (1.0 if turn % 2 == 0 else -1.0), 26.0)).snapped(Vector2(2, 2)))
	for line in [points, fork]:
		draw_polyline(line, Color(BOLT, 0.18 * strength), 10.0)
		draw_polyline(line, Color(BOLT, 0.75 * strength), 2.0)
