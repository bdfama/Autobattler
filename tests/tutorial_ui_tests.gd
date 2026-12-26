extends RefCounted
## The tutorial on screen: its button, the first game and replay in the main menu, every step on a real screen, Skip, resume and the texts.

const TEST_RUN := "user://test_tutorial_ui_run.json"
const SCREEN := Rect2(0, 0, 1280, 720)

var t: SceneTree
var _run: Node
var _save: Node
var _bus: Node
var _main: Node
var _guide: CanvasLayer
var _ids: Array[StringName] = []
var _texts: Array[String] = []
var _bad_boxes: Array[String] = []
var _stuck: Array[String] = []
var _covered: Array[String] = []
var _bad_wisps: Array[String] = []


func _init(tree: SceneTree) -> void:
	t = tree


func run() -> void:
	_run = t.root.get_node("RunState")
	_save = t.root.get_node("SaveManager")
	_bus = t.root.get_node("EventBus")
	var kept := [_save.tutorial_done, _save.last_class, _save.last_played, _save.battle_speed,
			_save.runs_played, _save.runs_won, _save.best_floor,
			t.root.get_node("CardDB").rules.start_relic_enabled, RunSave.game_path, _save.achievements]
	_save.achievements = PackedStringArray()
	RunSave.game_path = TEST_RUN
	t.root.get_node("CardDB").rules.start_relic_enabled = true
	_main = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(_main)
	await _frames(3)
	_guide = _main.find_child("TutorialGuide", false, false)
	await _test_first_game()
	await _test_replay()
	await _test_button()
	await _test_steps()
	await _test_early_close()
	_check_texts()
	_check_lines()
	await _test_achievements()
	await _test_skip_and_resume()
	_main.queue_free()
	await _frames(2)
	_save.tutorial_done = kept[0]
	_save.last_class = kept[1]
	_save.last_played = kept[2]
	_save.battle_speed = kept[3]
	t.root.get_node("CardDB").rules.start_relic_enabled = kept[7]
	_save.runs_played = kept[4]
	_save.runs_won = kept[5]
	_save.best_floor = kept[6]
	RunSave.clear()
	RunSave.game_path = kept[8]
	_save.achievements = kept[9]
	_run.start_run(t.lib.classes[&"warrior"], 1)


func _frames(count: int = 3) -> void:
	for i in count:
		await t.process_frame


func _screen() -> Node:
	var found: Node = null
	for child in _main.get_children():
		if child.scene_file_path.begins_with("res://scenes/screens/") and not child.is_queued_for_deletion():
			found = child
	return found


func _go(screen_name: String) -> Node:
	_bus.go_to(screen_name)
	await _frames()
	return _screen()


func _setup_screen(class_id: String) -> Button:
	_save.last_class = class_id
	var screen := await _go("player_setup")
	return screen.find_child("Tutorial", true, false) as Button


## Opens the main menu without a running run and presses New game; returns where it led.
func _new_game() -> String:
	var menu := await _go("main_menu")
	(menu.find_child("NewGame", true, false) as Button).pressed.emit()
	await _frames()
	return _bus.current_screen


func _unplayed() -> void:
	RunSave.clear()
	_save.tutorial_done = false
	_save.runs_played = 0
	_run.active = false


func _test_first_game() -> void:
	_unplayed()
	var to := await _new_game()
	t.check(to == "map" and _run.active and _run.tutorial.on and _save.last_played == "warrior"
			and _save.last_class == "warrior", "tutorial_ui: the first New game is the tutorial")
	_run.end_run(false) # Lost.
	RunSave.clear()
	t.check(await _new_game() == "class_select", "tutorial_ui: after a lost tutorial New game is normal")
	_unplayed()
	_save.tutorial_done = true
	t.check(await _new_game() == "class_select", "tutorial_ui: after the tutorial New game is normal")
	_unplayed()
	_save.runs_played = 1
	t.check(await _new_game() == "class_select", "tutorial_ui: after a finished run New game is normal")
	_unplayed()
	_run.start_run(t.lib.classes[&"warrior"], 1)
	RunSave.checkpoint("map")
	t.check(await _new_game() == "class_select" and not _run.tutorial.on,
			"tutorial_ui: with a saved run New game is normal")


