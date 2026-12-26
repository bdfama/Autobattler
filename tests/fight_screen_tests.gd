extends RefCounted
## The fight screen: the hand (stacks, sorting, filters), the charge rail, strips and glows,
## range states, keys and jumps. Part of tests/run_tests.gd. UI scripts need the autoloads, so
## they are not named by class here.

var t ## The test run: check(), card() and the battle screen helpers.
var _save: Node
var _screen: Control


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	_save = t.root.get_node("SaveManager")
	var choice: String = _save.hand_sort
	var folded: bool = _save.sort_minimized
	_save.set_hand_sorting("element|-1|-1", false)
	var kit = load("res://scripts/ui/ui_kit.gd")
	t.check(kit.number(999) == "999" and kit.number(-12340) == "-12,340" and kit.number(1234567) == "1,234,567", "big numbers get separators")
	t.lib.rules.recipes_enabled = false # The sort panel stands where the recipe slot is.
	await _test_stacks_sorting_and_keys()
	await _test_hovered_card_leaves()
	t.lib.rules.recipes_enabled = true
	await _test_recipe_slot()
	await _test_card_zoom()
	await _test_rail_hand_rail()
	await _test_outcomes_and_strips()
	await _test_range_states()
	await _test_player_skills_and_jump()
	await _test_player_hp()
	await _test_turns()
	await _test_world_end()
	await _test_prep_hand()
	await _test_queued_skill()
	await _test_lingering()
	await _test_first_placement()
	await _test_no_energy()
	await _test_damage_preview()
	await _test_enemy_info()
	await _test_status_icons()
	await _test_outro()
	await _test_projectiles()
	await _test_big_hits()
	await _test_burn_numbers()
	await _test_detonate_shows()
	await _test_gold()
	_save.set_hand_sorting(choice, folded)


func _open(on_board: Dictionary) -> void:
	_screen = await t._battle_screen(0, on_board)
	_screen._start_fight()
	_screen.set_process(false)
	for unit: BattleUnit in _screen.sim.units:
		unit.max_hp = 100000
		unit.hp = 100000


func _test_status_icons() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("nullwing"))})
	var token = _screen._tokens.values()[0]
	token.set_block(0, 1) # Block has a chip of its own.
	for status: int in BattleUnit.STATUS_NAMES:
		token.set_statuses({status: 12})
		var icon: TextureRect = token._chips.get_child(0).get_child(0)
		var number: Label = token._chips.get_child(0).get_child(1)
		t.check(icon.texture != null and number.text == str(token.status_amount(status, 12)), "%s shows an icon and its stacks" % BattleUnit.STATUS_NAMES[status])
	var all := {}
	for status: int in BattleUnit.STATUS_NAMES:
		all[status] = 1
	token.set_statuses(all)
	t.check(token._chips.get_child_count() == mini(all.size(), token.CHIPS_PER_ROW * token.CHIP_ROWS), "one chip per status, up to what fits")
	for element: CardData.Element in CardData.ELEMENTS:
		token.set_mark(element)
		t.check(token._mark.visible and token._mark.texture != null, "the %s mark is an icon" % CardData.element_name(element))
	token.set_mark(CardData.Element.NEUTRAL)
	t.check(not token._mark.visible, "neutral hides the mark")
	_close()


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _apply() -> void:
	_screen._play._apply_events(_screen.sim.take_events())


func _give(ids: Array) -> void:
	_screen.hand.clear()
	for id: String in ids:
		_screen.hand.append(CardInstance.new(t.card(id)))
	_screen._refresh_hand()


func _key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_screen._unhandled_key_input(event)


func _keys_of(cards: Array) -> Array:
	return cards.map(func(c) -> String: return c.key.get_slice(":", 1))


func _test_stacks_sorting_and_keys() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var view = _screen._hand_view
	_screen.energy = 10
	_give(["tidal_surge", "fireball", "fireball", "fireball", "supernova_core", "mist_step"])
	var cards: Array = view.cards()
	t.check(cards.size() == 4 and view.card_of(_screen.hand[1]).count == 3, "equal cards stack: %s" % [_keys_of(cards)])
	var stack = view.card_of(_screen.hand[1])
	t.check(stack.get_node("Count").visible and stack.get_node("Count").get_child(0).text == "x3", "the stack counts")
	t.check(_keys_of(cards) == ["fireball", "supernova_core", "tidal_surge", "mist_step"], "sorted by element: %s" % [_keys_of(cards)])
	t.check(cards.all(func(c) -> bool: return c.target.x >= 0.0 and c.target.x + c.size.x <= 1280.0), "nothing leaves the screen")

	_screen._sort.find_child("SortBy_type", true, false).pressed.emit()
	t.check(_keys_of(view.cards()) == ["fireball", "tidal_surge", "mist_step", "supernova_core"], "by type: %s" % [_keys_of(view.cards())])
	_screen._sort.find_child("Filter_water", true, false).pressed.emit()
	cards = view.cards()
	t.check(_keys_of(cards).slice(0, 2) == ["tidal_surge", "mist_step"] and not cards[0].filtered and cards[3].filtered
			and cards.size() == 4, "other elements dim and go to the back")
	_screen._sort.find_child("Type_bridge", true, false).pressed.emit()
	t.check(_keys_of(view.cards())[0] == "mist_step" and view.cards()[1].filtered, "element and type together")

	_key(KEY_S)
	var open: Button = _screen._sort.find_child("SortOpen", true, false)
	t.check(open.visible and not _screen._sort.find_child("Box", true, false).visible, "S folds the panel")
	t.check(open.find_children("*", "TextureRect", true, false).size() == 2, "the button shows both filters")
	t.check(_save.sort_minimized and _save.hand_sort == "type|%d|%d" % [CardData.Element.WATER, CardData.ComboType.BRIDGE],
			"choice and folded state are saved: %s" % _save.hand_sort)
	_close()
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	view = _screen._hand_view
	t.check(_screen._sort.minimized and view.sort_by == "type" and view.filter_element == CardData.Element.WATER,
			"and remembered in the next fight")
	open = _screen._sort.find_child("SortOpen", true, false)
	open.pressed.emit()
	for chip: String in ["Filter_water", "Type_bridge", "SortBy_element"]:
		_screen._sort.find_child(chip, true, false).pressed.emit()
	t.check(not _save.sort_minimized and _save.hand_sort == "element|-1|-1", "cleared again")

	# Number keys follow the order on screen; a stack counts once.
	_screen.energy = 10
	_give(["barrier", "barrier", "fireball"])
	_key(KEY_1)
	var aim = _screen._aim
	t.check(aim.card != null and aim.card.data.id == &"fireball", "key 1 is the leftmost card")
	t.check(view.card_of(aim.card).selected and view.card_of(aim.card).target.y == 552.0, "and it stands out")
	aim.cancel()
	_key(KEY_3)
	t.check(aim.card == null, "no third card")
	# A deck card can also be dragged onto the field.
	var card = view.card_of(_screen.hand[2])
	var from: Vector2 = card.get_global_rect().position + Vector2(40, 30)
	card.gui_input.emit(t._button(from, true))
	card.gui_input.emit(t._motion(from + Vector2(0, -60), MOUSE_BUTTON_MASK_LEFT))
	t.check(aim.card == _screen.hand[2], "a press that moves drags the card")
	var foe: BattleUnit = _screen.sim.living(BattleSim.Team.ENEMY)[0]
	var at: Vector2 = t._center(_screen, foe.cell)
	_screen._input(t._motion(at, MOUSE_BUTTON_MASK_LEFT))
	_screen._input(t._button(at, false))
	t.check(aim.card == null and _screen.hand.size() == 2 and _screen.energy < 10, "and dropping it casts")
	_close()


