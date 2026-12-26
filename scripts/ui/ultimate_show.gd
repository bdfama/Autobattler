class_name UltimateShow
extends BossFx
## The show of an ultimate, looks only: time stops, the field goes dark but for who hits and who is hit, the
## name slams in and the `ultimate_hit` steps land one by one. Each step brings its own events (split()), which
## the battle screen applies when it lands, so numbers, HP bars and deaths stay in step with the picture.
## On the layers, particles and places of BossFx; a function of the clock BattleScreen advances (times the
## fight speed). Everything is a DUMMY drawing. skip() shows the outcome at once.

const INTRO := 1.0
const SLAM := 0.2
const FADE := 0.65 ## After the last hit.
## The hits never take longer than this together; more of them follow each other faster.
const MAX_SPAN := 2.5
## Seconds before a step lands, counted from the one before it.
const WAITS := {&"blow": 0.75, &"execute": 0.35, &"hero": 0.3, &"rise": 0.75, &"meteor": 0.36, &"moon": 1.0, &"oath": 0.85}
## Every next meteor waits this much shorter, but at least MIN_WAIT.
const FASTER := 0.86
const MIN_WAIT := 0.07
const DARK := 0.8
## Who a step reaches lights up this long before it lands.
const LIGHT_UP := 0.55
const NAME_AT := Vector2(640, 262)
const NAME_REST := Vector2(640, 72)
const SWORD_FROM := Vector2(110, 610)
const SWORD_LENGTH := 1060.0
const MOON_RADIUS := 178.0
const BLOOD := Color("c2122f")
const BLOOD_LIGHT := Color("a30a10") ## As a glow over the dark.
const STAGE_NAMES: Array[String] = ["", "Awakened I", "Awakened II", "Awakened III"]

## Of the fight: the animations of heroes and You follow it.
var speed: float = 1.0
## func(unit id) -> Color of a hero's slash.
var color_of: Callable
var id: StringName
var color: Color = Color.WHITE
var steps: Array[Dictionary] = [] ## {"kind", "source", "targets", "events", "at", "wait", "hit", "points", "feet", "from"}
var t: float = 0.0
var end: float = 0.0

var _on: bool = false
var _apply: Callable
var _done: Callable
var _plate: Node2D
## Over all but the header: no tooltips and outlines while time stands still.
var _shield: Control


func _init() -> void:
	super()
	name = "UltimateShow"
	# Under the damage numbers of the fighters.
	(_layers[&"front"] as Node2D).z_index = 40
	(_layers[&"glow"] as Node2D).z_index = 41
	_shield = Control.new()
	_shield.name = "Shield"
	_shield.z_index = 71
	_shield.position = Vector2(0, UiKit.HEADER_HEIGHT)
	_shield.size = Vector2(1280, 720 - UiKit.HEADER_HEIGHT)
	_shield.visible = false
	add_child(_shield)


## `events` follow an "ultimate" event: {"before" (until the first hit), "steps" ({"hit", "events"} each),
## "after" (from the end of the ultimate on)}.
static func split(events: Array[Dictionary]) -> Dictionary:
	var before: Array[Dictionary] = []
	var hits: Array[Dictionary] = []
	for i in events.size():
		var event := events[i]
		if event["type"] == "ultimate_end":
			return {"before": before, "steps": hits, "after": events.slice(i + 1)}
		if event["type"] == "ultimate_hit":
			hits.append({"hit": event, "events": [] as Array[Dictionary]})
		elif hits.is_empty():
			before.append(event)
		else:
			(hits[-1]["events"] as Array[Dictionary]).append(event)
	return {"before": before, "steps": hits, "after": [] as Array[Dictionary]}


## Starts the show of `event` ("ultimate"). `apply` gets the events of each step as it lands, `done` is called
## once after the last.
func play(event: Dictionary, element: CardData.Element, hits: Array[Dictionary], apply: Callable, done: Callable) -> void:
	clear()
	id = event["id"]
	color = UiKit.element_color(element)
	_apply = apply
	_done = done
	_on = true
	t = 0.0
	steps.clear()
	var wait := 0.0
	var total := 0.0
	for i in hits.size():
		var hit: Dictionary = hits[i]["hit"]
		var kind: StringName = hit["kind"]
		var next: float = WAITS.get(kind, 0.4)
		if i > 0 and kind == &"meteor":
			next = maxf(wait * FASTER, MIN_WAIT)
		elif i > 0 and kind == &"oath":
			next = 0.45
		wait = next
		total += next
		steps.append({"kind": kind, "source": hit["source"], "targets": hit["targets"], "events": hits[i]["events"],
			"wait": next, "hit": false, "wound": false})
	var squeeze := minf(1.0, MAX_SPAN / maxf(total, 0.01))
	var at := INTRO
	for step in steps:
		at += step["wait"] * squeeze
		step["at"] = at
		step["from"] = center(step["source"])
		step["points"] = (step["targets"] as Array).map(func(u: String) -> Vector2: return center(u))
		step["feet"] = (step["targets"] as Array).map(func(u: String) -> Vector2: return feet(u))
	end = at + FADE
	_add_plate(event["name"], int(event["stage"]))
	_shield.visible = true
	if figure != null:
		figure.cast(speed)
	Sfx.play("recipe_boom", 0.65)
	_apply_stage()
	_redraw()