func _test_replay() -> void:
	_unplayed()
	_save.tutorial_done = true
	var menu := await _go("main_menu")
	var settings := menu.find_child("Sound", true, false) as Button
	var replay := menu.find_child("PlayTutorial", true, false) as Button
	t.check(settings.text == "Settings" and not replay.is_visible_in_tree(), "tutorial_ui: Settings starts closed")
	settings.pressed.emit()
	t.check(replay.is_visible_in_tree() and settings.get_node(settings.focus_neighbor_top) == replay,
			"tutorial_ui: it opens Play tutorial, reachable by keys")
	replay.pressed.emit()
	await _frames()
	t.check(_run.active and _run.tutorial.on and _bus.current_screen == "map"
			and not _run.tutorial.has_seen(&"m_welcome"),
			"tutorial_ui: without a saved run one click replays it")
	_unplayed()
	_save.tutorial_done = true
	_run.start_run(t.lib.classes[&"warrior"], 1)
	RunSave.checkpoint("map")
	menu = await _go("main_menu")
	settings = menu.find_child("Sound", true, false)
	replay = menu.find_child("PlayTutorial", true, false)
	settings.pressed.emit()
	replay.pressed.emit()
	await _frames()
	t.check(_bus.current_screen == "main_menu" and not _run.tutorial.on
			and replay.text == "Replaces your run. Sure?", "tutorial_ui: with a saved run it asks first")
	settings.pressed.emit()
	t.check(replay.text == "Play tutorial", "tutorial_ui: closing the panel forgets the question")
	settings.pressed.emit()
	replay.pressed.emit()
	replay.pressed.emit()
	await _frames()
	t.check(_run.tutorial.on and _bus.current_screen == "map", "tutorial_ui: the second click starts it")
	var pause := _main.find_child("PauseMenu", true, false)
	pause.open()
	await _frames()
	t.check(pause.find_child("Volume", true, false) != null and pause.find_child("PlayTutorial", true, false) == null,
			"tutorial_ui: the pause menu has no tutorial button")
	pause.close()
	await _frames()
	RunSave.clear()
	_save.tutorial_done = false


func _test_button() -> void:
	t.check(await _setup_screen("mage") == null, "tutorial_ui: no Tutorial button for Gwyn")
	_save.tutorial_done = false
	var button := await _setup_screen("warrior")
	var start := _screen().find_child("Start", true, false) as Control
	t.check(button != null and not button.get_rect().intersects(start.get_rect()) and SCREEN.encloses(button.get_rect()),
			"tutorial_ui: David has a Tutorial button beside Start run")
	t.check(button.find_child("NewRim", true, false) != null, "tutorial_ui: it has a gold rim until the tutorial is done")
	_save.tutorial_done = true
	button = await _setup_screen("warrior")
	t.check(button.find_child("NewRim", true, false) == null, "tutorial_ui: no rim after it")
	_save.tutorial_done = false
	var decks := str(_save.saved_decks)
	_screen().set("deck", [] as Array[CardData]) # An invalid chosen deck does not matter.
	button = _screen().find_child("Tutorial", true, false)
	button.pressed.emit()
	await _frames()
	t.check(_run.active and _run.tutorial.on and _bus.current_screen == "map", "tutorial_ui: the button starts the tutorial")
	t.check(str(_save.saved_decks) == decks and _save.last_played == "warrior", "tutorial_ui: the saved deck is untouched")


## A card for David in the hand: the step lights his portrait and has Next; without it, no step.
func _test_david_step(screen: Node) -> void:
	var card := CardInstance.new(t.root.get_node("CardDB").get_card(&"dewdrop_mend"))
	var energy: int = screen.energy
	screen.energy = 0
	screen.hand.append(card)
	screen.call("_refresh_hand")
	_guide.update()
	if not (load("res://scripts/battle/david_target.gd").takes(card.data) and screen.get("deck").cost_of(card) > 0):
		t.check(false, "tutorial_ui: the card for David costs energy")
	t.check(_guide.current_id() != &"f_david", "tutorial_ui: no David step without the energy")
	screen.energy = 10
	if await _see(&"f_david"):
		screen.get("_look")._sync_david_light()
		t.check(screen.get("_portrait").light() == 1.0 and _guide.has_next(), "tutorial_ui: David is lit and Next is there")
		_guide.next()
		screen.get("_look")._sync_david_light()
		t.check(screen.get("_portrait").light() == 0.0, "tutorial_ui: the light goes out with the step")
	screen.hand.erase(card)
	screen.call("_refresh_hand")
	screen.energy = energy
	_guide.update()


