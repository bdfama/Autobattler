class_name TokenMarks
extends RefCounted
## The marks on and around a unit: Epic title, lock, cage, bomb countdown, the "play later"
## badge, the charm heart, the weak-to tag and the strong or weak arrow.

const TITLE_FONT := 14
const COUNTDOWN_FONT := 54
const HEART := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]


## The "play later" badge beside the bars, drawn in the color in its meta "color".
static func queued_mark(bar_width: float) -> Control:
	var mark := Control.new()
	mark.name = "QueuedMark"
	mark.position = Vector2(bar_width / 2.0 + 14, -30)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var tint: Color = mark.get_meta(&"color")
		mark.draw_circle(Vector2.ZERO, 12.0, UiKit.OUTLINE)
		mark.draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 28, tint.lightened(0.25), 3.0, true)
		for x: float in [-5.0, 1.0]:
			mark.draw_polyline(PackedVector2Array([Vector2(x, -5), Vector2(x + 5, 0), Vector2(x, 5)]), Color.WHITE, 2.5, true))
	return mark


static func draw_title(plate: Control, token: UnitToken) -> void:
	plate.draw_rect(Rect2(Vector2.ZERO, plate.size), Color(0.09, 0.05, 0.15, 0.92))
	plate.draw_rect(Rect2(Vector2.ZERO, plate.size).grow(-0.5), ThreatPanel.TRICK_TRIM, false, 1.0)
	var crown := PackedVector2Array()
	for point: Vector2 in [Vector2(0, 11), Vector2(0, 2), Vector2(4, 6), Vector2(7, 0), Vector2(10, 6), Vector2(14, 2), Vector2(14, 11)]:
		crown.append(point + Vector2(5, 4))
	plate.draw_colored_polygon(crown, UiKit.GOLD)
	plate.draw_string(UiKit.heading_font(), Vector2(24, 15), token._title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT, ThreatPanel.TRICK_INK)


static func draw_lock(at: Control) -> void:
	var middle := at.size / 2.0 + Vector2(0, 4)
	for pass_color: Array in [[UiKit.OUTLINE, 3.0], [Color("d8dee2"), 0.0]]:
		var wide: float = pass_color[1]
		at.draw_arc(middle + Vector2(0, -6), 8.0, PI, TAU, 16, pass_color[0], 4.0 + wide * 2.0)
		at.draw_rect(Rect2(middle + Vector2(-10, -7), Vector2(20, 4)).grow(wide), pass_color[0])
		at.draw_rect(Rect2(middle + Vector2(-13, -4), Vector2(26, 20)).grow(wide), pass_color[0] if wide > 0.0 else UiKit.GOLD)
	at.draw_circle(middle + Vector2(0, 4), 3.5, UiKit.OUTLINE)
	at.draw_rect(Rect2(middle + Vector2(-1.5, 5), Vector2(3, 7)), UiKit.OUTLINE)


static func draw_cage(at: Control) -> void:
	var area := Rect2(Vector2(-7, -4), at.size + Vector2(14, 12))
	var bars := maxi(roundi(area.size.x / 22.0), 3)
	for wide: float in [1.0, 0.0]:
		var color := UiKit.OUTLINE if wide > 0.0 else Color("aeb9c0")
		for i in bars + 1:
			var x := roundf(area.position.x + (area.size.x - 4.0) * i / bars)
			at.draw_rect(Rect2(x, area.position.y, 4, area.size.y).grow(wide), color)
		for y: float in [area.position.y, area.end.y - 6.0]:
			at.draw_rect(Rect2(area.position.x - 3.0, y, area.size.x + 6.0, 6).grow(wide), color)


static func draw_countdown(at: Control, token: UnitToken) -> void:
	var font := UiKit.title_font()
	var words := str(token._countdown)
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNTDOWN_FONT).x
	var from := Vector2((at.size.x - width) / 2.0, at.size.y / 2.0 + COUNTDOWN_FONT * 0.32).round()
	at.draw_string_outline(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNTDOWN_FONT, 14, UiKit.OUTLINE)
	at.draw_string(font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNTDOWN_FONT, Color("ff5340") if token._countdown == 1 else Color("ffe38a"))


## A drawing over the body, made at its first use.
static func overlay(token: UnitToken, id: String, painter: Callable) -> Control:
	var layer := token.get_node_or_null(id) as Control
	if layer == null:
		layer = Control.new()
		layer.name = id
		layer.z_index = 1
		layer.size = token.size
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.draw.connect(func() -> void: painter.call(layer))
		token.add_child(layer)
	layer.queue_redraw()
	return layer


static func draw_heart(heart: Control) -> void:
	for edge in [true, false]:
		for y in HEART.size():
			for x in HEART[y].length():
				if HEART[y][x] == ".":
					continue
				var rect := Rect2(Vector2(x - 3.5, y - 3.0) * 3.0, Vector2(3, 3))
				if edge:
					heart.draw_rect(rect.grow(2.0), UiKit.OUTLINE)
				else:
					heart.draw_rect(rect, Color("ff5fa2"))


## Before a fight: a small tag with what this enemy is weak to.
static func add_weak_tag(token: UnitToken, elements: Array[int]) -> void:
	var tag := PanelContainer.new()
	tag.name = "WeakTag"
	tag.visible = not elements.is_empty()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.panel_style(Color(0, 0, 0, 0.85), UiKit.TRIM_DARK, 1)
	style.set_content_margin_all(2)
	tag.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(row)
	for element in elements:
		var icon := TokenChips.status_icon(load(UnitToken.STATUS_ICON % CardData.element_name(element as CardData.Element).to_lower()))
		icon.name = CardData.element_name(element as CardData.Element)
		icon.custom_minimum_size = icon.size
		row.add_child(icon)
	tag.position = Vector2(token._bar_width / 2.0 + 3, -22)
	token._hud.add_child(tag)


## Your hero against this enemy: a green arrow up (1, strong), a red one down (-1, weak), 0 none.
static func show_matchup(token: UnitToken, how: int) -> void:
	var mark: Control = token._hud.get_node_or_null("Matchup")
	if mark == null:
		if how == 0:
			return
		mark = Control.new()
		mark.name = "Matchup"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.position = Vector2(token._bar_width / 2.0 + 14, -36)
		var drawn := mark
		mark.draw.connect(func() -> void:
			var way := -float(drawn.get_meta(&"how"))
			var shape := PackedVector2Array([Vector2(0, 11 * way), Vector2(10, -1 * way), Vector2(4, -1 * way),
				Vector2(4, -10 * way), Vector2(-4, -10 * way), Vector2(-4, -1 * way), Vector2(-10, -1 * way)])
			drawn.draw_colored_polygon(shape, UiKit.BETTER if way < 0 else UiKit.WORSE)
			shape.append(shape[0])
			drawn.draw_polyline(shape, UiKit.OUTLINE, 2.0))
		token._hud.add_child(mark)
	mark.visible = how != 0
	mark.set_meta(&"how", how)
	mark.queue_redraw()
