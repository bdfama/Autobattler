class_name DangerView
extends Control
## The Player in danger (MarkRules), drawn over the board: a badge and a calm arrow for every marked enemy
## whose plan hits You this turn or that is still running to You, the line over your plate with what You are about to lose (and its part of
## the HP drop, YouBar), and a slow red pulse along the screen edges while You are low. Does nothing in a
## fight without marks. All dummies, drawn in code.

const LOW_SHARE := 0.3 ## Below this share of your HP the edges pulse.
const LINE_AT := Vector2(118, 552) ## Right of your portrait, over the chips of the plate.
const LINE_HEIGHT := 24.0
const BADGE_HEIGHT := 20.0
const FONT_SIZE := 15
const EDGE := 56.0
const PULSE_SECONDS := 2.2
const RED := Color("d23b3b")

var _bar: YouBar
var _tokens: Dictionary
var _hint: Label
var _hint_home: float
var _hint_height: float
var _point: Callable ## unit id -> screen point
var _arrows: IntentLines
var _marked: Array[String] = []
var _player: String = ""
var _line: String = ""
var _deadly: bool = false
var _low: bool = false
var _time: float = 0.0
## The one enemy whose badge shows, "" for none; null = all of them (BattlePreviews, a full field).
var only: Variant = null


## `tokens` is the screen's unit id -> UnitToken; `hint` makes room for the line; `arrow_layer`
## lies under the hint and the plate.
func setup(bar: YouBar, tokens: Dictionary, hint: Label, point: Callable, arrow_layer: IntentLines) -> DangerView:
	name = "Danger"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar = bar
	_tokens = tokens
	_hint = hint
	_hint_home = hint.position.y
	_hint_height = hint.size.y
	_point = point
	_arrows = arrow_layer
	return self


## Marked, and its plan (EnemyPlans.of) really reaches You this turn.
static func hits_you(sim: BattleSim, unit: BattleUnit, plan: Dictionary) -> bool:
	if sim.marks == null or plan.is_empty() or not sim.marks.goes_for_you(unit):
		return false
	if plan["target"] == sim.commander and plan["hits"] > 0:
		return true
	return plan["skills"].any(func(skill: Dictionary) -> bool:
		return skill["targets"].any(func(entry: Dictionary) -> bool: return entry["unit"] == sim.commander))


## A marked walker still on its way: it comes for You but does not get there this turn.
static func runs_to_you(sim: BattleSim, unit: BattleUnit, plan: Dictionary) -> bool:
	return sim.marks != null and not plan.is_empty() and plan["target"] == sim.commander \
		and unit.stun_ticks < sim.turn_ticks() and sim.marks.is_running(unit) and not hits_you(sim, unit, plan)


## `plans` as EnemyPlans.all(), empty while the turn runs; `mine` is David's entry of TurnForecast.
func update(sim: BattleSim, plans: Dictionary, mine: Dictionary = {}) -> void:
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
	var running := 0
	if not plans.is_empty():
		for unit in sim.living(BattleSim.Team.ENEMY):
			var plan: Dictionary = plans.get(unit.id, {})
			var runs := runs_to_you(sim, unit, plan)
			running += int(runs)
			if runs or hits_you(sim, unit, plan):
				_marked.append(unit.id)
		var count: int = EnemyPlans.on_you(plans, sim)["attackers"]
		_deadly = mine.get("falls", false)
		losing = PlayerHp.to_hp(you.hp) - PlayerHp.to_hp(maxi(you.hp - mine.get("total", 0), 0))
		if _deadly:
			_line = "%s dies this turn!" % _player
		elif count > 0:
			_line = "%s %s %s: %s%s" % [_enemies(count), "attacks" if count == 1 else "attack", _player,
				"-%s" % UiKit.number(losing) if losing > 0 else "blocked",
				", %d on the way" % running if running > 0 else ""]
		elif losing > 0:
			_line = "%s loses %s this turn" % [_player, UiKit.number(losing)]
		elif running > 0:
			_line = "%s %s to %s" % [_enemies(running), "runs" if running == 1 else "run", _player]
	_bar.show_danger(losing)
	_place()


func clear() -> void:
	_marked.clear()
	_line = ""
	_deadly = false
	_low = false
	if _bar != null:
		_bar.show_danger(0)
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
		list.append({"from": _point.call(id), "to": PlayerPortrait.GEM, "skill": false, "calm": true, "player": true})
	_arrows.show_arrows(list)
	_place_hint()
	queue_redraw()


## Out of the way of the line, however many lines the hint takes (it is aligned to its bottom).
func _place_hint() -> void:
	var height := _hint_height
	var home := _hint_home
	if _line != "":
		height = maxf(height, _hint.get_line_count() * (_hint.get_line_height() + 3.0))
		home = LINE_AT.y - height - 2.0
	_hint.size.y = height
	_hint.position.y = home


func _draw() -> void:
	var pulse := 0.5 - 0.5 * cos(_time * TAU / PULSE_SECONDS)
	if _low:
		_draw_edge(0.4 + 0.4 * pulse)
	for id in _marked:
		if only == null or id == only:
			_draw_badge(id)
	if _line != "":
		var width := _width(_line) + 16.0
		var box := Rect2(LINE_AT, Vector2(width + 8.0, LINE_HEIGHT))
		_tag(box)
		if _deadly:
			draw_rect(box.grow(1), Color(Color("ffb0a0"), 0.4 + 0.6 * pulse), false, 2.0)
		_text(LINE_AT + Vector2(12, 17), _line, Color.WHITE)


static func _enemies(count: int) -> String:
	return "%d %s" % [count, "enemy" if count == 1 else "enemies"]


## Above what the enemy announces.
func _draw_badge(id: String) -> void:
	var token: UnitToken = _tokens.get(id)
	if token == null:
		return
	var tag := token.find_child("Intent", true, false) as Control
	var top: Vector2 = tag.global_position + Vector2(tag.size.x / 2.0, 0) if tag != null and tag.visible \
		else token.over_bars()
	var width := _width(_player) + 18.0
	var box := Rect2(Vector2(roundf(top.x - width / 2.0), maxf(top.y - BADGE_HEIGHT - 1.0, UiKit.HEADER_HEIGHT)),
		Vector2(width, BADGE_HEIGHT))
	_tag(box)
	_text(box.position + Vector2(9, 15), _player, Color("ffe9dd"))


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


## The red tag of the art (tag.png).
func _tag(box: Rect2) -> void:
	draw_style_box(UiKit.panel_style().picture("tag"), box)


func _width(text: String) -> float:
	return UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _text(at: Vector2, text: String, color: Color) -> void:
	draw_string_outline(UiKit.heading_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, UiKit.OUTLINE)
	draw_string(UiKit.heading_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