## A card under the pointer that is played, or closed with the screen, tells the hand while the tree is busy.
func _test_hovered_card_leaves() -> void:
	var errors = load("res://tests/error_counter.gd").new("Parent node is busy")
	OS.add_logger(errors)
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var view = _screen._hand_view
	_screen.energy = 10
	_give(["barrier", "fireball", "tidal_surge"])
	var card = view.card_of(_screen.hand[1])
	t.root.push_input(t._motion(card.get_global_rect().position + Vector2(40, 30)), true)
	await t.process_frame
	t.check(view.hovered_card() == card and card.is_hovered, "the card under the pointer is raised")
	_screen.hand.remove_at(1)
	_screen._refresh_hand()
	t.check(errors.found.is_empty(), "a hovered card leaves without an error: %s" % [errors.found])
	await t.process_frame
	t.check(view.cards().size() == 2 and view.cards().all(func(c) -> bool: return c.position == c.target), "the others close the gap")
	errors.found.clear()
	card = view.cards()[0]
	t.root.push_input(t._motion(card.get_global_rect().position + Vector2(40, 30)), true)
	await t.process_frame
	t.check(view.hovered_card() == card, "the next card is raised")
	_close()
	await t.process_frame
	t.check(errors.found.is_empty(), "nor when the screen closes: %s" % [errors.found])
	OS.remove_logger(errors)


## Drags the filled place `from` of the recipe slot onto place `to`, or to `point`.
func _drag_place(from: int, to: int, point: Vector2 = Vector2.ZERO) -> void:
	var cell: Control = _screen._slot.find_child("Cell_%d" % from, true, false)
	var at: Vector2 = cell.get_global_rect().get_center()
	var goal: Vector2 = point if to < 0 else _screen._slot.find_child("Cell_%d" % to, true, false).get_global_rect().get_center()
	cell.gui_input.emit(t._button(at, true))
	_screen._slot._input(t._motion(goal, MOUSE_BUTTON_MASK_LEFT))
	_screen._slot._input(t._button(goal, false))
	await t.process_frame


func _finish_brew() -> void:
	for i in 900:
		if not _screen._brewing:
			break
		var brew = _screen.get_children().filter(func(c: Node) -> bool: return c is Control and c.has_signal(&"finished") and c.has_method(&"play"))
		if not brew.is_empty():
			brew[0].advance(0.1)
		await t.process_frame


## Ends the turn and plays on until it is yours again, with the next hand.
func _pass_turn() -> void:
	var turn: int = _screen.sim.turn
	_screen.sim.commander.hp = _screen.sim.commander.max_hp
	_screen.end_turn()
	for i in 900:
		if _screen.sim.finished or (_screen.sim.planning and _screen.sim.turn > turn and not _screen._busy()):
			break
		_frame(0.1)
		await t.process_frame


## One card per turn: every card after the first goes in on a later turn.
func _slot_over_turns(cards: Array) -> void:
	for i in cards.size():
		if i > 0:
			await _pass_turn()
		_screen._slots.slot_card(cards[i])


func _test_recipe_slot() -> void:
	var data: Dictionary = _save._recipe_data.duplicate(true)
	_save._recipe_data.clear()
	_save._recipe_books.clear()
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_screen.speed = 4.0
	_screen.energy = 10
	_give(["fireball", "tidal_surge", "fireball", "tidal_surge"])
	var cards: Array = _screen.hand.duplicate()
	t.check(_screen._slot != null and not _screen._sort.visible and _screen._slots._slot_open(), "the slot is open with energy left")
	_screen._on_card_clicked(cards[0])
	t.check(_screen.sim.recipes.slot.is_empty() and _screen._aim.card == cards[0], "a click plays, it never slots")
	_screen._aim.cancel()
	_screen._slots.slot_card(cards[0])
	t.check(_screen._slots.take_back(0) and _screen.sim.recipes.slot.is_empty() and _screen.hand.has(cards[0]), "a place gives its card back")
	var view = _screen._hand_view.card_of(cards[0])
	view.hovered.emit(true)
	var zoom = _right(view)
	t.check(zoom != null and _screen.sim.recipes.slot.is_empty() and _screen.hand.has(cards[0]), "a right click opens the card large, nothing is slotted")
	t.check(not t.paused, "in your turn nothing needs to stand still")
	_shut(zoom, MOUSE_BUTTON_RIGHT)
	t.check(not load("res://scripts/ui/card_zoom.gd").is_open(), "a second right click closes it")
	zoom = _right(view)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	zoom._input(esc)
	t.check(not load("res://scripts/ui/card_zoom.gd").is_open() and _screen._aim.card == null, "Esc closes it too")
	view = _screen._hand_view.card_of(cards[0])
	var from: Vector2 = view.get_global_rect().position + Vector2(40, 30)
	var on_slot: Vector2 = _screen._slot.get_global_rect().get_center()
	view.gui_input.emit(t._button(from, true))
	_screen._input(t._motion(on_slot, MOUSE_BUTTON_MASK_LEFT))
	t.check(_screen._slot.is_highlighted(), "the slot lights up while a card is dragged")
	_screen._input(t._button(on_slot, false))
	t.check(_screen.sim.recipes.slot.size() == 1 and not _screen._slot.is_highlighted() and _screen.energy == 10, "a drag onto the slot puts it in, free")
	_screen._slots.take_back(0)
	cards = _screen.hand.duplicate()
	cards.sort_custom(func(a: CardInstance, b: CardInstance) -> bool: return String(a.data.id) < String(b.data.id))
	cards = [cards[0], cards[2], cards[1], cards[3]]
	_screen.energy = 0
	_screen._refresh_hand()
	var before: int = _screen.sim.team_stats().size()
	t.check(_screen._slots.slot_card(cards[0]) and not _screen._slots.slot_card(cards[1])
			and _screen.sim.recipes.slot.size() == 1 and _screen.hand.has(cards[1]), "one card per turn")
	t.check(_screen._slot.get_node("Content/How").text == "Next card: next turn", "and the slot says so")
	await _pass_turn()
	t.check(not _screen._slots.take_back(0) and not _screen.hand.has(cards[0]), "a card of an earlier turn stays in")
	await _drag_place(0, -1, _screen._slot.get_global_rect().position + Vector2(100, -80))
	t.check(_screen.sim.recipes.slot.size() == 1 and _screen._slot.get_node("Content/How").text == "1 card per turn", "also dragged out")
	_screen._slots.slot_card(cards[1])
	await _pass_turn()
	_screen._slots.slot_card(cards[2])
	await _pass_turn()
	_screen.energy = 0
	_screen._refresh_hand()
	t.check(_screen.sim.recipes.slot.size() == 3 and _screen.energy == 0 and before > 0, "cards go in over turns, free")
	var plain: float = _screen.sim.mult.value()
	var button: Button = _screen._slot.get_node("Brew")
	t.check(not button.visible and not _screen._slots.brew_slot(), "no Brew button before the slot is full")
	_screen._slots.slot_card(cards[3])
	button = _screen._slot.get_node("Brew")
	t.check(not _screen._brewing and button.visible and _screen.sim.recipes.slot.size() == 4
			and _screen._slot.get_node("Content/How").text == "Ready: brew it when you like", "a full slot waits for Brew")
	t.check(_screen._slot.get_global_rect().encloses(button.get_global_rect()), "the button is inside the slot: %s" % [button.get_rect()])
	await _drag_place(3, 0)
	t.check(_screen.sim.recipes.slot[0]["card"] == cards[3] and _screen.sim.recipes.slot[1]["card"] == cards[0], "a place dragged onto another moves, the others shift")
	await _drag_place(0, 3)
	var outside: Vector2 = _screen._slot.get_global_rect().position + Vector2(100, -80)
	await _drag_place(3, -1, outside)
	t.check(_screen.sim.recipes.slot.size() == 3 and _screen.hand.has(cards[3]) and not _screen._slot.get_node("Brew").visible, "this turn's card, dragged out, goes back to the hand")
	var view2 = _screen._hand_view.card_of(cards[3])
	var first: Vector2 = _screen._slot.find_child("Cell_0", true, false).get_global_rect().get_center()
	view2.gui_input.emit(t._button(view2.get_global_rect().position + Vector2(40, 30), true))
	_screen._input(t._motion(first, MOUSE_BUTTON_MASK_LEFT))
	_screen._input(t._button(first, false))
	t.check(_screen.sim.recipes.slot.size() == 4 and _screen.sim.recipes.slot[0]["card"] == cards[3], "a card dropped on a filled place goes in there")
	await _drag_place(0, 3)
	button = _screen._slot.get_node("Brew")
	button.pressed.emit()
	button.pressed.emit()
	t.check(_screen._brewing and not button.visible and _screen.sim.recipes.pending()["right"] == 4 and not _screen._slots.brew_slot()
			and not _screen.end_turn(), "Brew starts it once: perfect order")
	await _finish_brew()
	t.check(_screen.sim.planning, "Brew keeps your turn")
	t.check(not _screen._brewing and _screen.sim.recipes.slot.is_empty() and plain >= 1.0, "the brew ends and empties the slot")
	t.check(cards.all(func(c: CardInstance) -> bool: return _screen.deck.all_cards().has(c)), "the cards come back in a later hand")
	t.check(_save.recipe_book(&"warrior").known(&"warrior_boiling_sea") or _save.recipe_book(&"mage").count() > 0, "the book has the new recipe")
	await _close()
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_screen.speed = 4.0
	_give(["mist_step", "mist_step", "mist_step", "mist_step"])
	await _slot_over_turns(_screen.hand.duplicate())
	var turn: int = _screen.sim.turn
	t.check(_screen.end_turn() and not _screen._brewing and not _screen.sim.planning
			and _screen.sim.recipes.slot.size() == 4, "End turn doesn't brew a full slot")
	for i in 900:
		if _screen.sim.planning and _screen.sim.turn > turn:
			break
		_frame(0.1)
		await t.process_frame
	_screen.sim.mult.add(t.lib.rules.recipe_perfect_mult, &"cards")
	_screen.sim.recipes.slot.clear()
	var best: RecipeData = t.root.get_node("RunState").recipes()[0]
	for element: int in best.order:
		_screen.sim.recipes._add("Card", element, 200, null)
	_screen._refresh_hand()
	t.check(_screen._slots.brew_slot(), "a perfect one is brewed")
	await _finish_brew()
	t.check(not _screen.find_children("PerfectFx*", "", false, false).is_empty(), "HaloWisp says PERFECT after the brew")
	await _close()
	await _test_carried()
	await _test_burn()
	_save._recipe_data = data
	_save._recipe_books.clear()


