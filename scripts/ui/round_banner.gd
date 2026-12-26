class_name RoundBanner
extends Control
## "ROUND 2" over the field with the name of who comes, then it fades. DUMMY effect "other/round_start".

const HEIGHT := 124.0
const HOLD := 1.1
const FADE := 0.5


static func create(round_number: int, who: String) -> RoundBanner:
	var banner := RoundBanner.new()
	banner.name = "RoundBanner"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.z_index = 70
	banner.position = Vector2(0, 150)
	banner.size = Vector2(1280, HEIGHT)
	var title := UiKit.title("ROUND %d" % round_number)
	title.name = "Title"
	title.add_theme_font_size_override("font_size", 66)
	title.add_theme_color_override("font_color", UiKit.GOLD)
	banner._add_line(title, 4, 72)
	var under := UiKit.heading(who, 24, UiKit.INK)
	under.name = "Who"
	banner._add_line(under, 80, 30)
	return banner


func _ready() -> void:
	var tween := create_tween()
	tween.tween_interval(HOLD)
	tween.tween_property(self, "modulate:a", 0.0, FADE)
	tween.tween_callback(queue_free)


func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(UiKit.OUTLINE, 0.72))
	draw_rect(Rect2(0, 0, size.x, 3), UiKit.GOLD)
	draw_rect(Rect2(0, size.y - 3, size.x, 3), UiKit.GOLD)


func _add_line(label: Label, y: float, height: float) -> void:
	label.position = Vector2(0, y)
	label.size = Vector2(1280, height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	label.add_theme_constant_override("outline_size", 10)
	add_child(label)
