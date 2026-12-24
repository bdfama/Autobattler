class_name ShotFx
extends Node2D
## The projectile of one ranged basic attack: it leaves the shooter, follows its target and calls
## back when it lands. Pictures in art/fx/shots/ all point to the right. Make it a child of
## BattleFx, whose children hold back the Victory screen until they are gone.

const DIR := "res://art/fx/shots/"
## Units with a projectile of their own; all others get the arrow or orb of their element.
const OWN: Dictionary[StringName, String] = {
	&"bog_witch": "poison_glob",
	&"hollow_queen": "dark_crescent",
	&"prismroot": "prism",
	&"railthorn": "thorn_seed",
	&"razor_dronekeeper": "drone_disc",
	&"storm_harpy": "storm_feather",
	&"sunlance": "sun_beam",
	&"tide_leviathan": "water_drill",
	&"void_lich": "skull",
	&"worldeater": "meteor",
}
## A Player who fights without heroes.
const PLAYER_SHOTS: Dictionary[StringName, String] = {&"mage": "dark_orb", &"warrior": "fire_orb"}
const ELEMENT_NAMES: Dictionary[CardData.Element, String] = {
	CardData.Element.WATER: "water", CardData.Element.EARTH: "earth", CardData.Element.FIRE: "fire",
	CardData.Element.DARK: "dark", CardData.Element.LIGHT: "light", CardData.Element.LIGHTNING: "lightning",
}
const NEUTRAL_SHOT := "steel_bolt"
const SPINNING: Array[String] = ["drone_disc"]
const PIXEL_SIZE := 1.5 ## Screen pixels per art pixel.
const SPEED := 850.0 ## Pixels per second at 1x.
const MIN_TIME := 0.18
const MAX_TIME := 0.42
const ARC := 0.1 ## Height of the curve as a share of the distance.
const MUZZLE := 26.0 ## How far in front of the shooter's middle it starts.
const CHEST := 20.0 ## A shot leaves a unit this far below the middle of its token.
const TRAIL := 0.22 ## Length of the trail as a share of the way.
const TRAIL_POINTS := 6
const TRAIL_FADE := 0.15 ## Seconds after landing.

var _from: Vector2
var _to: Vector2
var _aim: Callable
var _land: Callable
var _time: float = 0.0
var _delay: float = 0.0
var _duration: float = 0.0
var _color: Color
var _spin: bool = false
var _body: Sprite2D
var _trail: Line2D
var _landed: bool = false


## The picture (a file in DIR without .png) for the basic attack of `data`.
static func picture_of(data: UnitData, element: CardData.Element) -> String:
	if OWN.has(data.id):
		return OWN[data.id]
	if not ELEMENT_NAMES.has(element):
		return NEUTRAL_SHOT
	return ELEMENT_NAMES[element] + ("_arrow" if data.unit_class == UnitData.UnitClass.RANGER else "_orb")


## `aim` gives the place of the target (it may walk on); `land` is called once on arrival.
## `delay` is the wind-up of the shooter. Both times shrink with `speed`.
func setup(picture: String, color: Color, from: Vector2, aim: Callable, land: Callable,
		size: float = 1.0, delay: float = 0.0, speed: float = 1.0) -> ShotFx:
	_aim = aim
	_land = land
	_color = color
	_to = aim.call()
	_from = from + (_to - from).limit_length(MUZZLE * size)
	_spin = picture in SPINNING
	_delay = delay / maxf(speed, 0.01)
	_duration = clampf(_from.distance_to(_to) / SPEED, MIN_TIME, MAX_TIME) / maxf(speed, 0.01)
	_body = Sprite2D.new()
	_body.texture = load(DIR + picture + ".png")
	_body.scale = Vector2.ONE * PIXEL_SIZE * size
	_trail = _new_trail(size)
	add_child(_trail)
	add_child(_body)
	position = _from
	visible = false
	return self


## Seconds until it lands.
func time_left() -> float:
	return maxf(_delay + _duration - _time, 0.0)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	if _landed:
		_trail.modulate.a = maxf(1.0 - _time / TRAIL_FADE, 0.0)
		if _time >= TRAIL_FADE:
			queue_free()
		return
	if _time < _delay:
		return
	visible = true
	_to = _aim.call()
	var share := clampf((_time - _delay) / _duration, 0.0, 1.0)
	position = _place(share)
	for i in TRAIL_POINTS:
		var back := TRAIL * (1.0 - float(i) / (TRAIL_POINTS - 1))
		_trail.set_point_position(i, _place(maxf(share - back, 0.0)) - position)
	if _spin:
		_body.rotation += delta * 25.0
	else:
		_body.rotation = (_place(share + 0.02) - _place(share - 0.02)).angle()
		_body.flip_v = absf(_body.rotation) > PI / 2.0 # Never upside down when it flies to the left.
	if share >= 1.0:
		_arrive()


func _place(share: float) -> Vector2:
	var height := _from.distance_to(_to) * ARC
	return _from.lerp(_to, share) - Vector2(0, height * 4.0 * share * (1.0 - share))


func _arrive() -> void:
	_landed = true
	_time = 0.0
	_body.visible = false
	var fx := get_parent() as BattleFx
	if fx != null:
		fx.shot_hit(position, _color)
	_land.call()


## A streak of light that gets thinner and fainter towards its tail.
func _new_trail(size: float) -> Line2D:
	var line := Line2D.new()
	for i in TRAIL_POINTS:
		line.add_point(Vector2.ZERO)
	line.width = 12.0 * size
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 0.1))
	taper.add_point(Vector2(1.0, 1.0))
	line.width_curve = taper
	var fade := Gradient.new()
	fade.set_color(0, Color(_color, 0.0))
	fade.set_color(1, Color(_color.lightened(0.3), 0.75))
	line.gradient = fade
	return line