## Shows what fits now, notes the step and checks its box.
func _see(expected: StringName) -> bool:
	await _frames(2)
	_guide.update()
	await _frames(2)
	_guide.update() # A box over a choice becomes a bar.
	await _frames(2)
	_guide.update()
	var id: StringName = _guide.current_id()
	if id != expected:
		t.check(false, "tutorial_ui: step %s shows (saw '%s')" % [expected, id])
		return false
	_ids.append(id)
	_texts.append(_guide.words())
	var box: Rect2 = _guide.box_rect()
	if not SCREEN.encloses(box) or _guide.target_rects().any(func(r: Rect2) -> bool: return r.intersects(box)):
		_bad_boxes.append("%s %s" % [id, box])
	_check_options(id, box)
	_check_wisp(id, box)
	return true


## HaloWisp stands on screen beside the box, over neither the target nor a choice.
func _check_wisp(id: StringName, box: Rect2) -> void:
	var wisp := _guide.find_child("HaloWisp", false, false) as Control
	var spot: Rect2 = _guide.figure_rect()
	_guide.advance(1.0)
	if not wisp.is_visible_in_tree() or not spot.has_area() or not SCREEN.encloses(spot) or spot.intersects(box) \
			or wisp.mouse_filter != Control.MOUSE_FILTER_IGNORE or wisp.position != spot.position \
			or _guide.target_rects().any(func(r: Rect2) -> bool: return r.intersects(spot)):
		_bad_wisps.append("%s %s" % [id, spot])
	var line := _guide.find_child("Line", true, false) as Label
	if line == null or line.text != HaloWispLines.of_step(id):
		_bad_wisps.append("%s says nothing" % id)
	_check_options(id, spot)


## No box lies over anything the player chooses between.
func _check_options(id: StringName, box: Rect2) -> void:
	var by_step := {&"m_relic": ["Pick_*"], &"m_level": ["Option_*"],
		&"m_level_pick": ["Option_*"], &"r_take": ["Reward_*", "Relic_*", "Totem_*"],
		&"s_choose": ["Offer_*", "Pack_*", "Service", "Reroll", "Lock", "Leave", "BanBreaker", "SwapBoss"], &"e_raise": []}
	if not by_step.has(id):
		return
	var names: Array = by_step[id]
	var found: Array[Node] = []
	var from := _screen()
	if id == &"r_take": # The relics of the reward, not the ones in the run header.
		from = load("res://scripts/ui/tutorial_steps.gd")._find_class(from, "FreeChoice")
	for pattern in names:
		found.append_array(from.find_children(pattern, "Control", true, false))
	var raise := _screen().find_child("CardRaise", true, false)
	if raise != null:
		found.append_array(raise.find_children("*", "Button", true, false))
	for node in found:
		var control := node as Control
		if control.is_visible_in_tree() and control.get_global_rect().intersection(SCREEN).intersects(box):
			_covered.append("%s over %s %s" % [id, control.name, box])


## A read step: see it, Next.
func _read(expected: StringName) -> void:
	if await _see(expected):
		if not _guide.has_next():
			_stuck.append("%s has no Next" % expected)
		_guide.next()


## A step the player has to do: no Next, `act` ends it.
func _do(expected: StringName, act: Callable) -> void:
	var shown := await _see(expected)
	if shown and _guide.has_next():
		_stuck.append("%s has a Next while it can be done" % expected)
	await act.call()
	await _frames()
	_guide.update()
	if shown and not _run.tutorial.has_seen(expected):
		_stuck.append("%s did not end" % expected)


func _close(type: String) -> void:
	var popup: Node = load("res://scripts/ui/tutorial_steps.gd")._find_class(_screen(), type)
	if popup != null:
		popup.queue_free()
	await _frames()


