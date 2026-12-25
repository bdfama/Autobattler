class_name DangerView
extends Control
## The Player in danger (MarkRules), drawn over the board: a badge and a calm arrow for every marked enemy
## whose plan hits You this turn, the line over your plate with what You are about to lose (and its part of
## the HP drop, YouBar), and a slow red pulse along the screen edges while You are low. Does nothing in a
## fight without marks. All dummies, drawn in code.

const LOW_SHARE := 0.3 ## Below this share of your HP the edges pulse.
const LINE_AT := Vector2(128, 534) ## Right of your figure, over the chips of the plate.
const LINE_HEIGHT := 22.0
const BADGE_HEIGHT := 17.0
const FONT_SIZE := 15
const EDGE := 56.0
const PULSE_SECONDS := 2.2
const RED := Color("d23b3b")

var _bar: YouBar
var _tokens: Dictionary
var _hint: Label
var _hint_home: float
var _point: Callable ## unit id -> screen point
var _arrows: IntentLines
var _marked: Array[String] = []
var _player: String = ""
var _line: String = ""
var _deadly: bool = false
var _low: bool = false
var _time: float = 0.0


## `tokens` is the screen's unit id -> UnitToken; `hint` makes room for the line.
func setup(bar: YouBar, tokens: Dictionary, hint: Label, point: Callable) -> DangerView:
	name = "Danger"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar = bar
	_tokens = tokens
	_hint = hint
	_hint_home = hint.position.y
	_point = point
	_arrows = IntentLines.new()
	_arrows.name = "MarkArrows"
	add_child(_arrows)
	return self


## Marked, and its plan (EnemyPlans.of) really reaches You this turn.
static func hits_you(sim: BattleSim, unit: BattleUnit, plan: Dictionary) -> bool:
	if sim.marks == null or plan.is_empty() or not sim.marks.goes_for_you(unit):
		return false
	if plan["target"] == sim.commander and plan["hits"] > 0:
		return true
	return plan["skills"].any(func(skill: Dictionary) -> bool:
		return skill["targets"].any(func(entry: Dictionary) -> bool: return entry["unit"] == sim.commander))


## `plans` as EnemyPlans.all(), empty while the turn runs.
func update(sim: BattleSim, plans: Dictionary) -> void:
	if sim.marks == null or sim.finished or not sim.commander.is_alive():
		clear()
		return
	var you := sim.commander
	_player = PlayerClassData.you_name()
	_low = you.hp < you.max_hp * LOW_SHARE
	_marked.clear()
	_line = ""
	_deadly = false
	var losing := 0
	if not plans.is_empty():
		for unit in sim.living(BattleSim.Team.ENEMY):
			if hits_you(sim, unit, plans.get(unit.id, {})):
				_marked.append(unit.id)
		var coming := EnemyPlans.on_you(plans, sim)
		var count: int = coming["attackers"]
		if count > 0:
			_deadly = coming["deadly"]
			losing = PlayerHp.to_hp(you.hp) - PlayerHp.to_hp(maxi(you.hp - coming["loss"], 0))
			_line = "%s dies this turn!" % _player if _deadly else "%d %s %s %s: %s" % [count,
				"enemy" if count == 1 else "enemies", "attacks" if count == 1 else "attack", _player,
				"-%s" % UiKit.number(losing) if losing > 0 else "blocked"]
	_bar.show_danger(losing)
	_hint.position.y = _hint_home - (LINE_HEIGHT if _line != "" else 0.0)
	_place()


func clear() -> void:
	_marked.clear()
	_line = ""
	_deadly = false
	_low = false
	if _bar != null:
		_bar.show_danger(0)
		_hint.position.y = _hint_home
		_place()


func line() -> String:
	return _line


## Ids of the enemies with a badge and an arrow.
func marked() -> Array[String]:
	return _marked


func edge_on() -> bool:
	return _low


func arrows() -> Array[Dictionary]:
	return _arrows.arrows


func _process(delta: float) -> void:
	_time += delta
	_place() # Tokens may still be gliding.


func _place() -> void:
	var list: Array[Dictionary] = []
	for id in _marked:
		list.append({"from": _point.call(id), "to": _point.call("player"), "skill": false, "calm": true})
	_arrows.show_arrows(list)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 - 0.5 * cos(_time * TAU / PULSE_SECONDS)
	if _low:
		_draw_edge(0.4 + 0.4 * pulse)
	for id in _marked:
		_draw_badge(id)
	if _line != "":
		var width := _width(_line) + 16.0
		var box := Rect2(LINE_AT, Vector2(width, LINE_HEIGHT))
		draw_rect(box, RED.darkened(0.35 - 0.3 * pulse) if _deadly else Color(0.16, 0.02, 0.03, 0.92))
		draw_rect(box.grow(-0.5), Color("ffb0a0") if _deadly else RED, false, 2.0 if _deadly else 1.0)
		_text(LINE_AT + Vector2(8, 16), _line, Color.WHITE)


## Above what the enemy announces.
func _draw_badge(id: String) -> void:
	var token: UnitToken = _tokens.get(id)
	if token == null:
		return
	var tag := token.find_child("Intent", true, false) as Control
	var top: Vector2 = tag.global_position + Vector2(tag.size.x / 2.0, 0) if tag != null and tag.visible \
		else (_point.call(id) as Vector2) + Vector2(0, -40)
	var width := _width(_player) + 12.0
	var box := Rect2(Vector2(roundf(top.x - width / 2.0), maxf(top.y - BADGE_HEIGHT - 1.0, UiKit.HEADER_HEIGHT)),
		Vector2(width, BADGE_HEIGHT))
	draw_rect(box, RED.darkened(0.2))
	draw_rect(box.grow(-0.5), Color("ffb0a0"), false, 1.0)
	_text(box.position + Vector2(6, 14), _player, Color.WHITE)


## Red that fades inwards; the top one starts under the header.
func _draw_edge(alpha: float) -> void:
	var outer := Rect2(0, UiKit.HEADER_HEIGHT, size.x, size.y - UiKit.HEADER_HEIGHT)
	var inner := outer.grow(-EDGE)
	var out: Array[Vector2] = [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]
	var into: Array[Vector2] = [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	var full := Color(RED, alpha)
	var none := Color(RED, 0.0)
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([out[i], out[j], into[j], into[i]]), PackedColorArray([full, full, none, none]))


func _width(text: String) -> float:
	return UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _text(at: Vector2, text: String, color: Color) -> void:
	draw_string(UiKit.heading_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
