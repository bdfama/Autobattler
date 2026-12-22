class_name MapView
extends Control
## The run map: the act runs left to right, every node is a small floating island in its
## element (art/map/stop_*, at 2x), dots show the paths, your hero stands where you are.
## The map is wider than the screen and pans sideways (wheel, drag, left and right).

signal node_chosen(index: int)
## The node under the pointer or with focus, -1 when there is none.
signal node_hovered(index: int)

const ART := "res://art/map/"
const PIXEL := 2.0 ## Art scale.
const SCREEN := Vector2(1280, 720)
const LEFT := 160.0 ## Center of the first floor.
const RIGHT_MARGIN := 190.0 ## Room after the last floor.
const TOP := 106.0 ## MapNode.x = 0.
const SPAN := 500.0 ## Height from MapNode.x = 0 to 1: 100 px between lanes.
const FLOOR_GAP := 160.0
const BOSS_ENTRY_GAP := 210.0 ## The gap in front of the first boss.
const BOSS_GAP := 240.0 ## Between two bosses.
const JITTER := Vector2i(12, 6)
const ISLAND := Vector2(54, 39) ## Largest stop_* art.
const BOSS_ISLAND := Vector2(82, 58)
const FLOOR := Vector2(27, 15) ## Middle of the floor in the art.
const BOSS_FLOOR := Vector2(41, 23)
const WORLD_ELEMENT := {"verdant": "nature", "ember": "fire", "spire": "shadow"}
const GLOW: SpriteFrames = preload("res://art/map/node_glow.tres")
const BOSS_GLOW: SpriteFrames = preload("res://art/map/node_glow_boss.tres")
const FALLBACK_HERO := "res://art/units/warrior/south.png"
const DOT := 4.0
const DOT_SPACING := 12.0
const DOT_NORMAL := Color(0.86, 0.95, 0.93, 0.55)
const DOT_AVAILABLE := Color("ffd25e")
const DOT_WALKED := Color("d98a4e")
const DOT_LOST := Color(0.6, 0.68, 0.72, 0.22)
const HOME := 0.25 ## Where on the screen the current node sits when the map opens.
const DRAG_START := 8.0 ## Pointer travel that turns a click into a drag.
const WHEEL_STEP := 160.0
const KEY_STEP := 320.0
const LOST := Color(0.5, 0.52, 0.6) ## Nodes that can't be reached any more.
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
var _hero: TextureRect
var _world: Control ## Everything that pans.
var _arrows: Control
var _dots: Array[Dictionary] = [] ## {"at": Vector2, "color": Color}
var _scroll := 0.0
var _target := 0.0
var _max_scroll := 0.0
var _pan: Tween
var _pressing := false
var _press_at := Vector2.ZERO
var _press_scroll := 0.0
var _dragged := false ## The last press moved the map, so it is not a click.


## The island set of an act: "verdant", "ember" or "spire".
static func world_of(act: int) -> String:
	return String(BoardLayout.WORLDS[posmod(act - 1, BoardLayout.WORLDS.size())][0])


## node index -> middle of the island's floor, in map coordinates. The jitter depends only
## on the node, never on the run's rng.
static func node_positions(map: Array[MapNode], floors: int, act: int) -> Dictionary:
	var bosses: Dictionary = {}
	for node in map:
		if node.type == MapNode.Type.BOSS:
			bosses[node.floor_index] = true
	var at: Array[float] = [LEFT]
	for f in range(1, floors):
		var gap := FLOOR_GAP
		if bosses.has(f):
			gap = BOSS_GAP if bosses.has(f - 1) else BOSS_ENTRY_GAP
		at.append(at[f - 1] + gap)
	var result: Dictionary = {}
	for node in map:
		var p := Vector2(at[node.floor_index], TOP + node.x * SPAN)
		if node.type != MapNode.Type.BOSS:
			var mix := absi(hash(Vector3i(node.index, node.floor_index, act)))
			p += Vector2(mix % (JITTER.x * 2 + 1) - JITTER.x, (mix / 31) % (JITTER.y * 2 + 1) - JITTER.y)
		result[node.index] = p.snappedf(PIXEL)
	return result


