extends RefCounted
## The run header, team screen and placing heroes in battle. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_team_screen() -> void:
	await t.process_frame
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	t.starters(run)
	var team_script: GDScript = load("res://scripts/ui/team_screen.gd")
	var map: Control = load("res://scenes/screens/map.tscn").instantiate()
	t.root.add_child(map)
	await t.process_frame
	run.add_relic(t.plain_relic("ui_a", CardData.Rarity.COMMON))
	var openers: Array = [["TeamButton", 0], ["DeckButton", 1], ["ElementsButton", 3], ["Relic_ui_a", 2]]
	for opener: Array in openers:
		t.check(t._press(map, opener[0]), "%s can be pressed" % opener[0])
		var opened := map.find_child("TeamScreen", false, false)
		t.check(opened != null and opened.tab == opener[1], "%s opens its tab" % opener[0])
		if opened != null:
			opened.free()
	var screen: Control = team_script.open(map)

	# Heroes: one, then twenty.
	for count: int in [1, 20]:
		var first: CardInstance = run.heroes()[0]
		for hero: CardInstance in run.heroes():
			run.deck.erase(hero)
		run.board.clear()
		run.deck.append(first)
		var data: Array[CardData] = t._class_heroes()
		for i in count - 1:
			run.deck.append(CardInstance.new(data[i % data.size()]))
		screen.show_tab(0)
		await t.process_frame
		var shown: int = run.heroes().filter(func(h: CardInstance) -> bool:
			return screen.find_child("Hero_%d" % h.uid, true, false) != null).size()
		t.check(shown == count and screen.find_child("Hero_%d" % run.you.uid, true, false) != null,
			"%d heroes and you are listed: %d" % [count, shown])
		_check_reachable(screen, "%d heroes" % count)

	# Gear: from the bag to a hero, to you, back to the bag.
	run.player_class = t.lib.classes[&"mage"] # David wears no items.
	run._update_you_slots()
	var gear := CardInstance.new(t._plain_gear(1, 0))
	run.deck.append(gear)
	var tab: Control = screen.heroes_tab
	var hero: CardInstance = run.heroes()[0]
	tab.refresh()
	t.check(tab.find_child("Gear_%d" % gear.uid, true, false) != null, "the bag lists loose gear")
	_tap(tab, "Gear_%d" % gear.uid)
	_tap(tab, "Hero_%d" % hero.uid)
	t.check(hero.items.has(gear), "gear goes from the bag to a hero")
	_tap(tab, "Slot_0")
	_tap(tab, "Hero_%d" % run.you.uid)
	t.check(run.you.items.has(gear) and not hero.items.has(gear), "and from a hero to you")
	_tap(tab, "Hero_%d" % run.you.uid)
	var slot: Object = tab.find_child("Slot_0", true, false)
	slot.right_clicked.emit(slot)
	t.check(run.you.items.is_empty() and run.bag().has(gear), "right click empties the slot")
	run.player_class = t.lib.classes[&"warrior"]
	run._update_you_slots()

	# Merging: a Nature hero onto a Mech hero asks in a popup.
	run.merges_left = 1 # A new run has none before its first fight.
	var other: CardInstance = run.heroes()[1]
	hero.origin = CardInstance.Origin.NATURE
	other.origin = CardInstance.Origin.MECH
	run.merges_left = 9
	tab.put_down()
	run.merges_left = 1 # None before the first fight.
	_tap(tab, "Hero_%d" % other.uid)
	_tap(tab, "Hero_%d" % hero.uid)
	var popups := screen.find_children("*", "Control", false, false).filter(
		func(c: Node) -> bool: return c.get_script() == load("res://scripts/ui/merge_popup.gd"))
	t.check(popups.size() == 1, "a merge can be started")
	for popup: Node in popups:
		popup.free()

	# Every skill text fits its box.
	var too_long: PackedStringArray = []
	for card_data: CardData in t._class_heroes():
		var unit := card_data.unit
		var longest := ""
		for level in range(1, t.lib.rules.max_level + 1):
			for index in HeroSkill.choices(level):
				var text := HeroSkill.describe(unit, index, level, unit.skill_power_at(level))
				if text.length() > longest.length():
					longest = text
		var merged := FusionSkillData.of(unit) # Cast by a merged hero.
		if merged != null and merged.describe(unit, t.lib.rules.max_level).length() > longest.length():
			longest = merged.describe(unit, t.lib.rules.max_level)
		tab.set_skill_text(longest, unit.element)
		if not tab.text_fits():
			too_long.append(String(card_data.id))
	t.check(too_long.is_empty(), "the longest skill texts fit: %s" % ", ".join(too_long))

	# Deck: equal copies share a tile; a big deck scrolls.
	for data: CardData in t.lib.active_cards().filter(func(c: CardData) -> bool: return c.is_combat_card()):
		run.deck.append(CardInstance.new(data))
		run.deck.append(CardInstance.new(data))
	screen.show_tab(1)
	await t.process_frame
	var owned: Array = run.deck.filter(func(c: CardInstance) -> bool: return c.data.is_combat_card() or c.data.is_gear())
	var missing: Array = team_script.stacks(owned).filter(func(group: Array) -> bool:
		return screen.find_child("Card_%d" % group[0].uid, true, false) == null)
	t.check(missing.is_empty() and team_script.stacks(owned).size() < owned.size(), "every card has its tile or shares one")
	_check_reachable(screen, "a big deck")
	t._press(screen, "Card_%d" % owned[0].uid)
	var offer := screen.find_child("OfferPopup", false, false)
	t.check(offer != null and offer.find_child("Buy", true, false) == null, "a card opens without a Buy button")
	offer.free()

	# Relics: none, then many, with a blessing and a curse.
	run.relics.clear()
	run.blessings.clear()
	run.afflictions.clear()
	screen.show_tab(2)
	await t.process_frame
	t.check(screen.find_children("Tile_*", "Button", true, false).is_empty(), "no relics, no tiles")
	_check_reachable(screen, "0 relics")
	for i in 40:
		run.add_relic(t.plain_relic("many_%d" % i, CardData.Rarity.COMMON))
	var blessing: RelicData = t.lib.blessings.values()[0]
	var curse: RelicData = load("res://data/afflictions/frailty.tres")
	run.blessings.append({"relic": blessing, "fights": 2})
	run.afflictions.append(curse)
	screen.show_tab(2)
	await t.process_frame
	t.check(screen.find_children("Tile_*", "Button", true, false).size() == 42
		and screen.find_child("Tile_%s" % blessing.id, true, false) != null
		and screen.find_child("Tile_%s" % curse.id, true, false) != null, "40 relics, the blessing and the curse show")
	_check_reachable(screen, "40 relics")

	# Elements: every pair has its combo.
	screen.show_tab(3)
	await t.process_frame
	var view: Node = screen.find_child("Elements", true, false)
	var view_script: GDScript = load("res://scripts/ui/elements_view.gd")
	var example: Array = view_script.ORDER_EXAMPLE
	var order := TeamMult.new(t.lib.rules, func(_kind: String, _data: Dictionary) -> void: pass)
	for i in example.size():
		var chain: bool = example[i][1] == CardData.ComboType.CHAIN
		var was := order.value()
		var fits: bool = order.fits(example[i][0]) or not chain
		order.count_card(example[i][0], 1, example[i][1])
		var shown: String = (view.find_child("Gain_%d" % i, true, false) as Label).text
		t.check(fits and (not chain or is_equal_approx(shown.to_float(), snappedf(order.value() - was, 0.01))),
			"card order example, card %d: %s" % [i, shown])
	var ring: Array = view_script.RING
	for a: int in ring:
		for b: int in ring:
			if a == b:
				continue
			view.select(a)
			view.select(b)
			var combo: SkillComboData = view_script.combo_of(a, b)
			var title: Label = view.find_child("ComboName", true, false)
			t.check(combo != null and combo.matches(a, b) and title.text == combo.display_name, "combo of %d and %d" % [a, b])

	# Keys: Q and E switch tabs, M still toggles the music, Esc closes.
	var saves := t.root.get_node("/root/SaveManager")
	var music: bool = saves.music_on
	screen.show_tab(0)
	await t.process_frame
	t.press_key(KEY_E)
	t.check(screen.tab == 1, "E goes to the next tab")
	t.press_key(KEY_Q)
	t.press_key(KEY_Q)
	t.check(screen.tab == 3, "Q goes back and wraps")
	t.press_key(KEY_M)
	t.check(saves.music_on != music and screen.tab == 3, "M still toggles the music")
	t.press_key(KEY_M)
	t.press_key(KEY_ESCAPE)
	t.check(screen.is_queued_for_deletion(), "Esc closes")
	map.free()
	run.blessings.clear()
	run.afflictions.clear()


