class_name RunEndView
extends Control
## The screen after a run, on the 1280x720 stage: title, filters on the left and the tabs
## Overview, Heroes, Cards & skills and Fights (RunEndTabs). The numbers come from RunStats.
## Every change builds the side and the tab again; focus and scroll places are kept by name.

enum Tab { OVERVIEW, HEROES, CARDS, FIGHTS }

const TAB_NAMES: Array[String] = ["Overview", "Heroes", "Cards & skills", "Fights"]
const RULE_Y := 108.0
const SIDE := Rect2(28, 124, 188, 576)
const MAIN := Rect2(232, 124, 1020, 576)
const MUTED := Color("a3bcb7")
const EDGE := Color("5d4a31")
const BOX_EDGE := Color("6b5033")
const BOX_FILL := Color("1a1512", 0.95)
const ROW_FILL := Color("1d1713", 0.94)
const CHOSEN := Color("a84f28")
const FOCUS := Color("7fd9c7")
const KIND_NAMES: Array[String] = ["Normal", "Epic", "Boss"]
const KIND_ICONS: Array[String] = ["fight", "elite", "boss"]
const ROMAN: Array[String] = ["All", "I", "II", "III", "IV", "V", "VI"]

## Why the last fight was lost, "" without a special cause. Set by the battle screen.
static var lost_cause := ""

var stats: RunStats
var tab: Tab = Tab.OVERVIEW
var hero_sort: StringName = &"damage"
var source_sort: StringName = &"damage"
var by_hero := true ## Fights chart: by hero, else by damage type.
var share := true ## Fights chart: every column full, else by amount.
var fight: int = -1 ## The fight whose details show.

var _tabs: Array[Button] = []
var _side: Control
var _main: Control
var _scrolls: Dictionary = {} ## Scroll container name -> Vector2i


## Builds the screen for these fights (RunState.fights(), or a fixture).
func setup(fights: Array) -> RunEndView:
	name = "RunEnd"
	stats = RunStats.new(fights)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	TealTheme.install()
	var stage := Control.new()
	stage.name = "Stage"
	stage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	stage.offset_left = -640
	stage.offset_top = -360
	stage.offset_right = 640
	stage.offset_bottom = 360
	add_child(stage)
	TeamScreen.add_book(stage)
	_build_header(stage)
	if fights.is_empty():
		var none := text(stage, "No fights in this run.", Rect2(0, 340, 1280, 40), 24, UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER)
		none.name = "NoFights"
		return self
	rect(stage, Rect2(28, RULE_Y - 3, 1224, 3), UiKit.TRIM)
	for i in TAB_NAMES.size():
		var b := TeamScreen.tab_button(TAB_NAMES[i])
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(show_tab.bind(i))
		stage.add_child(b)
		_tabs.append(b)
	_side = _holder(stage, "Side", SIDE)
	_main = _holder(stage, "Main", MAIN)
	show_tab(Tab.OVERVIEW)
	return self


func _ready() -> void:
	if not _tabs.is_empty():
		_tabs[tab].grab_focus.call_deferred(true)


func _holder(stage: Control, node_name: String, area: Rect2) -> Control:
	var holder := Control.new()
	holder.name = node_name
	holder.position = area.position
	holder.size = area.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(holder)
	return holder


func show_tab(which: Tab) -> void:
	tab = which
	for i in _tabs.size():
		var on := i == tab
		var b := _tabs[i]
		TeamScreen.style_tab(b, 232.0 + i * 220.0, RULE_Y, on)
		b.position.y = 54.0 if on else 62.0
		b.size = Vector2(212, 57 if on else 46)
		b.add_theme_stylebox_override("focus", _focus_style())
		b.z_index = 1 if on else 0
	_scrolls.clear()
	_build(false)


func turn(way: int) -> void:
	show_tab(wrapi(tab + way, 0, TAB_NAMES.size()) as Tab)


## The Cards & skills tab with only this hero.
func show_hero(id: StringName) -> void:
	stats.owner = id
	stats.group = &""
	show_tab(Tab.CARDS)
	var chip := _main.find_child("Owner_%s" % id, true, false) as Button
	if chip != null and chip.is_inside_tree():
		chip.grab_focus(true)


## Rebuilds after a change of a filter, a sort key or a choice.
func refresh() -> void:
	_build(true)


func _build(keep: bool) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_name := ""
	var hidden := true
	if keep and focused != null and (_side.is_ancestor_of(focused) or _main.is_ancestor_of(focused)):
		focus_name = focused.name
		hidden = not focused.has_focus(true)
	if keep:
		for scroll: ScrollContainer in _main.find_children("*", "ScrollContainer", true, false):
			_scrolls[String(scroll.name)] = Vector2i(scroll.scroll_horizontal, scroll.scroll_vertical)
	for holder: Control in [_side, _main]:
		for child in holder.get_children():
			holder.remove_child(child)
			child.queue_free()
	_build_side()
	var tabs := RunEndTabs.new(self, _main)
	match tab:
		Tab.OVERVIEW:
			tabs.overview()
		Tab.HEROES:
			tabs.heroes()
		Tab.CARDS:
			tabs.cards()
		Tab.FIGHTS:
			tabs.fights()
	if focus_name != "":
		var again := find_child(focus_name, true, false) as Control
		if again != null:
			again.grab_focus(hidden)


## Where a scroll container was before the rebuild, or `otherwise`.
func restore_scroll(scroll: ScrollContainer, otherwise: Vector2i = Vector2i.ZERO) -> void:
	var at: Vector2i = _scrolls.get(String(scroll.name), otherwise)
	# Weak: a rebuild in the same frame frees the container before the deferred call.
	var ref: WeakRef = weakref(scroll)
	var apply := func() -> void:
		var target: ScrollContainer = ref.get_ref()
		if target != null:
			target.scroll_horizontal = at.x
			target.scroll_vertical = at.y
	# The content has its size a frame later.
	apply.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _tabs.is_empty() or not key.pressed or key.echo or key.keycode not in [KEY_Q, KEY_E]:
		return
	get_viewport().set_input_as_handled()
	turn(-1 if key.keycode == KEY_Q else 1)


# ---------------------------------------------------------------- header

func _build_header(stage: Control) -> void:
	var eternal := RunState.is_eternal()
	var head := HBoxContainer.new()
	head.name = "Head"
	head.position = Vector2(28, 2)
	head.size = Vector2(800, 48)
	head.add_theme_constant_override("separation", 18)
	stage.add_child(head)
	var title := UiKit.title("The Eternal claims you" if eternal else ("Victory!" if RunState.last_victory else "Defeated"))
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 42)
	head.add_child(title)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -2)
	head.add_child(lines)
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 14)
	lines.add_child(first)
	var parts: PackedStringArray = []
	if not stats.fights.is_empty():
		var worlds := {}
		for f: Dictionary in stats.fights:
			worlds[int(f["act"])] = true
		parts.append("%d %s" % [worlds.size(), "world" if worlds.size() == 1 else "worlds"])
		parts.append("%d %s" % [stats.fights.size(), "fight" if stats.fights.size() == 1 else "fights"])
	if RunState.player_class != null:
		parts.append(RunState.player_class.display_name)
	var summary := UiKit.label(", ".join(parts), 17, MUTED)
	summary.name = "Summary"
	var place := UiKit.label("%s, fight %d" % [RunState.act_name(), RunState.floor_number()], 17, UiKit.INK)
	place.name = "Place"
	place.mouse_filter = Control.MOUSE_FILTER_PASS
	place.tooltip_text = "Fight %d of the whole run" % RunState.total_floor()
	var gems := UiKit.stat("gem", "+%d" % RunState.gems_earned, 17, UiKit.GLOW,
		"Gems, now %d in total. Spend them on new cards in the main menu." % SaveManager.gems)
	gems.name = "Gems"
	var cause: Label = null
	if lost_cause != "" and not RunState.last_victory and not stats.fights.is_empty() and not stats.fights.back()["won"]:
		cause = UiKit.label(lost_cause, 17, TurnControl.LAST)
		cause.name = "Cause"
	if eternal: # Two lines, so the buttons keep their room.
		first.add_child(summary)
		var second := HBoxContainer.new()
		second.add_theme_constant_override("separation", 14)
		lines.add_child(second)
		second.add_child(place)
		var score := UiKit.label("Score: %d floors  ·  Season %d" % [RunState.eternal_score(), Leaderboard.current_season()], 17, UiKit.ORANGE)
		score.name = "Score"
		second.add_child(score)
		second.add_child(gems)
	else:
		first.add_child(summary)
		first.add_child(place)
		first.add_child(gems)
	if cause != null: # In the Eternal both lines are taken: beside the summary.
		if eternal:
			first.add_child(cause)
		else:
			lines.add_child(cause)

	var buttons := HBoxContainer.new()
	buttons.name = "Buttons"
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	buttons.position = Vector2(852, 4)
	buttons.size = Vector2(400, 44)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stage.add_child(buttons)
	if eternal:
		var board := UiKit.button("Leaderboard", func() -> void: EventBus.go_to("leaderboard"), 130)
		board.name = "Leaderboard"
		buttons.add_child(board)
	var back := UiKit.button("Main menu", func() -> void: EventBus.go_to("main_menu"), 130)
	back.name = "MainMenu"
	buttons.add_child(back)
	var again := UiKit.primary_button("New run", func() -> void: EventBus.go_to("class_select"), 130)
	again.name = "NewRun"
	buttons.add_child(again)
	for b: Button in buttons.get_children():
		b.custom_minimum_size.y = 44