## The room the island under a node at `center` takes.
static func island_rect(center: Vector2, boss: bool) -> Rect2:
	var art := BOSS_ISLAND if boss else ISLAND
	var floor_at := BOSS_FLOOR if boss else FLOOR
	return Rect2(center - floor_at * PIXEL, art * PIXEL)


## How far the map with these node positions can pan.
static func max_scroll(positions: Dictionary) -> float:
	var last := 0.0
	for p: Vector2 in positions.values():
		last = maxf(last, p.x)
	return maxf(last + RIGHT_MARGIN - SCREEN.x, 0.0)


## The element of a node's island: its enemies', else the world's.
static func element_of(node: MapNode, act: int) -> String:
	if node.encounter != null:
		return String(CardData.Element.keys()[node.encounter.main_element()]).to_lower()
	return WORLD_ELEMENT.get(world_of(act), "neutral")


## The picture of the first hero on the team that has unit art.
static func hero_texture() -> Texture2D:
	for hero in RunState.heroes():
		var art := PieceIcon.picture_texture(hero.data)
		if art != null and UnitSprite.has_directions(art):
			art = UnitSprite.look_art(art, hero.level, PieceIcon.is_hybrid(hero))
			var south := art.resource_path.get_base_dir() + "/south.png"
			if ResourceLoader.exists(south):
				return load(south)
	return load(FALLBACK_HERO)


func build() -> void:
	for child in get_children():
		child.queue_free()
	_hero = null
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = SCREEN
	if not gui_input.is_connected(_on_pointer):
		gui_input.connect(_on_pointer)
	_available = RunState.available_nodes()
	_positions = node_positions(RunState.map, RunState.act_floors(), RunState.act)
	_max_scroll = max_scroll(_positions)
	_world = Control.new()
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	var reachable := _reachable()
	var order: Array = RunState.map.duplicate()
	order.sort_custom(func(a: MapNode, b: MapNode) -> bool: return _positions[a.index].y < _positions[b.index].y)
	_add_paths(reachable)
	for node: MapNode in order:
		_add_island(node, reachable.has(node.index))
	for node: MapNode in order:
		_add_node(node, reachable.has(node.index))
	if RunState.current_node >= 0:
		_add_hero(_positions[RunState.current_node])
	_add_arrows()
	var home: Vector2 = _positions[maxi(RunState.current_node, 0)]
	pan_to(home.x - SCREEN.x * HOME, false)


## How far the map is panned, in pixels from its left end.
func scroll() -> float:
	return _scroll


