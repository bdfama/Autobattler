class_name TutorialGuide
extends CanvasLayer
## The guide of the tutorial (RunState.tutorial): HaloWisp says a line (HaloWispLines) in a speech
## box beside what it explains, the explanation below it, and a gold frame around that. Steps:
## TutorialSteps. The game stays playable: only the box takes the mouse, no keys and no dimming.
## Where the box or HaloWisp would cover a choice (a step's "options") the box becomes a low bar
## along an edge. A step is marked seen when it ends (Next, or the player doing it), so it
## comes back after a resume. Below PauseMenu, above the popups of the screens.

const LAYER := 90
const WIDTH := 400.0
## The box of a "small" step.
const SMALL_WIDTH := 290.0
const SCREEN := Rect2(0, 0, 1280, 720)
const MARGIN := 8.0
const GAP := 14.0
## The box as a bar: its width (HaloWisp stands beside it) and how close to the edge it lies.
const BAR_WIDTH := 1130.0
const BAR_EDGE := 2.0
## Its title and buttons stand left of the words.
const BAR_HEAD := 260.0
const EVERY := 0.1
## HaloWisp: room between him and the box (the tail), his flight to a new step, and the steps
## where he is bigger when there is room.
const TAIL := 14.0
const FLY_SECONDS := 0.35
const BIG_STEPS: Array[StringName] = [&"m_welcome", &"e_end"]
const LINE_COLOR := Color("ffe39a")
## Full popups of the game: they hide a step whose target lies under them.
const POPUPS: Array[String] = ["PickScreen", "LevelUpPicker", "OfferPopup", "TeamScreen", "MergePopup",
	"DeckPicker", "ElementsHelp", "SkillPicker", "SpellMergePicker", "FormChoice", "FreeChoice",
	"RecipePagePicker", "PackPicker", "RetrainPicker", "AwakeningPopup",
	"VictoryPanel", "EquipScreen"]
const POPUP_NAMES: Array[String] = ["ChestShade", "CardRaise", "ConfirmGiveUp"]

## The guide of the running game, for covers().
static var _current: TutorialGuide

var _screen: Node
var _screen_name: String = ""
var _steps: Array[Dictionary] = []
var _step: Dictionary = {}
## Steps of this run that were shown and can still be ended by the player, also while hidden
## (id -> step).
var _open: Dictionary = {}
var _run: TutorialRun
var _rects: Array[Rect2] = []
var _frame: Control
var _box: PanelContainer
var _style: PixelFrame
var _column: BoxContainer
var _head: VBoxContainer
## The box is a bar, so it covers none of the options.
var _bar: bool = false
var _title: Label
var _words: VBoxContainer
var _buttons: HBoxContainer
var _wait: float = 0.0
## The box asks whether to skip.
var _asking: bool = false
## What the box shows now, so it is only built again when that changes.
var _shown: String = ""
var _figure: HaloWispFigure
var _tail: Control
## Where HaloWisp stands for this box, and how big.
var _spot := Rect2()
var _spot_zoom: int = 2
var _from := Vector2.ZERO
## 0..1 along his flight; he has no place to fly from before the first step.
var _flight: float = 1.0
var _placed: bool = false


## Starts the tutorial run (David's) and opens its map; a saved run is replaced.
static func begin() -> void:
	var warrior := CardDB.get_class_data(&"warrior")
	SaveManager.last_played = String(warrior.id)
	SaveManager.set_last_class(warrior)
	RunState.start_tutorial()
	EventBus.go_to("map")


## True while the step `id` is on screen.
static func showing(id: StringName) -> bool:
	return is_instance_valid(_current) and _current._step.get("id", &"") == id and _current._box.visible


## True on the box, so a click there is not also one on the field below it.
static func covers(point: Vector2) -> bool:
	return is_instance_valid(_current) and _current._box.is_visible_in_tree() \
		and _current._box.get_global_rect().has_point(point)