func _tap(node: Node, child: String) -> void:
	var icon: Object = node.find_child(child, true, false)
	t.check(icon != null, "%s is there" % child)
	if icon != null:
		icon.clicked.emit(icon)


## Every button is on the screen, or in a scroll area that is.
func _check_reachable(screen: Control, what: String) -> void:
	var area := Rect2(0, 0, 1280, 720)
	var out: PackedStringArray = []
	for node: Control in screen.find_children("*", "Control", true, false):
		if not (node is BaseButton or node is ScrollContainer or node.has_signal("right_clicked")) or not node.is_visible_in_tree():
			continue
		var parent := node.get_parent()
		while parent != screen and not parent is ScrollContainer:
			parent = parent.get_parent()
		if parent == screen and not area.encloses(node.get_global_rect()):
			out.append("%s %s" % [node.name, node.get_global_rect()])
	t.check(out.is_empty(), "%s stays on screen: %s" % [what, ", ".join(out)])


func _header_texts(node: Node, texts: PackedStringArray) -> PackedStringArray:
	for child in node.get_children():
		if child is Label or child is Button:
			texts.append(child.text)
		_header_texts(child, texts)
	return texts


func test_run_header() -> void:
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	t.starters(run)
	run.relics.clear()
	run.afflictions.assign([t.lib.afflictions[&"open_wound"]])
	for count: int in [0, 25, 60]:
		run.relics.assign(t.lib.relics.values().slice(0, count))
		for keep_free: float in [0.0, 200.0]:
			var host := Control.new()
			host.size = Vector2(1280, 720)
			t.root.add_child(host)
			var bar: HBoxContainer = ui.run_header(host, keep_free)
			await t.process_frame
			await t.process_frame
			var texts := _header_texts(bar, [])
			var all := " ".join(texts)
			t.check(not all.contains("Cards") and not all.contains("Relics") and not all.contains("HP") and not all.contains("Gold") and not all.contains("Warrior"),
				"the header has no words for its numbers: " + all)
			t.check(texts.has("%d/%d" % [run.hp, run.max_hp]) and texts.has(str(run.gold)), "HP and gold: " + all)
			t.check(bar.get_node("Hp").tooltip_text.contains(run.player_class.passive_text()), "the class passive is in the heart's tooltip")
			t.check(bar.get_node("Curses").tooltip_text.contains(t.lib.afflictions[&"open_wound"].display_name), "curses are named in the tooltip")
			var shown := 0
			var right := 0.0
			for relic: RelicData in run.relics:
				var icon := bar.find_child("Relic_%s" % relic.id, true, false) as Control
				if icon != null:
					shown += 1
					right = maxf(right, icon.get_global_rect().end.x)
			var more := bar.find_child("MoreRelics", true, false) as Button
			if more != null:
				right = more.get_global_rect().end.x
			t.check(right <= 1280 - 16 - keep_free and bar.get_global_rect().end.x <= 1280 - 16 - keep_free + 0.5, "%d relics fit in the bar: %d" % [count, int(right)])
			t.check(shown == count or (more != null and more.text == "+%d" % (count - shown)), "%d relics are all reachable" % count)
			t.check(count != 25 or keep_free > 0.0 or shown == 25, "25 relics all show on a screen without buttons")
			host.free()
	run.relics.clear()
	run.afflictions.clear()


