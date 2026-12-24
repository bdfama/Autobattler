class_name DestinationCard
extends Button
## One stop in the carousel of the Destination screen: a picture of the place and, below it,
## the node icon and what it gives. Big and bright when selected, small and dimmed else.

const BIG := Vector2(320, 346)
const SMALL := Vector2(228, 286)
const EDGE := 14.0
const FOOTER := 60.0
const ROW := 22.0 ## One line of the choices strip.
const STRIP_PAD := 8.0
const DIM := Color(0.52, 0.64, 0.66)
const LIGHT_FILL := Color("fff0cc")
const DARK_INK := Color("2b1a10")
const PLACES := {MapNode.Type.REST: ["res://art/places/campfire.png", Vector2(320, 262)],
	MapNode.Type.WELL: ["res://art/places/well.png", Vector2(320, 252)]} ## art, what to center on
## Enemy feet on the island floor, from the middle of the window.
const SPOTS := {1: [Vector2(0, 26)], 2: [Vector2(-48, 14), Vector2(48, 30)],
	3: [Vector2(-60, 14), Vector2(58, -6), Vector2(6, 46)]}

var node: MapNode
var big := false
var _content: Control


func setup(p_node: MapNode) -> DestinationCard:
	node = p_node
	name = "Card_%d" % node.index
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS # The wheel goes on to the carousel.
	tooltip_text = RouteMinimap.tooltip(node)
	set_big(false, true)
	return self


func set_big(value: bool, force: bool = false) -> void:
	if value == big and not force:
		return
	big = value
	size = BIG if big else SMALL
	var fill := LIGHT_FILL if big else UiKit.PANEL
	var style := PixelFrame.create(fill, UiKit.TRIM_LIGHT if big else UiKit.TRIM, 3 if big else 2)
	for state in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, style)
	if _content != null:
		remove_child(_content)
		_content.queue_free()
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.size = size
	add_child(_content)
	_add_picture()
	_add_footer()


## Gold range of this fight, as RunState.finish_battle rolls it.
func gold_text() -> String:
	var bonus := RunState.perk_bonus(&"gold_per_win")
	return "%d-%d" % [node.encounter.gold_min + bonus, node.encounter.gold_max + bonus]