## The slot of a won fight is there again in the next one, locked in.
func _test_carried() -> void:
	var state: Node = t.root.get_node("RunState")
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_give(["fireball"])
	var card: CardInstance = _screen.hand[0]
	state.deck.append(card)
	_screen._slots.slot_card(card)
	_screen._finish._end_battle({"winner": "player", "player_hp": 100, "seconds": 1.0})
	var kept: Array[Dictionary] = []
	kept.assign(state.recipe_slot.duplicate(true))
	t.check(kept.size() == 1, "a won fight keeps the slot")
	_close()
	_screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	state.deck.append(card)
	kept[0]["card"] = card
	state.recipe_slot = kept
	_screen._start_fight()
	_screen.set_process(false)
	t.check(_screen.sim.recipes.slot.size() == 1 and _screen.sim.recipes.slot[0]["card"] == card
			and not _screen._slots.take_back(0), "it is in the slot of the next fight, locked in")
	for i in 3:
		_screen.sim.recipes._add("Card", CardData.Element.DARK, 200, null)
	_screen._refresh_hand()
	_screen._slots.brew_slot()
	await _finish_brew()
	t.check(_screen.deck.discard.has(card), "brewed, it goes to this fight's discard")
	state.deck.erase(card)
	await _close()


## A curse is burned in the slot from Mult x2 on and leaves the run.
func _test_burn() -> void:
	var state: Node = t.root.get_node("RunState")
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_screen.speed = 4.0
	_give(["hex", "mist_step", "mist_step", "mist_step"])
	var cards: Array = _screen.hand.duplicate()
	var hex: CardInstance = cards[0]
	state.deck.append(hex)
	_screen._on_card_clicked(hex)
	t.check(_screen._hint.text.contains("At Mult x2") and not _screen._slots.slot_card(hex)
			and _screen._hand_view.card_of(hex).outcome != "burn", "below x2 a curse stays out")
	_screen.sim.mult.add(state.rules.recipe_burn_mult, &"cards")
	_screen._refresh_hand()
	var view = _screen._hand_view.card_of(hex)
	_screen._on_card_clicked(hex)
	t.check(view.outcome == "burn" and not view.dimmed and _screen._hint.text.begins_with("Drag it into"), "from x2 it glows")
	t.check(_screen._slots.slot_card(hex) and _screen._slots.take_back(0) and _screen.hand.has(hex) and state.deck.has(hex), "taken back")
	await _slot_over_turns(cards)
	_screen._refresh_hand()
	t.check(_screen._slots.brew_slot(), "brewed with a curse")
	await _finish_brew()
	t.check(not state.deck.has(hex) and not _screen.deck.all_cards().has(hex)
			and _screen.deck.all_cards().has(cards[1]), "the curse is burned, the others come back")
	await _close()


func _test_rail_hand_rail() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"), 2), Vector2i(2, 6): CardInstance.new(t.card("aegis_01"), 2)})
	_give([])
	var sim: BattleSim = _screen.sim
	var rail = _screen._rail
	var view = _screen._hand_view
	var first: BattleUnit = sim.units[0]
	var second: BattleUnit = sim.units[1]
	sim.add_mana(first, first.max_mana / 2)
	_apply()
	var tile = rail.tile_of(first)
	t.check(tile != null and tile.name == "Rail_%s" % first.id and not tile.in_hand
			and tile.time_text() in ["1 turn", "2 turns"] and tile.blocks >= 1, "a charging tile says how many turns")
	t.check(view.cards().is_empty(), "nothing in the hand yet")
	sim.gain_mana(first, 1000)
	_apply()
	var card = view.card_for_unit(first)
	t.check(card != null and tile.in_hand and tile.time_text() == "In hand", "a full skill moves to the hand")
	t.check(card.info()["title"] == sim.next_cast(first)["name"] and card.info()["portrait"] != null
			and card.info()["range"] > 0, "with the hero and its range")
	t.check(card.get_node_or_null("TimeBar") == null, "without a countdown")
	sim.gain_mana(second, 1000)
	_apply()
	t.check(view.cards().size() == 1 and view.cards()[0].count == 2, "the same skill stacks")
	t.step(sim)
	_screen._after_events()
	t.check(not _screen.play_skill(first) or _screen._aim.skill == first, "a ready skill can be aimed")
	_screen._aim.cancel()
	t.check(_screen.cast_skill(second), "play it")
	t.check(view.cards().size() == 1 and view.cards()[0].unit == first and view.cards()[0].count == 1
			and not rail.tile_of(second).in_hand, "the tile charges again")
	_key(KEY_1)
	t.check(_screen._aim.skill == first, "key 1 aims the skill")
	var best := sim.best_skill_aim(first)
	if not sim.skill_aim(first).is_empty():
		_key(KEY_1)
		t.check(not sim.is_holding(first) and sim.command_log[-1]["aim"] == best, "a second press casts at the best aim")
		t.check(view.cards().is_empty() and _screen._mult_view.value == sim.mult.value(), "and the Mult rises")
	_close()


