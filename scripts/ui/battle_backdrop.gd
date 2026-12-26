class_name BattleBackdrop
extends Control
## The sky behind the floating island: the painted clouds of the world, darkened, and
## drifting motes. Some islands have their own sky: storm with distant lightning, light with HaloWisp
## floating around, water, and the arena of every final boss (`ArenaLife` moves in it). Redrawn a few times per second.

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

## HaloWisp, the mascot, floats around the Light sky: a walk sheet of 8 directions (rows,
## UnitSprite.DIRECTIONS) x 8 frames, drawn at 2x.
const WISP_SHEET := "res://art/units/halowisp/walk.png"
const WISP_FRAMES := 8
const WISP_FPS := 8.0
const WISP_STEP := 0.04 ## Redraws more often, so it floats smoothly.
## Seconds of its wide swing over the sky, and of the smaller turns on top.
const WISP_SWING := 47.0
const WISP_SWAY := 19.0
const WISP_RISE := 23.0
const WISP_BOB := 2.6

## Set before adding to the tree: the island of the fight.
var island: StringName = &""
var _time: float = 0.0
var _sky: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _wisp: Texture2D
var _wait: float = 0.0
var _motes: Array[Vector3] = [] ## x, y, speed


func _ready() -> void:
	_sky = load(WorldInfo.ART + "sky_%s.png" % sky_name(island, RunState.act if RunState.active else 1))
	if island == &"light":
		_wisp = load(WISP_SHEET)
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
	return family if WorldInfo.WORLD_ELEMENT.has(family) else WorldInfo.world_of(act)


func _process(delta: float) -> void:
	_time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = STEP if _wisp == null else WISP_STEP
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, SCREEN), false)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(TOP, LIGHT_SHADE if island == &"light" or ArenaLife.ARENAS.has(island) else SHADE))
	if island == &"storm":
		_draw_bolt()
	if _wisp != null and not (RunState.active and RunState.tutorial.on): # There he is the guide.
		_draw_wisp()
	for i in _motes.size():
		var mote := _motes[i]
		var at := Vector2(mote.x, fposmod(mote.y - _time * mote.z, SCREEN.y)).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else Color("f0cf8e")
		color.a = 0.25 + 0.35 * absf(sin(_time * 0.8 + i))
		draw_rect(Rect2(at, Vector2(2, 2)), color)


## Where the middle of HaloWisp is after `time` seconds: a calm swing over the sky above the
## island, between the Mult view and the right hand corner, rising over the island's far tip.
static func wisp_at(time: float) -> Vector2:
	var x := 630.0 - 340.0 * cos(time * TAU / WISP_SWING) + 45.0 * sin(time * TAU / WISP_SWAY)
	var over_tip := exp(-pow((x - BoardView.cell_top(Vector2i.ZERO).x) / 230.0, 2.0))
	var y := 162.0 + 12.0 * sin(time * TAU / WISP_RISE) + 5.0 * sin(time * TAU / WISP_BOB) - 60.0 * over_tip
	return Vector2(x, y)


## The sheet row for the way it goes (it looks at you when it hardly moves).
static func wisp_facing(time: float) -> String:
	var way := wisp_at(time + 0.3) - wisp_at(time - 0.3)
	if way.length() < 6.0:
		return "south"
	# Bobbing does not turn it up or down: the sideways flight counts most.
	var angle := Vector2(way.x, way.y * 0.4).angle()
	return UnitSprite.DIRECTIONS[posmod(roundi((PI / 2.0 - angle) / (PI / 4.0)), 8)]


## Behind the island, so it never hides a fighter.
func _draw_wisp() -> void:
	var frame := Vector2(_wisp.get_width() / float(WISP_FRAMES), _wisp.get_height() / float(UnitSprite.DIRECTIONS.size()))
	var row := UnitSprite.DIRECTIONS.find(wisp_facing(_time))
	var region := Rect2(Vector2(int(_time * WISP_FPS) % WISP_FRAMES, row) * frame, frame)
	draw_texture_rect_region(_wisp, Rect2((wisp_at(_time) - frame).snapped(Vector2(2, 2)), frame * 2.0), region)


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