func _test_steps() -> void:
	var screen := _screen()
	await _read(&"m_welcome")
	await _read(&"m_relic")
	_check_relic_words()
	screen.find_child("PickScreen", true, false).take(0)
	await _read(&"m_level")
	await _read(&"m_level_pick")
	var pick_words := _texts[-1]
	t.check(pick_words.contains("PASSIVE") and pick_words.contains("no energy") and pick_words.contains("CARD")
			and pick_words.contains("does not come back"), "tutorial_ui: m_level_pick compares the three kinds")
	while _run.has_pending_level_up():
		_run.choose_perk(0)
	await _close("LevelUpPicker")
	await _close("PickScreen")
	await _read(&"m_fight")
	await _test_elements(screen)
	await _do(&"m_go", func() -> void: screen.call("_fight"))
	screen = _screen()
	var hero: CardInstance = _run.heroes()[0]
	await _do(&"b_place", func() -> void: screen._prep.auto_place(hero))
	await _read(&"b_stats")
	var deck: Array = _run.deck.duplicate()
	for gear: CardInstance in _run.bag():
		_run.deck.erase(gear)
	if await _see(&"b_item"):
		t.check(_guide.has_next(), "tutorial_ui: without an item the step does not block")
	_run.deck.assign(deck)
	_guide.update()
	await _do(&"b_item", func() -> void:
		screen._prep.open_equip()
		await _frames()
		screen.get("_team").equip(_run.bag()[0], hero))
	await _do(&"b_start", func() -> void: screen.call("_start_fight"))
	await _frames(5)
	var energy: int = screen.energy
	screen.energy = -1 # With Weightless Deck cards cost 0, so 0 energy would still pay them.
	if await _see(&"f_cards"):
		t.check(_guide.has_next(), "tutorial_ui: without a card you can pay, the step does not block")
	screen.energy = energy
	_guide.update()
	await _do(&"f_cards", func() -> void:
		for card: CardInstance in screen.hand.duplicate():
			if screen.cast(card):
				break
		await _wait_for_planning(screen))
	await _read(&"f_plans")
	await _test_david_step(screen)
	await _do(&"f_recipe", func() -> void:
		var wanted: CardInstance = _run.tutorial.recipe_card(screen.sim, screen.hand)
		t.check(wanted != null and _texts[-1].contains(wanted.data.display_name), "tutorial_ui: f_recipe names the card")
		screen._slots.slot_card(wanted))
	await _do(&"f_end", func() -> void: await _next_turn(screen))
	await _read(&"f_skills")
	await _read(&"f_mult")
	await _read(&"f_defence")
	await _test_slot_turns(screen)
	screen.sim.turn = _run.rules.world_end_turn - 1
	screen.call("_show_turn")
	if await _see(&"f_wisphalo"):
		_guide.next()
	await _test_rewards_and_shop()
	await _test_later_steps()
	var missing: Array = load("res://scripts/ui/tutorial_steps.gd").all().filter(
		func(s: Dictionary) -> bool: return not _ids.has(s["id"])).map(func(s: Dictionary) -> StringName: return s["id"])
	t.check(missing.is_empty(), "tutorial_ui: every step shows, missing %s" % [missing])
	t.check(_bad_boxes.is_empty(), "tutorial_ui: the box is on screen and beside its target %s" % [_bad_boxes])
	t.check(_stuck.is_empty(), "tutorial_ui: read steps have Next, do steps end by doing %s" % [_stuck])
	t.check(_covered.is_empty(), "tutorial_ui: the box and HaloWisp cover no choice %s" % [_covered])
	t.check(_bad_wisps.is_empty(), "tutorial_ui: HaloWisp speaks every step from a free spot %s" % [_bad_wisps])


func _check_relic_words() -> void:
	var words: String = _texts[-1]
	var total: int = _run.draw_pile().size()
	var counted := 0
	var fact := words.get_slice("Your deck: ", 1).get_slice(".", 0)
	for part in fact.split(", "):
		counted += int(part)
	t.check(words.contains("whole run") and words.contains("read what it asks for") and counted == total,
			"tutorial_ui: m_relic says how to weigh it and counts the deck (%s)" % words)


func _open_elements(screen: Node) -> void:
	(screen.find_child("ElementsButton", true, false) as Button).pressed.emit()
	await _frames()


func _press_close(screen: Node) -> void:
	var team := screen.find_child("Elements", true, false)
	while team != null and not team.has_method("show_tab"):
		team = team.get_parent()
	if team != null:
		(team.find_child("Close", true, false) as Button).pressed.emit()
	await _frames()