func _test_outcomes_and_strips() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var view = _screen._hand_view
	_screen.energy = 10
	_give(["fireball", "tidal_surge", "vine_snare", "mist_step", "supernova_core"])
	var of := func(id: String):
		return view.cards().filter(func(c) -> bool: return c.key.get_slice(":", 1) == id)[0]
	t.check(of.call("fireball").outcome == "gain" and of.call("fireball").find_child("Badge", true, false) == null, "a gain, and nothing written above the card")
	t.check(of.call("mist_step").outcome == "keep", "a Bridge keeps")
	t.check(of.call("supernova_core").outcome == "detonate", "a Detonate glows")
	for i in 3:
		sim.mult.count_card(CardData.Element.FIRE, 1)
	_screen._after_events()
	var crush = of.call("vine_snare")
	t.check(crush.outcome == "break" and crush.face._glow.visible and crush.strip_top == "Breaks chain"
			and crush.strip_bottom == sim.outlook(_screen.hand[2])["skill_name"], "a wrong element says what breaks: %s" % crush.strip_top)
	var mult_view = _screen._mult_view
	t.check(mult_view._last_icon.visible and mult_view._last.tooltip_text.contains("Fire") and not mult_view._last_bridge.visible,
			"the last element stands beside the Mult")
	sim.mult.count_card(CardData.Element.FIRE, 1, CardData.ComboType.BRIDGE)
	_screen._after_events()
	t.check(mult_view._last_bridge.visible, "a Bridge on it says everything fits")
	crush = of.call("vine_snare")
	t.check(sim.outlook(_screen.hand[2])["skill_name"] == "" and crush.strip_bottom == "", "David gets no pair skill after a Bridge: %s" % crush.strip_top)
	var mult = _screen._mult_view
	t.check(mult.tooltip_text.contains("Next Water: +%s" % mult.number_of(sim.mult.preview(CardData.Element.WATER, 1, 0) - sim.mult.value())),
			"the Mult says what each element does")
	mult.push_trail(CardData.Element.FIRE, CardData.ComboType.CHAIN, false)
	mult.push_trail(CardData.Element.EARTH, CardData.ComboType.CHAIN, true)
	t.check(mult.trail.size() == 1, "a break starts the trail over")
	mult.push_trail(CardData.Element.FIRE, CardData.ComboType.DETONATE, false)
	t.check(mult.trail.is_empty(), "a Detonate empties it")
	_close()


func _test_range_states() -> void:
	await _open({Vector2i(3, 9): CardInstance.new(t.card("aegis_01"), 2)})
	var sim: BattleSim = _screen.sim
	var hero: BattleUnit = sim.units[0]
	var foes := sim.living(BattleSim.Team.ENEMY)
	for i in foes.size():
		foes[i].stun_ticks = 100000
		foes[i].cell = Vector2i(3, 8) if i == 0 else Vector2i(i, 0)
	sim.gain_mana(hero, 1000)
	_apply()
	var view = _screen._hand_view
	var range_area = _screen._range
	view.card_for_unit(hero).hovered.emit(true)
	t.check(range_area.visible and not _screen._note.visible, "hovering a hero card shows its range")
	view.card_for_unit(hero).hovered.emit(false)
	t.check(not range_area.visible, "until the pointer leaves")
	t.check(_screen.play_skill(hero), "aim")
	var aim = _screen._aim
	var at := func(cell: Vector2i) -> void:
		var motion: InputEventMouseMotion = t._motion(t._center(_screen, cell))
		_screen._input(motion)
		_screen._sync_range()
	at.call(Vector2i(3, 8))
	var note: Label = _screen._note.get_child(0)
	t.check(range_area.visible and _screen._note.visible and note.text == "In range: casts at once", "in range: %s" % note.text)
	t.check(range_area.destination == BattleSim.NO_AIM, "no walk")
	at.call(Vector2i(3, 2))
	var plan := sim.cast_plan(hero, Vector2(3, 2))
	t.check(not plan["in_range"] and note.text.begins_with("Too far: ") and note.text.contains("walks %d step" % plan["steps"]),
			"too far: %s" % note.text)
	t.check(range_area.destination == Vector2(plan["cell"]) and range_area.get_node("Ghost").visible, "with a ghost where it casts from")
	aim.cancel()
	_screen._sync_range()
	t.check(not range_area.visible and not _screen._note.visible, "gone after aiming")
	# Deck cards have no range area.
	_screen.energy = 10
	_give(["fireball"])
	_screen._on_card_clicked(_screen.hand[0])
	_screen._sync_range()
	t.check(aim.card != null and not range_area.visible and not _screen._note.visible, "no range for deck cards")
	_close()


func _test_player_skills_and_jump() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("nullwing"))})
	var sim: BattleSim = _screen.sim
	var tiles = _screen._player_tiles
	sim.ultimate_charge = 100.0
	sim._player_charge[1] = 1
	_screen._after_events()
	var ready = tiles.find_child("PlayerSkill_0", false, false)
	var tile = tiles.find_child("PlayerSkill_1", false, false)
	t.check(tile != null and tile.get_node("Key").text == "W" and is_equal_approx(tiles.uncharged(1), 1.0 - 1.0 / sim.player_skills[1].data.player_charge_turns()), "the cover of a player skill sweeps away as it charges")
	t.check(tiles.is_ready(0) and ready.find_child("Badge", true, false) == null, "a ready one has no number above it")
	var hero: BattleUnit = sim.units[0]
	var token = _screen._tokens[hero.id]
	var start: Vector2i = hero.cell
	t.check(_screen._marks.prey_ids().is_empty() and token.cell == start, "no jump and no prey mark while you plan")
	_screen.end_turn()
	_screen._process(0.1)
	var prey: String = hero.flags.get("prey", "")
	t.check(prey != "" and _screen._marks.prey_ids() == [prey], "the prey of the Assassin is marked")
	t.check(hero.cell != start and token.cell == hero.cell and token.has_meta(&"jumping"), "it jumps when the fight runs")
	var to := Vector2i(0, 7)
	_screen._stage._on_jump({"unit": hero.id, "from": token.cell, "to": to})
	t.check(token.cell == to and token.has_meta(&"jumping"), "the Assassin leaps")
	for i in 60:
		await t.process_frame
		if not token.has_meta(&"jumping"):
			break
	await t.create_timer(0.5).timeout
	t.check(token.position.is_equal_approx(_screen._board.token_position(token, to)), "and lands on the cell")
	var events: Array[Dictionary] = [{"type": "cast_walk", "unit": hero.id, "cell": to, "aim": Vector2.ZERO}]
	_screen._play._apply_events(events)
	_close()


## The Player has HP, the fight counts points; the screen shows HP.
func _test_player_hp() -> void:
	_screen = await t._battle_screen(0, {})
	var run: Node = t.root.get_node("RunState")
	_screen._start_fight()
	_screen.set_process(false)
	var you: BattleUnit = _screen.sim.commander
	t.check(you.max_hp >= PlayerHp.to_points(run.max_hp) and you.hp >= PlayerHp.to_points(run.hp), "the fight counts your HP in points")
	you.max_hp = 140
	you.hp = 138
	you.block = 1
	_screen._refresh_from_commander()
	var text: String = _screen._you_bar._label.text + " " + _screen._you_bar._hp_text.text
	t.check(text == "David 99" and _screen._you_bar._hp.value == 99 and _screen._you_bar._hp.max_value == 100
		and _screen._you_bar._shields.count == 1, "the You bar shows HP: %s" % text)
	_screen._play._on_hp_change("player", you.hp, -1, Color.WHITE)
	var pops: Array = _screen._you_figure.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(pops.has("-1"), "a hit under 1 HP pops as 1: %s" % [pops])
	var panel: GDScript = load("res://scripts/ui/fight_stats_panel.gd")
	var row: Dictionary = panel.in_hp({"unit": you, "taken": 14, "blocked": 1, "shield": 14})
	t.check(row["taken"] == 10 and row["blocked"] == 1 and row["shield"] == 14, "damage taken by You is in HP")
	t.check(load("res://scripts/ui/hero_panel.gd").hp_text(you) == "99/100", "your stats show HP")
	_close()


