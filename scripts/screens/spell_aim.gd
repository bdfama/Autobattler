class_name SpellAim
extends Node
## Casting a card from the hand by hand: drag it onto the field, or click it and then click
## the field. Aimed cards show their circle, cards with a target wait for a hero or You.
## A skill card with a shape (`skill`, the hero whose skill it is) is aimed the same way.
## The battle screen pauses the fight while `active()`.

signal cast_requested(card: CardInstance, focus: BattleUnit, aim: Vector2)
signal skill_requested(unit: BattleUnit, aim: Vector2)
## Started, moved or stopped: the hint line should be refreshed.
signal changed
## Released without casting, with the reason.
signal refused(text: String)

## Pointer travel before a press on a card becomes a drag.
const DRAG_START := 12.0
const WALK_COLOR := Color("ff9a3c")
const NOPE_COLOR := Color("ff5340")

var sim: BattleSim
## The card being aimed, or null.
var card: CardInstance
## The hero whose skill card is being aimed, or null.
var skill: BattleUnit
## True if the skill card can be played right now: func(unit) -> bool.
var can_play_skill: Callable
## True if the card can be cast right now: func(card) -> bool.
var can_play: Callable
## True where the UI lies over the board: func(point) -> bool.
var covered: Callable
var _board: BoardView
var _you_bar: YouBar
var _hand: FightHand
var _tokens: Dictionary ## unit id -> UnitToken
var _circle: AimCircle
var _dragging: bool = false
## Click mode: the button went down on the field, the release casts.
var _armed: bool = false
## The button that pressed a skill card is still down: moving away makes it a drag.
var _pressing: bool = false
var _press_view: HandCard
var _press_at: Vector2
var _point: Vector2
## Units in the circle right now.
var _inside: Array[BattleUnit] = []


func setup(board: BoardView, you_bar: YouBar, hand: FightHand, tokens: Dictionary) -> SpellAim:
	_board = board
	_you_bar = you_bar
	_hand = hand
	_tokens = tokens
	_circle = AimCircle.new()
	_circle.visible = false
	_board.add_floor(_circle)
	return self


func active() -> bool:
	return card != null or skill != null


func start(p_card: CardInstance, drag: bool) -> void:
	cancel()
	if not can_play.call(p_card):
		return
	card = p_card
	_dragging = drag
	var view := _hand.card_of(card)
	_begin(view)


## `press_at` is where the mouse button went down on the skill card, INF for a number key.
func start_skill(unit: BattleUnit, press_at: Vector2 = Vector2.INF) -> void:
	cancel()
	if not can_play_skill.call(unit):
		return
	skill = unit
	_dragging = false
	_pressing = press_at != Vector2.INF
	_press_at = press_at
	_point = press_at if _pressing else _board.get_viewport().get_mouse_position()
	_begin(_hand.card_for_unit(unit))


func _begin(view: HandCard) -> void:
	_armed = false
	_hand.set_sunk(true)
	_hand.select(view.key if view != null else "")
	# No tooltips over the circle.
	for token: UnitToken in _tokens.values():
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _wants_target():
		var cells: Array[Vector2i] = []
		for unit in sim.living(BattleSim.Team.PLAYER):
			cells.append(unit.cell)
		_board.highlight_cells(cells)
		_you_bar.set_highlight(true)
	_update()


func cancel() -> void:
	_press_view = null
	if not active():
		return
	card = null
	skill = null
	_armed = false
	_pressing = false
	_inside.clear()
	_hand.set_sunk(false)
	_hand.select("")
	_circle.visible = false
	for token: UnitToken in _tokens.values():
		token.set_aimed(false)
		token.mouse_filter = Control.MOUSE_FILTER_PASS
	_board.highlight_cells([] as Array[Vector2i])
	_you_bar.set_highlight(false)
	changed.emit()


## Connected to gui_input of the cards in the hand: a press that moves becomes a drag.
func card_input(event: InputEvent, view: HandCard) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press_view = view if event.pressed else null
		_press_at = event.global_position
	elif event is InputEventMouseMotion and _press_view == view and event.global_position.distance_to(_press_at) > DRAG_START:
		_press_view = null
		if can_play.call(view.instance):
			_point = event.global_position
			# Forgets the press, so this never also counts as a click.
			view.notification(Node.NOTIFICATION_DRAG_BEGIN)
			start(view.instance, true)