func _init() -> void:
	name = "TutorialGuide"
	layer = LAYER
	_current = self
	_steps = TutorialSteps.all()
	_frame = Control.new()
	_frame.name = "Frame"
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_box = PanelContainer.new()
	_box.name = "Box"
	_style = UiKit.panel_style(Color(UiKit.INSET, 0.98), UiKit.GOLD, 3)
	_box.add_theme_stylebox_override("panel", _style)
	_box.visible = false
	add_child(_box)
	_column = BoxContainer.new()
	_column.vertical = true
	_box.add_child(_column)
	_head = VBoxContainer.new()
	_column.add_child(_head)
	_title = UiKit.heading("", 22, UiKit.GOLD)
	_title.name = "Title"
	_head.add_child(_title)
	_words = VBoxContainer.new()
	_words.name = "Words"
	_column.add_child(_words)
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.add_theme_constant_override("separation", 8)
	_buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_child(_buttons)
	_tail = Control.new()
	_tail.name = "Tail"
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.draw.connect(_draw_tail)
	add_child(_tail)
	_figure = HaloWispFigure.new()
	_figure.name = "HaloWisp"
	_figure.visible = false
	add_child(_figure)


## main.gd tells which screen is up.
func show_screen(screen_name: String, screen: Node) -> void:
	_screen_name = screen_name
	_screen = screen
	for step: Dictionary in _open.values():
		if step.get("left", "") == screen_name:
			_done(step)
	_put_away()
	_wait = EVERY


func _process(delta: float) -> void:
	advance(delta)
	_wait -= delta
	if _wait <= 0.0:
		update()


## Moves HaloWisp along his flight.
func advance(delta: float) -> void:
	if _flight >= 1.0:
		return
	_flight = minf(_flight + delta / FLY_SECONDS, 1.0)
	_figure.position = _from.lerp(_spot.position, smoothstep(0.0, 1.0, _flight)).round()
	_tail.queue_redraw()


## Ends the step that is done and shows the one that fits now.
func update() -> void:
	_wait = EVERY
	if not RunState.tutorial.on or not RunState.active or not is_instance_valid(_screen):
		_put_away()
		return
	if CardZoom.is_open(): # Reading a card: nothing over it.
		_put_away()
		return
	if _run != RunState.tutorial: # Another run, or a loaded one.
		_run = RunState.tutorial
		_open.clear()
	for step: Dictionary in _open.values():
		if step.has("until") and step["on"].has(_screen_name) and step["until"].call(_screen):
			_done(step)
	if _step.get("repeat", false) and _step["on"].has(_screen_name) and _step["until"].call(_screen):
		_figure.cast()
		_step = {}
	var popup := _top_popup(_screen)
	for step in _steps:
		if not step["on"].has(_screen_name) or RunState.tutorial.has_seen(step["id"]) or not step["when"].call(_screen):
			continue
		var rects: Array[Rect2] = [Rect2(SCREEN.get_center(), Vector2.ZERO)] # "alone": about nothing on screen.
		if not step.get("alone", false):
			rects = _rects_of(step["target"].call(_screen), popup)
		if rects.is_empty():
			continue
		if _step.get("id") != step["id"]:
			_asking = false
			_bar = false
		_step = step
		_rects = rects
		if (step.has("until") or step.has("left")) and not step.get("repeat", false):
			_open[step["id"]] = step
		_show_box()
		return
	_put_away()


func current_id() -> StringName:
	return _step.get("id", &"")


func box_rect() -> Rect2:
	return Rect2(_box.position, _box.size)


## Where HaloWisp stays for this step (empty without one).
func figure_rect() -> Rect2:
	return _spot if _figure.visible else Rect2()


func target_rects() -> Array[Rect2]:
	return [] if _step.get("alone", false) else _rects


func words() -> String:
	return "" if _step.is_empty() else String(_step["text"].call(_screen))


func has_next() -> bool:
	return not _step.is_empty() and (not _step.get("do", false) \
		or (_step.has("stuck") and _step["stuck"].call(_screen)))


func next() -> void:
	if not has_next():
		return
	var stop: bool = _step.get("stop", false)
	_end(_step)
	if stop:
		RunState.tutorial.finish()
	_put_away()
	update()


## "Skip tutorial": asks first.
func ask_skip() -> void:
	_asking = true
	_show_box()


func keep_going() -> void:
	_asking = false
	_show_box()


func skip() -> void:
	RunState.tutorial.stop()
	_put_away()


## The player did what a step asked for.
func _done(step: Dictionary) -> void:
	if step.get("do", false):
		_figure.cast()
	_end(step)


