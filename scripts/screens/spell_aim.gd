class_name SpellAim
extends Node
## Casting a card or skill by hand: drag it onto the field, or click it (which only picks it up)
## and then click the field, or click it again. A click or key on a card or own skill that goes on
## one unit and has only one to pick casts it at once (Sexy HaloWisp can't be undone, so it waits). Aimed cards show their circle; cards and skills that hit or help one unit wait for a
## click on it (BattleSim.card_picks / skill_picks). A unit under the pointer always gets hit: units
## the card can't go on are looked through, and an area moves onto it when it would miss.
## A skill card with a shape (`skill`, the hero whose skill it is) is aimed the same way.
## The battle screen pauses the fight while `active()`.

signal cast_requested(card: CardInstance, focus: BattleUnit, aim: Vector2)
signal skill_requested(unit: BattleUnit, aim: Vector2, focus: BattleUnit)
## Started, moved or stopped: the hint line should be refreshed.
signal changed
## Released without casting, with the reason.
signal refused(text: String)
## Right click or Esc: whatever else hangs on the held card lets go too.
signal put_back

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
## Your heroes' tiles: they count as the hero itself while aiming.
var allies: AllyList
## The enemy list: its tiles count as the enemy while aiming.
var foes: EnemyList
## Your own skills lie over your plate: a press on them is theirs.
var tiles: PlayerSkillTiles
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
## That press was on the held skill: letting go plays it.
var _again: bool = false
var _press_view: HandCard
var _press_at: Vector2 = Vector2.INF
## Where the click was that picked the card up, INF for a key.
var _picked_at: Vector2 = Vector2.INF
var _point: Vector2
## Units in the circle right now.
var _inside: Array[BattleUnit] = []
## Last answer of _aim_now() and what it was for.
var _aim_key: Array = []
var _aim_spot: Vector2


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


## True if the card is now held, or was cast at once on its only target.
func start(p_card: CardInstance, drag: bool) -> bool:
	cancel()
	if not can_play.call(p_card):
		return false
	card = p_card
	if not drag and not _aimed() and not _charms():
		var picks := _picks()
		if picks.size() == 1:
			card = null
			_press_at = Vector2.INF
			cast_requested.emit(p_card, picks[0], BattleSim.NO_AIM)
			return true
	_dragging = drag
	_picked_at = _press_at
	_press_at = Vector2.INF
	var view := _hand.card_of(card)
	_begin(view)
	return true


## A press on the skill card of `unit` (at `press_at`) or its number key: picks it up. On the held
## one the key plays it at once, the button when it is let go, unless the press becomes a drag.
func take_skill(unit: BattleUnit, press_at: Vector2 = Vector2.INF) -> bool:
	if skill != unit:
		start_skill(unit, press_at)
		return skill == unit
	if press_at == Vector2.INF:
		return play()
	_pressing = true
	_again = true
	_press_at = press_at
	return true


## A second click on the held card or skill, or its key again: plays it at the best aim. A skill
## that goes on one unit picks it itself; a card that needs a chosen unit stays held.
func play() -> bool:
	if not active():
		return false
	if _wants_target() and not _picks_itself():
		changed.emit()
		return true
	var dropped := card
	var caster := skill
	cancel()
	if caster != null:
		skill_requested.emit(caster, BattleSim.NO_AIM, null)
	else:
		cast_requested.emit(dropped, null, BattleSim.NO_AIM)
	return true


func _picks_itself() -> bool:
	return skill != null or sim.is_own_skill(card)


## `press_at` is where the mouse button went down on the skill card, INF for a number key.
func start_skill(unit: BattleUnit, press_at: Vector2 = Vector2.INF) -> void:
	cancel()
	if not can_play_skill.call(unit):
		return
	skill = unit
	_dragging = false
	_pressing = press_at != Vector2.INF
	_again = false
	_press_at = press_at
	_picked_at = press_at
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
		for unit in _picks():
			if not unit.is_commander:
				cells.append(unit.cell)
		_board.highlight_cells(cells)
		_you_bar.set_highlight(_picks().has(sim.commander))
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
		if is_instance_valid(_press_view): # Letting go of it must not pick it up again.
			_press_view.notification(Node.NOTIFICATION_DRAG_BEGIN)
		cancel()
		put_back.emit()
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
				if _again:
					play()
				return # The first click on the skill card: it is picked up.
		_point = event.global_position
		_update()
		if _dragging:
			# Not marked as handled: the card under the press still needs its release.
			if not event.pressed:
				_drop()
		else:
			_click(event.pressed)