func test_placement_spots() -> void:
	var at := Vector2i(3, 5)
	var other := Vector2i(1, 7)
	var screen: Control = await t._battle_screen(1, {at: CardInstance.new(t.card("mosswarden"))})
	var board: Control = screen._board
	var free: Vector2 = board.cell_center(other)
	screen._prep.open_place()
	screen._prep._update_spots({}, free)
	t.check(board.show_spots and board.landing == Vector2i(-1, -1), "placing shows the dots, nothing lights up")
	screen._prep.open_equip()
	screen._prep._update_spots({}, free)
	t.check(not board.show_spots, "no dots on the equip screen")
	screen._prep.open_place()
	screen._prep._update_spots({"hero_cell": at}, free)
	t.check(board.show_spots and board.landing == other, "carrying a hero shows the dots and where it lands")
	screen._prep._update_spots({"hero_cell": at}, board.cell_center(Vector2i(3, 1)))
	t.check(board.landing == Vector2i(-1, -1), "a hero can't land on the enemy side")
	screen._start_fight()
	t.check(not board.show_spots and board.landing == Vector2i(-1, -1), "no dots in the fight")
	screen.free()


func test_missing_cells_on_screen() -> void:
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	t.starters(run)
	for id: int in run.map.size():
		if run.map[id].floor_index == 1:
			run.current_node = id
			break
	run.map[run.current_node].encounter = t.lib.encounters[&"goblins"]
	var hero := CardInstance.new(t.card("mosswarden"))
	run.deck.append(hero)
	run.board.clear()
	run.board[Vector2i(0, 9)] = hero
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	var layout: BoardLayout = screen._board.layout
	var cell: Vector2i = run.hero_cell(hero)
	t.check(layout.id == &"verdant_steps" and run.board.size() == 1 and layout.has_cell(cell), "a hero on a missing cell moves to an existing one")
	t.check(not screen._prep._can_drop(Vector2i(0, 9), {"hero_cell": cell}) and screen._prep._can_drop(Vector2i(3, 9), {"hero_cell": cell}),
		"heroes can't be put on missing cells")
	screen._start_fight()
	t.check(screen.sim.layout == layout, "the fight uses the layout of the screen")
	screen.free()


