class_name ArenaLife
extends Control
## What moves in the arena of a final boss: butterflies for the Moth Empress, planet chunks and
## embers for the Worldeater, ghost hands and candles for the Hollow Queen, falling feathers for
## the First Champion. One layer hangs in the sky behind the island (`near` off), one lies over
## the floor but under every unit (`near` on), so nothing ever hides a fighter.
## Positions are pure functions of the time, so they can be tested without drawing.

const SCREEN := Vector2(1280, 720)
const ART := "res://art/battlefields/life/"
const STEP := 0.04 ## Seconds between redraws.
const ARENAS: Array[StringName] = [&"moth_empress", &"worldeater", &"hollow_queen", &"first_champion"]

## Butterflies: the sheet has one per color, side by side.
const BUTTERFLY_COLORS := 4
const BUTTERFLIES_FAR := 12
const BUTTERFLIES_NEAR := 9
## Flowers on the rim where the near butterflies rest, on the screen.
const FLOWERS: Array[Vector2] = [Vector2(410, 156), Vector2(1187, 318), Vector2(698, 580), Vector2(125, 280),
	Vector2(850, 126), Vector2(556, 652), Vector2(877, 498), Vector2(240, 190), Vector2(500, 628)]
const REST_EVERY := 17.0 ## A near butterfly lands once every so many seconds...
const REST_SECONDS := 4.0 ## ...and sits this long...
const LAND_SECONDS := 2.0 ## ...after flying to its flower, and the same back.

const HAND_EVERY := 4.0
const HAND_SECONDS := 3.6
const HANDS := 6 ## One in each ring of the floor picture, in turn.
const HAND_ALPHA := 0.6
const CANDLES: Array[Vector2] = [Vector2(300, 100), Vector2(220, 215), Vector2(1236, 150), Vector2(1200, 90),
	Vector2(1236, 450), Vector2(1180, 680), Vector2(370, 675), Vector2(950, 680)]
## Planet chunks: height, speed, scale and picture (0 or 1).
const ROCKS: Array[Vector4] = [Vector4(110, 9, 2, 0), Vector4(250, 14, 2, 1), Vector4(430, 11, 2, 1),
	Vector4(600, 17, 2, 0), Vector4(170, 6, 1, 1), Vector4(330, 5, 1, 0), Vector4(520, 7, 1, 1)]
const FEATHERS_FAR := 14
const FEATHERS_NEAR := 5
const EMBERS := 26

const EMBER_COLORS: Array[Color] = [Color("ffd070"), Color("ff8a2a"), Color("d8481c")]
const WISP := Color("c070f0")

## Set before adding to the tree.
var arena: StringName = &""
var near: bool = false
var time: float = 0.0
var _wait: float = 0.0
var _art: Dictionary = {} ## Name -> Texture2D; kept here, a texture only used in _draw would be freed.


## The layer of an island, or null when the island is not the arena of a boss.
static func create(island: StringName, in_front: bool) -> ArenaLife:
	if not ARENAS.has(island):
		return null
	var life := ArenaLife.new()
	life.arena = island
	life.near = in_front
	return life


func _ready() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for picture: String in {&"moth_empress": ["butterfly"], &"worldeater": ["rock_a", "rock_b"],
			&"hollow_queen": ["hand", "candle"], &"first_champion": ["feather"]}[arena]:
		_art[picture] = load(ART + picture + ".png")


func _process(delta: float) -> void:
	time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = STEP
		queue_redraw()


func _draw() -> void:
	match arena:
		&"moth_empress":
			for i in BUTTERFLIES_NEAR if near else BUTTERFLIES_FAR:
				_draw_butterfly(i)
		&"worldeater":
			if not near:
				_draw_rocks()
			_draw_embers(EMBERS if not near else EMBERS / 2)
		&"hollow_queen":
			if near:
				_draw_wisps()
				_draw_hand()
			else:
				_draw_candles()
		&"first_champion":
			for i in FEATHERS_NEAR if near else FEATHERS_FAR:
				_draw_feather(i)


## A number from 0 to 1 that is always the same for `index` and `salt`.
static func _pick(index: int, salt: int) -> float:
	return fposmod(sin(float(index) * 127.1 + float(salt) * 311.7) * 43758.5453, 1.0)


