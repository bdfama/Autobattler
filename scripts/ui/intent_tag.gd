class_name IntentTag
extends Control
## A small dark plate with icons and numbers: over an enemy what it does this turn (sword "12 x3", skill "40"),
## over one of your units the skills that are coming for it, and the shield when Block stops them.

const HEIGHT := 20.0
const ICON := 16
const FONT_SIZE := 15
const GAP := 3.0
const PART_GAP := 7.0
const ATTACK := Color("ffd9c2")
const SKILL := Color("ffd95e")
const DANGER := Color("ff8a8a")
const SAFE := Color("9fd0ff")

static var _icons: Dictionary = {} ## A picture that is only drawn has to be kept somewhere.

## [{"icon", "text", "color"}], "alarm": the whole tag turns red (a hero that falls).
var parts: Array[Dictionary] = []
## Over one of yours: a green edge, so it never reads as the tag of an enemy next to it.
var ally: bool = false:
	set(value):
		if value != ally:
			ally = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false


func show_parts(p_parts: Array[Dictionary]) -> void:
	if p_parts == parts:
		return
	parts = p_parts
	visible = not parts.is_empty()
	var width := 8.0
	for i in parts.size():
		width += _part_width(parts[i]) + (PART_GAP if i > 0 else 0.0)
	size = Vector2(ceilf(width), HEIGHT)
	queue_redraw()


## What an enemy does this turn, from EnemyPlans.of().
static func of_plan(plan: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if plan.is_empty():
		return result
	if plan["hits"] > 0:
		result.append(_part("sword", "%s×%d" % [UiKit.number(PlayerHp.shown_damage(plan["target"], plan["damage"])), plan["hits"]], ATTACK))
	for skill: Dictionary in plan["skills"]:
		var most := 0
		for entry: Dictionary in skill["targets"]:
			most = maxi(most, PlayerHp.shown_damage(entry["unit"], entry["damage"]))
		result.append(_part("skill", UiKit.number(most) if most > 0 else "!", SKILL))
	return result


## The skills coming for one of your units, from EnemyPlans.skills_on().
static func of_incoming(sum: Dictionary, target: BattleUnit = null, burn: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sum.is_empty():
		return result
	if sum["stopped"] > 0:
		result.append(_part("block", "" if sum["stopped"] == 1 else "×%d" % sum["stopped"], SAFE))
	if sum["count"] > sum["stopped"]:
		result.append(_part("skill", "-%s" % UiKit.number(PlayerHp.shown_damage(target, sum["damage"])) if sum["damage"] > 0 else "!", DANGER))
	if burn > 0:
		result.append(_part("status/fire", str(burn), DANGER))
	return result


## New Burn the planned skills put on `target`; what Block stops brings none.
static func burn_on(plans: Dictionary, target: BattleUnit) -> int:
	var total := 0
	for id: String in plans:
		for skill: Dictionary in plans[id]["skills"]:
			for entry: Dictionary in skill["targets"]:
				if entry["unit"] == target and not entry["stopped"]:
					total += entry.get("burn", 0)
	return total


static func _part(icon: String, text: String, color: Color) -> Dictionary:
	return {"icon": icon, "text": text, "color": color}


static func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = UiKit.icon_texture(id, ICON)
	return _icons[id]


static func _text_width(text: String) -> float:
	return UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x if text != "" else 0.0


static func _part_width(part: Dictionary) -> float:
	return ICON + (GAP + _text_width(part["text"]) if part["text"] != "" else 0.0)


func _draw() -> void:
	var alarm := parts.any(func(part: Dictionary) -> bool: return part.get("alarm", false))
	draw_rect(Rect2(Vector2.ZERO, size), Color("a81f1f") if alarm else Color(0.02, 0.05, 0.06, 0.88))
	if ally:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), AllyTile.EDGE, false, 2.0)
	else:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), Color(parts.back()["color"], 0.75) if not parts.is_empty() else UiKit.TRIM, false, 1.0)
	var x := 4.0
	var font := UiKit.heading_font()
	for part in parts:
		draw_texture_rect(_icon(part["icon"]), Rect2(x, (HEIGHT - ICON) / 2.0, ICON, ICON), false)
		if part["text"] != "":
			draw_string(font, Vector2(x + ICON + GAP, HEIGHT - 5.0), part["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, part["color"])
		x += _part_width(part) + PART_GAP