func _end(step: Dictionary) -> void:
	RunState.tutorial.mark(step["id"])
	_open.erase(step["id"])
	if _step.get("id") == step["id"]:
		_step = {}
		_asking = false


func _put_away() -> void:
	_step = {}
	_asking = false
	_rects = []
	_shown = ""
	_box.visible = false
	_figure.visible = false
	_frame.queue_redraw()
	_tail.queue_redraw()


func _show_box() -> void:
	var line := HaloWispLines.SKIP if _asking else HaloWispLines.of_step(_step["id"])
	var text := "" if _asking else words()
	var title := "Skip the tutorial?" if _asking else String(_step["title"])
	var next_button := has_next()
	var key := "%s|%s|%s|%s|%s" % [_step["id"], text, next_button, _asking, _bar]
	var width := BAR_WIDTH if _bar else (SMALL_WIDTH if _step.get("small", false) else WIDTH)
	if key != _shown:
		_shown = key
		_title.text = title
		for box: Control in [_words, _buttons]:
			for child in box.get_children():
				box.remove_child(child)
				child.queue_free()
		_lay_out()
		var text_width := width - (BAR_HEAD + 52.0 if _bar else 28.0)
		var said := UiKit.label(line, 15 if _bar else 17, LINE_COLOR)
		said.name = "Line"
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.custom_minimum_size.x = text_width
		_words.add_child(said)
		if not text.is_empty():
			_words.add_child(RulesText.create(text, CardData.Element.NEUTRAL, text_width, 15 if _bar else 17))
		_fill_buttons(next_button)
		_box.modulate.a = 0.0 # One frame for the text to know its height.
	else:
		_box.modulate.a = 1.0
	_box.visible = true
	_box.size = Vector2(width, 0)
	_box.position = _place(_box.size)
	_frame.queue_redraw()
	_tail.queue_redraw()
	# Only measured once the text knows its height.
	var area := Rect2(_box.position, _box.size)
	if _box.modulate.a < 1.0:
		return
	if not _bar and _options().any(func(r: Rect2) -> bool: return r.intersects(area) or r.intersects(_spot)):
		_bar = true
		_show_box()
		return
	_stand()


## HaloWisp to his spot: flying from where he was, looking at what the step is about.
func _stand() -> void:
	var goal := _rects[0].get_center() - _spot.get_center()
	var facing := "south"
	if absf(goal.x) > 90.0:
		var side := "east" if goal.x > 0.0 else "west"
		facing = side if absf(goal.y) < absf(goal.x) * 0.35 else "south-" + side
	_figure.facing = facing
	if _figure.zoom != _spot_zoom:
		_figure.zoom = _spot_zoom
	if not _placed:
		_placed = true
		_figure.position = _spot.position
	elif _figure.position != _spot.position and (_flight >= 1.0 or _from != _figure.position):
		_from = _figure.position
		_flight = 0.0
	_figure.visible = true


## The bar is low: the words stand beside the title and its buttons.
func _lay_out() -> void:
	_style.set_content_margin_all(6 if _bar else 14)
	if _bar: # Low, but the words stay clear of the frame's sides.
		_style.content_margin_left = 16
		_style.content_margin_right = 16
	_column.vertical = not _bar
	_column.add_theme_constant_override("separation", 20 if _bar else 8)
	_head.add_theme_constant_override("separation", 0)
	_words.add_theme_constant_override("separation", -4 if _bar else 8)
	_title.add_theme_font_size_override("font_size", 18 if _bar else 22)
	_head.custom_minimum_size.x = BAR_HEAD if _bar else 0.0
	_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_box.custom_minimum_size.x = BAR_WIDTH if _bar else (SMALL_WIDTH if _step.get("small", false) else WIDTH)
	var parent: Node = _head if _bar else _column
	if _buttons.get_parent() != parent:
		_buttons.reparent(parent, false)


func _options() -> Array[Rect2]:
	if not _step.has("options"):
		return []
	return _rects_of(_step["options"].call(_screen), _top_popup(_screen))


