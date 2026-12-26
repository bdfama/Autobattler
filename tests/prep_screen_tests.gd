extends RefCounted
## The preparation: the equip screen (step 1) and the hero cards below the field (step 2).
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are not named by class here.

var t ## The test run: check(), card() and the battle screen helpers.
var _run: Node


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	_run = t.root.get_node("RunState")
	await _test_equipping()
	await _test_main_button()
	await _test_row_and_back()
	await _test_full_house()
	_run.deck.clear()


func _on_field() -> Dictionary:
	return {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))}


func _enter() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	t.root.push_input(key)
	await t.process_frame


func _test_equipping() -> void:
	var screen: Control = await t._battle_screen(2, _on_field())
	var team: Node = screen._team
	var equip: Control = team.equip_screen
	t.check(screen.phase == screen.Phase.PLACE and not equip.visible, "a fight opens on the field")
	var button: Button = screen._equip_button
	t.check(button.visible and button.get_node_or_null("EquipMark") != null
		and button.get_node("EquipMark/Count").text == "2", "the Equip button counts the loose skills")
	button.pressed.emit()
	t.check(screen.phase == screen.Phase.EQUIP and equip.visible, "Equip opens the equip screen")
	t.check(equip.cards.size() == 2, "a panel per hero, none for you without slots")
	t.check(equip.cards[0].find_child("Tag", true, false).text == "On field"
		and equip.cards[1].find_child("Tag", true, false).text == "Bench",
		"those on the field first, then the bench")
	t.check(equip.pulsing(), "loose skills with a free slot pulse")
	var hero: CardInstance = equip.cards[0].piece
	var gear: CardInstance = equip.tiles[0].piece
	equip.tiles[0].clicked.emit(equip.tiles[0])
	equip.show_carry(team.held)
	var slots: Array = equip.cards[0].slots
	t.check(team.held == gear and slots[0].carry_state() == 1 and slots[1].carry_state() == -1, "accepting slots glow, locked ones dim")
	slots[1].clicked.emit(slots[1])
	t.check(hero.items.is_empty() and team.held == gear and equip.find_child("Notice", true, false).text.begins_with("This slot opens"),
		"a locked slot refuses")
	t.check(not slots[1].can_drop_check.call(slots[1], {"card": gear}), "also a drop")
	slots[0].clicked.emit(slots[0])
	t.check(hero.items == [gear] and team.held == null, "click a skill, then a slot")
	t.check(equip.cards[0].slots[0].carry_state() == 0 and equip.tiles.size() == 1, "nothing glows after it")

	# By drop data: back to the tray, then onto a hero's panel.
	var tray: Control = equip.tray
	t.check(tray.can_drop_check.call({"card": gear}), "worn gear can go back to the tray")
	tray.dropped.emit({"card": gear})
	t.check(hero.items.is_empty() and equip.tiles.size() == 2, "dragged back into the tray")
	var other: Control = equip.cards[1]
	t.check(other.can_drop_check.call(other, {"card": gear}), "a panel takes gear")
	other.dropped.emit(other, {"card": gear})
	t.check(other.piece.items == [gear], "dropped on a hero")

	equip.cards[0].portrait_clicked.emit(equip.cards[0])
	t.check(team.hero_panel.visible and team.selected == hero and not team.summary.visible, "a portrait opens the details")
	team.close_details()
	t.check(not team.hero_panel.visible and team.selected == null, "and Close leaves nothing selected")
	screen.free()


func _test_main_button() -> void:
	var screen: Control = await t._battle_screen(0, _on_field())
	var equip: Control = screen._team.equip_screen
	t.check(screen._equip_button.get_node_or_null("EquipMark") == null, "nothing waits: no mark")
	screen._prep.open_equip()
	t.check(equip.main_button() == equip.place_button and equip.place_button.text == "Place heroes"
		and not equip.start_button.visible, "someone can be placed: the main button leads to the field")
	await _enter()
	t.check(screen.phase == screen.Phase.PLACE, "Enter presses it")
	screen._prep.auto_place(_run.bench()[0])
	screen._prep.open_equip()
	t.check(equip.main_button() == equip.start_button and equip.start_button.visible and equip.place_button.visible
		and equip.place_button.theme_type_variation != &"PrimaryButton", "all placed: Start battle is orange, the field beside it")
	await _enter()
	t.check(screen.phase == screen.Phase.FIGHT, "leaving everything as it is takes one press")
	screen.free()


func _test_row_and_back() -> void:
	var screen: Control = await t._battle_screen(0, _on_field())
	var team: Node = screen._team
	screen._prep.open_place()
	var moss: CardInstance = _run.bench()[0]
	var card: Control = team.row.find_child("Hero_%d" % moss.uid, true, false)
	var energy: int = screen.energy
	card.clicked.emit(card)
	screen._prep._on_drop(Vector2i(1, 7), {"card": moss})
	t.check(_run.board.get(Vector2i(1, 7)) == moss, "a card goes to a cell")
	screen._prep.open_equip()
	screen._prep.open_place()
	t.check(_run.board.get(Vector2i(1, 7)) == moss and _run.board.size() == 2 and screen.energy == energy, "Equip and back keeps the field")
	screen._prep.show_heroes()
	team.bench_requested.emit(moss)
	t.check(_run.bench().has(moss) and screen.energy == energy, "back to the bench, with the energy back")
	screen.free()


## A panel per hero on the equip screen, many cards in the row, nothing over the You bar or buttons.
func _test_full_house() -> void:
	var on_field := {}
	for i in 7:
		var hero := CardInstance.new(t.card("aegis_01"))
		on_field[Vector2i(i, 5 if i < 3 else 8)] = hero
	var screen: Control = await t._battle_screen(1, on_field)
	var equip: Control = screen._team.equip_screen
	screen._prep.open_equip()
	await t.process_frame
	t.check(equip.cards.size() == 8, "eight panels")
	var area: Rect2 = equip.find_child("Heroes", true, false).get_global_rect()
	t.check(equip.cards.slice(0, 8).all(func(c: Control) -> bool: return area.grow(1).encloses(c.get_global_rect())),
		"eight fit without scrolling")
	screen._prep.open_place()
	screen._prep.show_heroes()
	await t.process_frame
	var cards: Array = screen._team.row.cards
	var busy: Array = [screen._you_bar, screen._start_button, screen._equip_button, screen._heroes_button, screen._hand_button]
	var clear := true
	for card: Control in cards:
		var rect := card.get_global_rect()
		clear = clear and rect.position.x >= 330.0 and rect.end.x <= 1280.0 and rect.end.y <= 720.0 \
			and busy.all(func(b: Control) -> bool: return not b.get_global_rect().intersects(rect))
	t.check(cards.size() == 8 and clear, "the row keeps clear of the You bar and the buttons")
	screen.free()