## End turn, the running turn and the block you see.
func _test_world_end() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var words: Label = _screen._turn.get_node("Whose")
	var from := sim.world_end_start()
	var hits := "WISPHALO: everyone loses %d%% when this turn ends"
	var texts := {1: "Turn 1", from - 4: "Turn %d" % (from - 4), from - 3: "WISPHALO in 3 turns", from - 1: "WISPHALO in 1 turn",
		from: hits % sim.world_end_percent(from), from + sim.rules.world_end_steps.size() - 1: hits % 100}
	for turn: int in texts:
		sim.turn = turn
		_screen._show_turn()
		await t.process_frame
		t.check(words.text == texts[turn], "turn %d reads \"%s\": %s" % [turn, texts[turn], words.text])
		t.check(words.get_line_count() <= 3 and words.position.y + words.size.y <= _screen._turn.button.position.y,
			"the words of turn %d stay above the button" % turn)
	_screen._turn.show_limit(from, from, 100, true)
	_screen._turn.show_turn(from, false, 0.0, false)
	await t.process_frame
	t.check(words.text.ends_with("Your side is spared") and words.get_line_count() <= 3, "a spared side is told")
	_screen._turn.show_limit(from, from, 25, false, true)
	_screen._turn.show_turn(from, false, 0.0, false)
	t.check(words.text.ends_with("Your side heals"), "a blessed side is told")
	var hp := sim.commander.hp
	_screen._play._apply_events([{"type": "world_end", "turn": from, "percent": 25, "spared": false, "blessed": false},
		{"type": "lose_hp", "target": "player", "amount": 5, "cause": "WISPHALO", "hp": hp}] as Array[Dictionary])
	var halo: Node = _screen.get_node("WorldEndFx")
	t.check(halo.get_node("Banner").text == "WISPHALO" and halo.get_node("Banner/Line").text == "Everyone loses 25% of max HP"
		and _screen._log.get_parsed_text().contains("25% of max HP"), "WISPHALO is announced")
	t.check(_screen._busy(), "the fight waits for the halo")
	halo.advance(10.0)
	t.check(not _screen._busy(), "the halo lands and the fight goes on")
	_close()


func _test_turns() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var turn = _screen._turn
	_screen.energy = 10
	_give(["fireball", "fireball"])
	t.check(turn.visible and not turn.button.disabled and turn.get_node("Whose").text == "Turn 1" and not turn.is_glowing(), "your turn")
	for i in 5:
		_screen._process(0.5)
	t.check(sim.tick == 0, "the fight stands still while you plan")
	_screen.energy = 0
	_screen._refresh_hand()
	t.check(turn.is_glowing(), "End turn glows when nothing is left to play")
	_key(KEY_SPACE)
	t.check(not sim.planning and turn.button.disabled and _screen.hand.size() == 2 and _screen._hand_view.visible
			and _screen._hand_view.cards().size() == 1 and _screen._hand_view.cards()[0].count == 2, "Space ends the turn, the hand stays")
	_screen.speed = 4.0
	_screen._process(0.5)
	t.check(sim.tick > 0 and sim.tick < sim.turn_ticks() and turn.get_node("Whose").text == "Turn 1" \
			and _screen._hand_view.modulate != Color.WHITE and turn.get_node("Progress").visible, "everyone fights, the hand is dimmed")
	t.check(not _screen.cast(_screen.hand[0]) and _screen.hand.size() == 2 and not _screen.end_turn(), "nothing is played meanwhile")
	for i in 40:
		if sim.planning or _screen.phase != _screen.Phase.FIGHT:
			break
		_screen._process(0.1)
	t.check(sim.planning and sim.turn == 2 and sim.tick == sim.turn_ticks() and not turn.button.disabled
			and _screen.hand.size() > 2 and _screen.energy > 0 and _screen._hand_view.modulate == Color.WHITE, "then it is your turn again, with new cards")
	var count: Label = _screen._hand_count
	t.check(count.visible and count.text == "Hand %d/%d" % [_screen.deck.held(), t.lib.rules.max_hand_size], "the hand count: %s" % count.text)
	var drawn: CardInstance = _screen.deck.last_drawn[0]
	t.check(_screen._hand_view.card_of(drawn).has_meta(&"flying"), "new cards come in")
	while _screen.deck.held() < t.lib.rules.max_hand_size:
		_screen.hand.append(CardInstance.new(t.card("fireball")))
	_screen._refresh_hand()
	t.check(count.get_theme_color("font_color") != load("res://scripts/ui/ui_kit.gd").INK, "a full hand is highlighted")
	var token = _screen._tokens[sim.units[0].id]
	t.check(token.blocks() == sim.charge_turns(sim.units[0]) or sim.is_holding(sim.units[0]), "one block per turn of charge")
	t.check(token.tooltip_text.begins_with("%s Lv" % sim.units[0].display_name) and token.tooltip_text.split("\n").size() <= 3,
		"the tooltip is short, name and statuses: %s" % token.tooltip_text)

	var hit: Array[Dictionary] = [{"type": "damage", "source": "x", "target": sim.units[0].id, "amount": 0, "blocked": 12,
		"hp": sim.units[0].hp, "block": 0, "element": 0, "crit": false, "effect": 0}]
	_screen._play._apply_events(hit)
	var words := func(node: Node) -> Array:
		return node.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(words.call(token).has("Blocked 12"), "block that took a hit floats over the unit")
	hit[0]["target"] = "player"
	hit[0]["blocked"] = 14
	_screen._play._apply_events(hit)
	t.check(words.call(_screen._you_figure).has("Blocked 10"), "and over You, in HP")
	_close()


## While placing, the hand lies where the heroes are once nobody waits; the buttons switch.
func _test_prep_hand() -> void:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var view = screen._hand_view
	var row: Control = screen._team.row
	screen._prep.open_equip()
	t.check(not view.visible and not row.visible, "neither on the equip screen")
	screen._prep.open_place()
	t.check(row.visible and not view.visible and screen._heroes_button.button_pressed, "the heroes while one can be placed")
	screen._hand_button.pressed.emit()
	t.check(view.visible and not view.cards().is_empty() and not row.visible and screen._hand_button.button_pressed, "Hand shows the cards")
	screen._prep.open_equip()
	screen._prep.open_place()
	t.check(view.visible and not row.visible, "the choice holds for this preparation")
	screen._heroes_button.pressed.emit()
	t.check(row.visible and not view.visible, "Heroes brings the row back")
	screen.free()
	t.root.get_node("RunState").deck.clear()


func _test_queued_skill() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"), 2)})
	_give([])
	var sim: BattleSim = _screen.sim
	var hero: BattleUnit = sim.units[0]
	var foes := sim.living(BattleSim.Team.ENEMY)
	foes[0].cell = Vector2i(3, 5)
	for foe in foes:
		foe.stun_ticks = 100000
	sim.gain_mana(hero, 1000)
	_apply()
	t.check(_screen.cast_skill(hero), "play the skill")
	_screen._show_turn()
	var token = _screen._tokens[hero.id]
	var tile = _screen._rail.tile_of(hero)
	var area: Node = _screen._board.find_child("QueuedArea", true, false)
	t.check(sim.is_queued(hero) and token.is_marked_queued() and tile.queued and tile.time_text() == "After\nEnd turn", "a played skill is marked on the hero and the rail")
	t.check(sim.skill_aim(hero).is_empty() or (area != null and area.visible), "its area stays softly visible")
	_screen.end_turn()
	for i in 30:
		_screen._process(0.1)
		if not sim.is_queued(hero):
			break
	_screen._show_turn()
	t.check(not sim.is_queued(hero) and not token.is_marked_queued() and not tile.queued
			and (area == null or not is_instance_valid(area) or area.is_queued_for_deletion()), "all gone when it casts")
	_close()