func _fill_buttons(next_button: bool) -> void:
	if _asking:
		_add_button("Skip", "Skip", skip)
		_add_button("Keep", "Keep going", keep_going)
		return
	if next_button:
		_add_button("Next", "Done" if _step.get("stop", false) else "Next", next)
	else:
		var note := UiKit.label("Do it to go on", 15, UiKit.MUTED)
		note.name = "DoIt"
		_buttons.add_child(note)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.add_child(space)
	_add_button("SkipTutorial", "Skip tutorial", ask_skip)


func _add_button(node_name: String, text: String, on_pressed: Callable) -> void:
	var button := UiKit.button(text, on_pressed, 90)
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 30
	button.add_theme_font_size_override("font_size", 16)
	_buttons.add_child(button)


## The screen rects of the targets that are visible and not under a popup.
func _rects_of(targets: Array, popup: Node) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for target: Variant in targets:
		var rect := Rect2()
		if target is Array: # Part of a control: shown when the control could be.
			if not _rects_of([target[0]], popup).is_empty():
				rect = target[1]
		elif target is Rect2:
			if popup == null:
				rect = target
		elif target is Control and is_instance_valid(target):
			var control := target as Control
			if control.is_visible_in_tree() and (popup == null or popup == control or popup.is_ancestor_of(control)):
				rect = control.get_global_rect()
		rect = rect.intersection(SCREEN)
		if rect.has_area():
			rects.append(rect)
	return rects


## The popup drawn over all others, or null.
func _top_popup(node: Node) -> Node:
	var top: Node = null
	for child in node.get_children():
		if child.is_queued_for_deletion() or (child is CanvasItem and not (child as CanvasItem).visible):
			continue
		var script := child.get_script() as Script
		if (script != null and POPUPS.has(String(script.get_global_name()))) or POPUP_NAMES.has(String(child.name)):
			top = child
		var inner := _top_popup(child)
		if inner != null:
			top = inner
	return top


## Beside the target with room, else where it covers the least of it; HaloWisp's place beside
## the box counts with it (_spot).
func _place(box: Vector2) -> Vector2:
	var around := _rects[0]
	for rect in _rects:
		around = around.merge(rect)
	var avoid: Array[Rect2] = []
	if _step.has("avoid"):
		avoid = _rects_of(_step["avoid"].call(_screen), _top_popup(_screen))
	# The tiles left of the field (heroes and enemies) stay readable.
	for list: Node in _screen.find_children("*List", "Control", false, false):
		if list is TileList:
			avoid.append_array(_rects_of((list as TileList).tiles(), _top_popup(_screen)))
	var options := _options()
	var edge := BAR_EDGE if _bar else MARGIN
	var low := Vector2(MARGIN, edge)
	var high := SCREEN.size - box - low
	var mid := around.get_center() - box / 2.0
	var spots: Array[Vector2] = [
		Vector2(around.end.x + GAP, mid.y), Vector2(around.position.x - box.x - GAP, mid.y),
		Vector2(mid.x, around.end.y + GAP), Vector2(mid.x, around.position.y - box.y - GAP),
		Vector2(high.x, low.y), low, high, Vector2(low.x, high.y),
		Vector2(high.x, mid.y), Vector2(low.x, mid.y), Vector2(mid.x, high.y), Vector2(mid.x, low.y),
		Vector2(around.end.x + GAP, high.y)]
	var right := SCREEN.size.x - box.x - MARGIN
	if not _bar: # Also with room beside it for HaloWisp.
		var beside := HaloWispFigure.size_at(2).x + TAIL
		spots.append_array([Vector2(around.end.x + GAP + beside, mid.y),
			Vector2(around.position.x - box.x - GAP - beside, mid.y),
			Vector2(high.x - beside, low.y), Vector2(low.x + beside, low.y),
			Vector2(high.x - beside, high.y), Vector2(low.x + beside, high.y)])
	if _bar: # Along the top or the bottom, else just above or below the options.
		var all := options[0] if not options.is_empty() else around
		for rect in options:
			all = all.merge(rect)
		var heights: Array[float] = [low.y, high.y, all.position.y - box.y - BAR_EDGE, all.end.y + BAR_EDGE]
		for rect in options: # A free strip between two rows of them.
			heights.append(rect.end.y + BAR_EDGE)
		spots = []
		for y in heights:
			spots.append(Vector2(low.x, y))
			spots.append(Vector2(right, y))
		mid = spots[0]
	if _step.get("alone", false):
		spots = [mid]
	var best := low
	var best_score := INF
	for i in spots.size():
		var at := spots[i].clamp(low, high).round()
		var area := Rect2(at, box)
		var score := at.distance_to(mid) + i
		score += _cost(area, options, avoid)
		var spot := _figure_spot(area, options, avoid)
		score += spot["score"]
		if score < best_score:
			best = at
			best_score = score
			_spot = spot["rect"]
			_spot_zoom = spot["zoom"]
	return best


