class_name MapView
extends Control
## Draws the run map: floors bottom to top, lines between connected nodes, one button per node.

signal node_chosen(index: int)

const FLOOR_HEIGHT := 60.0
const NODE_SIZE := Vector2(96, 34)

var _positions: Dictionary = {} ## node index -> center position
var _floor_height: float = FLOOR_HEIGHT


func build() -> void:
	for child in get_children():
		child.queue_free()
	_positions.clear()
	var floors := RunState.act_floors()
	_floor_height = minf(FLOOR_HEIGHT, 640.0 / floors)
	custom_minimum_size = Vector2(760, floors * _floor_height)
	size = custom_minimum_size
	var available := RunState.available_nodes()
	var visited := _visited_nodes()
	for node in RunState.map:
		var center := Vector2(60 + node.x * (size.x - 120), size.y - (node.floor_index + 0.5) * _floor_height)
		_positions[node.index] = center
		var b := Button.new()
		b.text = node.label()
		b.size = NODE_SIZE
		b.position = center - NODE_SIZE / 2
		b.add_theme_font_size_override("font_size", 15)
		var color := _node_color(node)
		var border := UiKit.GOLD if available.has(node.index) else color.darkened(0.3)
		b.add_theme_stylebox_override("normal", UiKit.panel_style(color.darkened(0.45), border, 3 if available.has(node.index) else 1))
		b.add_theme_stylebox_override("hover", UiKit.panel_style(color.darkened(0.2), UiKit.GOLD, 3))
		b.add_theme_stylebox_override("disabled", UiKit.panel_style(color.darkened(0.65), color.darkened(0.5), 1))
		b.disabled = not available.has(node.index)
		if visited.has(node.index):
			b.modulate = Color(1, 1, 1, 0.5)
		if node.index == RunState.current_node:
			b.text = "> " + b.text
		b.tooltip_text = _tooltip(node)
		b.pressed.connect(func() -> void: node_chosen.emit(node.index))
		add_child(b)
	queue_redraw()


func _draw() -> void:
	for node in RunState.map:
		for next_index in node.next:
			draw_line(_positions[node.index], _positions[next_index], Color(1, 1, 1, 0.18), 2.0)


func _visited_nodes() -> Array[int]:
	# The map has no stored path, so only the current node counts as visited for now.
	var result: Array[int] = []
	if RunState.current_node >= 0:
		result.append(RunState.current_node)
	return result


func _node_color(node: MapNode) -> Color:
	if node.encounter != null:
		return UiKit.element_color(node.encounter.main_element())
	match node.type:
		MapNode.Type.SHOP:
			return Color("d9a531")
		MapNode.Type.REST:
			return Color("6aa7a0")
		MapNode.Type.TREASURE:
			return Color("c9a0ff")
		MapNode.Type.WELL:
			return Color("5ab4ff")
	return Color.GRAY


func _tooltip(node: MapNode) -> String:
	if node.encounter != null:
		var text := "%s (%s)\n%s\nMain element: %s" % [node.encounter.display_name, node.label(), node.encounter.describe(),
			CardData.element_name(node.encounter.main_element())]
		if node.type == MapNode.Type.ELITE:
			text += "\nReward: a relic. Risk: the elite curses you."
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