## True while everything else has to wait.
func active() -> bool:
	return _on


func holding() -> bool:
	return _on


func playing() -> bool:
	return _on or not parts.is_empty() or _flash > 0.0


## Where the number of the running hit goes, so that those of many meteors do not lie on each other.
func number_shift() -> Vector2:
	if not _on:
		return Vector2.ZERO
	var landed := steps.filter(func(s: Dictionary) -> bool: return s["hit"]).size()
	return Vector2((landed * 5 % 7 - 3) * 13.0, (landed * 3 % 4) * -17.0)


## The rest at once: every hit still counts, in order.
func skip() -> void:
	if not _on:
		return
	_stop = 0.0
	for step in steps:
		if not step["hit"]:
			step["hit"] = true
			_apply.call(step["events"])
	Sfx.play("recipe_boom", 0.8)
	_flash = FLASH_SECONDS
	_flash_light = 0.5
	_finish()


## Drops the show; what did not land yet is not applied.
func clear() -> void:
	_on = false
	_shield.visible = false
	steps.clear()
	_apply = Callable()
	_done = Callable()
	if _plate != null:
		remove_child(_plate)
		_plate.queue_free()
		_plate = null
	super()


func _finish() -> void:
	var done := _done
	var flash := _flash
	clear()
	_flash = flash
	if done.is_valid():
		done.call()


func advance(delta: float) -> void:
	if not playing():
		return
	_flash = maxf(_flash - delta, 0.0)
	if _stop > 0.0:
		_stop = maxf(_stop - delta, 0.0)
		_redraw()
		return
	_advance_parts(delta)
	if _on:
		var before := t
		t += delta
		if before < SLAM and t >= SLAM:
			shake(9.0, 0.3)
			burst(NAME_AT, 26, 520.0, 0.6, [color, color.lightened(0.5), Color.WHITE], 5.0, 0.0)
		for step in steps:
			_wind_up(step)
			if not step["hit"] and t >= step["at"]:
				_land_step(step)
				if _stop > 0.0:
					break # The picture stands still for a moment; what follows comes after it.
		if t >= end:
			_finish()
	_update_plate()
	_apply_stage()
	_redraw()


## The body moves just before its blow.
func _wind_up(step: Dictionary) -> void:
	if step["wound"] or t < step["at"] - 0.2:
		return
	step["wound"] = true
	var token: UnitToken = tokens.get(step["source"])
	if step["kind"] == &"hero" and token != null and not (step["targets"] as Array).is_empty():
		var target: UnitToken = tokens.get(step["targets"][0])
		if target != null:
			token.play_attack(target.cell, speed)
	elif step["kind"] == &"blow" and figure != null:
		figure.attack(speed)
	elif step["kind"] == &"oath" and figure != null:
		figure.cast(speed)


func _land_step(step: Dictionary) -> void:
	step["hit"] = true
	var points: Array = step["points"]
	var bright := color.lightened(0.5)
	match step["kind"]:
		&"blow":
			_big_hit(16.0, 0.12, 0.5)
			for at: Vector2 in points:
				burst(at, 12, 420.0, 0.7, [color, bright, Color.WHITE], 5.0)
			Sfx.play("recipe_boom", 0.75)
			Sfx.play("mega", 0.9)
		&"execute":
			shake(7.0, 0.2)
			for at: Vector2 in points:
				burst(at, 14, 300.0, 0.5, [BLOOD, Color("ff5a4a")], 4.0)
			Sfx.play("crit", 0.7)
		&"hero":
			shake(5.0, 0.15)
			var tint := _slash_color(step)
			burst(points[0], 10, 360.0, 0.45, [tint, tint.lightened(0.6)], 4.0)
			Sfx.play("attack_warrior", 1.0 + 0.04 * steps.find(step), -4.0)
		&"rise":
			_big_hit(6.0, 0.0, 0.45)
			for at: Vector2 in step["feet"]:
				burst(at, 16, 260.0, 1.0, [Color("fff3c4"), UiKit.GOLD, bright], 5.0, -120.0)
			Sfx.play("recipe_perfect", 0.8)
		&"meteor":
			shake(5.0, 0.16)
			for at: Vector2 in points:
				burst(at, 7, 330.0, 0.5, [color, bright], 5.0)
			Sfx.play("recipe_boom", 1.25 + 0.03 * mini(steps.find(step), 16), -9.0)
		&"moon":
			_big_hit(24.0, 0.12, 1.0)
			for at: Vector2 in points:
				burst(at, 16, 520.0, 0.9, [Color.WHITE, Color("d8d4f0"), color], 7.0)
			Sfx.play("recipe_boom", 0.5, 2.0)
			Sfx.play("mega", 0.7)
		&"oath":
			_big_hit(18.0, 0.12, 0.35)
			for at: Vector2 in points:
				burst(at, 34, 520.0, 0.8, [BLOOD, BLOOD.darkened(0.4), color], 6.0)
			Sfx.play("recipe_boom", 0.6)
			Sfx.play("crit", 0.6)
	_apply.call(step["events"])


