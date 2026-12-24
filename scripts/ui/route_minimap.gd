class_name RouteMinimap
extends Control
## The route below the Destination screen: the walked path, the current stop and every stop
## that can still be reached. Unreachable stops are not drawn. Scrolls sideways (wheel, drag).

signal node_picked(index: int)

const ART := "res://art/map/"
const WIDTH := 1280.0
const HEIGHT := 184.0
const MIDDLE := 93.0
const FIRST_X := 80.0 ## Center of the first floor.
const FLOOR_GAP := 128.0
const END_MARGIN := 44.0
const HOME_X := 210.0 ## Where the current stop sits when the screen opens.
const MIN_GAP := 38.0 ## Between centers on a floor with 5 stops.
const HIT := 34.0
const DOT_SPACING := 8.0
const DOT_WALKED := Color("d6794d")
const DOT_NEXT := Color("ffc94a")
const DOT_ONWARD := Color("dbe9e2")
const DOT_OTHER := Color("496566")
const TAG_HEIGHT := 18.0
const FADED := Color(0.6, 0.66, 0.68) ## Stops the selected destination doesn't lead to.
const DRAG_START := 8.0
const WORLD_ELEMENT := {"verdant": "earth", "ember": "fire", "spire": "dark"}
const TYPE_FILES := {
	MapNode.Type.FIGHT: "node_fight",
	MapNode.Type.ELITE: "node_elite",
	MapNode.Type.SHOP: "node_shop",
	MapNode.Type.REST: "node_rest",
	MapNode.Type.TREASURE: "node_treasure",
	MapNode.Type.BOSS: "node_boss",
	MapNode.Type.WELL: "node_well",
}

var _positions: Dictionary = {} ## node index -> center, only the shown stops
var _buttons: Dictionary = {} ## node index -> Button
var _world: Control
var _paths: Control
var _marks: Control
var _arrows: Control
var _portrait: TextureRect
var _selected := -1
var _onward: Dictionary = {}
var _ahead: Dictionary = {} ## RunState.choices_ahead() over all routes.
var _tags: Control
var _scroll := 0.0
var _max_scroll := 0.0
var _pressing := false
var _press_at := Vector2.ZERO
var _press_scroll := 0.0
var _dragged := false ## The last press moved the map, so it is not a click.


## The island set of an act: "verdant", "ember" or "spire".
static func world_of(act: int) -> String:
	return String(BoardLayout.WORLDS[posmod(act - 1, BoardLayout.WORLDS.size())][0])


static func element_name_of(element: CardData.Element) -> String:
	return String(CardData.Element.keys()[element]).to_lower()


static func icon_of(node: MapNode, visited: bool = false) -> Texture2D:
	return load(ART + String(TYPE_FILES[node.type]) + ("_visited" if visited else "") + ".png")


## The same picture larger (52 px), for the destination cards.
static func big_icon_of(node: MapNode) -> Texture2D:
	return load("res://art/icons/%s.png" % TYPE_FILES[node.type])


## What a shop, rest, relic or well stop does.
static func place_text(type: MapNode.Type) -> String:
	match type:
		MapNode.Type.SHOP:
			return "Buy cards and relics, remove a card, cleanse curses"
		MapNode.Type.REST:
			return "Heal, remove a card or purify curses"
		MapNode.Type.TREASURE:
			return "Choose a relic"
		MapNode.Type.WELL:
			return "Pay gold to heal your heroes, or for a blessing that lasts a few fights"
	return ""


static func tooltip(node: MapNode) -> String:
	return _place_tooltip(node) + ChoiceKit.tooltip_lines(ChoiceKit.of_node(node, RunState.choices_ahead(node.index).get(node.index, [])))


static func _place_tooltip(node: MapNode) -> String:
	if node.encounter != null:
		var text := "%s (%s)\n%s\nMain element: %s" % [node.encounter.display_name, node.label(), node.encounter.describe(),
			CardData.element_name(node.encounter.main_element())]
		if node.type == MapNode.Type.ELITE:
			text += "\nReward: a relic and 2 rewards of your choice. Risk: the elite curses you."
		elif node.type == MapNode.Type.BOSS:
			text += "\nReward: a treasure chest. Fewer turns and less time give a higher class."
		return text
	return "%s: %s" % [node.label(), place_text(node.type)]


## Every stop reachable from `starts`, those included.
static func ahead_of(starts: Array[int]) -> Dictionary:
	var result: Dictionary = {}
	var open: Array[int] = starts.duplicate()
	while not open.is_empty():
		var index: int = open.pop_back()
		if not result.has(index):
			result[index] = true
			open.append_array(RunState.map[index].next)
	return result