## A spell that stays: not drawn while you plan, back when the fight runs.
func _test_lingering() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var fusion = _screen._fusion
	for kind: String in ["poison", "storm", "light", "dark"]:
		var events: Array[Dictionary] = [{"type": "zone", "id": "spell_zone_%s" % kind, "kind": kind,
			"cells": [Vector2i(3, 2)] as Array[Vector2i], "turns": 1, "seconds": 5, "team": 0}]
		_screen._play._apply_events(events)
	_screen._show_turn()
	t.check(fusion.shown_zones().is_empty(), "lingering areas are hidden while you plan")
	_screen.end_turn()
	t.check(fusion.shown_zones().size() == 4, "and drawn while the fight runs")
	for kind: String in ["poison", "storm", "light", "dark"]:
		var events: Array[Dictionary] = [{"type": "zone_end", "id": "spell_zone_%s" % kind}]
		_screen._play._apply_events(events)
	t.check(fusion.shown_zones().is_empty(), "until they end")
	_close()


func _test_first_placement() -> void:
	var screen: Control = await t._battle_screen(0)
	var team: Node = screen._team
	var run: Node = t.root.get_node("RunState")
	var hero: CardInstance = run.bench()[0]
	t.check(team.held == hero and not team.equip_screen.visible, "the only hero is picked up when the fight opens")
	t.check(screen._hint.text == "Click a yellow cell to place %s." % hero.data.display_name, "the hint names it: %s" % screen._hint.text)
	t.check(screen._board.cell_at(Vector2(-1, -1)) == Vector2i(-1, -1) and not screen._prep._valid_cells({"card": hero}).is_empty(), "cells to go to")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	t.root.push_input(escape)
	await t.process_frame
	t.check(team.held == null and team.row.visible, "Escape puts it down again")
	screen.free()
	screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	t.check(screen._team.held == null, "with a hero on the board nothing is picked up")
	screen.free()
	run.deck.clear()


func _test_no_energy() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var view = _screen._hand_view
	_screen.energy = 0
	_give(["fireball"])
	var card: CardInstance = _screen.hand[0]
	var shown = view.card_of(card)
	var banner: Control = shown.find_child("NoEnergy", true, false)
	t.check(shown.short == "No energy" and not banner.is_visible_in_tree(), "no banner until touched")
	shown.hovered.emit(true)
	await t.process_frame # The hand raises the card once the tree is free.
	t.check(banner.is_visible_in_tree() and shown.find_child("RedGem", true, false).is_visible_in_tree()
			and shown.face.modulate.r < 1.0, "hover: banner, red gem, dimmed")
	t.check(_screen._hint.text.begins_with("No energy.") and _screen._hint.text.contains("recipe slot"), "the hint: %s" % _screen._hint.text)
	shown.clicked.emit()
	t.check(shown.shaking() and _screen.hand.has(card) and _screen._meter.denying(), "a click denies it")
	shown.hovered.emit(false)
	await t.process_frame
	t.check(not banner.is_visible_in_tree(), "the banner leaves with the pointer")
	if card.get_cost() > 1:
		_screen.energy = 1
		_screen._refresh_hand()
		t.check(shown.short == "Needs %d energy" % card.get_cost(), "some energy: %s" % shown.short)
	_screen.energy = 10
	_screen._refresh_hand()
	t.check(shown.short == "", "enough energy, no banner")
	_close()


## Drives the fight screen's own frame (the tests keep it switched off).
func _frame(delta: float = 0.05) -> void:
	_screen._process(delta)


func _test_damage_preview() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	sim.surges.active = false # 61 cards in one turn: the lightning of a surge is not the card's own damage.
	var tried := 0
	var wrong: Array[String] = []
	for id: StringName in t.lib.cards:
		var data: CardData = t.lib.cards[id]
		if not data.is_castable() or not data.effects.any(func(e: Effect) -> bool: return e is DamageEffect and e.targets_enemies()):
			continue
		var card := CardInstance.new(data)
		var foes: Array[BattleUnit] = sim.living(BattleSim.Team.ENEMY)
		for foe in foes:
			foe.hp = foe.max_hp
			foe.block = 0
			foe.statuses.clear()
			foe.mark = 0
		var state := sim.rng.state
		var log_size := sim.command_log.size()
		var hp := foes.map(func(u: BattleUnit) -> int: return u.hp)
		var shown := DamagePreview.card(sim, card)
		t.check(foes.map(func(u: BattleUnit) -> int: return u.hp) == hp, "%s's preview leaves the HP alone" % id)
		t.check(sim.rng.state == state and sim.command_log.size() == log_size and sim._mult_override < 0.0
				and sim._spell.is_empty(), "the preview of %s changes nothing" % id)
		if data.effects.any(func(e: Effect) -> bool: return e is DamageEffect and e.target == Effect.Target.RANDOM_ENEMY):
			t.check(shown.is_empty(), "%s hits at random: nothing shown" % id)
			continue
		if shown.is_empty():
			continue
		sim.take_events()
		sim.play_spell(card)
		var dealt := {}
		var crit := false
		var reacted := false
		for event in sim.take_events():
			reacted = reacted or event["type"] == "reaction"
			if event["type"] == "damage" and dealt.size() < 99:
				crit = crit or event["crit"]
				dealt[event["target"]] = dealt.get(event["target"], 0) + event["amount"] + event["blocked"]
		if crit or reacted:
			continue
		tried += 1
		for unit_id: String in shown:
			if shown[unit_id]["damage"] != dealt.get(unit_id, 0):
				wrong.append("%s %s: shown %d, dealt %d" % [id, unit_id, shown[unit_id]["damage"], dealt.get(unit_id, 0)])
	t.check(tried > 5 and wrong.is_empty(), "the preview is what the card deals (%d cards): %s" % [tried, wrong.slice(0, 6)])

	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var token = _screen._tokens[foe.id]
	token.set_preview({"damage": 40, "lost": foe.hp, "kills": true, "effect": 1}, foe.hp, foe.max_hp)
	t.check(token.find_child("Kills", true, false) != null and token.find_child("Word", true, false).text == "Strong",
			"a strong killing hit says so")
	token.set_preview({})
	t.check(token.find_child("Damage", true, false) == null, "and goes away")
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	for enemy in sim.living(BattleSim.Team.ENEMY):
		enemy.hp = enemy.max_hp
	if not sim.skill_aim(hero).is_empty():
		t.check(not DamagePreview.skill(sim, hero).is_empty(), "an aimed hero skill shows its damage")
	_close()


func _test_enemy_info() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.statuses[BattleUnit.Status.POISON] = 3
	_screen._tokens[foe.id].clicked.emit()
	var info: Control = _screen.get_node_or_null("EnemyInfo")
	t.check(info != null and info.find_child("Status%d" % BattleUnit.Status.POISON, true, false) != null
			and info.find_child("Strongagainst", true, false) != null, "clicking an enemy tells about it")
	_screen.end_turn()
	t.check(_screen.get_node_or_null("EnemyInfo") == null, "ending the turn closes it")
	_screen._tokens[foe.id].clicked.emit()
	var tick := sim.tick
	_frame(0.5)
	t.check(sim.tick == tick, "the fight waits while it is open")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	_screen._input(escape)
	_frame(0.5)
	t.check(_screen.get_node_or_null("EnemyInfo") == null and sim.tick > tick, "Escape closes it and the fight goes on")
	for id: String in ["warrior", "sentinel", "assassin", "ranger", "mage", "cleric"]:
		var sfx: Node = t.root.get_node("Sfx")
		t.check(ResourceLoader.exists(sfx.path_for("attack_" + id, 0)) and ResourceLoader.exists(sfx.path_for("attack_" + id, 1)),
				"%s has two attack sounds" % id)
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	t.check(_screen._play._attack_sound(hero.id).begins_with("attack_") and _screen._play._attack_sound(foe.id) == "",
			"heroes sound when they attack, enemies do not")
	_close()


func _test_outro() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var run: Node = t.root.get_node("RunState")
	_screen._finish._end_battle({"winner": "player", "player_hp": run.hp, "seconds": 3.0})
	_frame(0.5)
	t.check(_screen.get_node_or_null("VictoryPanel") == null and _screen.get_node_or_null("OutroBlock") != null,
			"the last blow plays out before the Victory screen")
	for i in 200:
		_frame(0.05)
	t.check(_screen.get_node_or_null("VictoryPanel") != null, "then it comes")
	_close()
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_screen._finish._end_battle({"winner": "player", "player_hp": run.hp, "seconds": 3.0})
	_screen.get_node("OutroBlock").gui_input.emit(t._button(Vector2(600, 300), true))
	t.check(_screen.get_node_or_null("VictoryPanel") != null, "a click skips the wait")
	_close()


