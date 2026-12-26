extends RefCounted
## A click, number key or Q/W only picks a card or skill up; the field or a second click plays it,
## right click or Esc puts it back unspent. All through real input events. Part of
## tests/run_tests.gd. UI scripts need the autoloads, so they are not named by class here.

var t ## The test run.
var _screen: Control
var _sim: BattleSim
var _aim: Node
var _plain_id: String = ""


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	await _test_cards()
	await _test_double_click()
	await _test_hero_skill()
	await _test_own_skill()
	await _test_david_cards()
	await _test_rage_and_cross()


func _open() -> void:
	_screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"), 2)})
	_screen._start_fight()
	_screen.set_process(false)
	_sim = _screen.sim
	_aim = _screen._aim
	for unit: BattleUnit in _sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
	_screen.energy = 10


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


## A big hit of the last card freezes the fight for a moment.
func _settle() -> void:
	for i in 600:
		if not _screen._busy():
			return
		_screen._process(0.05)
		await t.create_timer(0.02).timeout
	t.check(false, "the screen comes to rest")


## Fresh cards in the hand and full energy.
func _give(ids: Array) -> void:
	await _settle()
	_aim.cancel()
	_screen.hand.clear()
	for id: String in ids:
		_screen.hand.append(CardInstance.new(t.card(id)))
	_screen.energy = 10
	_screen._refresh_hand()
	await t.process_frame


## A point on the lower part of the card as it lies now.
func _on(view: Control) -> Vector2:
	return view.get_global_rect().position + Vector2(40, 60)


## A cell of the field with nothing of the UI over it.
func _field() -> Vector2:
	for y in [7, 6, 5, 4]:
		for x in [1, 5, 2, 4]:
			var at: Vector2 = t._center(_screen, Vector2i(x, y))
			if not _screen._ui_covers(at):
				return at
	t.check(false, "a free cell exists")
	return Vector2.ZERO