func _cost(area: Rect2, options: Array[Rect2], avoid: Array[Rect2], keep_clear: float = 0.1) -> float:
	var cost := 0.0
	for rect in _rects:
		cost += area.intersection(rect.grow(6)).get_area() * 1000.0
	for rect in options:
		cost += area.intersection(rect).get_area() * 2000.0
	for rect in avoid:
		cost += area.intersection(rect).get_area() * keep_clear
	return cost


## HaloWisp beside this box, else above or below it, smaller only when he fits nowhere:
## {rect, zoom, score}.
func _figure_spot(box: Rect2, options: Array[Rect2], avoid: Array[Rect2]) -> Dictionary:
	var zooms: Array[int] = [2, 1]
	if _step["id"] in BIG_STEPS and not _bar:
		zooms.push_front(3)
	var best := {"rect": Rect2(), "zoom": 2, "score": INF}
	for zoom in zooms:
		var own := HaloWispFigure.size_at(zoom)
		var left := box.position.x - TAIL - own.x
		var right := box.end.x + TAIL
		var above := box.position.y - TAIL - own.y
		var below := box.end.y + TAIL
		var middle := box.get_center().y - own.y / 2.0
		var spots: Array[Vector2] = [
			Vector2(left, box.position.y), Vector2(right, box.position.y),
			Vector2(left, middle), Vector2(right, middle),
			Vector2(left, box.end.y - own.y), Vector2(right, box.end.y - own.y),
			Vector2(box.position.x + 8, above), Vector2(box.end.x - own.x - 8, above),
			Vector2(box.position.x + 8, below), Vector2(box.end.x - own.x - 8, below)]
		var small := 0.0 if zoom == zooms[0] else (100.0 if zoom == 2 else 5000.0)
		for i in spots.size():
			var area := Rect2(spots[i].clamp(Vector2.ZERO, SCREEN.size - own).round(), own)
			var score := small + i * 4.0 + _cost(area, options, avoid, 1.0)
			score += area.intersection(box).get_area() * 1000.0
			if score < best["score"]:
				best = {"rect": area, "zoom": zoom, "score": score}
	return best


## The tail of the speech box, towards HaloWisp.
func _draw_tail() -> void:
	if not _box.visible or _box.modulate.a < 1.0 or not _figure.visible or _flight < 1.0:
		return
	var box := box_rect()
	var at := _spot.get_center()
	var way := Vector2.ZERO
	var base := Vector2.ZERO
	if _spot.end.x <= box.position.x or _spot.position.x >= box.end.x:
		way = Vector2.LEFT if at.x < box.position.x else Vector2.RIGHT
		base = Vector2(box.position.x if way.x < 0 else box.end.x, clampf(at.y, box.position.y + 16, box.end.y - 16))
	else:
		way = Vector2.UP if at.y < box.position.y else Vector2.DOWN
		base = Vector2(clampf(at.x, box.position.x + 20, box.end.x - 20), box.position.y if way.y < 0 else box.end.y)
	var side := way.orthogonal() * 9.0
	var tip := base + way * (TAIL - 1.0)
	var root := base - way * 6.0 # On the box's gold line, past its dark edge, so they are one shape.
	var points := PackedVector2Array([root + side, tip, root - side])
	var deep := base - way * 10.0
	_tail.draw_colored_polygon(PackedVector2Array([deep + side * 0.8, root + side, tip, root - side, deep - side * 0.8]),
			UiKit.INSET)
	_tail.draw_polyline(points, UiKit.GOLD, 3.0)


func _draw_frame() -> void:
	if _step.get("alone", false):
		return
	for rect in _rects:
		_frame.draw_rect(rect.grow(5), UiKit.OUTLINE, false, 7.0)
		_frame.draw_rect(rect.grow(5), UiKit.GOLD, false, 3.0)