## How far a near butterfly is on its flower: 0 = flying, 1 = sitting.
static func resting(index: int, at_time: float) -> float:
	var since := fposmod(at_time + _pick(index, 5) * REST_EVERY, REST_EVERY)
	if since < LAND_SECONDS:
		return smoothstep(0.0, LAND_SECONDS, since)
	return 1.0 - smoothstep(LAND_SECONDS + REST_SECONDS, LAND_SECONDS * 2.0 + REST_SECONDS, since)


## Fluttering in loose loops around an own spot, with small quick hops on top.
static func butterfly_at(index: int, at_time: float, in_front: bool) -> Vector2:
	var salt := 10 if in_front else 0
	var home := Vector2(lerpf(60.0, 1220.0, _pick(index, salt + 1)), lerpf(60.0, 660.0, _pick(index, salt + 2)))
	if in_front:
		home = BoardView.zoomed(FLOWERS[index % FLOWERS.size()]).lerp(Vector2(640, 370), 0.35)
	var pace := lerpf(0.22, 0.42, _pick(index, salt + 3))
	var phase := _pick(index, salt + 4) * TAU
	var at := home + Vector2(
		120.0 * sin(at_time * pace + phase) + 45.0 * sin(at_time * pace * 2.7 + phase * 2.0),
		60.0 * sin(at_time * pace * 1.6 + phase * 3.0) + 14.0 * sin(at_time * 3.1 + phase) + 5.0 * sin(at_time * 9.0 + phase))
	if in_front:
		at = at.lerp(FLOWERS[index % FLOWERS.size()], resting(index, at_time))
	return at


## Half the picture's width at `at_time`: the wings fold and open. Slow while it sits.
static func wing_spread(index: int, at_time: float, rest: float) -> float:
	var beat := absf(cos(at_time * 11.0 + index * 1.7))
	var slow := 0.5 + 0.5 * cos(at_time * 1.8 + index)
	return lerpf(0.25, 1.0, slow if rest >= 1.0 else beat)


func _draw_butterfly(index: int) -> void:
	var sheet: Texture2D = _art["butterfly"]
	var frame := Vector2(sheet.get_width() / float(BUTTERFLY_COLORS), sheet.get_height())
	var at := butterfly_at(index, time, near)
	var ahead := butterfly_at(index, time + 0.3, near) - at
	var rest := resting(index, time) if near else 0.0
	# Far away ones are smaller.
	var grow := 2.0 if near or index % 3 == 0 else 1.0
	var half := frame * grow / 2.0
	half.x *= wing_spread(index, time, rest)
	draw_set_transform(at.snapped(Vector2(2, 2)), clampf(ahead.x * 0.025, -0.9, 0.9), Vector2.ONE)
	draw_texture_rect_region(sheet, Rect2(-half, half * 2.0), Rect2(Vector2(frame.x * (index % BUTTERFLY_COLORS), 0), frame),
		Color(1, 1, 1, 1.0 if grow > 1.0 else 0.8))
	draw_set_transform(Vector2.ZERO)


## The chunks drift past the black sun, over and over.
static func rock_at(index: int, at_time: float) -> Vector2:
	var rock := ROCKS[index]
	var way := SCREEN.x + 320.0
	return Vector2(fposmod(_pick(index, 1) * way + at_time * rock.y, way) - 160.0, rock.x + 8.0 * sin(at_time * 0.5 + index * 2.0))


func _draw_rocks() -> void:
	for i in ROCKS.size():
		var art: Texture2D = _art["rock_a" if ROCKS[i].w == 0.0 else "rock_b"]
		var extent := art.get_size() * ROCKS[i].z
		draw_texture_rect(art, Rect2((rock_at(i, time) - extent / 2.0).snapped(Vector2(2, 2)), extent), false,
			Color.WHITE if ROCKS[i].z > 1.0 else Color(0.62, 0.62, 0.75))


func _draw_embers(count: int) -> void:
	for i in count:
		var speed := lerpf(18.0, 46.0, _pick(i, 2))
		var rise := fposmod(_pick(i, 3) * SCREEN.y + time * speed, SCREEN.y)
		var at := Vector2(_pick(i, 1) * SCREEN.x + 16.0 * sin(time * 0.9 + i), SCREEN.y - rise).snapped(Vector2(2, 2))
		if near and BoardView.point_to_cell(at) == Vector2i(-1, -1):
			continue
		var side := 4.0 if i % 4 == 0 else 2.0
		draw_rect(Rect2(at, Vector2(side, side)), Color(EMBER_COLORS[i % 3], 0.85 * (1.0 - rise / SCREEN.y)))