func _click(pressed: bool) -> void:
	if pressed and tiles != null and tiles.covers(_point):
		return
	var tile := _listed(_point)
	# A tile that is no target takes the click; the aimed skill's own tile casts it (play_skill).
	if pressed and tile != null and tile != skill and not tile_valid(tile) and not can_play_skill.call(tile):
		get_viewport().set_input_as_handled()
		return
	if pressed and _wrong_mob(_point):
		get_viewport().set_input_as_handled()
		refused.emit("Only a mob: no Elite, no boss.")
		return
	var usable := _focus_at(_point) != null if _wants_target() else _on_field(_point) or _on_david(_point) or _plain_on_you(_point)
	if pressed:
		if usable:
			_armed = true
			get_viewport().set_input_as_handled()
		elif not _wants_target() and not covered.call(_point):
			if _point.distance_to(_picked_at) <= DRAG_START: # The held card sank away from under a double click.
				get_viewport().set_input_as_handled()
				play()
			else:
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
			var wrong := _wrong_mob(_point)
			cancel()
			if wrong:
				refused.emit("Only a mob: no Elite, no boss.")
			return
	elif _on_david(_point):
		cancel()
		cast_requested.emit(dropped, sim.commander, BattleSim.NO_AIM)
		return
	elif not _on_field(_point) and not _plain_on_you(_point):
		cancel()
		return
	elif _aimed():
		focus = _pointed()
		aim = _aim_now()
		if _plants():
			if _planted(aim) == BattleSim.NOWHERE:
				cancel()
				refused.emit("Not on a cell: card kept.")
				return
			cancel()
			cast_requested.emit(dropped, null, aim)
			return
		if not cast_state()["possible"]:
			cancel()
			refused.emit("Can't reach: card kept.")
			return
		if _targets(aim, focus).is_empty():
			var words := _area_words()
			cancel()
			refused.emit("Nobody %s: card kept." % words)
			return
	cancel()
	if caster != null:
		skill_requested.emit(caster, aim, focus)
	else:
		cast_requested.emit(dropped, focus, aim)


## Where an aimed card would land with the pointer where it is, NO_AIM off the field.
func aim_spot() -> Vector2:
	return _aim_now() if _aimed() and _on_field(_point) else BattleSim.NO_AIM


## The unit the card or skill would go to with the pointer where it is, or null.
func focus() -> BattleUnit:
	if not active():
		return null
	if _on_david(_point):
		return sim.commander
	return _focus_at(_point) if _wants_target() else _pointed()


func hint() -> String:
	var verb := "Release" if _dragging else "Click"
	var title: String = sim.next_cast(skill)["name"] if skill != null else card.data.display_name
	if _wants_target():
		var under := _focus_at(_point)
		if under == null and _charms():
			return "%s a mob to charm it: no Elite, no boss (right click: cancel)." % ("Release on" if _dragging else "Click")
		if under != null:
			return "%s to cast %s on %s." % [verb, title, PlayerClassData.you_name() if under.is_commander else under.display_name]
		return "%s %s to cast %s (%sright click: cancel)." % ["Release on" if _dragging else "Click", _pick_words(), title,
			"again: it picks one, " if _picks_itself() and not _dragging else ""]
	if _on_david(_point):
		return "%s to cast on %s." % [verb, PlayerClassData.you_name()]
	if not _on_field(_point) and not _plain_on_you(_point):
		if _dragging:
			return "Drag %s onto the field. Release here to cancel." % title
		if not _aimed():
			var held := "skill" if skill != null or sim.is_own_skill(card) else "card"
			return "Click the field or the %s again to play %s. Right click: put it back." % [held, title]
		return "Click the field to cast %s (again: best aim, right click: cancel)." % title
	if not _aimed():
		return "%s to cast %s (right click: cancel)." % [verb, title]
	if _plants():
		if _planted(_aim_now()) == BattleSim.NOWHERE:
			return "It can't stand there."
		return "%s to plant it here: %d hero%s next to it (right click: cancel)." % [verb, _inside.size(), "" if _inside.size() == 1 else "es"]
	if not cast_state()["possible"]:
		return "Can't reach."
	if _inside.is_empty():
		return "Nobody %s." % _area_words()
	if _inside[0].is_commander:
		return "%s to cast on %s." % [verb, PlayerClassData.you_name()]
	var foes := skill != null or card.data.aims_at_enemies()
	var many := "enemies" if foes else "heroes"
	var one := "enemy" if foes else "hero"
	return "%s to cast: %d %s %s" % [verb, _inside.size(), one if _inside.size() == 1 else many, _area_words()]


func _pick_words() -> String:
	var picks := _picks()
	var words: PackedStringArray = []
	if picks.any(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY):
		words.append("an enemy")
	if picks.any(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER and not u.is_commander):
		words.append("a hero")
	if picks.has(sim.commander):
		words.append(PlayerClassData.you_name())
	return " or ".join(words)


