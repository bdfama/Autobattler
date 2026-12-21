class_name MapView
extends Control
## Draws the run map with the Aseprite run-map art (art/map, drawn at 2x): node icons per
## type (grey when visited), an animated glow behind nodes you can pick, element pips on
## fights, and dotted paths (visited / available / normal).

signal node_chosen(index: int)

const ART := "res://art/map/"
const PIXEL := 2.0 ## Art scale.
const FLOOR_HEIGHT := 88.0
const BOSS_GAP := 20.0 ## Extra room between floors next to a boss floor.
const PADDING := 64.0 ## Above and below, so glows, "You" and the boss icon are not clipped.
const ICON := 26.0
const BOSS_ICON := 40.0
const DOT_SPACING := 8.0 * PIXEL
const GLOW: SpriteFrames = preload("res://art/map/node_glow.tres")
const BOSS_GLOW: SpriteFrames = preload("res://art/map/node_glow_boss.tres")
const TYPE_FILES := {
	MapNode.Type.FIGHT: "node_fight",
	MapNode.Type.ELITE: "node_elite",
	MapNode.Type.SHOP: "node_shop",
	MapNode.Type.REST: "node_rest",
	MapNode.Type.TREASURE: "node_treasure",
	MapNode.Type.BOSS: "node_boss",
	MapNode.Type.WELL: "node_well",
}

var _positions: Dictionary = {} ## node index -> center position
var _available: Array[int] = []
var _dots: Dictionary = {} ## state -> Texture2D


func build() -> void:
	for child in get_children():
		child.queue_free()
	_positions.clear()
	_dots = {"normal": _tex("path_dot_normal"), "available": _tex("path_dot_available"), "visited": _tex("path_dot_visited")}
	var floors := RunState.act_floors()
	var boss_floors: Dictionary = {}
	for node in RunState.map:
		if node.type == MapNode.Type.BOSS:
			boss_floors[node.floor_index] = true
	var rise: Array[float] = [0.0] ## Height of each floor above the first.
	for f in range(1, floors):
		var gap := BOSS_GAP if boss_floors.has(f) or boss_floors.has(f - 1) else 0.0
		rise.append(rise[f - 1] + FLOOR_HEIGHT + gap)
	custom_minimum_size = Vector2(660, rise[floors - 1] + PADDING * 2.0)
	size = custom_minimum_size
	_available = RunState.available_nodes()
	for node in RunState.map:
		_positions[node.index] = Vector2(70 + node.x * (size.x - 140), size.y - PADDING - rise[node.floor_index])
	for node in RunState.map:
		_add_node(node)
	queue_redraw()


## Height of the node the run is at (the first floor before the first pick).
func focus_y() -> float:
	var index := RunState.current_node
	if index < 0:
		return size.y - PADDING
	var center: Vector2 = _positions[index]
	return center.y


static func _icon_size(node: MapNode) -> float:
	return (BOSS_ICON if node.type == MapNode.Type.BOSS else ICON) * PIXEL