func test_battle_steps() -> void:
	t.root.size = Vector2i(1280, 720)
	var screen := await t._battle_screen(0)
	var team: Node = screen.get("_team")
	var equip: Control = team.get("equip_screen")
	t.check(screen.phase == screen.Phase.PLACE and not equip.visible, "a fight opens on the field")
	(screen.find_child("Equip", true, false) as Button).pressed.emit()
	t.check(screen.phase == screen.Phase.EQUIP and equip.visible, "Equip opens the equip screen")
	t.check(not (team.get("details") as Control).visible, "no details by default")
	(screen.find_child("EquipStart", true, false) as Button).pressed.emit()
	t.check(screen.phase == screen.Phase.FIGHT and not equip.visible, "with nothing to do it starts in one click")
	screen.free()

	var hero := CardInstance.new(t.card("aegis_01"))
	hero.origin = CardInstance.Origin.MECH
	screen = await t._battle_screen(2, {Vector2i(3, 6): hero})
	team = screen.get("_team")
	equip = team.get("equip_screen")
	var row: Control = team.get("row")
	screen._prep.open_equip()
	var token: Node = screen.get("_board").token_on(Vector2i(3, 6))
	t.check(equip.get("tiles").size() == 2 and not row.visible, "the loose skills lie in the tray")
	t.check(token.find_child("Origin", true, false) != null, "origin badge in preparation")
	(screen.find_child("PlaceHeroes", true, false) as Button).pressed.emit()
	token = screen.get("_board").token_on(Vector2i(3, 6))
	t.check(screen.phase == screen.Phase.PLACE and not equip.visible and row.visible, "Place heroes leads to the field")
	(screen.find_child("Equip", true, false) as Button).pressed.emit()
	t.check(screen.phase == screen.Phase.EQUIP and equip.visible, "Equip returns to the first step")
	screen._prep.open_place()
	screen.get("_team").call("put_down")
	token = screen.get("_board").token_on(Vector2i(3, 6))

	var details: Control = team.get("details")
	for dismiss in ["field", "right", "esc"]:
		await t._click(t._center(screen, Vector2i(3, 6)))
		t.check(details.visible, "clicking a hero shows it (%s)" % dismiss)
		if dismiss == "field":
			await t._click(t._center(screen, Vector2i(6, 9)))
		elif dismiss == "right":
			await t._click(t._center(screen, Vector2i(6, 9)), MOUSE_BUTTON_RIGHT)
		else:
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			t.root.push_input(escape)
			await t.process_frame
		t.check(not details.visible, "%s closes the details" % dismiss)
	screen.call("_start_fight")
	t.check(not row.visible and not equip.visible and not details.visible, "no row or details in the fight")
	token = screen.get("_tokens").values()[0]
	t.check(screen.get("_board").token_on(Vector2i(3, 6)).find_child("Origin", true, false) == null, "no origin badge in the fight")
	await t._click(t._center(screen, Vector2i(3, 6)))
	t.check(details.visible, "clicking a hero in the fight shows it")
	await t._click(t._center(screen, Vector2i(6, 7)))
	screen._process(1.0)
	t.check(not details.visible, "a click on the field closes it in the fight too")
	screen.free()