func _area_words() -> String:
	match _area()["shape"]:
		CardData.AimShape.ROW:
			return "in the row"
		CardData.AimShape.COLUMN:
			return "in the column"
		CardData.AimShape.CROSS:
			return "in the cross"
		CardData.AimShape.CONE:
			return "in the cone"
	return "in the circle"


## True if a shape follows the pointer.
func _aimed() -> bool:
	return not sim.skill_aim(skill).is_empty() if skill != null else card.data.is_aimed()


## True for the card that is planted on a cell and covers the cells around it (Dragon Banner).
func _plants() -> bool:
	return skill == null and card != null and PlayerSkillRules.mode_of(card.data) == PlayerSkillEffect.Mode.BANNER


## The cell it would stand on, anywhere on the board; NOWHERE off it.
func _planted(aim: Vector2) -> Vector2i:
	return sim.skill_rules.banner_spot(sim, card.data, aim)


## {"shape", "radius", "element"} of what is aimed; a skill's also has "origin".
func _area() -> Dictionary:
	if skill != null:
		return sim.skill_aim(skill)
	return {"shape": card.data.aim_shape, "radius": sim.spell_radius(card) if sim != null else card.data.aim_radius, "element": card.data.element}


func _targets(aim: Vector2, chosen: BattleUnit = null) -> Array[BattleUnit]:
	return sim.skill_aim_targets(skill, aim) if skill != null else sim.aim_targets(card, aim, chosen)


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
		# Off the field a spell or skill waits at the best aim, wherever its targets stand:
		# what pressing its card again would do.
		var on_field := _on_field(_point)
		_inside.clear()
		_circle.cells = [] as Array[Vector2i]
		if _on_david(_point): # No area: the whole heal is for You.
			_circle.visible = false
			_inside.append(sim.commander)
			_mark(_inside)
			changed.emit()
			return
		if _plants():
			_show_planted(on_field)
			changed.emit()
			return
		var area := _area()
		var aim := _aim_now()
		if not on_field:
			aim = sim.best_skill_aim(skill) if skill != null else sim.best_aim(card)
		if aim == BattleSim.NO_AIM:
			aim = area["origin"]
		_inside = _targets(aim, _pointed() if on_field else null)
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


## The cells a planted card would cover, red where it can't stand; off the field its best place.
func _show_planted(on_field: bool) -> void:
	var aim := _aim_now() if on_field else BattleSim.NO_AIM
	var cell := _planted(aim)
	var fits := cell != BattleSim.NOWHERE
	if not fits:
		cell = Vector2i(aim.round())
	var reach := int(PlayerSkillRules.effect_of(card.data).at("reach"))
	_circle.cells = sim.skill_rules.cells_around(sim, cell, reach)
	_circle.position = BoardView.aim_to_point(Vector2(cell))
	_circle.color = UiKit.element_color(card.data.element) if fits else NOPE_COLOR
	_circle.visible = true
	_circle.queue_redraw()
	if fits:
		_inside.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool:
			return not u.is_totem() and _circle.cells.has(u.cell)))
	_mark(_inside)


## Where the aimed hero would cast from with the pointer where it is (BattleSim.cast_plan);
## in range for cards and while the pointer is off the field.
func cast_state() -> Dictionary:
	if skill == null or not _aimed() or not _on_field(_point):
		return {"in_range": true, "possible": true, "steps": 0, "cell": skill.cell if skill != null else Vector2i(-1, -1)}
	return sim.cast_plan(skill, _aim_now())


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
	var tint := UiKit.element_color(sim.next_cast(skill)["element"] if skill != null else card.data.element)
	for id: String in _tokens:
		(_tokens[id] as UnitToken).set_aimed(ids.has(id), tint)
	_you_bar.set_highlight(ids.has(sim.commander.id) or _picks().has(sim.commander)
		or (card != null and _aimed() and DavidTarget.can(sim, card)))


## True if the card or skill goes on one unit instead of on the field.
func _wants_target() -> bool:
	return not _picks().is_empty()


## The units it can go on when it has no area.
func _picks() -> Array[BattleUnit]:
	return sim.skill_picks(skill) if skill != null else sim.card_picks(card)


## Whether the card or skill being aimed can be cast through the tile of `unit`.
func tile_valid(unit: BattleUnit) -> bool:
	if not active() or unit == null or not unit.is_alive():
		return false
	if _wants_target():
		return _picks().has(unit)
	if unit.team == BattleSim.Team.ENEMY: # A tile of the enemy list: the area lands on it.
		return _aimed() and _targets(Vector2(unit.cell), unit).has(unit)
	if not sim.living(BattleSim.Team.PLAYER).has(unit):
		return false
	if not _aimed() or skill != null or card.data.aims_at_enemies():
		return false
	return not _targets(Vector2(unit.cell), unit).is_empty()