func _test_elements(screen: Node) -> void:
	await _do(&"m_elements", _open_elements.bind(screen))
	await _read(&"m_wheel")
	var rules: Resource = t.root.get_node("CardDB").rules
	t.check(_texts[-1].contains("x%s" % str(rules.element_strong)) and _texts[-1].contains("x%s" % str(rules.element_weak)),
			"tutorial_ui: the wheel step has the game's numbers")
	await _do(&"m_close", _press_close.bind(screen))


func _close_raise(screen: Node) -> void:
	var raise := screen.find_child("CardRaise", true, false)
	if raise != null:
		raise.queue_free()
	await _frames()


func _next_turn(screen: Node) -> void:
	screen.sim.commander.hp = screen.sim.commander.max_hp
	screen.end_turn()
	await _wait_for_planning(screen)


## The pointer comes back every turn, and a full slot gets a short hint before the Epic.
func _test_slot_turns(screen: Node) -> void:
	var first: CardInstance = _run.tutorial.recipe_card(screen.sim, screen.hand)
	if first == null:
		t.check(false, "tutorial_ui: the second turn has a card for the slot")
		return
	if await _see(&"f_slot"):
		t.check(_texts[-1] == "Put %s in the slot." % first.data.display_name and not _guide.has_next()
				and _guide.box_rect().size.x < 320.0, "tutorial_ui: later turns get a small pointer (%s)" % _texts[-1])
	await _next_turn(screen)
	t.check(not _run.tutorial.has_seen(&"f_slot"), "tutorial_ui: the pointer repeats")
	if await _see(&"f_slot"):
		var card: CardInstance = _run.tutorial.recipe_card(screen.sim, screen.hand)
		screen._slots.slot_card(card)
		_guide.update()
		t.check(_guide.current_id() != &"f_slot", "tutorial_ui: it ends when the card lies in the slot")
	for i in 4: # The player puts in whatever is at hand.
		if screen.sim.recipes.is_full():
			break
		await _next_turn(screen)
		for card: CardInstance in screen.hand.duplicate():
			if screen._slots.slot_card(card):
				break
	t.check(screen.sim.recipes.is_full(), "tutorial_ui: the slot fills")
	await _read(&"f_full")


## Closing the Elements tab before its step is read never blocks.
func _test_early_close() -> void:
	_save.tutorial_done = false
	_run.start_tutorial(9)
	_run.pending_picks.clear()
	_run.pending_level_ups.clear()
	for id: StringName in [&"m_welcome", &"m_fight"]:
		_run.tutorial.mark(id)
	var screen := await _go("map")
	await _see(&"m_elements")
	await _open_elements(screen)
	await _see(&"m_wheel")
	await _press_close(screen)
	await _see(&"m_go")
	t.check(_run.tutorial.has_seen(&"m_wheel"), "tutorial_ui: closing early ends the wheel step")


## Lets the running turn play out.
func _wait_for_planning(screen: Node) -> void:
	for i in 2000:
		await t.process_frame
		if screen.sim.finished or (screen.sim.planning and not screen.call("_busy")):
			return
		screen.call("_process", 0.1)


## Hands out nothing more and closes what the rewards screen opened.
func _quiet_rewards(screen: Node) -> void:
	screen.set("_free", [])
	screen.set("_chest_waits", false)
	screen.set("_giving", false)
	screen.set("_done", true)
	_run.card_raise = false
	_run.pending_picks.clear()
	_run.pending_level_ups.clear()
	for type: String in ["FreeChoice", "PickScreen", "LevelUpPicker"]:
		await _close(type)
	var shade := screen.find_child("ChestShade", true, false)
	if shade != null:
		shade.queue_free()
	await _frames()
	screen.call("_build")
	await _frames()