## A real right press on a card; the zoom it opened.
func _right(card: Control) -> CanvasLayer:
	var press: InputEventMouseButton = t._button(card.get_global_rect().get_center(), true)
	press.button_index = MOUSE_BUTTON_RIGHT
	card._gui_input(press)
	return load("res://scripts/ui/card_zoom.gd").current()


func _shut(zoom: CanvasLayer, button: int) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = t._button(Vector2(20, 20), pressed)
		event.button_index = button
		zoom._input(event)


func _rules_fit(zoom: CanvasLayer) -> bool:
	var rules: RichTextLabel = zoom.find_child("Face", true, false).get_node("Rules")
	return rules.get_theme_font_size("normal_font_size") >= 20 and rules.get_content_height() <= rules.size.y + 2


func _test_card_zoom() -> void:
	var zooms = load("res://scripts/ui/card_zoom.gd")
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_screen.energy = 10
	_give(["fireball"])
	var sim: BattleSim = _screen.sim
	var unit: BattleUnit = sim.units[0]
	sim.gain_mana(unit, 1000)
	_apply()
	var zoom = _right(_screen._hand_view.card_for_unit(unit))
	t.check(zoom != null and _rules_fit(zoom) and _text_of(zoom).contains("Cast by %s" % unit.display_name)
			and _text_of(zoom).contains("Ready "), "a skill card large, with caster and turns: %s" % _text_of(zoom))
	_shut(zoom, MOUSE_BUTTON_LEFT)
	t.check(not zooms.is_open(), "a click closes it")
	var rail_tile = _screen._rail.tile_of(unit)
	var press: InputEventMouseButton = t._button(rail_tile.get_global_rect().get_center(), true)
	press.button_index = MOUSE_BUTTON_RIGHT
	for tile: Control in [rail_tile, _screen._player_tiles.get_node("PlayerSkill_0")]:
		tile.gui_input.emit(press)
		t.check(zooms.is_open() and zooms.current().find_child("Face", true, false) != null, "%s opens large too" % tile.name)
		if zooms.is_open():
			zooms.current().close()
	_screen._slots.slot_card(_screen.hand[0])
	var cell: Control = _screen._slot.find_child("Cell_0", true, false)
	cell.gui_input.emit(press)
	t.check(zooms.is_open() and _screen.sim.recipes.slot.size() == 1, "a filled recipe place opens large")
	if zooms.is_open():
		zooms.current().close()
	_screen._slots.take_back(0)
	sim.end_turn()
	zoom = _right(_screen._hand_view.card_of(_screen.hand[0]))
	t.check(zoom != null and t.paused, "a running fight stands still")
	t.check(_right(_screen._hand_view.card_for_unit(unit)) == zoom, "only one at a time")
	_shut(zoom, MOUSE_BUTTON_LEFT)
	t.check(not t.paused, "and goes on after closing")

	var view: Control = load("res://scripts/ui/card_view.gd").new().setup_instance(CardInstance.new(t.card("aegis_01"), 3), false)
	_screen.add_child(view)
	zoom = _right(view)
	var stats: Node = zoom.find_child("Stats", true, false)
	t.check(stats != null and stats.get_child_count() == view.stat_rows().size(), "a hero shows all its combat stats")
	t.check(zoom.find_child("Picture", true, false) != null and zoom.find_child("Face", true, false) == null, "heroes have no card frame")
	_shut(zoom, MOUSE_BUTTON_RIGHT)

	var small: Array[String] = []
	for data: CardData in t.lib.cards.values():
		if not data.is_combat_card():
			continue
		var one: Control = load("res://scripts/ui/card_view.gd").new().setup(data, 3, false)
		_screen.add_child(one)
		zoom = _right(one)
		if not _rules_fit(zoom):
			var r: RichTextLabel = zoom.find_child("Face", true, false).get_node("Rules")
			small.append("%s %d %d/%d %s" % [data.id, r.get_theme_font_size("normal_font_size"), r.get_content_height(), r.size.y, r.get_parsed_text()])
		zoom.close()
		one.free()
	t.check(small.is_empty(), "every card text is readable large: %s" % [small])
	_close()


func _text_of(zoom: Node) -> String:
	return " | ".join(zoom.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


## Ranged basic attacks fly to their target; the hit shows when they land.
func _test_projectiles() -> void:
	var shots: GDScript = load("res://scripts/ui/fx/shot_fx.gd")
	var missing: Array[String] = []
	for file in DirAccess.get_files_at("res://data/units/enemies") + DirAccess.get_files_at("res://data/units/heroes"):
		var folder := "enemies/" if FileAccess.file_exists("res://data/units/enemies/" + file) else "heroes/"
		var data: UnitData = load("res://data/units/" + folder + file)
		for element: int in CardData.Element.values():
			if not ResourceLoader.exists(shots.DIR + shots.picture_of(data, element) + ".png"):
				missing.append("%s %d" % [file, element])
	t.check(missing.is_empty(), "every unit has a projectile: %s" % [missing])

	await _open({Vector2i(3, 9): CardInstance.new(t.card("stormpiercer")), Vector2i(1, 6): CardInstance.new(t.card("aegis_01"))})
	var units: Array = _screen.sim.units
	var archer: BattleUnit = units.filter(func(u: BattleUnit) -> bool: return u.data.id == &"stormpiercer")[0]
	var fighter: BattleUnit = units.filter(func(u: BattleUnit) -> bool: return u.data.id == &"aegis_01")[0]
	var foe: BattleUnit = units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY)[0]
	var token: Control = _screen._tokens[foe.id]
	var flying := func() -> Array:
		return _screen._fx.get_children().filter(func(n: Node) -> bool: return n.get_script() == shots and not n._landed)
	var full: float = token._hp_bar.size.x
	var hit := func(by: BattleUnit) -> Array[Dictionary]:
		foe.hp -= 10
		return [{"type": "attack", "unit": by.id, "target": foe.id},
			{"type": "damage", "source": by.id, "target": foe.id, "amount": 10, "blocked": 0, "hp": foe.hp}] as Array[Dictionary]
	_screen._play._apply_events(hit.call(archer))
	t.check(flying.call().size() == 1 and token._hp_bar.size.x == full, "a ranged hit waits for its projectile")
	flying.call()[0].advance(5.0)
	t.check(flying.call().is_empty() and token._hp_bar.size.x < full, "and shows when it lands")
	fighter.cell = foe.cell + Vector2i(0, 1)
	_screen._tokens[fighter.id].cell = fighter.cell
	var before: float = token._hp_bar.size.x
	_screen._play._apply_events(hit.call(fighter))
	t.check(flying.call().is_empty() and token._hp_bar.size.x < before, "a blow from close by hits at once")
	_screen._play._apply_events(hit.call(archer), false)
	t.check(flying.call().is_empty(), "a skipped fight fires nothing")

	var last: Array[Dictionary] = hit.call(archer)
	foe.hp = 0
	last.append({"type": "died", "unit": foe.id})
	_screen._play._apply_events(last)
	t.check(token._fade == null, "a target stands until the deadly shot lands")
	flying.call()[0].advance(5.0)
	t.check(token._fade != null and _screen._shots.is_empty(), "then it falls")
	_close()