## What you get to choose at this stop, along the bottom of the picture; the small card only
## names the headline choices. Null without any.
func _choices_strip(window: Vector2) -> Control:
	var choices: Array = RunState.choices_ahead(node.index).get(node.index, [])
	if not big:
		choices = ChoiceKit.headlines(choices)
	choices = ChoiceKit.of_node(node, choices)
	var boss := big and node.type == MapNode.Type.BOSS
	if choices.is_empty() and not boss:
		return null
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	if boss:
		_add_chest_lines(rows)
	if not choices.is_empty():
		rows.add_child(_strip_label("You choose", UiKit.MUTED, true))
	var row: HBoxContainer = null
	var used := 0.0
	for choice: Dictionary in choices:
		var said := ChoiceKit.text(choice) + ("" if choice.get("sure", true) else "?")
		var wide := 20.0 + UiKit.TEXT_FONT.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		if row == null or used + 12.0 + wide > window.x - STRIP_PAD * 2.0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row.custom_minimum_size.y = ROW
			rows.add_child(row)
			used = wide
		else:
			used += 12.0 + wide
		var entry := HBoxContainer.new()
		entry.name = "Choice_%s" % choice["id"]
		entry.add_theme_constant_override("separation", 4)
		entry.add_child(ChoiceKit.icon(choice["id"]))
		entry.add_child(_strip_label(said, UiKit.GOLD if ChoiceKit.HEADLINE.has(choice["id"]) else UiKit.INK))
		row.add_child(entry)
	var plate := ColorRect.new()
	plate.name = "Choices"
	plate.color = Color(UiKit.OUTLINE, 0.82)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size = Vector2(window.x, rows.get_child_count() * ROW + 6.0)
	plate.position = Vector2(0, window.y - plate.size.y)
	rows.position = Vector2(STRIP_PAD, 3)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for box in rows.find_children("*", "Control", true, false):
		(box as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(rows)
	return plate


## The boss gives a chest: what raises its class and where you stand.
func _add_chest_lines(rows: VBoxContainer) -> void:
	var hint := _strip_label("Chest class: fewer turns, less time", UiKit.GOLD, true)
	hint.name = "ChestHint"
	rows.add_child(hint)
	var progress := RunState.chest_progress()
	if progress.is_empty():
		return
	var turns: int = progress["turns"]
	var so_far := _strip_label("Chest so far: %s, %d turn%s, %s" % [ChestRating.letter(progress["grade"]),
		turns, "" if turns == 1 else "s", ChestView.clock(ceili(progress["seconds"]))], UiKit.INK)
	so_far.name = "ChestSoFar"
	rows.add_child(so_far)


func _strip_label(text: String, color: Color, is_heading: bool = false) -> Label:
	var l := UiKit.heading(text, 15, color) if is_heading else UiKit.label(text, 15, color)
	l.custom_minimum_size.y = ROW
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _add_picture() -> void:
	var window := Control.new()
	window.name = "Picture"
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.position = Vector2(EDGE, EDGE)
	window.size = size - Vector2(EDGE * 2.0, EDGE + FOOTER)
	window.modulate = Color.WHITE if big else DIM
	_content.add_child(window)
	var strip := _choices_strip(window.size)
	var free := window.size.y if strip == null else strip.position.y
	var middle := Vector2(window.size.x * 0.5, minf(window.size.y * 0.58, free - 48.0)).snappedf(2.0)
	if PLACES.has(node.type):
		var art: Texture2D = load(PLACES[node.type][0])
		var focus: Vector2 = PLACES[node.type][1]
		_picture(window, art, (window.size / 2.0 - focus * 2.0).snappedf(2.0), 2.0)
		_add_strip(window, strip)
		return
	var element := String(RouteMinimap.WORLD_ELEMENT[RouteMinimap.world_of(RunState.act)])
	if node.encounter != null:
		element = RouteMinimap.element_name_of(node.encounter.main_element())
	var world: String = {"fire": "ember", "dark": "spire", "lightning": "storm", "light": "light", "water": "water"}.get(element, "verdant")
	if node.encounter != null and node.encounter.arena() != &"":
		element = String(node.encounter.arena())
		world = element
	_picture(window, load(RouteMinimap.ART + "sky_%s.png" % world), Vector2(-520, -300), 2.0)
	var island: Texture2D = load(RouteMinimap.ART + "card_%s.png" % element)
	_picture(window, island, (middle + Vector2(0, 14) - island.get_size()).snappedf(2.0), 2.0)
	if node.encounter == null:
		var icon := RouteMinimap.big_icon_of(node)
		var times := 2.0
		_picture(window, icon, (middle - Vector2(0, 12) - icon.get_size() * times / 2.0).snappedf(2.0), times)
	else:
		_add_enemies(window, middle, free)
	_add_strip(window, strip)


func _add_strip(window: Control, strip: Control) -> void:
	if strip != null:
		window.add_child(strip)


func _add_enemies(window: Control, middle: Vector2, free: float) -> void:
	var slots: Array = node.encounter.enemies.filter(func(s: EncounterSlot) -> bool: return s != null and s.unit != null)
	var scale_by := 2.0
	if node.type == MapNode.Type.BOSS:
		# The biggest one stands for the fight.
		slots.sort_custom(func(a: EncounterSlot, b: EncounterSlot) -> bool: return a.unit.board_scale > b.unit.board_scale)
		slots = slots.slice(0, 1)
		scale_by = 3.0
	slots = slots.slice(0, 3)
	var spots: Array = SPOTS.get(slots.size(), [])
	var order: Array = range(slots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return spots[a].y < spots[b].y)
	for i: int in order:
		var art: Texture2D = slots[i].unit.art
		if art == null:
			continue
		var facing := art.resource_path.get_base_dir() + "/south-west.png"
		if ResourceLoader.exists(facing):
			art = load(facing)
		var used := art.get_image().get_used_rect()
		var feet: Vector2 = middle + spots[i] * (1.0 if big else 0.8)
		var times := scale_by
		if maxf(art.get_width(), art.get_height()) >= UnitToken.BIG_ART:
			times = 1.0 # Already fills the window.
			feet.y = maxf(feet.y, minf(used.size.y + 4.0, free - 4.0))
		_picture(window, art, (feet - Vector2(used.get_center().x, used.end.y) * times).snappedf(2.0), times)


func _add_footer() -> void:
	var y := size.y - FOOTER / 2.0 - 3.0
	var icon := RouteMinimap.big_icon_of(node)
	var times := 1.0
	var icon_size := icon.get_size() * times
	_picture(_content, icon, Vector2(EDGE, y - icon_size.y / 2.0).round(), times)
	var ink := DARK_INK if big else UiKit.INK
	var reward := HBoxContainer.new()
	reward.name = "Reward"
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.add_theme_constant_override("separation", 8)
	reward.alignment = BoxContainer.ALIGNMENT_END
	reward.position = Vector2(70, y - 16)
	reward.size = Vector2(size.x - 70 - EDGE - 2, 32)
	_content.add_child(reward)
	if node.encounter != null:
		reward.add_child(UiKit.stat("coin", gold_text(), 18, ink))
		if node.type == MapNode.Type.ELITE or node.type == MapNode.Type.BOSS:
			reward.add_child(_words("+", ink))
			var relic := TextureRect.new()
			relic.name = "Relic"
			relic.texture = load(RouteMinimap.ART + "node_treasure.png")
			relic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			relic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			relic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			reward.add_child(relic)
	elif node.type == MapNode.Type.REST:
		reward.add_child(UiKit.stat("heart", "+%d%%" % CardDB.rules.rest_heal_percent, 18, ink))
	else:
		var words: String = {MapNode.Type.SHOP: "Trade", MapNode.Type.TREASURE: "Free relic",
			MapNode.Type.WELL: "Blessings"}[node.type]
		reward.add_child(_words(words, ink))


func _words(text: String, color: Color) -> Label:
	var l := UiKit.label(text, 18, color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _picture(parent: Control, texture: Texture2D, at: Vector2, times: float) -> void:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = texture.get_size() * times
	rect.position = at
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
