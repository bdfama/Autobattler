class_name VictoryWidgets
extends RefCounted
## The building blocks of the VictoryPanel tabs: framed portraits, lines, legends, bars,
## numbers and the star and cross.

## From this portrait size an entry has a big number on a line of its own.
const BIG := 88
const LEGEND_Y := 428.0


## A gold star for the best damage dealer.
class Star extends Control:
	func _draw() -> void:
		var points := PackedVector2Array()
		for i in 10:
			var radius := 11.0 if i % 2 == 0 else 4.8
			points.append(size / 2.0 + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius)
		draw_colored_polygon(points, UiKit.COIN_COLOR)
		points.append(points[0])
		draw_polyline(points, UiKit.OUTLINE, 1.5)


## A red cross over the portrait of a fallen hero.
class Cross extends Control:
	func _draw() -> void:
		for ends: Array in [[Vector2(2, 2), Vector2(12, 12)], [Vector2(12, 2), Vector2(2, 12)]]:
			draw_line(ends[0], ends[1], UiKit.OUTLINE, 6.0)
			draw_line(ends[0], ends[1], Color("ff6b6b"), 3.0)


static func line(separation: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", separation)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## The centered line at the bottom of the window.
static func legend(body: Control) -> HBoxContainer:
	var legend := line(22)
	legend.name = "Legend"
	legend.alignment = BoxContainer.ALIGNMENT_CENTER
	legend.position = Vector2(VictoryPanel.CONTENT.position.x, LEGEND_Y)
	legend.size = Vector2(VictoryPanel.CONTENT.size.x, 22)
	body.add_child(legend)
	return legend


static func picture(texture: Texture2D, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = UiKit.picture_filter(texture, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func row(tip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size.y = 44
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	return row


static func name_label(text: String, color: Color, size: int) -> Label:
	var label := UiKit.heading(text, size)
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func number(value: int, size: int) -> Label:
	var label := UiKit.label(UiKit.number(value), size, UiKit.INK)
	label.name = "Number"
	label.add_theme_font_override("font", UiKit.title_font() if size >= 26 else UiKit.heading_font())
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if value == 0:
		label.modulate.a = 0.4
	return label


## Fills in from the left, one entry after the other.
static func bar(parts: Array[Dictionary], most: int, height: float, index: int,
		switched: bool) -> FightStatsPanel.DamageBar:
	var bar := FightStatsPanel.DamageBar.new()
	bar.custom_minimum_size.y = height
	bar.segments = parts
	bar.most = most
	bar.reveal = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_PASS # Hovering a part names it.
	bar.show_numbers = true
	var seconds := 0.25 if switched else 0.45
	var delay := (0.01 if switched else 0.05) * index
	bar.ready.connect(func() -> void:
		bar.create_tween().tween_property(bar, "reveal", 1.0, seconds).set_delay(delay).set_ease(Tween.EASE_OUT))
	return bar


static func card_style(best: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2f2418", 0.92) if best else Color(0.05, 0.09, 0.11, 0.75)
	style.border_color = Color("f0cf8e") if best else Color("5d4a31")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style


static func is_fallen(entry: Dictionary) -> bool:
	return not entry["alive"] and not (entry["unit"] as BattleUnit).is_commander


## The framed portrait with level badge; greyed with a red cross when fallen.
static func portrait(unit: BattleUnit, side: int, best: bool, fallen: bool, badges: bool = true) -> Control:
	var box := Control.new()
	box.name = "Portrait"
	box.custom_minimum_size = Vector2(side, side)
	box.size = box.custom_minimum_size
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var factor := 2 if side >= 80 else 1
	var face := Control.new()
	face.size = box.size
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(face)
	face.add_child(TeamScreen.frame("frame_small_hot" if best else "frame_small_dim", box.size, 20, factor))
	var inset := 9.0 if factor == 2 else 5.0
	var inner := Control.new()
	inner.position = Vector2.ONE * inset
	inner.size = Vector2.ONE * (side - inset * 2.0)
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(inner)
	var view := PortraitView.create_player(inner.size) if unit.is_commander else PortraitView.create(unit.data, inner.size,
		unit.card.origin if unit.card != null else CardInstance.Origin.NONE, UnitSprite.merged_look(unit.card))
	# Your figure is small pixel art: it may run off the bottom, so it is drawn a size up.
	var player := TeamScreen.player_picture(Rect2(Vector2.ZERO, inner.size * (1.5 if side < 112 else 1.3)), true) if unit.is_commander and view == null else null
	if player != null:
		player.position = Vector2((inner.size.x - player.size.x) / 2.0, maxf((inner.size.y - player.size.y) / 2.0, 0.0)).round()
		inner.add_child(player)
	elif view != null:
		inner.add_child(view)
	else:
		var disc: Control = PieceIcon.make_you_picture(inner.size.x) if unit.is_commander \
			else PieceIcon.make_picture(unit.card.data if unit.card != null else null, inner.size.x,
				UnitSprite.merged_look(unit.card), unit.level)
		inner.add_child(disc)
	if fallen:
		face.modulate = Color(0.4, 0.4, 0.42)
		var cross := Cross.new()
		cross.name = "Fallen"
		cross.scale = Vector2.ONE * maxf(side / 56.0, 1.0)
		cross.position = Vector2(side - 14.0 * cross.scale.x - 3.0, 3.0)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cross)
	if badges and not unit.is_commander:
		var badge := 24.0 if side >= BIG else (17.0 if side >= 58 else 14.0)
		var back := ColorRect.new()
		back.name = "LevelBadge"
		back.color = UiKit.BUTTON
		back.size = Vector2(badge, badge)
		back.position = box.size - back.size - Vector2(2, 2)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(back)
		var level := UiKit.small_label(str(unit.level), 17 if side >= BIG else (12 if side >= 58 else 10), UiKit.INK)
		level.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(level)
		if side >= BIG and unit.card != null and unit.card.origin != CardInstance.Origin.NONE:
			var origin := UiKit.origin_badge(unit.card.origin)
			origin.position = Vector2(2, side - origin.size.y - 2)
			box.add_child(origin)
	return box
