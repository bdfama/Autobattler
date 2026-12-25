class_name PartnerFrame
extends Control
## The glowing gold frame on a hero the carried (or pointed at) one can merge with, with
## "Merge with <name>" at `at`. Without a name it is just the frame.

var _words: Label


func _init(area: Vector2, at: Rect2 = Rect2()) -> void:
	name = "PartnerGlow"
	size = area
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var glow := Panel.new()
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = UiKit.GOLD
	line.set_border_width_all(3)
	line.set_corner_radius_all(4)
	line.shadow_color = Color(UiKit.GOLD, 0.45)
	line.shadow_size = 7
	glow.add_theme_stylebox_override("panel", line)
	glow.size = area
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	_words = UiKit.heading("", 15, MergeBadge.TEXT)
	_words.name = "Partner"
	var back := StyleBoxFlat.new()
	back.bg_color = MergeBadge.GOLD
	back.border_color = UiKit.OUTLINE
	back.set_border_width_all(2)
	back.set_corner_radius_all(4)
	back.set_content_margin_all(2)
	_words.add_theme_stylebox_override("normal", back)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_constant_override("line_spacing", -3)
	_words.position = at.position
	_words.custom_minimum_size = Vector2(at.size.x, 0)
	_words.size = at.size
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)


func show_partner(on: bool, partner: String = "") -> void:
	visible = on
	_words.visible = on and partner != ""
	_words.text = "Merge with %s" % partner
