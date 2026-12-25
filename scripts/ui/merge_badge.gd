class_name MergeBadge
extends Button
## The bright "Merge" badge of a hero that can merge now, "Fuse" on a loose skill, and the grey
## one of heroes that match while no merge is left. Pointing at it shows the partners, a click
## starts it (TeamPanel.use_badge).

## The pointer came on (true) or left.
signal pointed(on: bool)

const SIZE := Vector2(82, 26)
const SMALL := Vector2(62, 20)
const GOLD := Color("ffd34d")
const TEXT := Color("2a1a04")
const GREY := Color("54636a")

## Matching heroes, but no merge left.
var spent: bool = false


## Who `piece` can merge or fuse with right now.
static func partners(piece: CardInstance) -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	if piece == null or piece.is_you:
		return list
	if piece.data.kind == CardData.Kind.HERO:
		list.assign(RunState.heroes().filter(
			func(other: CardInstance) -> bool: return RunState.can_merge_heroes(piece, other)))
	elif RunState.bag().has(piece):
		list.assign(RunState.bag().filter(
			func(other: CardInstance) -> bool: return RunState.can_fuse_skills(piece, other)))
	return list


## Null for a hero without a match, merge left or not.
static func for_hero(hero: CardInstance) -> MergeBadge:
	if hero.is_you or not RunState.heroes().any(
			func(other: CardInstance) -> bool: return RunState.are_mergeable_heroes(hero, other)):
		return null
	return MergeBadge.new()._build("Merge", SIZE, partners(hero).is_empty())


## Null for a skill that can't fuse with another loose one.
static func for_skill(skill: CardInstance) -> MergeBadge:
	return null if partners(skill).is_empty() else MergeBadge.new()._build("Fuse", SMALL, false)


func _build(words: String, area: Vector2, p_spent: bool) -> MergeBadge:
	name = "MergeBadge"
	spent = p_spent
	disabled = spent
	text = words
	custom_minimum_size = area
	size = area
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS # A drag that starts here moves the piece.
	mouse_default_cursor_shape = Control.CURSOR_ARROW if spent else Control.CURSOR_POINTING_HAND
	if spent:
		tooltip_text = RunState.NO_MERGE_LEFT
	var small := area == SMALL
	add_theme_font_override("font", UiKit.heading_font())
	add_theme_font_size_override("font_size", 13 if small else 16)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, TEXT)
	add_theme_color_override("font_disabled_color", UiKit.INK)
	var styles := {"normal": GOLD, "hover": GOLD.lightened(0.3), "pressed": GOLD.darkened(0.15), "disabled": GREY}
	for state: String in styles:
		var style := StyleBoxFlat.new()
		style.bg_color = styles[state]
		style.border_color = UiKit.OUTLINE
		style.set_border_width_all(2)
		style.set_corner_radius_all(int(area.y / 2.0))
		style.content_margin_left = area.y * 1.05 # Room for the arrows.
		style.content_margin_right = 6
		if not spent:
			style.shadow_color = Color(GOLD, 0.5)
			style.shadow_size = 6
		add_theme_stylebox_override(state, style)
	mouse_entered.connect(pointed.emit.bind(true))
	mouse_exited.connect(pointed.emit.bind(false))
	return self


## Two arrows that run into one.
func _draw() -> void:
	var color := UiKit.INK if spent else TEXT
	var side := size.y * 0.24
	var tip := Vector2(size.y * 0.76, size.y / 2.0)
	var fork := tip - Vector2(side, 0)
	draw_line(fork - Vector2(side, side), fork, color, 2.0, true)
	draw_line(fork - Vector2(side, -side), fork, color, 2.0, true)
	draw_line(fork, tip, color, 2.0, true)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(3, 0), tip + Vector2(-2, -4), tip + Vector2(-2, 4)]), color)