## node index -> center of every stop to draw. Each floor spreads its stops over the height,
## in lane order.
static func layout() -> Dictionary:
	var shown := ahead_of(RunState.available_nodes())
	for index in RunState.visited:
		shown[index] = true
	if RunState.current_node >= 0:
		shown[RunState.current_node] = true
	var floors: Dictionary = {}
	for index: int in shown:
		var node := RunState.map[index]
		if not floors.has(node.floor_index):
			floors[node.floor_index] = []
		floors[node.floor_index].append(node)
	var result: Dictionary = {}
	for f: int in floors:
		var nodes: Array = floors[f]
		nodes.sort_custom(func(a: MapNode, b: MapNode) -> bool: return a.x < b.x)
		var gap := MIN_GAP if nodes.size() >= 5 else (HEIGHT - 8.0) / nodes.size()
		for i in nodes.size():
			var y := MIDDLE + (i - (nodes.size() - 1) / 2.0) * gap
			result[nodes[i].index] = Vector2(FIRST_X + f * FLOOR_GAP, roundf(y))
	return result


## `portrait` marks the current stop.
func build(portrait: Texture2D) -> void:
	size = Vector2(WIDTH, HEIGHT)
	clip_contents = true
	gui_input.connect(_on_pointer)
	_positions = layout()
	_ahead = RunState.choices_ahead()
	_world = Control.new()
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	var last := 0.0
	for index: int in _positions:
		var tag_room := 0.0 if ChoiceKit.tag(_ahead.get(index, [])).is_empty() else FLOOR_GAP - END_MARGIN
		last = maxf(last, _positions[index].x + tag_room)
	var home := 0.0
	if RunState.current_node >= 0:
		home = maxf(_positions[RunState.current_node].x - HOME_X, 0.0)
	_max_scroll = maxf(last + END_MARGIN - WIDTH, home)
	_paths = _layer("Paths", _world, _draw_paths)
	for index: int in _positions:
		_add_stop(RunState.map[index])
	_marks = _layer("Marks", _world, _draw_marks)
	if RunState.current_node >= 0:
		_portrait = TextureRect.new()
		_portrait.name = "Current"
		_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_portrait.size = Vector2(32, 32)
		_portrait.position = _positions[RunState.current_node] - _portrait.size / 2.0
		_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_world.add_child(_portrait)
		set_portrait(portrait)
		_layer("Frame", _world, func(on: Control) -> void:
			on.draw_rect(Rect2(_positions[RunState.current_node] - Vector2(17, 17), Vector2(34, 34)), UiKit.GOLD, false, 2.0))
	_tags = _layer("Tags", _world, func(_on: Control) -> void: pass)
	_show_choices(_ahead)
	_arrows = _layer("Arrows", self, _draw_arrows)
	_set_scroll(home)


func set_portrait(texture: Texture2D) -> void:
	if _portrait != null:
		_portrait.texture = texture


## Frames the destination and lights up the way onward from it.
func select(index: int) -> void:
	_selected = index
	var starts: Array[int] = [index]
	_onward = ahead_of(starts)
	var available := RunState.available_nodes()
	for other: int in _buttons:
		var keep := _onward.has(other) or available.has(other) or RunState.visited.has(other) or other == RunState.current_node
		_buttons[other].modulate = Color.WHITE if keep else FADED
	# Stops on the way from the destination show what that route holds.
	var chosen := RunState.choices_ahead(index)
	var choices := _ahead.duplicate()
	for other: int in _onward:
		choices[other] = chosen.get(other, [])
	_show_choices(choices)
	_paths.queue_redraw()
	_marks.queue_redraw()


## The tags beside the stops and the choice lines of their tooltips.
func _show_choices(choices: Dictionary) -> void:
	for child in _tags.get_children():
		_tags.remove_child(child)
		child.queue_free()
	for index: int in _buttons:
		var node := RunState.map[index]
		var list: Array = [] if RunState.visited.has(index) else choices.get(index, [])
		_buttons[index].tooltip_text = _place_tooltip(node) + ChoiceKit.tooltip_lines(ChoiceKit.of_node(node, list))
		var said := ChoiceKit.tag(list)
		if not said.is_empty():
			var tag := _tag(said["text"], said["sure"])
			tag.name = "Tag_%d" % index
			var clear := 26.0 if node.type == MapNode.Type.BOSS else 20.0
			tag.position = (_positions[index] + Vector2(clear, -TAG_HEIGHT / 2.0)).round()
			tag.modulate = _buttons[index].modulate
			_tags.add_child(tag)


