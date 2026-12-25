class_name IntentLines
extends Control
## Curved arrows from an enemy to whom it goes for: red for its attacks, gold for its skill. Shown while the
## mouse is on that enemy, or on one of your units (then from everyone who goes for it).

const SEGMENTS := 18

## [{"from", "to" (screen points), "skill" (bool)}]
var arrows: Array[Dictionary] = []


func _init() -> void:
	name = "IntentLines"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func show_arrows(p_arrows: Array[Dictionary]) -> void:
	if p_arrows == arrows:
		return
	arrows = p_arrows
	queue_redraw()


## The arrows for the hovered unit id. `plans` as EnemyPlans.all(), `place` gives the screen point of a unit id.
static func arrows_for(plans: Dictionary, unit_id: String, place: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for enemy: String in plans:
		var plan: Dictionary = plans[enemy]
		var target: BattleUnit = plan["target"]
		if target != null and plan["hits"] > 0 and unit_id in [enemy, target.id]:
			result.append({"from": place.call(enemy), "to": place.call(target.id), "skill": false})
		for skill: Dictionary in plan["skills"]:
			for entry: Dictionary in skill["targets"]:
				if unit_id in [enemy, entry["unit"].id]:
					result.append({"from": place.call(enemy), "to": place.call(entry["unit"].id), "skill": true})
	return result


func _draw() -> void:
	for arrow in arrows:
		var from: Vector2 = arrow["from"]
		var to: Vector2 = arrow["to"]
		var skill: bool = arrow["skill"]
		# Skill arrows bend more, so both stay visible on the same target.
		var middle := (from + to) / 2.0 + Vector2(0, -90.0 if skill else -40.0)
		var points := PackedVector2Array()
		for i in SEGMENTS + 1:
			var part := float(i) / SEGMENTS
			points.append(from.lerp(middle, part).lerp(middle.lerp(to, part), part))
		var color := IntentTag.SKILL if skill else Color("ff6b5e")
		var way := (points[SEGMENTS] - points[SEGMENTS - 2]).normalized()
		var side := way.orthogonal() * 8.0
		var tip := PackedVector2Array([to, to - way * 16.0 + side, to - way * 16.0 - side])
		points[SEGMENTS] = to - way * 12.0
		draw_polyline(points, Color(0, 0, 0, 0.7), 7.0, true)
		draw_polyline(points, color, 3.5, true)
		draw_colored_polygon(tip, color)
		draw_polyline(PackedVector2Array([tip[0], tip[1], tip[2], tip[0]]), Color(0, 0, 0, 0.7), 1.5, true)