func _test_rewards_and_shop() -> void:
	var none: Array[CardInstance] = []
	_run.note_pace(3, 20.0)
	_run.finish_battle("player", 100, none, {}, 10.0)
	var screen := await _go("rewards")
	await _read(&"r_take")
	t.check(_texts[-1].contains("You may take nothing"), "tutorial_ui: r_take says you may pass")
	await _quiet_rewards(screen)
	await _read(&"r_class")
	_run.leave_rewards()
	screen = await _go("shop")
	await _read(&"s_gold")
	_run.gold = 0 # Nothing to buy with: the step must not block.
	if await _see(&"s_hero"):
		t.check(_guide.has_next(), "tutorial_ui: a hero you can't pay does not block")
	var hero_price: int = t.root.get_node("CardDB").get_card(&"bloom_engine").get_shop_price()
	_run.gold = hero_price
	_guide.update()
	await _test_refusals(screen)
	_run.gold = 500
	_guide.update()
	var offers: Array = screen.get("_offers")["heroes"]
	var index := offers.find(t.root.get_node("CardDB").get_card(&"bloom_engine"))
	await _do(&"s_hero", func() -> void:
		screen.call("_open_card", "heroes", index)
		await _frames()
		await _see(&"s_hero") # On the close-up now.
		screen.call("_buy", "heroes", index)
		await _close("OfferPopup"))
	await _read(&"s_keep")
	await _read(&"s_choose")
	await _read(&"s_relic")
	await _read(&"s_extra")
	await _read(&"s_spare")
	_run.leave_shop({})


func _test_later_steps() -> void:
	_run.enter_node(_run.available_nodes()[0])
	var fight := await _go("battle")
	await _read(&"p_bench")
	await _test_merge(fight)
	await _test_brew(fight)
	var none: Array[CardInstance] = []
	_run.finish_battle("player", 100, none, {}, 10.0)
	_run.leave_rewards()
	await _test_second_shop()
	await _go("map")
	await _close("PickScreen")
	await _close("LevelUpPicker")
	await _read(&"k_rounds")
	await _read(&"k_boss")
	_run.enter_node(_run.available_nodes()[0])
	_run.note_pace(5, 30.0)
	_run.finish_battle("player", 100, none, {}, 10.0)
	_run.card_raise = false
	var screen := await _go("rewards")
	await _quiet_rewards(screen)
	_run.card_raise = true
	screen.call("_open_card_raise")
	await _frames()
	await _read(&"e_raise")
	_run.card_raise = false
	await _close_raise(screen)
	await _read(&"e_world")
	var toast := _main.find_child("AchievementToast", false, false)
	t.check(not toast.showing() and not _save.achievements.has("tutorial"), "tutorial_ui: no toast before the end")
	await _read(&"e_end")
	t.check(not _run.tutorial.on and _save.tutorial_done and _run.active, "tutorial_ui: the last step ends it, the run goes on")
	var title := toast.find_child("Title", true, false) as Label
	t.check(toast.showing() and title.text == "Wisp Approved" and _save.achievements.has("tutorial")
			and toast.find_children("*", "Control", true, false).all(
				func(c: Control) -> bool: return c.mouse_filter == Control.MOUSE_FILTER_IGNORE),
			"tutorial_ui: the end shows the achievement, the mouse goes through it")
	toast.advance(toast.SECONDS + 1.0)
	t.check(not toast.showing() and not _run.tutorial.finish() and not _save.earn_achievement(&"tutorial")
			and not toast.showing(), "tutorial_ui: the toast leaves and comes only once")


## Only what the shop asks for may be bought while its gold is needed.
func _test_refusals(screen: Node) -> void:
	var gold: int = _run.gold
	var cards: Array = screen.get("_offers")["cards"]
	var relics: Array = screen.get("_relics")
	screen.call("_buy", "cards", 0)
	var message := screen.find_child("Message", true, false) as Label
	t.check(_run.gold == gold and not screen.get("_sold").has("cards0") and message.text.begins_with("Keep "),
			"tutorial_ui: another card is refused and says why (%s)" % message.text)
	for act: Callable in [func() -> void: screen.call("_buy_relic", 0), func() -> void: screen.call("_buy_pack", 0),
			func() -> void: screen.call("_reroll"), func() -> void: screen.call("_remove"),
			func() -> void: screen.call("_heal"), func() -> void: screen.call("_buy_breaker")]:
		act.call()
	t.check(_run.gold == gold and screen.get("_sold").is_empty() and screen.find_child("DeckPicker", true, false) == null
			and not _run.has_ban_breaker and cards.size() > 0 and relics.size() > 0,
			"tutorial_ui: no way of spending gets past it")
	screen.call("_open_card", "cards", 0)
	await _frames()
	var popup: Node = load("res://scripts/ui/tutorial_steps.gd")._find_class(screen, "OfferPopup")
	t.check((popup.find_child("Buy", true, false) as Button).disabled, "tutorial_ui: the close-up says no too")
	await _close("OfferPopup")
	screen.call("_leave")
	await _frames()
	message = screen.find_child("Message", true, false) as Label
	t.check(_bus.current_screen == "shop" and message.text.begins_with("Buy "), "tutorial_ui: Leave is refused")
	_run.gold = 0
	t.check(_run.tutorial.leave_refusal(_run) == "" and _run.tutorial.buy_refusal(_run, 0, null) == "",
			"tutorial_ui: without gold nothing is locked")
	_run.gold = gold
	_guide.update()