## The Details panel lies right of the field: it covers no cell, and closes while a piece is carried.
func test_placement_under_details() -> void:
	t.root.size = Vector2i(1280, 720)
	var other := CardInstance.new(t.card("aegis_01"))
	var screen := await t._battle_screen(0, {Vector2i(6, 9): other})
	var team: Node = screen.get("_team")
	var details: Control = team.get("details")
	var run: Node = t.root.get_node("RunState")
	var moss: CardInstance = run.bench()[0]
	screen.get("_prep").call("open_place")
	team.call("open", other)
	for y in range(5, BattleSim.BOARD_HEIGHT):
		for x in BattleSim.BOARD_WIDTH:
			t.check(not details.get_global_rect().has_point(t._center(screen, Vector2i(x, y))), "Details leaves %s free" % Vector2i(x, y))
	# Click-hold.
	team.call("pick_up", moss)
	team.call("show_details", true)
	t.check(not details.visible, "Details stays closed while a piece is held")
	await t._click(t._center(screen, Vector2i(1, 5)))
	t.check(run.board.get(Vector2i(1, 5)) == moss, "click places it")
	# Drag from the board to the neighbour.
	team.call("open", other)
	var from := t._center(screen, Vector2i(6, 9))
	var to := t._center(screen, Vector2i(0, 6))
	t._mouse(from, true)
	t._mouse(from + Vector2(-30, -10), null, MOUSE_BUTTON_LEFT, from)
	await t.process_frame
	t.check(not details.visible, "Details closes when a drag starts")
	t._mouse(to, null, MOUSE_BUTTON_LEFT, from + Vector2(-30, -10))
	t._mouse(to, false)
	await t.process_frame
	t.check(run.board.get(Vector2i(0, 6)) == other, "drag moves a hero")
	screen.free()


func test_battle_speed() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var before: float = save.battle_speed
	var screen := await t._battle_screen(0)
	screen._start_fight()
	(screen.find_child("Speed4", true, false) as Button).pressed.emit()
	screen.free()
	save.battle_speed = 1.0
	save.load_game()
	t.check(save.battle_speed == 4.0, "the fight speed is saved")
	screen = await t._battle_screen(0)
	var fast := screen.find_child("Speed4", true, false) as Button
	t.check(screen.speed == 4.0 and fast.button_pressed,
		"the next fight keeps 4x and shows it selected")
	t.check(not (screen.find_child("Speed1", true, false) as Button).button_pressed, "only one speed is selected")
	screen.free()
	save.set_battle_speed(before)