func _add_node(node: MapNode) -> void:
	var center: Vector2 = _positions[node.index]
	var is_boss := node.type == MapNode.Type.BOSS
	var icon_size := _icon_size(node)
	var available := _available.has(node.index)
	var visited := RunState.visited.has(node.index)
	if available:
		var glow := AnimatedSprite2D.new()
		glow.sprite_frames = BOSS_GLOW if is_boss else GLOW
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glow.scale = Vector2.ONE * PIXEL
		glow.position = center
		glow.play(&"default")
		add_child(glow)
		# The glow sheet itself only shimmers slightly, so pulse it clearly.
		var pulse := glow.create_tween().set_loops()
		pulse.tween_property(glow, "modulate", Color(1.6, 1.4, 1.0, 1.0), 0.45).set_trans(Tween.TRANS_SINE)
		pulse.parallel().tween_property(glow, "scale", Vector2.ONE * PIXEL * 1.12, 0.45).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(glow, "modulate", Color(1, 1, 1, 0.35), 0.45).set_trans(Tween.TRANS_SINE)
		pulse.parallel().tween_property(glow, "scale", Vector2.ONE * PIXEL, 0.45).set_trans(Tween.TRANS_SINE)
	var button := TextureButton.new()
	var file: String = TYPE_FILES.get(node.type, "node_fight")
	button.texture_normal = _tex(file + ("_visited" if visited else ""))
	button.texture_disabled = _tex(file + "_visited") if not visited and not available else button.texture_normal
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.size = Vector2(icon_size, icon_size)
	button.position = center - button.size / 2.0
	button.disabled = not available
	if not available and not visited:
		# Upcoming nodes stay in color so you can plan, just a bit darker.
		button.texture_disabled = button.texture_normal
		button.modulate = Color(0.8, 0.8, 0.8)
	button.tooltip_text = _tooltip(node)
	button.pressed.connect(func() -> void: node_chosen.emit(node.index))
	if available:
		button.mouse_entered.connect(func() -> void: button.scale = Vector2.ONE * 1.12)
		button.mouse_exited.connect(func() -> void: button.scale = Vector2.ONE)
		button.pivot_offset = button.size / 2.0
	add_child(button)
	if node.encounter != null:
		var pip := TextureRect.new()
		pip.texture = _tex("element_" + String(CardData.Element.keys()[node.encounter.main_element()]).to_lower())
		pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pip.size = Vector2(11, 11) * PIXEL
		pip.position = center + Vector2(icon_size / 2.0 - 8 * PIXEL, icon_size / 2.0 - 8 * PIXEL) - pip.size / 2.0
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pip)
	if node.index == RunState.current_node:
		var here := UiKit.label("You", 13, UiKit.SAND)
		here.position = center + Vector2(-14, icon_size / 2.0 - 4)
		here.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(here)


func _draw() -> void:
	for node in RunState.map:
		for next_index: int in node.next:
			var state := "normal"
			var from_index := RunState.visited.find(node.index)
			if from_index >= 0 and from_index + 1 < RunState.visited.size() and RunState.visited[from_index + 1] == next_index:
				state = "visited"
			elif node.index == RunState.current_node and _available.has(next_index):
				state = "available"
			_draw_dots(node, RunState.map[next_index], _dots[state])
	if RunState.current_node < 0:
		return


## A dotted path between two nodes, spread evenly between the edges of their icons.
func _draw_dots(from_node: MapNode, to_node: MapNode, dot: Texture2D) -> void:
	if dot == null:
		return
	var from: Vector2 = _positions[from_node.index]
	var to: Vector2 = _positions[to_node.index]
	var length := from.distance_to(to)
	var start := _icon_size(from_node) / 2.0
	var free := length - start - _icon_size(to_node) / 2.0
	var count := maxi(2, roundi(free / DOT_SPACING))
	var dot_size := dot.get_size() * PIXEL
	for i in count:
		var p := from.lerp(to, (start + free * (i + 0.5) / count) / length)
		draw_texture_rect(dot, Rect2(p - dot_size / 2.0, dot_size), false)


func _tex(file: String) -> Texture2D:
	var path := ART + file + ".png"
	return load(path) if ResourceLoader.exists(path) else null


func _tooltip(node: MapNode) -> String:
	if node.encounter != null:
		var text := "%s (%s)\n%s\nMain element: %s" % [node.encounter.display_name, node.label(), node.encounter.describe(),
			CardData.element_name(node.encounter.main_element())]
		if node.type == MapNode.Type.ELITE:
			text += "\nReward: a relic and 2 rewards of your choice. Risk: the elite curses you."
		return text
	match node.type:
		MapNode.Type.SHOP:
			return "Shop: buy cards and relics, remove a card, cleanse curses"
		MapNode.Type.REST:
			return "Rest: heal, remove a card or purify curses"
		MapNode.Type.TREASURE:
			return "Choose a relic"
		MapNode.Type.WELL:
			return "Well: pay gold to heal your heroes, or for a blessing that lasts a few fights"
	return node.label()