## All input while aiming; the battle screen passes it on.
func handle(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		cancel()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _pressing and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.global_position.distance_to(_press_at) > DRAG_START:
			_pressing = false
			_dragging = true
		_point = event.global_position
		_update()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _pressing:
			_pressing = false
			if not event.pressed:
				return # A click on the skill card: now the field is clicked.
		_point = event.global_position
		_update()
		if _dragging:
			# Not marked as handled: the card under the press still needs its release.
			if not event.pressed:
				_drop()
		else:
			_click(event.pressed)


func _click(pressed: bool) -> void:
	var usable := _focus_at(_point) != null if _wants_target() else _on_field(_point)
	if pressed:
		if usable:
			_armed = true
			get_viewport().set_input_as_handled()
		elif not _wants_target() and not covered.call(_point):
			cancel() # Off the board. Buttons there still get the click.
	elif _armed:
		_armed = false
		get_viewport().set_input_as_handled()
		_drop()


## Casts where the pointer is, or gives the card back.
func _drop() -> void:
	var dropped := card
	var caster := skill
	var focus: BattleUnit = null
	var aim := BattleSim.NO_AIM
	if _wants_target():
		focus = _focus_at(_point)
		if focus == null:
			cancel()
			return
	elif not _on_field(_point):
		cancel()
		return
	elif _aimed():
		aim = _aim_at(_point)
		if not cast_state()["possible"]:
			cancel()
			refused.emit("Can't reach: card kept.")
			return
		if _targets(aim).is_empty():
			var words := _area_words()
			cancel()
			refused.emit("Nobody %s: card kept." % words)
			return
	cancel()
	if caster != null:
		skill_requested.emit(caster, aim)
	else:
		cast_requested.emit(dropped, focus, aim)


## Where an aimed card would land with the pointer where it is, NO_AIM off the field.
func aim_spot() -> Vector2:
	return _aim_at(_point) if _on_field(_point) else BattleSim.NO_AIM


func hint() -> String:
	var verb := "Release" if _dragging else "Click"
	var title: String = sim.next_cast(skill)["name"] if skill != null else card.data.display_name
	if _wants_target():
		if _dragging:
			return "Release on a hero or You to cast %s (right click: cancel)." % title
		return "Choose a target for %s: a hero or You (right click: cancel)." % title
	if not _on_field(_point):
		if _dragging:
			return "Drag %s onto the field. Release here to cancel." % title
		if skill != null:
			return "Click the field to cast %s (again: best aim, right click: cancel)." % title
		return "Click the field to cast %s (right click: cancel)." % title
	if not _aimed():
		return "%s to cast %s (right click: cancel)." % [verb, title]
	if not cast_state()["possible"]:
		return "Can't reach."
	if _inside.is_empty():
		return "Nobody %s." % _area_words()
	if _inside[0].is_commander:
		return "%s to cast on You." % verb
	var foes := skill != null or card.data.aims_at_enemies()
	var many := "enemies" if foes else "heroes"
	var one := "enemy" if foes else "hero"
	return "%s to cast: %d %s %s" % [verb, _inside.size(), one if _inside.size() == 1 else many, _area_words()]


func _area_words() -> String:
	match _area()["shape"]:
		CardData.AimShape.ROW:
			return "in the row"
		CardData.AimShape.COLUMN:
			return "in the column"
		CardData.AimShape.CONE:
			return "in the cone"
	return "in the circle"


## True if a shape follows the pointer.
func _aimed() -> bool:
	return skill != null or card.data.is_aimed()


## {"shape", "radius", "element"} of what is aimed; a skill's also has "origin".
func _area() -> Dictionary:
	if skill != null:
		return sim.skill_aim(skill)
	return {"shape": card.data.aim_shape, "radius": sim.spell_radius(card) if sim != null else card.data.aim_radius, "element": card.data.element}


func _targets(aim: Vector2) -> Array[BattleUnit]:
	return sim.skill_aim_targets(skill, aim) if skill != null else sim.aim_targets(card, aim)


func _process(_delta: float) -> void:
	if not active():
		return
	if not (can_play_skill.call(skill) if skill != null else can_play.call(card)):
		cancel()
		return
	_update()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _dragging:
		cancel() # The release may never arrive.


func _update() -> void:
	if not active():
		return
	if _aimed():
		# Off the field a spell waits in the middle of the side it is meant for, a skill at
		# the best aim: what pressing its card again would do.
		var on_field := _on_field(_point)
		_inside.clear()
		var area := _area()
		var aim := _aim_at(_point)
		if not on_field:
			aim = sim.best_skill_aim(skill) if skill != null else side_middle(card.data)
		if aim == BattleSim.NO_AIM:
			aim = area["origin"]
		_inside = _targets(aim)
		_circle.position = BoardView.aim_to_point(aim)
		_circle.radius = area["radius"]
		_circle.shape = area["shape"]
		_circle.origin = area.get("origin", Vector2.ZERO)
		_circle.aim = aim
		_circle.color = UiKit.element_color(area["element"])
		_circle.empty = _inside.is_empty()
		var state := cast_state()
		_circle.dashed = not state["in_range"]
		if not state["in_range"]:
			_circle.color = WALK_COLOR if state["possible"] else NOPE_COLOR
		if state["possible"] and skill != null and area.has("origin"):
			_circle.origin = Vector2(state["cell"])
		_circle.visible = true
		_circle.queue_redraw()
		_mark(_inside)
	elif _wants_target():
		var focus := _focus_at(_point)
		var under: Array[BattleUnit] = []
		if focus != null:
			under.append(focus)
		_mark(under)
	changed.emit()


## Where the aimed hero would cast from with the pointer where it is (BattleSim.cast_plan);
## in range for cards and while the pointer is off the field.
func cast_state() -> Dictionary:
	if skill == null or not _on_field(_point):
		return {"in_range": true, "possible": true, "steps": 0, "cell": skill.cell if skill != null else Vector2i(-1, -1)}
	return sim.cast_plan(skill, _aim_at(_point))


## The line over the field while a hero with a cast range aims: {"text", "color", "tag"}, or {}.
func range_note() -> Dictionary:
	if skill == null or sim.skill_aim(skill).get("range", INF) == INF:
		return {}
	if not _on_field(_point):
		return {"text": "Click where it should hit", "color": UiKit.INK, "tag": ""}
	var state := cast_state()
	if not state["possible"]:
		return {"text": "Can't reach", "color": NOPE_COLOR, "tag": "Can't reach"}
	if state["in_range"]:
		return {"text": "In range: casts at once", "color": Color("78ecd6"), "tag": "Casts now"}
	var steps: int = state["steps"]
	return {"text": "Too far: %s walks %d step%s first, then casts" % [skill.display_name, steps, "" if steps == 1 else "s"],
		"color": Color("ffb45e"), "tag": "Walks %d, then casts" % steps}


## Where the pointer is.
func point() -> Vector2:
	return _point


## Rings at the feet of these units; You lights up if the commander is one of them.
func _mark(units: Array[BattleUnit]) -> void:
	var ids := {}
	for unit in units:
		ids[unit.id] = true
	var tint := UiKit.element_color(_area()["element"] if skill != null else card.data.element)
	for id: String in _tokens:
		(_tokens[id] as UnitToken).set_aimed(ids.has(id), tint)
	_you_bar.set_highlight(_wants_target() or ids.has(sim.commander.id))


## True if the card goes on one hero or You instead of on the field.
func _wants_target() -> bool:
	return card != null and card.data.needs_target() and not sim.living(BattleSim.Team.PLAYER).is_empty()


func _on_field(point: Vector2) -> bool:
	return not covered.call(point) and _board.cell_at(point) != Vector2i(-1, -1)


## The aim in the middle of the enemy half or your own.
static func side_middle(data: CardData) -> Vector2:
	var first := 0 if data.aims_at_enemies() else BattleSim.PLAYER_FIRST_ROW
	var last := BattleSim.PLAYER_FIRST_ROW - 1 if data.aims_at_enemies() else BattleSim.BOARD_HEIGHT - 1
	return Vector2((BattleSim.BOARD_WIDTH - 1) / 2.0, (first + last) / 2.0)


func _aim_at(point: Vector2) -> Vector2:
	return BoardView.point_to_aim(_board.get_global_transform_with_canvas().affine_inverse() * point)


func _focus_at(point: Vector2) -> BattleUnit:
	if _you_bar.covers(point):
		return sim.commander
	if covered.call(point):
		return null
	var token := _board.token_at(point)
	var cell := _board.cell_at(point)
	var focus: BattleUnit = null
	for unit in sim.living(BattleSim.Team.PLAYER):
		if (token != null and token.unit_id == unit.id) or (focus == null and unit.cell == cell):
			focus = unit
	return focus