func test_hero_row() -> void:
	t.root.size = Vector2i(1280, 720)
	var on_board := CardInstance.new(t.card("aegis_01"))
	var screen := await t._battle_screen(0, {Vector2i(3, 6): on_board})
	var run: Node = t.root.get_node("RunState")
	var team: Node = screen.get("_team")
	var row: Control = team.get("row")
	var board: Control = screen.get("_board")
	screen.get("_prep").call("open_place")
	await t.process_frame
	t.check(row.visible, "placing opens with the heroes below the field")
	t.check(not board.show_zones, "no zone stripes with nothing carried")

	var moss: CardInstance = run.bench()[0]
	var waiting := row.find_child("Hero_%d" % moss.uid, true, false)
	var there := row.find_child("Hero_%d" % on_board.uid, true, false)
	t.check(waiting != null and there != null and waiting.get_index() < there.get_index(),
		"the row lists every hero, who waits first")
	t.check(there.find_child("Placed", true, false) != null and waiting.find_child("Placed", true, false) == null,
		"only the hero on the field is marked")
	there.emit_signal("clicked", there)
	t.check(team.get("held") == null and team.get("selected") == on_board and row.visible,
		"a click on a placed hero only selects it")
	team.call("select", null)
	there = row.find_child("Hero_%d" % on_board.uid, true, false)
	await t._drag(there.get_global_rect().get_center(), t._center(screen, Vector2i(5, 8)))
	t.check(run.board.get(Vector2i(5, 8)) == on_board and not run.board.has(Vector2i(3, 6)),
		"a placed hero moves when dragged out of the row")
	run.move_hero(Vector2i(5, 8), Vector2i(3, 6))
	screen.get("_prep").call("_refresh_team")
	team.call("select", null)
	var energy: int = screen.energy
	team.call("pick_up", moss)
	var glow: Dictionary = board.get("_cells")
	t.check(glow[Vector2i(0, 9)].highlighted and glow[Vector2i(6, 5)].highlighted and glow[Vector2i(3, 6)].highlighted
		and not glow[Vector2i(3, 2)].highlighted, "every cell the hero can go to glows, also to swap")
	team.call("put_down")
	t.check(row.visible and not glow[Vector2i(0, 9)].highlighted, "cancelling clears the glow")
	team.call("pick_up", moss)
	await t._click(t._center(screen, Vector2i(1, 7)))
	t.check(run.board.get(Vector2i(1, 7)) == moss and not row.visible, "nothing left to place: the hand takes its place")
	t.check((screen.get("_heroes_button") as Button).visible, "the heroes can still be opened when all of them are placed")

	# Dragging it off the field onto the drop zone refunds the energy.
	team.call("select", null)
	var from := t._center(screen, Vector2i(1, 7))
	var to: Vector2 = (team.get("stash") as Control).position + Vector2(60, 60)
	t._mouse(from, true)
	t._mouse(from + Vector2(30, 20), null, MOUSE_BUTTON_LEFT, from)
	await t.process_frame
	await t.process_frame
	t.check((team.get("stash") as Control).visible and row.visible, "carrying a hero off the field shows the bench zone")
	t._mouse(to, null, MOUSE_BUTTON_LEFT, from + Vector2(30, 20))
	t._mouse(to, false)
	await t.process_frame
	await t.process_frame
	t.check(run.bench().has(moss) and screen.energy == energy, "dropped there it goes back and is refunded")
	t.check(row.visible and not (team.get("stash") as Control).visible, "and the row returns")
	screen.call("_start_fight")
	t.check(not row.visible and not (screen.get("_heroes_button") as Button).visible and not board.show_zones, "nothing of it in the fight")
	screen.free()