func _press(at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	t._mouse(at, true, button)


func _release(at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	t._mouse(at, false, button)
	await t.process_frame


func _right() -> void:
	await t._click(_field(), MOUSE_BUTTON_RIGHT)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		t.root.push_input(event, true)


## Cards played and energy left: unchanged means nothing was spent.
func _state() -> Array:
	return [_screen.energy, _screen.hand.size(), _sim.command_log.size(), _sim.mult.value()]


func _test_cards() -> void:
	await _open()
	var view = _screen._hand_view
	var plain := ""
	var ids: Array = t.lib.cards.keys()
	ids.sort()
	for key: StringName in ids:
		var data: CardData = t.lib.cards[key]
		var probe := CardInstance.new(data)
		if data.kind == CardData.Kind.SPELL and data.cost <= 3 and not data.is_aimed() and _sim.card_picks(probe).is_empty() \
				and _sim.card_refusal(probe) == "":
			plain = String(key)
			break
	_plain_id = plain
	t.check(plain != "", "a card without target or area exists")
	for kind: Array in [[plain, "plain"], ["fireball", "aimed"], ["barrier", "unit"]]:
		var id: String = kind[0]
		var name: String = kind[1]
		await _give([id])
		var card: CardInstance = _screen.hand[0]
		if name == "unit":
			t.check(not _sim.card_picks(card).is_empty(), "%s needs a unit" % id)
		var before := _state()
		# The first click, held a while: only the release picks it up, and it is not a second click.
		var at := _on(view.card_of(card))
		_press(at)
		await t.process_frame
		await t.process_frame
		t.check(not _aim.active() and _state() == before, "%s: nothing on the press" % name)
		await _release(at)
		t.check(_aim.card == card and _state() == before, "%s: one click picks it up: %s" % [name, _state()])
		await _right()
		t.check(not _aim.active() and _state() == before, "%s: right click puts it back" % name)
		await t._click(_on(view.card_of(card)))
		_key(KEY_ESCAPE)
		t.check(not _aim.active() and _state() == before and not _screen.is_queued_for_deletion(), "%s: Esc puts it back" % name)
		_key(KEY_1)
		t.check(_aim.card == card and _state() == before, "%s: its number key picks it up" % name)
		_aim.cancel()
		# A right click between press and release.
		at = _on(view.card_of(card))
		_press(at)
		t._mouse(at, true, MOUSE_BUTTON_LEFT)
		_aim.cancel()
		await t._click(at)
		t.check(_state() == before, "%s: nothing spent by stray clicks" % name)
		_aim.cancel()
		# Twice on the card.
		await t._click(_on(view.card_of(card)))
		await t._click(_on(view.card_of(card)))
		if name == "unit":
			t.check(_aim.card == card and _state() == before and _screen._hint.text.begins_with("Click a"),
					"unit: the second click keeps it held: %s" % _screen._hint.text)
			await t._click(t._center(_screen, _sim.units[0].cell))
		else:
			t.check(not _screen.hand.has(card) and _screen.energy < 10, "%s: the second click plays it" % name)
		t.check(not _screen.hand.has(card) and _sim.command_log.size() == before[2] + 1, "%s: played once" % name)
		# Pick up, then the field.
		await _give([id])
		card = _screen.hand[0]
		before = _state()
		await t._click(_on(view.card_of(card)))
		var goal := _field()
		if name != "plain":
			var side: int = BattleSim.Team.ENEMY if name == "aimed" else BattleSim.Team.PLAYER
			goal = t._center(_screen, _sim.living(side)[0].cell)
		await t._click(goal)
		t.check(not _aim.active() and not _screen.hand.has(card) and _sim.command_log.size() == before[2] + 1,
				"%s: a click on the field plays it once" % name)

	# On your figure or plate too.
	await _give([plain])
	var held: CardInstance = _screen.hand[0]
	await t._click(_on(view.card_of(held)))
	await t._click(_screen._you_bar.get_global_rect().position + Vector2(20, 12))
	t.check(not _screen.hand.has(held), "a click on You plays a plain card")

	# Another card swaps, End turn puts back, a drag stays a drag.
	await _give([plain, "fireball"])
	var first: CardInstance = _screen.hand[0]
	var second: CardInstance = _screen.hand[1]
	var start := _state()
	await t._click(_on(view.card_of(first)))
	await t._click(_on(view.card_of(second)))
	t.check(_aim.card == second and _state() == start, "another card swaps, nothing spent")
	await t._drag(_on(view.card_of(first)), _on(view.card_of(first)) + Vector2(0, 40))
	t.check(not _aim.active() and _state() == start, "a drag let go off the field casts nothing")
	await t._drag(_on(view.card_of(first)), _field())
	t.check(not _screen.hand.has(first) and _screen.hand.has(second), "a drag onto the field casts")
	await t._click(_on(view.card_of(second)))
	start = _state()
	_screen.end_turn()
	t.check(not _aim.active() and _screen.hand.has(second) and _sim.command_log.size() <= start[2] + 1, "End turn puts it back")
	_close()


## The held card sinks: a double click near its top edge is still two clicks on it.
func _test_double_click() -> void:
	await _open()
	await _give([_plain_id])
	var card: CardInstance = _screen.hand[0]
	var edge: Vector2 = _screen._hand_view.card_of(card).get_global_rect().position + Vector2(40, 4)
	await t._click(edge)
	t.check(_aim.card == card, "the first click at the top edge picks it up")
	await t._click(edge)
	await _settle()
	t.check(not _screen.hand.has(card), "the second one plays it")
	_close()


func _fill(hero: BattleUnit) -> void:
	_sim.gain_mana(hero, 1000)
	_screen._play._apply_events(_sim.take_events())


## A fight with a ready hero skill that needs no target or area, its card in the hand.
func _open_skill() -> BattleUnit:
	await _open()
	await _give([])
	var hero: BattleUnit = _sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER)[0]
	_sim.gain_mana(hero, 1000)
	var entry: Dictionary = hero.hero_skills[maxi(hero.next_skill, 0) % hero.hero_skills.size()]
	for index in HeroSkill.TEMPLATES.size():
		entry["index"] = index
		if _sim.skill_aim(hero).is_empty() and _sim.skill_picks(hero).is_empty():
			break
	t.check(_sim.skill_aim(hero).is_empty() and _sim.skill_picks(hero).is_empty(), "a skill without target or area")
	_screen._play._apply_events(_sim.take_events())
	_screen._after_events()
	await t.process_frame
	return hero


func _test_hero_skill() -> void:
	var hero := await _open_skill()
	var view = _screen._hand_view
	var before := _state()
	var at := _on(view.card_for_unit(hero))
	_press(at)
	await t.process_frame
	await _release(at)
	t.check(_aim.skill == hero and _sim.is_holding(hero) and _state() == before, "one click picks the skill up")
	await _right()
	t.check(not _aim.active() and _sim.is_holding(hero) and _state() == before, "right click puts it back")
	await t._click(_on(view.card_for_unit(hero)))
	_key(KEY_ESCAPE)
	t.check(not _aim.active() and _sim.is_holding(hero) and _state() == before, "Esc puts it back")
	at = _on(view.card_for_unit(hero))
	_press(at)
	t._mouse(at, true, MOUSE_BUTTON_RIGHT)
	t._mouse(at, false, MOUSE_BUTTON_RIGHT)
	await _release(at)
	t.check(not _aim.active() and _sim.is_holding(hero) and _state() == before, "right click before the release is safe")
	await t._click(_on(view.card_for_unit(hero)))
	await t._click(_field())
	t.check(not _aim.active() and not _sim.is_holding(hero) and _sim.command_log.size() == before[2] + 1, "the field plays it once")
	_close()

	hero = await _open_skill()
	view = _screen._hand_view
	before = _state()
	await t._click(_on(view.card_for_unit(hero)))
	at = _on(view.card_for_unit(hero))
	_press(at)
	t.check(_sim.is_holding(hero), "the second press waits for the release")
	await _release(at)
	t.check(not _aim.active() and not _sim.is_holding(hero) and _sim.command_log.size() == before[2] + 1, "the second click plays it once")
	_close()

	# A press that moves is still a drag: onto the recipe slot.
	hero = await _open_skill()
	view = _screen._hand_view
	await t._drag(_on(view.card_for_unit(hero)), _screen._slot.get_global_rect().get_center())
	t.check(not _aim.active() and _sim.recipes.slot.size() == 1, "a skill dragged to the recipe slot goes in")
	_close()


func _test_own_skill() -> void:
	await _open()
	await _give([])
	_sim.ultimate_charge = 100.0
	_screen._after_events()
	await t.process_frame
	var tiles: Control = _screen._player_tiles
	var tile: Control = tiles.find_child("PlayerSkill_0", true, false)
	var at: Vector2 = tile.get_global_rect().get_center()
	var skill: CardInstance = _sim.player_skills[0]
	t.check(not skill.data.is_aimed() and _sim.card_picks(skill).is_empty(), "the first own skill needs no target")
	var before := _state()
	await t._click(at)
	t.check(_aim.card == skill and _sim.player_skill_cards()[0]["ready"] and _state() == before, "one click picks the own skill up")
	await _right()
	t.check(not _aim.active() and _sim.player_skill_cards()[0]["ready"] and _state() == before, "right click puts it back")
	_key(KEY_Q)
	t.check(_aim.card == skill, "Q picks it up")
	_key(KEY_ESCAPE)
	t.check(not _aim.active() and _sim.player_skill_cards()[0]["ready"] and _state() == before, "Esc puts it back")
	_key(KEY_Q)
	await t._click(_field())
	t.check(not _aim.active() and not _sim.player_skill_cards()[0]["ready"], "the field plays it")
	_sim.ultimate_charge = 100.0
	_screen._ultimate.skip()
	for i in 200:
		if not _screen._busy():
			break
		_screen._process(0.1)
	# A held plain card does not take the click on the Q tile.
	await _give([_plain_id])
	_sim.ultimate_charge = 100.0
	_screen._after_events()
	await t._click(_on(_screen._hand_view.card_of(_screen.hand[0])))
	before = _state()
	await t._click(at)
	t.check(_aim.card == skill and _state() == before and _screen.hand.size() == 1, "a click on Q swaps to the skill")
	await t._click(at)
	t.check(not _sim.player_skill_cards()[0]["ready"] and _screen.hand.size() == 1, "a second click on its tile plays it")
	_close()


## The pointer over your plate: every card that lists David lights it and takes him there, no other.
func _test_david_cards() -> void:
	await _open()
	var bar: Control = _screen.get("_you_bar")
	var lit := [false]
	bar.connect("highlight_changed", func(on: bool) -> void: lit[0] = on)
	var clicked := 0
	var dropped := 0
	var move := InputEventMouseMotion.new()
	move.global_position = bar.get_global_rect().get_center()
	move.position = move.global_position
	var all: Array = t.lib.cards.values()
	all.append_array([_made("made_block", BlockEffect.new(), {}),
		_made("made_rage", ApplyStatusEffect.new(), {"status": BattleUnit.Status.RAGE})])
	for data: CardData in all:
		if data.kind != CardData.Kind.SPELL or not data.is_castable():
			continue
		await _give([])
		_screen.hand.append(CardInstance.new(data))
		_screen._refresh_hand()
		var card: CardInstance = _screen.hand[0]
		var picks: Array = _sim.card_picks(card)
		_aim.start(card, false)
		if not _aim.active():
			continue
		_aim.handle(move)
		var listed := picks.has(_sim.commander)
		var area := data.is_aimed() and DavidTarget.can(_sim, card)
		if listed or area:
			clicked += 1 if listed else 0
			dropped += 1 if area else 0
			t.check(lit[0] and _aim.focus() == _sim.commander, "%s goes on David" % data.id)
		elif not picks.is_empty() or data.is_aimed():
			t.check(not lit[0] and _aim.focus() != _sim.commander, "%s does not go on David" % data.id)
		_aim.cancel()
	t.check(clicked > 0, "some cards list David")
	_close()


## A card for one hero with one effect: no card of this kind has to be in the content for the test.
func _made(id: String, effect: Effect, values: Dictionary) -> CardData:
	var data := CardData.new()
	data.id = StringName(id)
	data.display_name = id.capitalize()
	data.kind = CardData.Kind.SPELL
	effect.target = Effect.Target.ALLY
	for key: String in values:
		effect.set(key, values[key])
	data.effects.append(effect)
	return data


func _test_rage_and_cross() -> void:
	await _open()
	var hero: BattleUnit = await _open_skill()
	_sim.add_status(hero, BattleUnit.Status.RAGE, 2)
	_screen._refresh_hand()
	var tile: Control = _screen.get("_panels").allies.tile_of(hero.id)
	t.check(tile != null and tile.time_text().contains("Rage"), "the hero tile says the SKILL waits")
	var icons: Array = []
	for status: int in [BattleUnit.Status.RAGE, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]:
		var texture := UiKit.icon_texture("status/" + UnitToken.STATUS_ICONS[status])
		t.check(texture != null and not icons.has(texture), "its own icon")
		icons.append(texture)
		t.check(UnitToken.status_label(status, 2).ends_with("2 turns"), "counted in turns")
	var units: Array[BattleUnit] = _sim.living(BattleSim.Team.PLAYER) + _sim.living(BattleSim.Team.ENEMY)
	for at: Vector2 in [Vector2(3, 4), Vector2(0, 0)]:
		var outline := AimCircle.cross_area(at, 2.0)
		var hit := TargetRules.in_area(units, at, 2.0, CardData.AimShape.CROSS)
		t.check(units.all(func(u: BattleUnit) -> bool:
			return Geometry2D.is_point_in_polygon(Vector2(u.cell), outline) == hit.has(u)), "the drawn cross is the sim's")
	_close()