func _big_hit(strength: float, stop: float, light: float) -> void:
	shake(strength, 0.4)
	_stop = stop
	_flash = FLASH_SECONDS
	_flash_light = light


func _slash_color(step: Dictionary) -> Color:
	return (color_of.call(step["source"]) as Color).lightened(0.25) if color_of.is_valid() else color


# ---------------------------------------------------------------- the stage

func dim_amount() -> float:
	return DARK * clampf(t / 0.2, 0.0, 1.0) * clampf((end - t) / 0.4, 0.0, 1.0) if _on else 0.0


## You, who strikes and who is hit stand above the dark.
func _apply_stage() -> void:
	if not _on:
		for item: Variant in _raised:
			if is_instance_valid(item):
				item.z_index = 0
		_raised.clear()
		return
	if figure != null:
		_raise(figure)
	for step in steps:
		if t < step["at"] - LIGHT_UP:
			break
		for unit_id: String in [step["source"]] + (step["targets"] as Array):
			if tokens.has(unit_id):
				_raise(tokens[unit_id])


func _raise(item: CanvasItem) -> void:
	if not _raised.has(item):
		_raised[item] = true
		item.z_index = HERO_Z


# ---------------------------------------------------------------- the name

func _add_plate(title: String, stage: int) -> void:
	_plate = Node2D.new()
	_plate.name = "NamePlate"
	_plate.z_index = 70
	add_child(_plate)
	var band := Node2D.new()
	band.name = "Band"
	band.draw.connect(_draw_band.bind(band))
	_plate.add_child(band)
	var words := UiKit.title(title)
	words.name = "SkillName"
	words.add_theme_font_size_override("font_size", 118)
	words.add_theme_color_override("font_color", bright(color))
	words.add_theme_color_override("font_shadow_color", color.darkened(0.45))
	words.add_theme_constant_override("shadow_offset_x", 0)
	words.add_theme_constant_override("shadow_offset_y", 8)
	words.add_theme_constant_override("shadow_outline_size", 20)
	var small := UiKit.title(STAGE_NAMES[clampi(stage, 0, 3)])
	small.name = "Stage"
	small.add_theme_font_size_override("font_size", 36)
	small.add_theme_color_override("font_color", UiKit.INK)
	small.visible = stage > 0
	for label: Label in [words, small]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
		label.add_theme_constant_override("outline_size", 20 if label == words else 12)
		_plate.add_child(label)
		label.reset_size()
	words.position = Vector2(-words.size.x / 2.0, -words.size.y / 2.0 - 4.0)
	small.position = Vector2(-small.size.x / 2.0, 52)
	_update_plate()


## It slams in, stands, then makes room at the top while the hits land.
func _update_plate() -> void:
	if _plate == null:
		return
	var punch := clampf(t / SLAM, 0.0, 1.0)
	var away := smoothstep(INTRO - 0.22, INTRO + 0.1, t)
	var size := lerpf(3.4, 1.0, ease(punch, 0.4)) + 0.07 * sin(clampf((t - SLAM) / 0.16, 0.0, 1.0) * PI)
	_plate.position = NAME_AT.lerp(NAME_REST, away)
	_plate.scale = Vector2.ONE * lerpf(size, 0.42, away)
	_plate.modulate.a = minf(punch * 1.6, 1.0) * clampf((end - t) / 0.35, 0.0, 1.0)
	var band := _plate.get_node("Band") as Node2D
	band.modulate.a = 1.0 - away
	band.queue_redraw()


## An element color as large letters: warm ones glow towards yellow, not pink.
static func bright(tint: Color) -> Color:
	return tint.lerp(Color("ffeeb0") if tint.r > tint.b else Color.WHITE, 0.45)


