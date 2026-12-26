extends RefCounted
## Choosing a relic takes one click (RelicColumn), with real mouse events: on the free choice and
## the start relic. Part of tests/run_tests.gd.

const SCREEN := Rect2(0, 0, 1280, 720)

var t ## The test run: check() and lib.
var state: Node
var db: Node
var _taken: Array = []


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	db.rules.start_relic_enabled = false
	state.start_run(db.library.classes[&"warrior"], 7)
	state.pending_picks.clear()
	await _wait()
	await _test_free_choice()
	await _test_double_click()
	await _test_start_relic()
	state.end_run(false)


## Past the click guard of the choice before.
func _wait() -> void:
	await t.create_timer(0.5).timeout


func _longest(relics: Array, count: int) -> Array:
	var sorted := relics.duplicate()
	sorted.sort_custom(func(a: RelicData, b: RelicData) -> bool:
		return a.build_description().length() > b.build_description().length())
	return sorted.slice(0, count)


func _choice(options: Array) -> Control:
	_taken.clear()
	var offer := {"kind": &"relic", "options": options, "picks": 1}
	var choice: Control = load("res://scripts/ui/free_choice.gd").new().setup(offer, 1,
			func(relic: Resource) -> void: _taken.append(relic))
	t.root.add_child(choice)
	await t.process_frame
	await t.process_frame
	return choice