## Strength of a ghost hand `since` seconds after it started to rise: it fades in, stays, fades out.
static func hand_alpha(since: float) -> float:
	return smoothstep(0.0, 1.2, since) * (1.0 - smoothstep(HAND_SECONDS - 1.2, HAND_SECONDS, since))


## Where hand `index` comes out of the floor: the middle of its ring.
static func hand_at(index: int) -> Vector2:
	var turn := index * TAU / HANDS
	var spot := Vector2(3.5 + 2.7 * sin(turn), 5.0 - 3.8 * cos(turn))
	return BoardView.ORIGIN + Vector2(spot.x - spot.y, spot.x + spot.y) * BoardView.CELL_SIZE / 2.0


## A see-through hand grows out of a ring, waves and sinks back.
func _draw_hand() -> void:
	var art: Texture2D = _art["hand"]
	var since := fposmod(time, HAND_EVERY)
	var at := hand_at(int(time / HAND_EVERY) % HANDS) + Vector2(3.0 * sin(time * 2.6), 0)
	# Only the part above the floor is drawn.
	var out := roundf(art.get_height() * 0.8 * smoothstep(0.0, 1.4, since) * (1.0 - smoothstep(HAND_SECONDS - 1.0, HAND_SECONDS, since)))
	var part := Vector2(art.get_width(), out)
	draw_texture_rect_region(art, Rect2((at - Vector2(part.x, part.y * 2.0)).snapped(Vector2(2, 2)), part * 2.0),
		Rect2(Vector2.ZERO, part), Color(1, 1, 1, HAND_ALPHA * hand_alpha(since)))


func _draw_candles() -> void:
	var art: Texture2D = _art["candle"]
	for i in CANDLES.size():
		var at := CANDLES[i] + Vector2(0, 9.0 * sin(time * 0.7 + i * 1.9))
		var extent := art.get_size() * (2.0 if i % 2 == 0 else 1.0)
		var flicker := 0.5 + 0.2 * sin(time * 7.0 + i * 3.0) + 0.1 * sin(time * 17.0 + i)
		var flame := at - Vector2(0, extent.y * 0.3)
		for ring in 3:
			draw_circle(flame, extent.y * (0.7 - 0.2 * ring), Color(WISP, 0.10 * flicker))
		draw_texture_rect(art, Rect2((at - extent / 2.0).snapped(Vector2(2, 2)), extent), false)


## Violet lights that wander low over the floor.
func _draw_wisps() -> void:
	for i in 9:
		var at := Vector2(640, 380) + Vector2(330.0 * sin(time * 0.13 * (1.0 + _pick(i, 1)) + i * 2.1),
			150.0 * sin(time * 0.17 * (1.0 + _pick(i, 2)) + i * 1.3))
		var strength := 0.35 + 0.3 * sin(time * 1.4 + i)
		draw_circle(at, 9.0, Color(WISP, 0.12 * strength))
		draw_rect(Rect2(at.snapped(Vector2(2, 2)) - Vector2(2, 2), Vector2(4, 4)), Color(WISP, strength))


## Feathers fall slowly and swing from side to side.
static func feather_at(index: int, at_time: float, in_front: bool) -> Vector2:
	var salt := 10 if in_front else 0
	var way := SCREEN.y + 120.0
	var fall := fposmod(_pick(index, salt + 1) * way + at_time * lerpf(22.0, 40.0, _pick(index, salt + 2)), way) - 60.0
	return Vector2(lerpf(40.0, 1240.0, _pick(index, salt + 3)) + 46.0 * sin(at_time * 0.9 + index * 2.4), fall)


func _draw_feather(index: int) -> void:
	var art: Texture2D = _art["feather"]
	var at := feather_at(index, time, near)
	var extent := art.get_size() * (2.0 if near or index % 3 == 0 else 1.0)
	draw_set_transform(at.snapped(Vector2(2, 2)), 0.7 * cos(time * 0.9 + index * 2.4), Vector2.ONE)
	draw_texture_rect(art, Rect2(-extent / 2.0, extent), false, Color(1, 1, 1, 0.9))
	draw_set_transform(Vector2.ZERO)