## A dark strip over the whole width with burning edges, torn open from the middle.
func _draw_band(band: Node2D) -> void:
	var open := ease(clampf((t - 0.06) / 0.2, 0.0, 1.0), 0.3)
	var wide := 700.0 * open
	if open < 0.02:
		return
	band.draw_colored_polygon(PackedVector2Array([Vector2(-wide, -62), Vector2(wide, -86), Vector2(wide, 86), Vector2(-wide, 104)]),
		Color(0.02, 0.015, 0.05, 0.9))
	for edge: Array in [[Vector2(-wide, -62), Vector2(wide, -86)], [Vector2(-wide, 104), Vector2(wide, 86)]]:
		band.draw_line(edge[0], edge[1], Color(color, 0.35), 14.0)
		band.draw_line(edge[0], edge[1], color, 6.0)
		band.draw_line(edge[0], edge[1], color.lightened(0.7), 2.0)
	for i in 34: # Sparks that run along it.
		var way := fposmod(pick(i, 4) + t * (0.35 + pick(i, 5) * 0.6), 1.0)
		var at := Vector2(lerpf(-wide, wide, way), lerpf(-58.0, 96.0, pick(i, 6)))
		block(band, at, 4.0 if i % 3 else 7.0, Color(color.lightened(0.3), 0.55 * open))


# ---------------------------------------------------------------- drawing