## The unit of the hero or enemy tile at `point`, or null.
func _listed(point: Vector2) -> BattleUnit:
	if _hand.covers(point): # A card flying from its tile is still the card.
		return null
	var unit := allies.unit_at(point) if allies != null else null
	return unit if unit != null or foes == null else foes.unit_at(point)


## The unit whose tile at `point` is a target, or null.
func _tile_target(point: Vector2) -> BattleUnit:
	var unit := _listed(point)
	return unit if unit != null and tile_valid(unit) else null


## A heal for one hero with an area, held over your figure or plate: it can go on You (DavidTarget).
## Click-picked heals have You among _picks() already.
func _on_david(point: Vector2) -> bool:
	return card != null and _aimed() and _you_bar.covers(point) and DavidTarget.can(sim, card)


## A clicked card without an area or target can be played on your figure or plate as well.
func _plain_on_you(point: Vector2) -> bool:
	return not _dragging and not _wants_target() and not _aimed() and _you_bar.covers(point)


## A body that sticks out over the edge of the board counts as the field too.
func _on_field(point: Vector2) -> bool:
	if _tile_target(point) != null and _aimed():
		return true
	return not covered.call(point) and (_board.cell_at(point) != Vector2i(-1, -1) or (_aimed() and _pointed(point) != null))


## The unit under the pointer that the area is meant for, or null.
func _pointed(point: Vector2 = _point) -> BattleUnit:
	if not _aimed():
		return null
	if _tile_target(point) != null:
		return _tile_target(point)
	if covered.call(point):
		return null
	var enemies := skill != null or card.data.aims_at_enemies()
	return _unit_at(point, sim.living(BattleSim.Team.ENEMY if enemies else BattleSim.Team.PLAYER))


## The one of `units` whose body, else whose cell, is at `point`. Others in front don't count.
func _unit_at(point: Vector2, units: Array[BattleUnit]) -> BattleUnit:
	if units.is_empty():
		return null
	var token := _board.token_at(point, units.map(func(u: BattleUnit) -> String: return u.id))
	var cell := _board.cell_at(point)
	var found: BattleUnit = null
	for unit in units:
		if (token != null and token.unit_id == unit.id) or (found == null and unit.cell == cell):
			found = unit
	return found


## Where the area lands: on the pointer. On the unit under it instead when the area takes only some
## of the units inside, or when it would miss that unit (a body stands in front of other cells).
func _aim_now() -> Vector2:
	var key: Array = [_point, card, skill, sim.command_log.size()]
	if key == _aim_key:
		return _aim_spot
	_aim_key = key
	_aim_spot = _aim_at(_point)
	var unit := _pointed()
	if unit != null and (_tile_target(_point) == unit or (card != null and _takes_some()) or not _targets(_aim_spot).has(unit)):
		_aim_spot = Vector2(unit.cell)
	return _aim_spot


func _takes_some() -> bool:
	return card.data.effects.any(func(e: Effect) -> bool:
		return e != null and e.targets_enemies() == card.data.aims_at_enemies() and not e.target in [Effect.Target.ALL_ENEMIES,
			Effect.Target.ALL_ALLIES, Effect.Target.RANDOM_ENEMY, Effect.Target.SELF, Effect.Target.YOU])


func _aim_at(point: Vector2) -> Vector2:
	return BoardView.point_to_aim(_board.get_global_transform_with_canvas().affine_inverse() * point)


## Sexy HaloWisp is being aimed: it takes only the mob that is clicked.
func _charms() -> bool:
	return card != null and WispCards.is_charm(card)


## A charm held over an enemy that can't be picked: no other mob is taken instead.
func _wrong_mob(point: Vector2) -> bool:
	if not _charms() or covered.call(point):
		return false
	var under := _unit_at(point, sim.living(BattleSim.Team.ENEMY))
	return under != null and not _picks().has(under)


## The unit a click here picks. Beside the units, but on the field, the nearest enemy.
func _focus_at(point: Vector2) -> BattleUnit:
	var picks := _picks()
	if _you_bar.covers(point):
		return sim.commander if picks.has(sim.commander) else null
	var tile := _listed(point)
	if tile != null:
		return tile if picks.has(tile) else null
	if covered.call(point):
		return null
	var foes: Array[BattleUnit] = []
	foes.assign(picks.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY))
	picks.erase(sim.commander)
	if _wrong_mob(point):
		return null
	var found := _unit_at(point, picks)
	if found == null and not foes.is_empty() and _board.cell_at(point) != Vector2i(-1, -1):
		found = sim._closest_to(foes, _aim_at(point))
	return found