# ---------------------------------------------------------------- filters

func _build_side() -> void:
	box(_side, Rect2(Vector2.ZERO, SIDE.size), BOX_FILL)
	var y := 6.0
	_side_heading("World", y)
	y += 27
	var worlds: Array[int] = []
	worlds.assign(range(RunStats.eternal()))
	var step := 166.0 / worlds.size()
	if stats.has_eternal():
		worlds.append(RunStats.eternal())
	for world in worlds:
		var eternal := world == RunStats.eternal()
		var area := Rect2(13, y + 36, 162, 28) if eternal else Rect2(13 + world * step, y, step - 4, 32)
		var b := button(_side, "World_%d" % world, area, stats.world == world, func() -> void:
			stats.world = world
			refresh())
		b.text = "Eternal" if eternal else ROMAN[world]
		b.add_theme_font_override("font", UiKit.heading_font())
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = "Every Eternal world" if eternal else ("Every world" if world == 0 else "World %s" % ROMAN[world])
	y += 66 if stats.has_eternal() else 34
	_side_heading("Fights", y)
	y += 27
	var row_height := 28.0 if stats.has_eternal() else 30.0
	for kind in 3:
		var on := stats.kinds.has(kind)
		var row := _check(_side, "Kind_%d" % kind, Rect2(13, y, 162, row_height), on, func() -> void:
			stats.toggle_kind(kind)
			refresh())
		picture(row, load("res://art/icons/node_%s.png" % KIND_ICONS[kind]), Rect2(2, (row_height - 22) / 2.0, 22, 22))
		text(row, KIND_NAMES[kind], Rect2(32, 0, 90, row_height), 15, UiKit.INK)
		y += row_height
	y += 4
	_side_heading("Damage", y)
	y += 27
	var totals := stats.type_totals()
	var most := 1
	for type: StringName in totals:
		most = maxi(most, totals[type])
	var type_height := 25.0 if stats.has_eternal() else 27.0
	for type in RunStats.TYPES:
		var on := stats.types.has(type)
		var row := _check(_side, "Type_%s" % type, Rect2(13, y, 162, type_height), on, func() -> void:
			stats.toggle_type(type)
			refresh())
		row.tooltip_text = FightStatsPanel.type_name(type)
		picture(row, FightStatsPanel.type_icon(type), Rect2(3, (type_height - 20) / 2.0, 20, 20))
		var value := int(totals.get(type, 0))
		var middle := type_height / 2.0
		rect(row, Rect2(31, middle - 5, 52, 10), Color("090e10"))
		rect(row, Rect2(31, middle - 5, 52.0 * value / most, 10), FightStatsPanel.type_color(type))
		text(row, RunStats.short(value) if value > 0 else "-", Rect2(86, 0, 48, type_height), 15, MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
		y += type_height
	var all := button(_side, "Reset", Rect2(13, y + 6, 162, 30), false, func() -> void:
		stats.reset()
		refresh(), Color("1d4668"), Color("7cc4ef"))
	all.text = "Everything shown" if stats.is_default() else "Reset filters"
	all.add_theme_font_override("font", UiKit.heading_font())
	all.add_theme_font_size_override("font_size", 15)


func _side_heading(words: String, y: float) -> void:
	var label := text(_side, words, Rect2(13, y, 162, 24), 21, UiKit.GOLD)
	label.add_theme_font_override("font", UiKit.title_font())


## A row with a tick box at its end; dim when off.
func _check(parent: Control, node_name: String, area: Rect2, on: bool, pressed: Callable) -> Button:
	var b := button(parent, node_name, area, false, pressed, Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(1, 1, 1, 0.08))
	b.toggle_mode = false
	b.set_meta("on", on)
	var tick := Panel.new()
	tick.name = "Tick"
	tick.position = Vector2(area.size.x - 22, (area.size.y - 20) / 2.0)
	tick.size = Vector2(20, 20)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.add_theme_stylebox_override("panel", flat(Color("1d5f94") if on else Color("0c2233"), Color("7cc4ef") if on else Color("3f6b8a"), 2))
	b.add_child(tick)
	if on:
		var mark := Line2D.new()
		mark.points = PackedVector2Array([Vector2(5, 10), Vector2(9, 14), Vector2(15, 6)])
		mark.width = 3.0
		mark.default_color = Color.WHITE
		tick.add_child(mark)
	else:
		b.modulate = Color(1, 1, 1, 0.5)
	return b


# ---------------------------------------------------------------- widgets

static func flat(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.anti_aliasing = false
	return style


static func _focus_style() -> StyleBoxFlat:
	var style := flat(Color.TRANSPARENT, FOCUS, 3)
	style.draw_center = false
	style.set_expand_margin_all(2)
	return style


## A flat button at `area`; `chosen` fills it orange. Text or children go on it.
static func button(parent: Control, node_name: String, area: Rect2, chosen: bool, pressed: Callable,
		fill: Color = Color("171412"), edge: Color = EDGE, hover: Color = Color("2b2018")) -> Button:
	var b := Button.new()
	b.name = node_name
	var width := 2 if edge.a > 0.0 else 0
	var normal := flat(CHOSEN if chosen else fill, UiKit.TRIM_LIGHT if chosen else edge, width)
	var lit := flat(CHOSEN.lightened(0.12) if chosen else (hover if fill.a == 0.0 or fill == Color("171412") or fill == ROW_FILL else fill.lightened(0.15)),
		UiKit.TRIM_LIGHT if edge.a > 0.0 else edge, width)
	b.add_theme_stylebox_override("normal", normal)
	for state: String in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, lit)
	b.add_theme_stylebox_override("focus", _focus_style())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, UiKit.INK)
	b.add_theme_font_override("font", UiKit.medium_font())
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(pressed)
	b.position = area.position
	b.size = area.size
	parent.add_child(b)
	return b


static func rect(parent: Control, area: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	node.position = area.position
	node.size = area.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## A dark panel with a brass-brown edge and a dark outline.
static func box(parent: Control, area: Rect2, fill: Color = BOX_FILL) -> Panel:
	var panel := Panel.new()
	panel.position = area.position
	panel.size = area.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := flat(fill, BOX_EDGE, 3)
	style.shadow_color = UiKit.OUTLINE
	style.shadow_size = 3
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


## One line of text, centered in the height of `area`.
static func text(parent: Control, words: String, area: Rect2, size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> Label:
	var label := UiKit.label(words, size, color)
	if font != null:
		label.add_theme_font_override("font", font)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = area.position
	label.size = area.size
	parent.add_child(label)
	return label


static func picture(parent: Control, texture: Texture2D, area: Rect2) -> TextureRect:
	var art := TeamScreen.picture(texture, area, false)
	parent.add_child(art)
	return art