## Merging is done on the real screen; until then the fight does not start.
func _test_merge(screen: Node) -> void:
	screen.call("_start_fight")
	var hint: Label = screen.get("_hint")
	t.check(screen.preparing() and hint.text.begins_with("Merge"), "tutorial_ui: no start before the merge (%s)" % hint.text)
	hint.text = ""
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	screen.call("_unhandled_key_input", key)
	t.check(screen.preparing() and hint.text.begins_with("Merge"), "tutorial_ui: not by key either")
	var pair: Array[CardInstance] = _run.tutorial.merge_pair(_run)
	await _do(&"p_merge", func() -> void:
		var moved: CardInstance = pair[0] if not _run.is_on_board(pair[0]) else pair[1]
		screen.get("_team").drop_hero(moved, pair[1] if moved == pair[0] else pair[0])
		await _frames()
		if await _see(&"p_merge"):
			var popup: Node = load("res://scripts/ui/tutorial_steps.gd")._find_class(screen, "MergePopup")
			t.check(popup.keep == pair[0], "tutorial_ui: the shop's hero is the one to keep")
			(popup.find_child("Confirm", true, false) as Button).pressed.emit())
	t.check(_run.heroes().size() == 1 and not _run.tutorial.must_merge(_run), "tutorial_ui: the heroes are merged")
	t.check(not _run.has_pending_level_up(), "tutorial_ui: the planned merge asks nothing more")


## The slot saved for the Epic is brewed in its second round.
func _test_brew(screen: Node) -> void:
	screen.call("_start_fight")
	await _wait_for_planning(screen)
	for i in 6:
		if screen.sim.recipes.is_full():
			break
		for card: CardInstance in screen.hand.duplicate():
			if screen._slots.slot_card(card):
				break
		if not screen.sim.recipes.is_full():
			await _next_turn(screen)
	screen.sim.round = 2
	screen.call("_show_turn")
	await _do(&"f_brew", func() -> void:
		screen._slots.brew_slot()
		await _wait_for_planning(screen))


## The second shop explains nothing: two pointers.
func _test_second_shop() -> void:
	var screen := await _go("shop")
	await _close("LevelUpPicker")
	var wanted: Array = _run.tutorial.required(_run)
	t.check(wanted.size() == 2, "tutorial_ui: the second shop asks for two things (%s)" % [wanted])
	await _do(&"s2_hero", func() -> void:
		var card: CardData = wanted[0]
		t.check(_texts[-1] == "Buy %s again: that makes level 2." % card.display_name, "tutorial_ui: s2_hero says it (%s)" % _texts[-1])
		var index: int = screen.get("_offers")["heroes"].find(card)
		screen.call("_open_card", "heroes", index)
		await _frames()
		await _see(&"s2_hero")
		screen.call("_buy", "heroes", index)
		await _close("OfferPopup"))
	for i in 3:
		if _run.has_pending_level_up():
			_run.choose_perk(0)
	await _close("LevelUpPicker")
	await _do(&"s2_relic", func() -> void:
		var relic: RelicData = wanted[1]
		t.check(_texts[-1] == "Buy %s." % relic.display_name, "tutorial_ui: s2_relic says it (%s)" % _texts[-1])
		screen.call("_buy_relic", screen.get("_relics").find(relic)))
	_guide.update()
	t.check(_guide.current_id() == &"" and _run.tutorial.leave_refusal(_run) == "",
			"tutorial_ui: then nothing more (%s)" % _guide.current_id())
	_run.leave_shop({})