func _draw_layer(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	if not _on:
		return
	if layer == &"dim":
		var strength := dim_amount() / DARK
		glow(c, Vector2(700, 340), 620.0, Color(color, 0.16 * strength))
	elif layer == &"back_glow":
		_draw_power(c)
	for i in steps.size():
		var step := steps[i]
		var since: float = t - step["at"]
		if since < -1.1:
			break
		if since > 1.0:
			continue
		match step["kind"]:
			&"blow":
				if id == &"commanders_strike":
					_draw_sword(layer, c, since)
				_draw_shock(layer, c, step, since)
			&"execute":
				_draw_execute(layer, c, step, since)
			&"hero":
				_draw_slash(layer, c, step, since, i)
			&"rise":
				_draw_pillars(layer, c, step, since)
			&"meteor":
				_draw_meteor(layer, c, step, since, i)
			&"moon":
				_draw_moon(layer, c, step, since)
			&"oath":
				_draw_oath(layer, c, step, since, i)


## The power that gathers around You.
func _draw_power(c: CanvasItem) -> void:
	if figure == null:
		return
	var strength := clampf(t / 0.3, 0.0, 1.0) * clampf((end - t) / 0.4, 0.0, 1.0)
	var chest := center("player")
	var ground := feet("player")
	glow(c, chest, 150.0 + 12.0 * sin(t * 15.0), Color(color, 0.6 * strength))
	beam(c, ground, 96.0, Color(color, 0.4 * strength))
	for i in 22:
		var rise := fposmod(t * (1.0 + pick(i, 1)) + pick(i, 2), 1.0)
		var at := ground + Vector2((pick(i, 3) - 0.5) * 120.0, -rise * 260.0)
		block(c, at, 4.0 if i % 3 else 8.0, Color(color.lightened(0.4), strength * (1.0 - rise)))


## A soft pillar of light from the sky down to `ground`.
static func beam(c: CanvasItem, ground: Vector2, wide: float, tint: Color) -> void:
	var none := Color(tint, 0.0)
	for side: float in [-0.5, 0.5]:
		c.draw_polygon(PackedVector2Array([Vector2(ground.x, -30), Vector2(ground.x + wide * side, -30), ground + Vector2(wide * side, 0), ground]),
			PackedColorArray([tint, none, none, tint]))


# --- Dragonfall ---


## One blade as long as the field: raised, held, and swept across.
func _draw_sword(layer: StringName, c: CanvasItem, since: float) -> void:
	if since < -0.6 or since > 0.4 or not layer in [&"front", &"glow"]:
		return
	var raised := smoothstep(-0.6, -0.2, since)
	var swing := clampf((since + 0.1) / 0.24, 0.0, 1.0)
	var from := deg_to_rad(lerpf(-58.0, -82.0, raised))
	var to := deg_to_rad(14.0)
	var turn := lerpf(from, to, ease(swing, 0.7)) if since > -0.1 else from
	var alpha := raised * (1.0 - smoothstep(0.14, 0.34, since))
	if layer == &"glow":
		if turn - from > 0.05: # The burning trail behind it.
			var fade := 1.0 - smoothstep(0.08, 0.4, since)
			for i in 16:
				var a := lerpf(from, turn, i / 16.0)
				var b := lerpf(from, turn, (i + 1) / 16.0)
				var strength := fade * pow((i + 1) / 16.0, 2.0)
				var before := fade * pow(i / 16.0, 2.0)
				for ring: Array in [[180.0, SWORD_LENGTH * 0.86, 0.55], [SWORD_LENGTH * 0.86, SWORD_LENGTH, 0.9]]:
					var inner := 0.0 if ring[0] < 200.0 else 0.55
					c.draw_polygon(PackedVector2Array([SWORD_FROM + Vector2.from_angle(a) * ring[0], SWORD_FROM + Vector2.from_angle(b) * ring[0],
						SWORD_FROM + Vector2.from_angle(b) * ring[1], SWORD_FROM + Vector2.from_angle(a) * ring[1]]),
						PackedColorArray([Color(color, inner * before), Color(color, inner * strength), Color(color.lightened(0.15), ring[2] * strength),
							Color(color.lightened(0.15), ring[2] * before)]))
		c.draw_set_transform(SWORD_FROM, turn)
		c.draw_colored_polygon(_blade(1.9), Color(color, 0.4 * alpha))
		c.draw_set_transform(Vector2.ZERO)
		return
	c.draw_set_transform(SWORD_FROM, turn)
	c.draw_colored_polygon(_blade(1.22), Color(UiKit.OUTLINE, alpha))
	c.draw_colored_polygon(_blade(1.0), Color(color.lightened(0.2), alpha))
	c.draw_colored_polygon(_blade(0.62), Color(color.lightened(0.78), alpha))
	c.draw_colored_polygon(PackedVector2Array([Vector2(170, -7), Vector2(SWORD_LENGTH * 0.8, -3), Vector2(SWORD_LENGTH * 0.8, 3), Vector2(170, 7)]),
		Color(color.darkened(0.25), alpha))
	# Guard: two dragon wings and a gem.
	for side: float in [-1.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([Vector2(120, 0), Vector2(168, 0), Vector2(212, 112 * side), Vector2(176, 84 * side), Vector2(160, 124 * side),
			Vector2(138, 78 * side), Vector2(112, 88 * side)]), Color(UiKit.OUTLINE, alpha))
		c.draw_colored_polygon(PackedVector2Array([Vector2(128, 4 * side), Vector2(160, 4 * side), Vector2(196, 94 * side), Vector2(170, 70 * side), Vector2(158, 106 * side),
			Vector2(142, 68 * side), Vector2(122, 74 * side)]), Color("e0a23a", alpha))
	c.draw_rect(Rect2(10, -13, 116, 26), Color(UiKit.OUTLINE, alpha))
	c.draw_rect(Rect2(14, -8, 110, 16), Color(Color("7a3a1c"), alpha))
	c.draw_circle(Vector2(142, 0), 17.0, Color(UiKit.OUTLINE, alpha))
	c.draw_circle(Vector2(142, 0), 11.0, Color(color.lightened(0.55), alpha))
	c.draw_set_transform(Vector2.ZERO)


func _blade(factor: float) -> PackedVector2Array:
	var w := 40.0 * factor
	var tip := SWORD_LENGTH + 30.0 * (factor - 1.0)
	return PackedVector2Array([Vector2(150, -w * 0.8), Vector2(SWORD_LENGTH * 0.45, -w * 0.86), Vector2(SWORD_LENGTH * 0.82, -w), Vector2(tip, 0),
		Vector2(SWORD_LENGTH * 0.82, w), Vector2(SWORD_LENGTH * 0.45, w * 0.86), Vector2(150, w * 0.8)])


## A blow on all of them: rings over the floor and an explosion on each.
func _draw_shock(layer: StringName, c: CanvasItem, step: Dictionary, since: float) -> void:
	if since < 0.0:
		return
	var points: Array = step["points"]
	var middle := _middle(step["feet"])
	var from := middle if id == &"commanders_strike" else BoardView.cell_center(Vector2i(3, 7))
	if layer == &"floor_glow":
		var share := clampf(since / 0.55, 0.0, 1.0)
		for ring in 3:
			var reach := (ease(share, 0.45) * 620.0) - ring * 80.0
			if reach > 20.0:
				floor_band(c, from, reach, 48.0, Color(color.lightened(0.1 * ring), 0.75 * (1.0 - share)), 14.0)
	elif layer == &"back_glow":
		for at: Vector2 in points:
			glow(c, at, 130.0, Color(color, 0.7 * (1.0 - clampf(since / 0.6, 0.0, 1.0))))
	elif layer == &"front":
		for i in points.size():
			explosion_frame(c, points[i] - Vector2(0, 14), since - 0.03 * (i % 4), 1.9, _boom_tint())


## Someone almost dead is cut down: a red line falls through it.
func _draw_execute(layer: StringName, c: CanvasItem, step: Dictionary, since: float) -> void:
	if since < -0.16 or since > 0.4 or layer != &"glow":
		return
	var fall := clampf((since + 0.16) / 0.16, 0.0, 1.0)
	var alpha := 1.0 - clampf(since / 0.4, 0.0, 1.0)
	if fall < 0.05:
		return
	for at: Vector2 in step["points"]:
		var top := at + Vector2(0, -230)
		var tip := top.lerp(at + Vector2(0, 46), fall)
		for layer_of: Array in [[26.0, Color(BLOOD, 0.5 * alpha)], [10.0, Color("ff5a4a", alpha)], [4.0, Color(1, 1, 1, alpha)]]:
			var w: float = layer_of[0] / 2.0
			c.draw_colored_polygon(PackedVector2Array([top, Vector2(tip.x + w, lerpf(top.y, tip.y, 0.7)), tip, Vector2(tip.x - w, lerpf(top.y, tip.y, 0.7))]), layer_of[1])


## A hero's own cut: a dash of light from the hero and a crescent over the target.
func _draw_slash(layer: StringName, c: CanvasItem, step: Dictionary, since: float, index: int) -> void:
	if since < -0.1 or since > 0.32 or layer != &"glow":
		return
	var tint := _slash_color(step)
	var at: Vector2 = step["points"][0]
	var alpha := 1.0 - clampf(since / 0.32, 0.0, 1.0)
	var from: Vector2 = step["from"]
	var way := (at - from).normalized()
	var head := from.lerp(at, clampf((since + 0.1) / 0.1, 0.0, 1.0))
	var side := way.orthogonal() * 9.0
	c.draw_colored_polygon(PackedVector2Array([from.lerp(head, clampf(since / 0.2, 0.0, 0.9)), head + side, head + way * 16.0, head - side]), Color(tint, 0.6 * alpha))
	if since < 0.0:
		return
	glow(c, at, 90.0, Color(tint, 0.6 * alpha))
	var turn := deg_to_rad(-40.0 if index % 2 == 0 else 220.0)
	var shown := clampf(since / 0.09, 0.0, 1.0)
	for part: Array in [[96.0, 40.0, Color(tint, 0.7 * alpha)], [92.0, 24.0, Color(tint.lightened(0.6), alpha)], [90.0, 10.0, Color(1, 1, 1, alpha)]]:
		crescent(c, at, part[0], part[1], turn, shown, part[2])


## A sickle of light: an arc of 150 degrees, thick in the middle. `shown` draws it from its start on.
static func crescent(c: CanvasItem, at: Vector2, radius: float, thick: float, turn: float, shown: float, tint: Color) -> void:
	if shown < 0.08 or tint.a <= 0.0:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var middle := at - Vector2.from_angle(turn) * radius * 0.72
	for i in 15:
		var part := i / 14.0 * shown
		var way := Vector2.from_angle(turn + deg_to_rad(lerpf(-75.0, 75.0, part)))
		outer.append(middle + way * radius)
		inner.append(middle + way * (radius - maxf(thick * sin(part * PI), 0.6)))
	inner.reverse()
	outer.append_array(inner)
	if not Geometry2D.triangulate_polygon(outer).is_empty():
		c.draw_colored_polygon(outer, tint)


# --- Rise, My Legion ---


## Pillars of light out of the sky on whoever stands up.
func _draw_pillars(layer: StringName, c: CanvasItem, step: Dictionary, since: float) -> void:
	if since < -0.6:
		return
	var grow := smoothstep(-0.6, 0.0, since)
	var alpha := grow * (1.0 - smoothstep(0.45, 1.0, since))
	var gold := Color("ffd76a")
	for i in (step["feet"] as Array).size():
		var ground: Vector2 = step["feet"][i]
		if layer == &"back_glow" or layer == &"glow":
			var over := 1.0 if layer == &"back_glow" else 0.42
			var beat := 1.0 + 0.07 * sin(t * 22.0 + i)
			for ray: Array in [[190.0, 0.5, color], [120.0, 0.7, gold], [46.0, 1.0, Color("fff6d8")]]:
				beam(c, ground, ray[0] * grow * beat, Color(ray[2] as Color, ray[1] * alpha * over))
			if layer == &"back_glow":
				glow(c, ground, 110.0, Color(gold, 0.8 * alpha))
				for n in 12:
					var rise := fposmod(t * (0.8 + pick(n, 7)) + pick(n, 8), 1.0)
					block(c, ground + Vector2((pick(n, 9 + i) - 0.5) * 84.0, -rise * 230.0), 4.0 if n % 3 else 7.0, Color(gold, alpha * (1.0 - rise)))
		elif layer == &"floor_glow":
			floor_band(c, ground, 30.0 + 44.0 * grow, 22.0, Color(gold, 0.9 * alpha), 8.0)


# --- Starfall ---


func _draw_meteor(layer: StringName, c: CanvasItem, step: Dictionary, since: float, index: int) -> void:
	const FALL := 0.36
	if since < -FALL or since > 0.6 or (step["points"] as Array).is_empty():
		return
	var at: Vector2 = step["points"][0] + Vector2(pick(index, 11) - 0.5, pick(index, 12) - 0.5) * Vector2(46, 30)
	var from := at + Vector2(250.0 + 90.0 * pick(index, 13), -560.0)
	if since < 0.0:
		var share := (since + FALL) / FALL
		var head := from.lerp(at, share * share)
		var way := (at - from).normalized()
		var side := way.orthogonal()
		if layer == &"glow":
			for tail: Array in [[250.0, 24.0, 0.4, color], [170.0, 15.0, 0.6, color.lightened(0.4)], [90.0, 8.0, 0.9, Color(1, 1, 0.9)]]:
				c.draw_colored_polygon(PackedVector2Array([head - way * tail[0], head + side * tail[1], head + way * tail[1] * 0.7, head - side * tail[1]]),
					Color(tail[3] as Color, tail[2]))
			glow(c, head, 62.0, Color(color, 0.8))
		elif layer == &"front":
			var rock := PackedVector2Array()
			for i in 9:
				rock.append(head + Vector2.from_angle(TAU * i / 9.0 + t * 9.0) * (17.0 + 6.0 * pick(i, index + 20)))
			c.draw_colored_polygon(rock, Color("3a1c1a"))
			c.draw_circle(head + way * 5.0, 10.0, color.lightened(0.45))
		return
	if layer == &"front":
		explosion_frame(c, at - Vector2(0, 10), since, 1.25, _boom_tint())
	elif layer == &"floor_glow":
		var share := clampf(since / 0.5, 0.0, 1.0)
		floor_band(c, at + Vector2(0, 26), 20.0 + 74.0 * ease(share, 0.5), 20.0, Color(color, 0.8 * (1.0 - share)), 8.0)
	elif layer == &"back_glow":
		glow(c, at, 86.0, Color(color, 0.8 * (1.0 - clampf(since / 0.5, 0.0, 1.0))))


## The last one: the moon itself.
func _draw_moon(layer: StringName, c: CanvasItem, step: Dictionary, since: float) -> void:
	var ground := _middle(step["feet"])
	var pale := Color("e9e6f7")
	if since < 0.0:
		var share := smoothstep(-1.1, 0.0, since)
		share *= share
		var at := Vector2(ground.x + 210.0, -230.0).lerp(ground - Vector2(0, 90), share)
		var r := MOON_RADIUS * lerpf(0.8, 1.1, share)
		if layer == &"floor":
			c.draw_set_transform(ground, 0.0, Vector2(1.0, 0.5))
			c.draw_circle(Vector2.ZERO, 250.0 * share + 20.0, Color(0, 0, 0, 0.5 * share))
			c.draw_set_transform(Vector2.ZERO)
		elif layer == &"back_glow":
			glow(c, at + Vector2(-10, 40), r * 1.9, Color(color, 0.8))
		elif layer == &"glow":
			for i in 26: # It burns at its lower edge.
				var a := lerpf(0.05, PI - 0.05, pick(i, 31))
				var out := fposmod(t * 2.4 + pick(i, 32), 1.0)
				block(c, at + Vector2.from_angle(a) * (r + 4.0) + Vector2(24, -70) * out, 12.0 * (1.0 - out) + 3.0, Color(color.lightened(0.25), 0.9 * (1.0 - out)))
		elif layer == &"front":
			c.draw_circle(at, r + 7.0, UiKit.OUTLINE)
			c.draw_circle(at, r, Color("a9a5c6"))
			c.draw_circle(at + Vector2(-r * 0.07, -r * 0.07), r * 0.92, Color("cbc8e2"))
			c.draw_circle(at + Vector2(-r * 0.16, -r * 0.16), r * 0.76, pale)
			for hole: Array in [[-0.42, -0.3, 0.17], [0.2, -0.48, 0.12], [0.34, 0.1, 0.2], [-0.2, 0.26, 0.13], [-0.55, 0.16, 0.08], [0.08, 0.6, 0.12], [0.62, -0.26, 0.09]]:
				var spot := at + Vector2(hole[0], hole[1]) * r
				c.draw_circle(spot, hole[2] * r, Color("8f8bb0"))
				c.draw_circle(spot + Vector2(3, 4), hole[2] * r * 0.78, Color("b4b0cf"))
		return
	var out := clampf(since / 0.65, 0.0, 1.0)
	if layer == &"floor_glow":
		for ring in 4:
			var reach := ease(out, 0.4) * 760.0 - ring * 90.0
			if reach > 20.0:
				floor_band(c, ground, reach, 60.0, Color(pale if ring % 2 == 0 else color, 0.85 * (1.0 - out)), 16.0)
	elif layer == &"back_glow":
		glow(c, ground, 420.0, Color(pale, 0.9 * (1.0 - out)))
	elif layer == &"front":
		for i in 14: # Pieces of it fly over the field.
			var way := Vector2.from_angle(TAU * i / 14.0 + pick(i, 41))
			var spot := ground + way * Vector2(1.0, 0.6) * (60.0 + 460.0 * ease(out, 0.5)) - Vector2(0, sin(out * PI) * 120.0)
			block(c, spot, (26.0 - 10.0 * pick(i, 42)) * (1.0 - out), Color(pale.darkened(0.25 * pick(i, 43)), 1.0))
		for i in (step["points"] as Array).size():
			explosion_frame(c, step["points"][i] - Vector2(0, 14), since - 0.03 * (i % 4), 1.9, _boom_tint())


# --- Abyssal Oath ---


## Your blood rises, becomes one lance and goes through the enemy; after a kill it leaps on.
func _draw_oath(layer: StringName, c: CanvasItem, step: Dictionary, since: float, index: int) -> void:
	if (step["points"] as Array).is_empty() or since < -0.95:
		return
	var at: Vector2 = step["points"][0]
	var first := index == 0
	var flight := 0.16
	var chest := center("player")
	var hang := chest + Vector2(150, -160)
	var from: Vector2 = hang if first else (steps[index - 1]["points"][0] as Vector2)
	var way := (at - from).normalized()
	if first and since < -flight:
		var form := smoothstep(-0.9, -flight - 0.08, since)
		if layer == &"front":
			for strand in 5: # Streams that climb out of You and wind into the lance.
				var start := feet("player") + Vector2((strand - 2) * 26.0, -8.0)
				var goal := hang + way * lerpf(-150.0, 120.0, strand / 4.0)
				for i in 26:
					var climb := (i + fposmod(t * 9.0, 1.0)) / 26.0
					if climb > smoothstep(-0.95, -0.45, since) * 1.1:
						break
					var bend := Vector2(sin(climb * 6.0 + strand * 1.7 + t * 5.0) * 30.0, -46.0) * sin(climb * PI)
					var side := lerpf(15.0, 7.0, climb) + 3.0 * pick(i, strand + 51)
					block(c, start.lerp(goal, climb) + bend, side + 5.0, Color("2a0309"))
					block(c, start.lerp(goal, climb) + bend, side, BLOOD.darkened(0.45 * pick(i, strand + 57)))
			_draw_lance(c, hang, way, form, 1.0)
		elif layer == &"glow":
			glow(c, hang, 170.0 * form, Color(BLOOD_LIGHT, 0.7 * form))
		elif layer == &"floor_glow":
			floor_band(c, feet("player"), 90.0, 40.0, Color(BLOOD_LIGHT, 0.9 * form), 10.0)
		return
	if since < 0.0:
		var share := clampf((since + flight) / flight, 0.0, 1.0)
		if share > 0.05:
			if layer == &"front":
				_draw_lance(c, from.lerp(at, share), way, 1.0, 1.0)
			elif layer == &"glow":
				var head := from.lerp(at, share)
				var side := way.orthogonal() * 30.0
				c.draw_colored_polygon(PackedVector2Array([from, head + side, head - side]), Color(BLOOD_LIGHT, 0.8))
		return
	var fade := 1.0 - clampf(since / 0.6, 0.0, 1.0)
	if layer == &"front":
		_draw_lance(c, at + way * 26.0, way, 1.0, minf(fade * 1.6, 1.0))
		for i in 11 if since > 0.005 else 0: # Spikes of blood out of the wound.
			var spike := Vector2.from_angle(TAU * i / 11.0 + pick(i, 61)) * (70.0 + 130.0 * pick(i, 62)) * ease(clampf(since / 0.14, 0.0, 1.0), 0.4)
			var side := spike.orthogonal().normalized() * 13.0
			c.draw_colored_polygon(PackedVector2Array([at + side, at + spike, at - side]), Color(BLOOD.darkened(0.3 * pick(i, 63)), fade))
	elif layer == &"back_glow":
		glow(c, at, 280.0, Color(BLOOD_LIGHT, 1.0 * fade))
		glow(c, at, 380.0, Color(color, 0.3 * fade))
	elif layer == &"floor_glow":
		floor_band(c, (step["feet"] as Array)[0], 40.0 + 260.0 * ease(1.0 - fade, 0.5), 40.0, Color(BLOOD_LIGHT, 1.0 * fade), 12.0)


func _draw_lance(c: CanvasItem, middle: Vector2, way: Vector2, form: float, alpha: float) -> void:
	if form < 0.15 or alpha <= 0.0:
		return
	var side := way.orthogonal()
	for part: Array in [[1.0, 34.0, UiKit.OUTLINE], [0.95, 28.0, Color("4a0713")], [0.88, 17.0, BLOOD], [0.7, 6.0, Color("ff8a94")]]:
		var long: float = 200.0 * part[0] * form
		var w: float = part[1] * form
		c.draw_colored_polygon(PackedVector2Array([middle - way * long, middle + way * long * 0.35 + side * w, middle + way * long * 1.1,
			middle + way * long * 0.35 - side * w]), Color(part[2] as Color, alpha))


func _boom_tint() -> Color:
	return Color.WHITE if color.is_equal_approx(UiKit.element_color(CardData.Element.FIRE)) else color.lightened(0.4)


static func _middle(points: Array) -> Vector2:
	var sum := Vector2.ZERO
	for at: Vector2 in points:
		sum += at
	return sum / maxi(points.size(), 1) if not points.is_empty() else BoardView.zoomed(Vector2(730, 300))
