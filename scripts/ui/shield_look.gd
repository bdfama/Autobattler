class_name ShieldLook
extends RefCounted
## Everything Shield looks like (dummy art): a teal badge with the number, and a strip on the
## HP bar. Shield takes the damage of normal attacks until your next turn (ShieldRules).

## The badge id beside the statuses; -1 is Block.
const BADGE := -2
const COLOR := Color("5fe0c8")


static func tip(shield: int) -> String:
	return "Shield %s: takes damage of normal attacks until your next turn" % UiKit.number(shield)


static func icon(side: float) -> Control:
	var badge := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR
	style.border_color = UiKit.OUTLINE
	style.set_border_width_all(2)
	style.corner_radius_bottom_left = int(side / 2.0)
	style.corner_radius_bottom_right = int(side / 2.0)
	badge.add_theme_stylebox_override("panel", style)
	badge.size = Vector2(side - 2.0, side)
	badge.custom_minimum_size = badge.size
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge
