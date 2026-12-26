class_name BossFx
extends Node2D
## The attacks of the four final bosses, looks only. A skill is a cinematic (BossSkillAct): the
## battle screen holds the rest of the events until its impact (holding()). Basic attacks and
## rule moments are short acts (BossSmallAct) that hold nothing. Everything is a function of the
## clock that BattleScreen advances (times the fight speed): no tweens, no particle nodes.

## The full show once per fight, then quicker.
const REPEAT_RATE := 1.5
const BOSSES: Array[StringName] = [&"first_champion", &"worldeater", &"hollow_queen", &"moth_empress"]
const ART := "res://art/fx/boss/"
const LIFE := "res://art/battlefields/life/"
const MAX_PARTS := 150
const HIT_STOP := 0.08
const FLASH_SECONDS := 0.16
const SKILL_FLASH := 0.7
const EXTRA_FLASH := 0.25 ## The extra skills come every other turn, so softer.
## The skills that play at the Mult: it stands above the dark for them.
const AT_MULT: Array[StringName] = [&"shatter_chain", &"seal_element", &"kaleidoscope"]
const SCREEN := Rect2(-40, -40, 1360, 800) ## A bit larger, so a shake shows no edge.
## Draw layers, back to front: [name, z_index, additive].
const LAYERS := [[&"dim", 20, false], [&"floor", 24, false], [&"floor_glow", 25, true], [&"back", 26, false],
	[&"back_glow", 27, true], [&"front", 45, false], [&"glow", 46, true], [&"top", 60, false], [&"flash", 72, false]]
## Heroes and the boss stand above the dark during a skill.
const HERO_Z := 30
const BOSS_Z := 32
## The skill name stands at this height, beside the boss, toward the middle of the screen.
const TITLE_Y := 112.0
const TITLE_BESIDE := 330.0

var board: BoardView
var tokens: Dictionary = {} ## unit id -> UnitToken (the screen's own).
var figure: PlayerPortrait
var mult: MultView
var fx: BattleFx
## Set by the screen before an extra skill: the recipe slot and the closed hands of the queen.
var page_from: Vector2 = Vector2(640, 640)
var closed_hands: int = 0
var _mult_z: int = -1 ## Its own z_index while it is raised.

var acts: Array[BossAct] = []
var parts: Array[Dictionary] = []
var rng := RandomNumberGenerator.new() ## Looks only, never the sim's.
var _layers: Dictionary = {} ## name -> Node2D
var _art: Dictionary = {} ## name -> Texture2D
var _title: Label
var _stop: float = 0.0
var _flash: float = 0.0
var _flash_light: float = SKILL_FLASH ## How white the running flash is.
var _raised: Dictionary = {} ## CanvasItem -> true
var _tinted: Dictionary = {} ## UnitToken -> Color before


func _init() -> void:
	name = "BossFx"
	rng.seed = 7
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for layer: Array in LAYERS:
		var node := Node2D.new()
		node.name = String(layer[0])
		node.z_index = layer[1]
		if layer[2]:
			var material := CanvasItemMaterial.new()
			material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			node.material = material
		node.draw.connect(_draw_layer.bind(layer[0], node))
		add_child(node)
		_layers[layer[0]] = node


var _shown: Dictionary = {} ## Bosses whose skill was seen in this fight.


func setup(p_board: BoardView, p_tokens: Dictionary, p_figure: PlayerPortrait, p_mult: MultView, p_fx: BattleFx) -> BossFx:
	board = p_board
	tokens = p_tokens
	figure = p_figure
	mult = p_mult
	fx = p_fx
	return self


static func is_boss(unit: BattleUnit) -> bool:
	return unit != null and unit.team == BattleSim.Team.ENEMY and unit.data != null and unit.data.id in BOSSES


## The picture `id` of the boss effects (art/fx/boss/) or of the arena life.
func art(id: String) -> Texture2D:
	if not _art.has(id):
		var path := ART + id + ".png"
		_art[id] = load(path if ResourceLoader.exists(path) else LIFE + id + ".png")
	return _art[id]


# ---------------------------------------------------------------- what the screen calls

## The skill of a boss: `on_impact` is called once when it hits.
func cast(unit: BattleUnit, skill_name: String, on_impact: Callable) -> void:
	var act := BossSkillAct.create(unit.data.id)
	act.on_impact = on_impact
	act.held = true
	act.unit_id = unit.id
	act.color = UiKit.element_color(unit.element)
	act.rate = REPEAT_RATE if _shown.has(unit.id) else 1.0
	_shown[unit.id] = true
	_add(act)
	_show_title(skill_name, act.color, center(unit.id).x)
	_apply_stage()


## An extra skill: a "boss_skill" event. `on_impact` is called once when it hits.
func skill(unit: BattleUnit, event: Dictionary, on_impact: Callable) -> void:
	var id: StringName = event["id"]
	var act := BossExtraAct.create_for(unit.data.id)
	act.kind = id
	act.event = event
	act.on_impact = on_impact
	act.held = true
	act.unit_id = unit.id
	act.color = UiKit.element_color(unit.element)
	act.rate = REPEAT_RATE if _shown.has(id) else 1.0
	_shown[id] = true
	if act is BossWorldeaterExtra:
		(act as BossWorldeaterExtra).page_from = to_local(page_from)
	elif act is BossQueenExtra:
		(act as BossQueenExtra).closed_hands = closed_hands
		(act as BossQueenExtra).seal_to = mult_point() + Vector2(14, 66)
	_add(act)
	if id in AT_MULT and mult != null and _mult_z < 0:
		_mult_z = mult.z_index
		mult.z_index = HERO_Z
	_show_title(event["name"], act.color, center(unit.id).x)
	_apply_stage()


## The word that pops over the boss when a skill hits; "" for none.
static func note_of(event: Dictionary) -> String:
	if event.get("result", &"") == &"stumble":
		return "Stumbles!"
	return ""


## The line of an extra skill in the fight log.
static func log_line(event: Dictionary, boss_name: String) -> String:
	var line := "[color=#5ab4ff]%s uses [b]%s[/b]![/color]" % [boss_name, event["name"]]
	var result: StringName = event.get("result", &"")
	var element: int = event.get("element", CardData.Element.NEUTRAL)
	var more := ""
	match event["id"]:
		&"shatter_chain":
			more = "He stumbles." if result == &"stumble" else "Your combo breaks."
		&"eat_recipe":
			more = "Every hero is hit." if result == &"none" else "%s is eaten." % event.get("recipe_name", "A recipe")
		&"seal_element":
			if element != CardData.Element.NEUTRAL:
				more = "%s is sealed." % CardData.element_name(element as CardData.Element)
		&"kaleidoscope":
			if element != CardData.Element.NEUTRAL and result != &"none":
				more = "Your combo turns into %s." % CardData.element_name(element as CardData.Element)
		&"last_toll":
			if result == &"none":
				more = "All hands are open: nothing happens."
		&"toxic_bloom":
			if result == &"none":
				more = "No Poison to burst."
	return line if more == "" else "%s %s" % [line, more]


## A basic attack of boss `unit` reaches `target` (a unit id or "player").
func basic(unit: BattleUnit, target: String) -> void:
	var act := BossSmallAct.new()
	act.kind = unit.data.id
	act.unit_id = unit.id
	act.color = UiKit.element_color(unit.element)
	act.at = center(target)
	act.ground = feet(target)
	_add(act)


## A "boss_rule" event.
func rule(event: Dictionary) -> void:
	var act := BossSmallAct.new()
	act.kind = event["step"]
	act.unit_id = event["unit"]
	var element: int = event.get("element", CardData.Element.DARK)
	if element == CardData.Element.NEUTRAL:
		element = CardData.Element.DARK
	act.color = UiKit.element_color(element as CardData.Element).lightened(0.2)
	act.at = center(event["unit"])
	act.ground = feet(event["unit"])
	act.from = mult_point()
	_add(act)


## True while events wait for an impact.
func holding() -> bool:
	return _stop > 0.0 or acts.any(func(a: BossAct) -> bool: return a.held)


func playing() -> bool:
	return not acts.is_empty() or not parts.is_empty() or _flash > 0.0


## Ends everything at once; held events are dropped, not applied.
func clear() -> void:
	for act in acts:
		act.held = false
		act.on_impact = Callable()
	acts.clear()
	parts.clear()
	_stop = 0.0
	_flash = 0.0
	_drop_title()
	_apply_stage()
	_redraw()


func _exit_tree() -> void:
	clear()


func advance(delta: float) -> void:
	if not playing() and _stop <= 0.0:
		return
	_flash = maxf(_flash - delta, 0.0)
	if _stop > 0.0:
		_stop = maxf(_stop - delta, 0.0)
		_redraw()
		return
	_advance_parts(delta)
	for act: BossAct in acts.duplicate():
		if not acts.has(act):
			continue
		act.advance(delta * act.rate)
		if act.held and act.t >= act.impact:
			_land(act)
		if act.t >= act.end and not act.held:
			acts.erase(act)
	_update_title()
	_apply_stage()
	_redraw()


## The impact of a skill: the picture first, then the held events (which may start the next skill).
func _land(act: BossAct) -> void:
	act.held = false
	act.t = act.impact
	_flash = FLASH_SECONDS
	_flash_light = EXTRA_FLASH if act is BossExtraAct else SKILL_FLASH
	_stop = HIT_STOP
	act.hit()
	var apply := act.on_impact
	act.on_impact = Callable()
	if apply.is_valid():
		apply.call()


func _add(act: BossAct) -> void:
	act.fx = self
	act.start()
	acts.append(act)


func _redraw() -> void:
	for layer: Node2D in _layers.values():
		layer.queue_redraw()


# ---------------------------------------------------------------- places

## The middle of a token, or the Player's chest.
func center(id: String) -> Vector2:
	var token: UnitToken = tokens.get(id)
	if token != null:
		return to_local(token.get_global_transform() * (token.size / 2.0))
	if figure != null and figure.is_inside_tree():
		return to_local(figure.chest())
	return BoardView.zoomed(Vector2(730, 300))


func feet(id: String) -> Vector2:
	var token: UnitToken = tokens.get(id)
	if token != null:
		return to_local(token.get_global_transform() * token.foot())
	return center(id) + Vector2(0, 50)


## Everyone on your side who still stands on the field, else the Player.
func hero_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in tokens:
		var token: UnitToken = tokens[id]
		if is_instance_valid(token) and not token.is_enemy() and token.visible and token.modulate.a > 0.5:
			ids.append(id)
	if ids.is_empty():
		ids.append("player")
	return ids


func enemy_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in tokens:
		var token: UnitToken = tokens[id]
		if is_instance_valid(token) and token.is_enemy() and token.visible and token.modulate.a > 0.5:
			ids.append(id)
	return ids


## The big number of the Mult.
func mult_point() -> Vector2:
	if mult == null:
		return Vector2(70, 140)
	var number := mult.get_node("Value") as Control
	return to_local(number.get_global_transform() * (number.size / 2.0))


func shake(strength: float, duration: float = 0.3) -> void:
	if fx != null:
		fx.shake(strength, duration)


# ---------------------------------------------------------------- the stage of a skill

## Dark around the fighters: 0 = none.
func dim_amount() -> float:
	var amount := 0.0
	for act in acts:
		if act is BossSkillAct:
			amount = maxf(amount, (act as BossSkillAct).dim())
	return amount


func _apply_stage() -> void:
	var boss_ids: Array[String] = []
	var waiting := false
	for act in acts:
		if act is BossSkillAct:
			boss_ids.append(act.unit_id)
			waiting = waiting or act.held
	if boss_ids.is_empty():
		if _mult_z >= 0 and is_instance_valid(mult):
			mult.z_index = _mult_z
		_mult_z = -1
		for item: Variant in _raised:
			if is_instance_valid(item):
				item.z_index = 0
		_raised.clear()
		_untint()
		return
	for id: String in tokens:
		var token: UnitToken = tokens[id]
		if not is_instance_valid(token):
			continue
		var is_caster := id in boss_ids
		if is_caster or not token.is_enemy():
			token.z_index = BOSS_Z if is_caster else HERO_Z
			_raised[token] = true
		if not is_caster and not token.is_enemy() and waiting and not _tinted.has(token):
			_tinted[token] = token.body_tint()
			token.set_body_tint(_tinted[token] * Color(0.72, 0.7, 0.78))
	if figure != null:
		figure.z_index = HERO_Z
		_raised[figure] = true
	if not waiting:
		_untint()


func _untint() -> void:
	for token: Variant in _tinted:
		if is_instance_valid(token):
			token.set_body_tint(_tinted[token])
	_tinted.clear()


# ---------------------------------------------------------------- title

func _show_title(text: String, color: Color, boss_x: float) -> void:
	_drop_title()
	_title = UiKit.title(text)
	_title.name = "SkillName"
	_title.z_index = 70
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_title.add_theme_font_size_override("font_size", 66)
	_title.add_theme_color_override("font_color", color.lightened(0.45))
	_title.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_title.add_theme_constant_override("outline_size", 16)
	_title.add_theme_color_override("font_shadow_color", Color(color.darkened(0.3), 0.9))
	_title.add_theme_constant_override("shadow_offset_y", 7)
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_outline_size", 16)
	add_child(_title)
	_title.reset_size()
	var x := boss_x - TITLE_BESIDE if boss_x > 600.0 else boss_x + TITLE_BESIDE
	_title.position = Vector2(clampf(x, 420.0, 900.0), TITLE_Y) - _title.size / 2.0
	_title.pivot_offset = _title.size / 2.0
	_update_title()


func _drop_title() -> void:
	if _title != null:
		remove_child(_title)
		_title.queue_free()
		_title = null


func _update_title() -> void:
	if _title == null:
		return
	var act: BossSkillAct = null
	for a in acts:
		if a is BossSkillAct:
			act = a
	if act == null:
		_drop_title()
		return
	var punch := clampf(act.t / 0.18, 0.0, 1.0)
	_title.scale = Vector2.ONE * (lerpf(2.6, 1.0, ease(punch, 0.35)) + 0.08 * sin(clampf((act.t - 0.18) / 0.14, 0.0, 1.0) * PI))
	_title.modulate.a = minf(punch * 2.0, 1.0) * (1.0 - clampf((act.t - (act.end - 0.45)) / 0.35, 0.0, 1.0))


# ---------------------------------------------------------------- particles (square pixels)

func emit(at: Vector2, velocity: Vector2, life: float, color: Color, size: float = 4.0,
		gravity: float = 0.0, glowing: bool = true, home: Vector2 = Vector2.INF) -> void:
	if parts.size() >= MAX_PARTS:
		return
	parts.append({"p": at, "v": velocity, "t": 0.0, "life": life, "c": color, "s": size, "g": gravity, "add": glowing, "home": home})


func burst(at: Vector2, count: int, speed: float, life: float, colors: Array, size: float = 4.0, gravity: float = 260.0) -> void:
	for i in count:
		var velocity := Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.3, 1.0)
		emit(at, velocity + Vector2(0, -speed * 0.35), life * rng.randf_range(0.6, 1.0), colors[i % colors.size()],
			size + (2.0 if i % 3 == 0 else 0.0), gravity)


func _advance_parts(delta: float) -> void:
	for i in range(parts.size() - 1, -1, -1):
		var part := parts[i]
		part["t"] += delta
		if part["t"] >= part["life"]:
			parts.remove_at(i)
			continue
		var velocity: Vector2 = part["v"]
		var home: Vector2 = part["home"]
		if home != Vector2.INF: # Pulled in, faster and faster, and there by the end.
			var share := clampf(part["t"] / part["life"], 0.0, 1.0)
			part["p"] = (part["p"] as Vector2).lerp(home, clampf(delta * share * share * 14.0, 0.0, 1.0))
			velocity *= maxf(1.0 - delta * 4.0, 0.0)
		else:
			velocity.y += part["g"] * delta
		part["v"] = velocity
		part["p"] += velocity * delta