func _move(at: Vector2, held: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	t.root.push_input(event, true)


func _button(at: Vector2, down: bool, index: MouseButton = MOUSE_BUTTON_LEFT, double: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = index
	event.pressed = down
	event.double_click = double
	t.root.push_input(event, true)


func _click(at: Vector2, double: bool = false) -> void:
	_move(at)
	_button(at, true, MOUSE_BUTTON_LEFT, double)
	_button(at, false)


func _column(screen: Node, place: String) -> Control:
	return screen.find_child(place, true, false) as Control


func _text_of(column: Control) -> ScrollContainer:
	return column.find_child("Text", true, false) as ScrollContainer


## Columns on screen, apart from each other and from the buttons under them, parts inside.
func _check_fit(screen: Control, columns: Array, foot: Array, what: String) -> void:
	var bad: PackedStringArray = []
	var rects: Array[Rect2] = []
	for place: String in columns:
		var column := _column(screen, place)
		var rect := column.get_global_rect()
		if not SCREEN.encloses(rect) or rects.any(func(r: Rect2) -> bool: return r.intersects(rect)):
			bad.append("%s %s" % [place, rect])
		rects.append(rect)
		for part: Node in column.find_children("*", "Control", false, false):
			if not rect.grow(1).encloses((part as Control).get_global_rect()):
				bad.append("%s/%s" % [place, part.name])
		var scroll := _text_of(column)
		if scroll.size.y < 60 or (scroll.get_child(0) as Control).size.x > scroll.size.x:
			bad.append("%s text %s" % [place, scroll.size])
	for part: String in foot:
		var rect := _column(screen, part).get_global_rect()
		if not SCREEN.encloses(rect) or rects.any(func(r: Rect2) -> bool: return r.intersects(rect)):
			bad.append("%s %s" % [part, rect])
	t.check(bad.is_empty(), "relic columns fit, %s: %s" % [what, ", ".join(bad)])


func _test_free_choice() -> void:
	var options := _longest(db.all_relics(), 4)
	var places: Array = options.map(func(r: RelicData) -> String: return "Relic_%s" % r.id)
	var choice := await _choice(options)
	_check_fit(choice, places, ["CloseChoice", "ViewDeck", "Title"], "4 longest")
	var column := _column(choice, places[1])
	var words := column.find_child("Text", true, false).find_children("*", "RichTextLabel", true, false)
	t.check((column.find_child("Name", true, false) as Label).text == options[1].display_name and not words.is_empty()
			and column.find_child("Tags", true, false) != null, "a column tells the relic")

	var scroll := _text_of(column)
	var inside := scroll.get_global_rect().get_center()
	_move(inside)
	var scrollable: bool = (scroll.get_child(0) as Control).size.y > scroll.size.y
	for i in 3:
		_button(inside, true, MOUSE_BUTTON_WHEEL_DOWN)
		_button(inside, false, MOUSE_BUTTON_WHEEL_DOWN)
	await t.process_frame
	t.check(_taken.is_empty() and (scroll.scroll_vertical > 0) == scrollable, "the wheel scrolls and takes nothing")

	_move(inside)
	_button(inside, true)
	_move(Vector2(4, 4), true)
	_button(Vector2(4, 4), false)
	t.check(_taken.is_empty(), "a press dragged off takes nothing")

	_click(inside)
	t.check(_taken == [options[1]], "one click on the text takes it (%s)" % [_taken])
	choice.free()
	await _wait()

	choice = await _choice(options)
	_click((_column(choice, places[2]).find_child("Tile", true, false) as Control).get_global_rect().get_center())
	t.check(_taken == [options[2]], "one click on the picture takes it (%s)" % [_taken])
	choice.free()
	await _wait()
	choice = await _choice(options.slice(0, 3))
	_check_fit(choice, places.slice(0, 3), ["CloseChoice", "ViewDeck"], "3")
	choice.free()


## The second click of a double click reaches neither a second relic nor what comes next.
func _test_double_click() -> void:
	var options := _longest(db.all_relics(), 3)
	var choice := await _choice(options)
	var at := _column(choice, "Relic_%s" % options[0].id).get_global_rect().position + Vector2(20, 20)
	var pressed: Array = []
	_click(at)
	choice.free()
	var next := Button.new()
	next.position = at - Vector2(10, 10)
	next.size = Vector2(40, 40)
	next.pressed.connect(func() -> void: pressed.append(true))
	t.root.add_child(next)
	await t.process_frame
	_click(at, true)
	t.check(_taken.size() == 1 and pressed.is_empty(), "a double click takes one thing")
	await _wait()
	_click(at)
	t.check(pressed.size() == 1, "clicks work again after it")
	next.free()


func _test_start_relic() -> void:
	db.rules.start_relic_enabled = true
	state.start_run(db.library.classes[&"warrior"], 5)
	db.rules.start_relic_enabled = false
	# The longest texts, two of them with the two cards an element relic brings.
	var pick: Dictionary = state.next_pick()
	var options: Array = pick["options"]
	var long := _longest(db.all_relics(), 3)
	var brought: Array = db.library.cards.values().filter(func(c: CardData) -> bool: return c.is_castable()).slice(0, 2)
	options.assign(long)
	pick["cards"] = {long[0].id: brought, long[1].id: brought}
	var host := Control.new()
	t.root.add_child(host)
	var picks: Control = load("res://scripts/ui/pick_screen.gd").open_pick(host)
	await t.process_frame
	await t.process_frame
	_check_fit(picks, ["Pick_0", "Pick_1", "Pick_2"], ["RerollRelics", "ViewDeck"], "start relic")
	t.check(_column(picks, "Pick_0").find_child("Card_1", true, false) != null, "with the cards it brings")

	_click((picks.find_child("RerollRelics", true, false) as Control).get_global_rect().get_center())
	await t.process_frame
	await t.process_frame
	var fresh: Array = state.next_pick()["options"].duplicate()
	t.check(fresh != long, "rerolled")
	_click(_text_of(_column(picks, "Pick_1")).get_global_rect().get_center())
	t.check(state.relics.has(fresh[1]) and state.relics.filter(func(r: RelicData) -> bool: return fresh.has(r)).size() == 1,
			"a click takes the new one, without a close-up")
	await t.process_frame
	t.check(picks.find_child("OfferPopup", true, false) == null, "no close-up")
	host.free()
	await _wait()