## Earned ones are gold in the Settings popup; a skip earns nothing.
func _test_achievements() -> void:
	var menu := await _go("main_menu")
	var row := menu.find_child("Achievement_tutorial", true, false) as Label
	(menu.find_child("Sound", true, false) as Button).pressed.emit()
	await _frames()
	t.check(row != null and row.is_visible_in_tree() and row.get_theme_color("font_color") == AchievementList.EARNED
			and SCREEN.encloses((menu.find_child("Music", true, false) as Control).get_global_rect()),
			"tutorial_ui: Settings shows the earned achievement")
	_save.achievements = PackedStringArray()
	menu = await _go("main_menu")
	row = menu.find_child("Achievement_tutorial", true, false) as Label
	t.check(row.get_theme_color("font_color") == UiKit.MUTED, "tutorial_ui: grey before it is earned")
	_run.start_tutorial(3)
	_guide.skip()
	t.check(_save.achievements.is_empty() and not _main.find_child("AchievementToast", false, false).showing(),
			"tutorial_ui: skipping earns nothing")


func _check_lines() -> void:
	var steps: Array = load("res://scripts/ui/tutorial_steps.gd").all().map(
			func(s: Dictionary) -> StringName: return s["id"])
	var spoken: Array = HaloWispLines.TUTORIAL.keys()
	steps.sort()
	spoken.sort()
	t.check(steps == spoken, "tutorial_ui: every step has a line and every line a step")
	var terms: GDScript = load("res://scripts/data/terms.gd")
	var bad := PackedStringArray()
	for text: String in HaloWispLines.TUTORIAL.values() + [HaloWispLines.SKIP]:
		var plain := " %s " % text.to_lower()
		for mark: String in [".", ",", ":", ";", "(", ")", "!", "?", "\n"]:
			plain = plain.replace(mark, " ")
		for word: String in terms.RETIRED:
			if plain.contains(" %s " % word):
				bad.append("%s: %s" % [word, text])
	t.check(bad.is_empty(), "tutorial_ui: HaloWisp uses the game's words %s" % [bad])


func _check_texts() -> void:
	var bad := PackedStringArray()
	var terms: GDScript = load("res://scripts/data/terms.gd")
	for text in _texts:
		var plain := " %s " % text.to_lower()
		for mark: String in [".", ",", ":", ";", "(", ")", "!", "?", "\n"]:
			plain = plain.replace(mark, " ")
		for word: String in terms.RETIRED + (["second", "seconds"] as Array[String]):
			# "second hero" is the place in a row, not time.
			if plain.contains(" %s " % word) and word != "second":
				bad.append("%s: %s" % [word, text])
		if text.split(" ", false).size() > 48:
			bad.append("long: %s" % text)
	t.check(bad.is_empty(), "tutorial_ui: texts use the game's words, no seconds, short %s" % [bad])


func _test_skip_and_resume() -> void:
	_save.tutorial_done = false
	_run.start_tutorial(7)
	await _go("map")
	await _see(&"m_welcome")
	await _see(&"m_welcome")
	_guide.next()
	_guide.update()
	var waiting: StringName = _guide.current_id()
	RunSave.checkpoint("map")
	_run.start_run(t.lib.classes[&"warrior"], 1)
	RunSave.resume()
	await _go("map")
	_guide.update()
	t.check(waiting == &"m_relic" and _guide.current_id() == waiting and _run.tutorial.has_seen(&"m_welcome")
			and not _run.tutorial.has_seen(waiting), "tutorial_ui: resume keeps the place")
	var box := _guide.find_child("Box", true, false) as Control
	(box.find_child("SkipTutorial", true, false) as Button).pressed.emit()
	await _frames()
	t.check((box.find_child("Line", true, false) as Label).text == HaloWispLines.SKIP,
			"tutorial_ui: HaloWisp asks before skipping")
	(box.find_child("Keep", true, false) as Button).pressed.emit()
	t.check(_run.tutorial.on and _guide.current_id() == waiting, "tutorial_ui: Keep going keeps the tutorial")
	(box.find_child("SkipTutorial", true, false) as Button).pressed.emit()
	(box.find_child("Skip", true, false) as Button).pressed.emit()
	_guide.update()
	t.check(not (_guide.find_child("HaloWisp", false, false) as Control).visible,
			"tutorial_ui: no HaloWisp without a step")
	t.check(not _run.tutorial.on and _run.active and _save.tutorial_done and not box.visible,
			"tutorial_ui: Skip ends it after asking, the run goes on")