## Big and mega damage numbers: by the share of the enemy's max HP, never for resisted hits
## or your own side.
func _test_big_hits() -> void:
	var sizes = load("res://scripts/ui/hit_size.gd")
	t.check(sizes.grade(100, 1000) == sizes.Size.NORMAL and sizes.grade(150, 1000) == sizes.Size.BIG
			and sizes.grade(300, 1000) == sizes.Size.MEGA, "a hit is graded by its share of max HP")
	t.check(sizes.grade(60, 1000, true) == sizes.Size.BIG and sizes.grade(100, 1000, true) == sizes.Size.MEGA, "a boss needs less")
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	foe.max_hp = 1000
	hero.max_hp = 1000
	var hit := {"type": "damage", "source": hero.id, "target": foe.id, "amount": 900, "hp": 100, "crit": false, "effect": 0}
	t.check(_screen._play.hit_grade(hit) == sizes.Size.MEGA, "your big hit on an enemy")
	t.check(_screen._play.hit_grade(hit.merged({"effect": -1}, true)) == sizes.Size.NORMAL, "a resisted hit is never big")
	t.check(_screen._play.hit_grade(hit.merged({"target": hero.id}, true)) == sizes.Size.NORMAL, "nor is damage on your side")
	_screen._play._on_damage(hit)
	var token = _screen._tokens[foe.id]
	var mega = token.get_node_or_null("Mega")
	t.check(mega != null and mega.get_node("Digits").text == "-900" and mega.z_index > 20, "a mega number above the others")
	var place: Vector2 = token.mega_place(Vector2(1275, -40), Vector2(160, 60))
	t.check(place.y >= 46.0 and place.x + 160.0 <= 1280.0, "it stays under the header and on screen")
	_close()


## Burn on an enemy takes the steps of hits, in Fire and under them; other causes stay as they were.
func _test_burn_numbers() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.max_hp = 1000
	var play: RefCounted = load("res://scripts/screens/battle_playback.gd").new(_screen)
	var token = _screen._tokens[foe.id]
	var burn := {"type": "lose_hp", "target": foe.id, "cause": "Burn", "hp": 100}
	var fire: Color = load("res://scripts/ui/ui_kit.gd").element_color(CardData.Element.FIRE)
	var last := func() -> Label:
		return token.find_children("*", "Label", false, false).back()
	play.on_lose_hp(burn.merged({"amount": 50}))
	var small: Label = last.call()
	var size_of := func(label: Label) -> int: return label.get_theme_font_size("font_size")
	t.check(size_of.call(small) == 22 and small.get_theme_color("font_color") == fire, "a small Burn: normal size in Fire")
	play.on_lose_hp(burn.merged({"amount": 200}))
	var big: Label = last.call()
	t.check(size_of.call(big) == _screen.BIG_HIT_FONT and big.get_theme_color("font_color") == fire, "a big Burn")
	play.on_lose_hp(burn.merged({"amount": 900}))
	var mega = token.get_node_or_null("BurnMega")
	t.check(mega != null and mega.get_node("Digits").text == "-900" and mega.z_index < 20
			and token.get_node_or_null("Mega") == null, "a mega Burn, under the hit numbers")
	play.on_lose_hp(burn.merged({"amount": 900, "cause": "Poison"}, true))
	var other: Label = last.call()
	t.check(size_of.call(other) == 18 and other.get_theme_color("font_color") == Color("c77dff"), "other causes stay")
	_close()


## The Detonate icon, and the hot glow from Mult 5 on.
func _test_detonate_shows() -> void:
	await _open({Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var sim: BattleSim = _screen.sim
	_screen.energy = 10
	_give(["supernova_core", "fireball"])
	var view = _screen._hand_view
	var of := func(id: String):
		return view.cards().filter(func(c) -> bool: return c.key.get_slice(":", 1) == id)[0]
	var bomb = of.call("supernova_core")
	t.check(not bomb.lit() and bomb.face.modulate == Color.WHITE, "under x5 a Detonate only glows")
	t.check(bomb.face.find_child("ComboIcon", true, false).size.x > of.call("fireball").face.find_child("ComboIcon", true, false).size.x * 1.3,
			"the bomb is larger than the other icons")
	sim.mult.add(5.0, &"cards")
	_screen._after_events()
	t.check(bomb.lit() and not of.call("fireball").lit() and bomb.face.modulate != Color.WHITE, "from x5 the Detonate lights up")
	sim.mult.count_card(CardData.Element.FIRE, 1, CardData.ComboType.DETONATE)
	sim.mult.end_detonate()
	_apply()
	t.check(not bomb.hot, "and it stops after the Detonate")
	_close()
	var tiles = load("res://scripts/ui/offer_tile.gd")
	var reward: Control = tiles.for_card(t.card("supernova_core"), 1)
	var plain: Control = tiles.for_card(t.card("fireball"), 1)
	t.check(reward.get_node_or_null("Detonate") != null and plain.get_node_or_null("Detonate") == null, "a Detonate offer has the bomb badge")
	reward.free()
	plain.free()


## Gold earned in a fight: coins over the field, the counter, the parts on the victory screen and
## the gold trait of a hero.
func _test_gold() -> void:
	var data: Resource
	for id: StringName in t.lib.cards:
		var card: Resource = t.lib.cards[id]
		if card.unit != null and card.unit.hero_class != null and card.unit.hero_class.kill_gold > 0 and not card.shelved:
			data = card
			break
	var hero := CardInstance.new(data)
	await _open({Vector2i(3, 6): hero})
	var earned: Control = _screen._header.get_node("Earned")
	t.check(not earned.visible and earned.tooltip_text.contains("when you win"), "no gold counter before something is earned")
	var sim: BattleSim = _screen.sim
	var unit: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER and not u.is_commander)[0]
	var foe: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY)[0]
	var events: Array[Dictionary] = []
	for i in 3:
		events.append({"type": "gold", "unit": unit.id, "at": foe.id, "amount": 5, "kind": &"kill"})
	events.append({"type": "gold", "unit": sim.commander.id, "at": "", "amount": 2, "kind": &"recipe"})
	_screen._play._apply_events(events)
	await t.process_frame
	var pops: Array = _screen._gold_pops
	t.check(pops.size() == 4 and pops[0].get_node("Value").text == "+5", "a coin per payment")
	var apart := true
	for i in pops.size():
		for j in range(i + 1, pops.size()):
			apart = apart and not pops[i].get_global_rect().intersects(pops[j].get_global_rect())
	t.check(apart, "coins do not cover each other")
	t.check(earned.visible and earned.get_node("Value").text == "+17", "the counter adds them up: " + earned.get_node("Value").text)

	var shot := {"unit": unit.id, "target": foe.id, "events": [{"type": "damage", "target": foe.id}] as Array[Dictionary]}
	_screen._shots.append(shot)
	t.check(_screen._play._wait_for_shot({"type": "gold", "unit": unit.id, "at": foe.id, "amount": 5, "kind": &"kill"}, {})
		and shot["events"].size() == 2, "a kill by a projectile pays when it lands")
	_screen._shots.clear()

	var kit = load("res://scripts/ui/victory_panel.gd")
	var panel = kit.new().setup(true, 3.0, 40, sim.team_stats(), sim.source_stats(), [], t.lib, 1.0,
		EncounterData.Kind.NORMAL, 3)
	panel.show_gold_parts([{"kind": &"kill", "unit": unit.id, "amount": 10}, {"kind": &"card", "unit": sim.commander.id, "amount": 4},
		{"kind": &"recipe", "unit": sim.commander.id, "amount": 6}] as Array[Dictionary])
	_screen.add_child(panel)
	var tip: String = panel._boxes[2].tooltip_text
	t.check(tip.contains("Fight reward: 20") and tip.contains("Bounty (%s): 10" % data.display_name)
		and tip.contains("Recipes: 6\nCards: 4\nInterest: 3"), "the gold tooltip lists the parts: " + tip)

	var heroes = load("res://scripts/ui/hero_panel.gd")
	var details = heroes.new()
	_screen.add_child(details)
	details.show_hero(hero, unit)
	var row: Node = details.find_child("GoldTrait", true, false)
	t.check(row != null and row.get_node("Words").tooltip_text == data.unit.hero_class.gold_text(1), "the hero panel names the gold trait")
	_screen.queue_free()
	await t.process_frame