# ---------------------------------------------------------------- drawing

func _draw_layer(id: StringName, c: CanvasItem) -> void:
	if id == &"dim" and dim_amount() > 0.0:
		c.draw_rect(SCREEN, Color(0.03, 0.02, 0.08, dim_amount()))
	for act in acts:
		act.draw(id, c)
	if id == &"glow" or id == &"front":
		for part in parts:
			if part["add"] != (id == &"glow"):
				continue
			var left: float = 1.0 - part["t"] / part["life"]
			var color: Color = part["c"]
			color.a *= minf(left * 2.0, 1.0)
			block(c, part["p"], part["s"], color)
	if id == &"flash" and _flash > 0.0:
		c.draw_rect(SCREEN, Color(1, 1, 1, _flash_light * _flash / FLASH_SECONDS))


static func block(c: CanvasItem, at: Vector2, side: float, color: Color) -> void:
	c.draw_rect(Rect2((at - Vector2.ONE * side / 2.0).snapped(Vector2(2, 2)), Vector2.ONE * side), color)


## A soft round light.
static func glow(c: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	c.draw_texture_rect(BattleFx._soft_light(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## A pixel star: a plus with a bright middle.
static func glint(c: CanvasItem, at: Vector2, reach: float, color: Color) -> void:
	if reach < 2.0:
		return
	c.draw_rect(Rect2(at - Vector2(reach, 2), Vector2(reach * 2.0, 4)), color)
	c.draw_rect(Rect2(at - Vector2(2, reach), Vector2(4, reach * 2.0)), color)
	block(c, at, maxf(reach * 0.6, 4.0), Color(1, 1, 1, color.a))


## Picture `texture` with its point `anchor` (0..1 of the picture) at `at`. `shown` keeps only the
## upper part, as if the rest is under the floor (the anchor is then measured on that part).
static func sprite(c: CanvasItem, texture: Texture2D, at: Vector2, factor: Vector2, turn: float = 0.0,
		color: Color = Color.WHITE, anchor: Vector2 = Vector2(0.5, 0.5), shown: float = 1.0) -> void:
	if color.a <= 0.0 or shown <= 0.0 or is_zero_approx(factor.x) or is_zero_approx(factor.y):
		return
	var part := Vector2(texture.get_width(), texture.get_height() * shown)
	c.draw_set_transform(at, turn, factor)
	c.draw_texture_rect_region(texture, Rect2(-part * anchor, part), Rect2(Vector2.ZERO, part), color)
	c.draw_set_transform(Vector2.ZERO)


## A chunky ellipse on the isometric floor: a band of blocks, `width` wide.
static func floor_band(c: CanvasItem, at: Vector2, radius: float, width: float, color: Color, side: float = 12.0) -> void:
	var rows := maxi(int(width / side), 1)
	for row in rows:
		var r := radius - row * side
		if r <= 0.0:
			return
		var count := maxi(int(r * 4.6 / side), 8)
		var shade := Color(color, color.a * (1.0 - 0.7 * row / rows))
		for i in count:
			var a := TAU * (i + 0.5 * (row % 2)) / count
			block(c, at + Vector2(cos(a), sin(a) * 0.5) * r, side, shade)


## One frame of the explosion sheet, `since` seconds after it began.
static func explosion_frame(c: CanvasItem, at: Vector2, since: float, factor: float, color: Color = Color.WHITE) -> void:
	var frames := BattleFx.EXPLOSION_FRAMES
	var index := int(since * 16.0)
	if since < 0.0 or index >= frames.get_frame_count(&"default"):
		return
	sprite(c, frames.get_frame_texture(&"default", index), at, Vector2.ONE * factor, 0.0, color)


## A number from 0 to 1 that is always the same for `index` and `salt`.
static func pick(index: int, salt: int) -> float:
	return ArenaLife._pick(index, salt)