func _tag(text: String, sure: bool) -> PanelContainer:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(UiKit.OUTLINE, 0.94)
	plate.border_color = UiKit.GOLD if sure else UiKit.TRIM_DARK
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(3)
	plate.content_margin_left = 4
	plate.content_margin_right = 4
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", plate)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := UiKit.small_label(text, 12, UiKit.GOLD if sure else UiKit.MUTED)
	words.add_theme_font_override("font", UiKit.heading_font())
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(words)
	tag.custom_minimum_size.y = TAG_HEIGHT
	return tag


func shown() -> Array:
	return _positions.keys()


func position_of(index: int) -> Vector2:
	return _positions[index]


func scroll() -> float:
	return _scroll


func max_scroll() -> float:
	return _max_scroll


func pan_to(value: float) -> void:
	_set_scroll(clampf(value, 0.0, _max_scroll))


func _set_scroll(value: float) -> void:
	_scroll = value
	_world.position.x = -roundf(value)
	_arrows.queue_redraw()


func _layer(layer_name: String, parent: Control, painter: Callable) -> Control:
	var layer := Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.size = Vector2(_max_scroll + WIDTH, HEIGHT) # Else it is culled once panned.
	layer.draw.connect(painter.bind(layer))
	parent.add_child(layer)
	return layer


func _add_stop(node: MapNode) -> void:
	var visited := RunState.visited.has(node.index)
	var art := icon_of(node, visited)
	var side := maxf(HIT, art.get_width())
	var button := Button.new()
	button.name = "Node_%d" % node.index
	button.flat = true
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_force_pass_scroll_events = false
	button.size = Vector2(side, side)
	button.position = _positions[node.index] - button.size / 2.0
	button.tooltip_text = tooltip(node)
	button.gui_input.connect(_on_pointer)
	button.pressed.connect(func() -> void:
		if not _dragged:
			node_picked.emit(node.index))
	_world.add_child(button)
	button.add_child(_picture(art, (button.size - art.get_size()) / 2.0))
	if node.encounter != null:
		var gem: Texture2D = load(ART + "element_%s.png" % element_name_of(node.encounter.main_element()))
		button.add_child(_picture(gem, button.size / 2.0 + Vector2(10, 9) - gem.get_size() / 2.0))
	_buttons[node.index] = button


func _picture(texture: Texture2D, at: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.position = at.round()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _draw_paths(on: Control) -> void:
	for index: int in _positions:
		var node := RunState.map[index]
		for next: int in node.next:
			if not _positions.has(next):
				continue
			var color := DOT_OTHER
			var step := RunState.visited.find(index)
			if step >= 0 and step + 1 < RunState.visited.size() and RunState.visited[step + 1] == next:
				color = DOT_WALKED
			elif index == RunState.current_node:
				color = DOT_NEXT
			elif _onward.has(index):
				color = DOT_ONWARD
			var a: Vector2 = _positions[index]
			var b: Vector2 = _positions[next]
			var length := a.distance_to(b)
			var at := 19.0
			var end := length - (23.0 if RunState.map[next].type == MapNode.Type.BOSS else 19.0)
			while at <= end:
				on.draw_rect(Rect2((a.lerp(b, at / length) - Vector2.ONE).round(), Vector2(3, 3)), color)
				at += DOT_SPACING


func _draw_marks(on: Control) -> void:
	if _positions.has(_selected):
		var side := 46.0 if RunState.map[_selected].type == MapNode.Type.BOSS else 34.0
		on.draw_rect(Rect2(_positions[_selected] - Vector2.ONE * side / 2.0, Vector2.ONE * side), Color("fff0cc"), false, 2.0)


## Small arrows at the edges while there is more route that way.
func _draw_arrows(_on: Control) -> void:
	for way: float in [-1.0, 1.0]:
		if (way < 0 and _scroll <= 1.0) or (way > 0 and _scroll >= _max_scroll - 1.0):
			continue
		var tip := Vector2(WIDTH / 2.0 + way * (WIDTH / 2.0 - 6.0), MIDDLE)
		var points := PackedVector2Array([tip, tip + Vector2(-way * 12, -16), tip + Vector2(-way * 12, 16)])
		_arrows.draw_colored_polygon(points, UiKit.GOLD)
		_arrows.draw_polyline(points + PackedVector2Array([tip]), UiKit.OUTLINE, 2.0)


## Wheel scrolls, a held button drags.
func _on_pointer(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_LEFT:
				_pressing = button.pressed
				if button.pressed:
					_dragged = false
					_press_at = button.global_position
					_press_scroll = _scroll
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
				if button.pressed:
					pan_to(_scroll - FLOOR_GAP)
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
				if button.pressed:
					pan_to(_scroll + FLOOR_GAP)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressing:
		_dragged = _dragged or motion.global_position.distance_to(_press_at) > DRAG_START
		if _dragged:
			pan_to(_press_scroll - (motion.global_position.x - _press_at.x))