## Pans so that `value` is the left edge of the screen, clamped to the ends of the map.
func pan_to(value: float, smooth: bool = true) -> void:
	_target = clampf(value, 0.0, _max_scroll)
	if _pan != null:
		_pan.kill()
		_pan = null
	if smooth and is_inside_tree():
		_pan = create_tween()
		_pan.tween_method(_set_scroll, _scroll, _target, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_set_scroll(_target)


func _set_scroll(value: float) -> void:
	_scroll = value
	_world.position.x = -snappedf(value, PIXEL)
	_arrows.queue_redraw()


## Mouse input on the background and on the nodes: wheel pans, a held button drags.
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
					pan_to(_target - WHEEL_STEP)
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
				if button.pressed:
					pan_to(_target + WHEEL_STEP)
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _pressing:
		var moved := motion.global_position.x - _press_at.x
		_dragged = _dragged or motion.global_position.distance_to(_press_at) > DRAG_START
		if _dragged:
			pan_to(_press_scroll - moved, false)


func _unhandled_input(event: InputEvent) -> void:
	for step: Array in [["ui_left", -KEY_STEP], ["ui_right", KEY_STEP]]:
		if event.is_action_pressed(step[0], true):
			pan_to(_target + float(step[1]))
			get_viewport().set_input_as_handled()


## Swaps the picture of the hero on the map, after the team changed.
func update_hero() -> void:
	if _hero != null:
		_show_hero(hero_texture())


## Visited nodes and everything that still lies ahead.
func _reachable() -> Dictionary:
	var result: Dictionary = {}
	for index in RunState.visited:
		result[index] = true
	var open: Array[int] = RunState.available_nodes()
	while not open.is_empty():
		var index: int = open.pop_back()
		if not result.has(index):
			result[index] = true
			open.append_array(RunState.map[index].next)
	return result


func _picture(texture: Texture2D, at: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = texture.get_size() * PIXEL
	rect.position = at.snappedf(PIXEL)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(rect)
	return rect


func _add_island(node: MapNode, reachable: bool) -> void:
	var boss := node.type == MapNode.Type.BOSS
	var file := "stop_%s%s" % [element_of(node, RunState.act), "_boss" if boss else ""]
	var island := _picture(_tex(file), island_rect(_positions[node.index], boss).position)
	island.name = "Island_%d" % node.index
	if not reachable:
		island.modulate = LOST


## Small dots from island to island.
func _add_paths(reachable: Dictionary) -> void:
	_dots.clear()
	for node in RunState.map:
		for next_index: int in node.next:
			var color := DOT_NORMAL
			var from_index := RunState.visited.find(node.index)
			if from_index >= 0 and from_index + 1 < RunState.visited.size() and RunState.visited[from_index + 1] == next_index:
				color = DOT_WALKED
			elif node.index == RunState.current_node and _available.has(next_index):
				color = DOT_AVAILABLE
			elif not reachable.has(node.index) or not reachable.has(next_index):
				color = DOT_LOST
			var a: Vector2 = _positions[node.index]
			var b: Vector2 = _positions[next_index]
			var length := a.distance_to(b)
			var next_boss := RunState.map[next_index].type == MapNode.Type.BOSS
			# The part of the line between the two islands.
			var from := _edge(b - a, node.type == MapNode.Type.BOSS) / length
			var to := 1.0 - _edge(b - a, next_boss) / length
			var room := (to - from) * length
			var count := maxi(int(room / DOT_SPACING) + 1, 1)
			var first := from + (room - (count - 1) * DOT_SPACING) / 2.0 / length
			for i in count:
				var at := a.lerp(b, first + i * DOT_SPACING / length)
				_dots.append({"at": (at - Vector2.ONE * DOT / 2.0).snappedf(PIXEL), "color": color})
	var paths := Control.new()
	paths.name = "Paths"
	paths.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paths.size = Vector2(_max_scroll + SCREEN.x, SCREEN.y) # Else it is culled once panned.
	paths.draw.connect(func() -> void:
		for dot in _dots:
			var color: Color = dot["color"]
			paths.draw_rect(Rect2(dot["at"] + Vector2(0, PIXEL), Vector2.ONE * DOT), Color(0, 0, 0, color.a * 0.45))
			paths.draw_rect(Rect2(dot["at"], Vector2.ONE * DOT), color))
	_world.add_child(paths)


## Distance from the middle of an island to its rim in the direction `way`.
static func _edge(way: Vector2, boss: bool) -> float:
	var radius := Vector2(90, 62) if boss else Vector2(62, 42)
	return 1.0 / (way.normalized() / radius).length()


## Small arrows at the screen edges while there is more map that way.
func _add_arrows() -> void:
	_arrows = Control.new()
	_arrows.name = "Arrows"
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows.size = SCREEN
	_arrows.draw.connect(func() -> void:
		if _scroll > 1.0:
			_draw_arrow(Vector2(10, 332), -1.0)
		if _scroll < _max_scroll - 1.0:
			_draw_arrow(Vector2(SCREEN.x - 14, 332), 1.0))
	add_child(_arrows)


## A chevron of pixel blocks; `at` is its left column, `way` -1 points left.
func _draw_arrow(at: Vector2, way: float) -> void:
	var blocks: Array[Vector2] = []
	for i in range(-3, 4):
		var out := 3 - absi(i)
		blocks.append(at + Vector2((out if way > 0 else 3 - out) * 4 - 8 * int(way > 0), i * 4))
	for block in blocks:
		_arrows.draw_rect(Rect2(block - Vector2(2, 2), Vector2(12, 8)), Color(0.05, 0.1, 0.12, 0.85))
	for block in blocks:
		_arrows.draw_rect(Rect2(block, Vector2(8, 4)), DOT_AVAILABLE)


func _add_node(node: MapNode, reachable: bool) -> void:
	var is_boss := node.type == MapNode.Type.BOSS
	var file: String = TYPE_FILES.get(node.type, "node_fight")
	var icon := _tex(file).get_size() * PIXEL
	# The lower third of the icon rests on the middle of the floor.
	var center: Vector2 = (_positions[node.index] - Vector2(0, icon.y / 6.0)).snappedf(PIXEL)
	var available := _available.has(node.index)
	var visited := RunState.visited.has(node.index)
	if available:
		_add_glow(center, is_boss)
	var button := TextureButton.new()
	button.name = "Node_%d" % node.index
	button.texture_normal = _tex(file + ("_visited" if visited else ""))
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.size = button.texture_normal.get_size() * PIXEL
	button.position = center - button.size / 2.0
	button.pivot_offset = button.size / 2.0
	button.disabled = not available
	button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	if not reachable:
		button.modulate = LOST
	button.tooltip_text = tooltip(node)
	button.gui_input.connect(_on_pointer)
	button.pressed.connect(func() -> void:
		if not _dragged:
			node_chosen.emit(node.index))
	var enter := func() -> void:
		if available:
			button.scale = Vector2.ONE * 1.12
		node_hovered.emit(node.index)
	var leave := func() -> void:
		button.scale = Vector2.ONE
		node_hovered.emit(-1)
	button.mouse_entered.connect(enter)
	button.focus_entered.connect(enter)
	button.focus_entered.connect(func() -> void:
		_dragged = false
		var x: float = _positions[node.index].x
		if x - _target < 100.0 or x - _target > SCREEN.x - 100.0:
			pan_to(x - SCREEN.x / 2.0))
	button.mouse_exited.connect(leave)
	button.focus_exited.connect(leave)
	_world.add_child(button)
	if node.encounter != null:
		var gem := _tex("element_" + String(CardData.Element.keys()[node.encounter.main_element()]).to_lower())
		var corner := button.size / 2.0 - Vector2(8, 8) * PIXEL
		var pip := _picture(gem, center + corner - gem.get_size() * PIXEL / 2.0)
		if not reachable:
			pip.modulate = LOST


func _add_glow(center: Vector2, boss: bool) -> void:
	var glow := AnimatedSprite2D.new()
	glow.sprite_frames = BOSS_GLOW if boss else GLOW
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glow.scale = Vector2.ONE * PIXEL
	glow.position = center
	glow.play(&"default")
	_world.add_child(glow)
	# The glow sheet itself only shimmers slightly, so pulse it clearly.
	var pulse := glow.create_tween().set_loops()
	pulse.tween_property(glow, "modulate", Color(1.6, 1.4, 1.0, 1.0), 0.45).set_trans(Tween.TRANS_SINE)
	pulse.parallel().tween_property(glow, "scale", Vector2.ONE * PIXEL * 1.12, 0.45).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(glow, "modulate", Color(1, 1, 1, 0.35), 0.45).set_trans(Tween.TRANS_SINE)
	pulse.parallel().tween_property(glow, "scale", Vector2.ONE * PIXEL, 0.45).set_trans(Tween.TRANS_SINE)


func _add_hero(center: Vector2) -> void:
	_hero = TextureRect.new()
	_hero.name = "Hero"
	_hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.set_meta("feet", center + Vector2(0, 10))
	_world.add_child(_hero)
	_show_hero(hero_texture())
	# Bobs in whole art pixels.
	var bob := _hero.create_tween().set_loops()
	bob.tween_interval(0.55)
	bob.tween_callback(func() -> void: _hero.position.y -= PIXEL)
	bob.tween_interval(0.55)
	bob.tween_callback(func() -> void: _hero.position.y += PIXEL)


## Puts the lowest pixel of the picture on the island.
func _show_hero(texture: Texture2D) -> void:
	var used := texture.get_image().get_used_rect()
	var feet: Vector2 = _hero.get_meta("feet")
	_hero.texture = texture
	_hero.size = texture.get_size() * PIXEL
	_hero.position = (feet - Vector2(used.get_center().x, used.end.y) * PIXEL).snappedf(PIXEL)


func _tex(file: String) -> Texture2D:
	return load(ART + file + ".png")


static func tooltip(node: MapNode) -> String:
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
