class_name IntentLines
extends Control
## Curved arrows from an enemy to whom it goes for: red for its attacks, gold for its skill. Shown while the
## mouse is on that enemy, or on one of your units (then from everyone who goes for it).

const SEGMENTS := 18

## [{"from", "to" (screen points), "skill" (bool), "calm" (bool, optional: thin and faint, for arrows that stay)}]
var arrows: Array[Dictionary] = []
## Draws the arrows to David instead of this one: it lies under the hint and the plate.
var under: IntentLines


func _init() -> void:
	name = "IntentLines"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func show_arrows(p_arrows: Array[Dictionary]) -> void:
	if p_arrows == arrows:
		return
	arrows = p_arrows
	if under != null:
		var low: Array[Dictionary] = []
		low.assign(arrows.filter(func(a: Dictionary) -> bool: return a.get("player", false)))
		under.show_arrows(low)
	queue_redraw()


## The bend of an arrow: its control point. One to David comes down on the gem from above.
static func middle_of(arrow: Dictionary) -> Vector2:
	var from: Vector2 = arrow["from"]
	var to := end_of(arrow)
	if arrow.get("player", false):
		return Vector2(to.x + (from.x - to.x) * 0.22, maxf(minf(from.y - 20.0, to.y - 170.0), 70.0))
	# Skill arrows bend more, so both stay visible on the same target.
	return (from + to) / 2.0 + Vector2(0, -90.0 if arrow["skill"] else -40.0)


## The arrows for the hovered unit id. `plans` as EnemyPlans.all(), `place` gives the screen point of a unit id.
static func arrows_for(plans: Dictionary, unit_id: String, place: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for enemy: String in plans:
		var plan: Dictionary = plans[enemy]
		var target: BattleUnit = plan["target"]
		if target != null and plan["hits"] > 0 and unit_id in [enemy, target.id]:
			result.append(_arrow(place, enemy, target, false))
		for skill: Dictionary in plan["skills"]:
			for entry: Dictionary in skill["targets"]:
				if unit_id in [enemy, entry["unit"].id]:
					result.append(_arrow(place, enemy, entry["unit"], true))
	return result


static func _arrow(place: Callable, enemy: String, target: BattleUnit, skill: bool) -> Dictionary:
	if target.is_commander:
		return {"from": place.call(enemy), "to": place.call(target.id), "skill": skill, "player": true}
	return {"from": place.call(enemy), "to": place.call(target.id), "skill": skill}


## Where the point of an arrow ends: on David the gem of the arch, not his face.
static func end_of(arrow: Dictionary) -> Vector2:
	return PlayerPortrait.GEM if arrow.get("player", false) else arrow["to"]


func _draw() -> void:
	for arrow in arrows:
		if under != null and arrow.get("player", false):
			continue
		var from: Vector2 = arrow["from"]
		var to := end_of(arrow)
		var skill: bool = arrow["skill"]
		var calm: bool = arrow.get("calm", false)
		var head := 0.75 if calm else 1.0
		var alpha := 0.7 if calm else 1.0
		var middle := middle_of(arrow)
		var points := PackedVector2Array()
		for i in SEGMENTS + 1:
			var part := float(i) / SEGMENTS
			points.append(from.lerp(middle, part).lerp(middle.lerp(to, part), part))
		var color := Color(IntentTag.SKILL if skill else Color("ff6b5e"), alpha)
		var shade := Color(0, 0, 0, 0.7 * alpha)
		var way := (points[SEGMENTS] - points[SEGMENTS - 2]).normalized()
		var side := way.orthogonal() * 8.0 * head
		var tip := PackedVector2Array([to, to - way * 16.0 * head + side, to - way * 16.0 * head - side])
		points[SEGMENTS] = to - way * 12.0 * head
		draw_polyline(points, shade, 4.0 if calm else 7.0, true)
		draw_polyline(points, color, 2.0 if calm else 3.5, true)
		draw_colored_polygon(tip, color)
		draw_polyline(PackedVector2Array([tip[0], tip[1], tip[2], tip[0]]), shade, 1.5, true)
