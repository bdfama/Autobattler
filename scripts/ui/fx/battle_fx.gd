class_name BattleFx
extends Node2D
## Spell effects on the battle screen: fireball projectiles, explosions, water splashes,
## embers and smoke, a flash of 2D light, heat haze and screen shake.
## Effects run in real time (not sped up by the 2x/4x buttons) so they stay readable.

const FIREBALL_FRAMES: SpriteFrames = preload("res://art/fx/fireball.tres")
const EXPLOSION_FRAMES: SpriteFrames = preload("res://art/fx/fire_explosion.tres")
const SPLASH_FRAMES: SpriteFrames = preload("res://art/fx/water_splash.tres")
## Hand-made Aseprite sheets for the six skill combos (SkillComboData.Fx names).
const COMBO_FRAMES: Dictionary[String, SpriteFrames] = {
	"magma": preload("res://art/fx/magma_eruption.tres"),
	"steam": preload("res://art/fx/steam_blast.tres"),
	"bloom": preload("res://art/fx/bloom_tide.tres"),
	"hellfire": preload("res://art/fx/hellfire.tres"),
	"drown": preload("res://art/fx/abyssal_drown.tres"),
	"plague": preload("res://art/fx/plague_spores.tres"),
}
const GLOW_SHADER: Shader = preload("res://scripts/ui/fx/fx_glow.gdshader")
const HAZE_SHADER: Shader = preload("res://scripts/ui/fx/heat_haze.gdshader")
const FIRE_GLOW := Color(1.0, 0.5, 0.12)
const WATER_GLOW := Color(0.35, 0.7, 1.0)
const FIREBALL_SPEED := 620.0 ## Pixels per second.

## The Control that shakes (the battle screen).
var shake_target: Control
var _shake_strength: float = 0.0
var _shake_time: float = 0.0
var _shake_origin: Vector2 = Vector2.ZERO
static var _light_texture: Texture2D
static var _dot_texture: Texture2D


func _ready() -> void:
	z_index = 50
	if shake_target != null:
		_shake_origin = shake_target.position


func _process(delta: float) -> void:
	if shake_target == null:
		return
	if _shake_time > 0.0:
		_shake_time -= delta
		var amount := _shake_strength * clampf(_shake_time / 0.35, 0.0, 1.0)
		shake_target.position = _shake_origin + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount
	elif shake_target.position != _shake_origin:
		shake_target.position = _shake_origin


func shake(strength: float, duration: float = 0.35) -> void:
	_shake_strength = maxf(_shake_strength if _shake_time > 0.0 else 0.0, strength)
	_shake_time = maxf(_shake_time, duration)


# ---------------------------------------------------------------- fire

## Flies a fireball from `from` to `to` (local positions) and calls `on_impact` on arrival.
func fireball(from: Vector2, to: Vector2, on_impact: Callable) -> void:
	var ball := Node2D.new()
	ball.position = from
	ball.rotation = (to - from).angle()
	add_child(ball)
	var trail := _embers(ball, 40, 0.5, false)
	trail.emitting = true
	trail.local_coords = false
	trail.direction = Vector2.LEFT
	trail.spread = 25.0
	trail.initial_velocity_min = 20.0
	trail.initial_velocity_max = 70.0
	trail.gravity = Vector2(0, -60)
	var halo := _sprite(FIREBALL_FRAMES, 2.0, true)
	halo.material = _glow_material(FIRE_GLOW, 1.8, 4.0)
	halo.scale = Vector2.ONE * 2.6
	ball.add_child(halo)
	ball.add_child(_sprite(FIREBALL_FRAMES, 2.0, true))
	var light := _light(FIRE_GLOW, 1.4, 2.2)
	ball.add_child(light)
	var distance := from.distance_to(to)
	var duration := maxf(distance / FIREBALL_SPEED, 0.3)
	var tween := create_tween()
	# A small arc makes it feel thrown, not slid.
	var arc := Vector2(0, -minf(distance * 0.18, 60.0))
	tween.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t) + arc * 4.0 * t * (1.0 - t)
		var next := from.lerp(to, minf(t + 0.02, 1.0)) + arc * 4.0 * minf(t + 0.02, 1.0) * (1.0 - minf(t + 0.02, 1.0))
		if next != p:
			ball.rotation = (next - p).angle()
		ball.position = p, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		trail.emitting = false
		halo.visible = false
		for child in ball.get_children():
			if child is AnimatedSprite2D:
				child.visible = false
		light.queue_free()
		on_impact.call()
		# Let the trail embers die out before freeing.
		get_tree().create_timer(0.8).timeout.connect(ball.queue_free))


## Big fiery explosion with embers, smoke, light flash, heat haze and shake.
func explosion(at: Vector2, size: float = 1.0) -> void:
	var boom := _sprite(EXPLOSION_FRAMES, 1.7 * size, false)
	boom.position = at + Vector2(0, -10)
	var glow := _sprite(EXPLOSION_FRAMES, 1.7 * size, false)
	glow.position = boom.position
	glow.material = _glow_material(FIRE_GLOW, 1.2, 3.0)
	add_child(glow)
	add_child(boom)
	var embers := _embers(self, 70, 1.1, true)
	embers.position = at
	embers.initial_velocity_min = 120.0
	embers.initial_velocity_max = 320.0
	embers.emitting = true
	var smoke := _smoke(at)
	smoke.emitting = true
	_flash(at, FIRE_GLOW, 2.2 * size, 0.7)
	_heat_haze(at, 190.0 * size, 0.9)
	shake(9.0 * size, 0.4)


# ---------------------------------------------------------------- water

## Water splash with droplets and a cool flash of light.
func splash(at: Vector2, size: float = 1.0) -> void:
	var water := _sprite(SPLASH_FRAMES, 1.4 * size, false)
	water.position = at + Vector2(0, -14)
	add_child(water)
	var drops := _embers(self, 36, 0.9, true)
	drops.position = at
	drops.color_ramp = _ramp([Color(0.85, 0.95, 1.0, 1.0), Color(0.3, 0.6, 1.0, 0.9), Color(0.2, 0.4, 0.9, 0.0)])
	drops.gravity = Vector2(0, 520)
	drops.direction = Vector2.UP
	drops.spread = 55.0
	drops.initial_velocity_min = 140.0
	drops.initial_velocity_max = 300.0
	drops.emitting = true
	_flash(at, WATER_GLOW, 1.5 * size, 0.5)


## A plain sword cut, for hits without an element.
func slash(at: Vector2) -> void:
	for layer: Array in [[13.0, Color(0.7, 0.8, 1.0, 0.45)], [5.0, Color.WHITE]]:
		var line := Line2D.new()
		for i in 9:
			var part := i / 8.0
			line.add_point(at + Vector2(lerpf(46.0, -46.0, part), lerpf(-50.0, 34.0, part) - sin(part * PI) * 16.0))
		line.width = layer[0]
		line.default_color = layer[1]
		var taper := Curve.new()
		taper.add_point(Vector2(0.0, 0.1))
		taper.add_point(Vector2(0.6, 1.0))
		taper.add_point(Vector2(1.0, 0.0))
		line.width_curve = taper
		add_child(line)
		var tween := create_tween()
		tween.tween_interval(0.08)
		tween.tween_property(line, "modulate:a", 0.0, 0.22)
		tween.tween_callback(line.queue_free)
	_flash(at, Color(0.8, 0.88, 1.0), 1.0, 0.25)


## Fire hitting water: the explosion turns into a hissing burst of steam and spray.
func steam_burst(at: Vector2) -> void:
	splash(at, 1.1)
	var steam := _smoke(at)
	steam.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(0.92, 0.96, 1.0, 0.7), Color(0.8, 0.85, 0.9, 0.0)])
	steam.amount = 22
	steam.emitting = true


# ---------------------------------------------------------------- skills and combos

const EARTH_GLOW := Color(0.8, 0.52, 0.25)
const LIGHT_GLOW := Color(1.0, 0.85, 0.4)
const DARK_GLOW := Color(0.65, 0.3, 1.0)
const LIGHTNING_GLOW := Color(0.35, 1.0, 0.9)

## Plays an equipped skill (fx = element name) or a combo (fx = SkillComboData.Fx name)
## from the caster at `from` onto `points`.
func skill(fx: String, from: Vector2, points: Array[Vector2], combo: bool) -> void:
	match fx:
		"fire":
			for p in points:
				explosion(p, 0.6)
		"earth":
			for p in points:
				_rock_burst(p, 1.0)
			shake(4.0)
		"water":
			for p in points:
				splash(p, 0.7)
		"dark":
			for p in points:
				_bolt(from, p, DARK_GLOW, func() -> void: _flash(p, DARK_GLOW, 1.6, 0.4))
		"light":
			for p in points:
				_holy_light(p, 1.0)
		"lightning":
			for p in points:
				_strike(p, 1.0, LIGHTNING_GLOW)
		"quake":
			for p in points:
				_strike(p, 1.3, LIGHTNING_GLOW)
				_rock_burst(p, 1.4)
			shake(12.0, 0.4)
		"plasma":
			for p in points:
				_strike(p, 1.4, LIGHTNING_GLOW)
				explosion(p, 1.0)
			shake(12.0, 0.4)
		"surge":
			for p in points:
				splash(p, 0.8)
				_strike(p, 1.2, LIGHTNING_GLOW)
			shake(7.0)
		"flash":
			for p in points:
				_strike(p, 1.0, LIGHTNING_GLOW)
				_holy_light(p, 1.4)
		"blackbolt":
			for p in points:
				_strike(p, 1.8, DARK_GLOW)
				_flash(p, DARK_GLOW, 2.6, 0.8)
			shake(14.0, 0.5)
		"solar":
			for p in points:
				explosion(p, 0.7)
				_holy_light(p, 1.4)
		"prism":
			for p in points:
				splash(p, 0.7)
				_holy_light(p, 1.0)
		"dawn":
			for p in points:
				_leaves(p)
				_holy_light(p, 1.0)
		"eclipse":
			for p in points:
				_bolt(from, p, DARK_GLOW, func() -> void:
					_holy_light(p, 1.6)
					_flash(p, DARK_GLOW, 2.6, 0.8)
					shake(12.0, 0.4))
		"magma":
			for p in points:
				_combo_sprite("magma", p, 1.6, FIRE_GLOW)
				_rock_burst(p, 1.6)
				_flash(p, FIRE_GLOW, 2.4, 0.7)
				_heat_haze(p, 200.0, 0.9)
			shake(14.0, 0.5)
		"steam":
			for p in points:
				_combo_sprite("steam", p, 1.6, Color(0.85, 0.95, 1.0))
				var steam := _smoke(p)
				steam.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(0.92, 0.96, 1.0, 0.7), Color(0.8, 0.85, 0.9, 0.0)])
				steam.amount = 22
				steam.emitting = true
				_heat_haze(p, 170.0, 0.8)
			shake(7.0)
		"bloom":
			for p in points:
				_combo_sprite("bloom", p, 1.5, EARTH_GLOW)
				_leaves(p)
				_flash(p, EARTH_GLOW, 1.5, 0.6)
		"hellfire":
			for p in points:
				_bolt(from, p, Color(1.0, 0.25, 0.4), func() -> void:
					_combo_sprite("hellfire", p, 1.7, DARK_GLOW)
					_flash(p, DARK_GLOW, 2.8, 0.8)
					_heat_haze(p, 220.0, 1.0)
					shake(16.0, 0.5))
		"drown":
			for p in points:
				_combo_sprite("drown", p, 1.6, Color(0.35, 0.35, 1.0))
				_flash(p, Color(0.3, 0.3, 0.9), 2.0, 0.6)
			shake(8.0)
		"plague":
			for p in points:
				_combo_sprite("plague", p, 1.5, EARTH_GLOW)
				var cloud := _smoke(p)
				cloud.color_ramp = _ramp([Color(0.5, 0.9, 0.3, 0.0), Color(0.45, 0.8, 0.2, 0.75), Color(0.3, 0.5, 0.1, 0.0)])
				cloud.amount = 16
				cloud.emitting = true
				_flash(p, EARTH_GLOW, 1.4, 0.7)
	if combo and points.size() > 0:
		_flash(from, Color(1, 0.9, 0.7), 1.2, 0.4)


## Plays a combo sheet centred on `at`, with a soft glow copy behind it.
func _combo_sprite(fx: String, at: Vector2, scale_factor: float, glow_color: Color) -> void:
	var frames: SpriteFrames = COMBO_FRAMES[fx]
	var glow := _sprite(frames, scale_factor, false)
	glow.position = at + Vector2(0, -8)
	glow.material = _glow_material(glow_color, 0.9, 3.0)
	add_child(glow)
	var sprite := _sprite(frames, scale_factor, false)
	sprite.position = glow.position
	add_child(sprite)


## A glowing orb flying from `from` to `to` (Shadow Bolt, Hellfire).
func _bolt(from: Vector2, to: Vector2, color: Color, on_impact: Callable) -> void:
	var orb := _sprite(FIREBALL_FRAMES, 1.6, true)
	orb.modulate = color * 1.4
	orb.material = _glow_material(color, 1.6, 3.0)
	orb.position = from
	orb.rotation = (to - from).angle()
	add_child(orb)
	var tween := create_tween()
	tween.tween_property(orb, "position", to, maxf(from.distance_to(to) / 700.0, 0.2)).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		orb.queue_free()
		on_impact.call())


## Lightning: a jagged bolt from the sky that flickers and fades, with sparks where it lands.
func _strike(at: Vector2, size: float, color: Color) -> void:
	var path: PackedVector2Array = []
	var steps := 7
	for i in steps + 1:
		var part := float(i) / steps
		var side := 0.0 if i == steps else (12.0 if i % 2 == 0 else -14.0) * size
		path.append(at + Vector2(side * (1.2 - part), -230.0 * size * (1.0 - part)))
	for layer: Array in [[11.0, Color(color, 0.4)], [4.0, color.lightened(0.6)]]:
		var line := Line2D.new()
		line.points = path
		line.width = layer[0] * size
		line.default_color = layer[1]
		line.joint_mode = Line2D.LINE_JOINT_SHARP
		add_child(line)
		var tween := create_tween()
		for alpha: float in [0.3, 1.0, 0.0]:
			tween.tween_property(line, "modulate:a", alpha, 0.07 if alpha > 0.0 else 0.25)
		tween.tween_callback(line.queue_free)
	_motes(at, color)
	_flash(at, color, 1.5 * size, 0.35)


## Earth: chunks of rock and dust bursting up from the ground.
func _rock_burst(at: Vector2, size: float) -> void:
	var rocks := _embers(self, int(26 * size), 0.9, true)
	rocks.position = at + Vector2(0, 10)
	rocks.material = null
	rocks.color_ramp = _ramp([Color(0.75, 0.6, 0.4, 1.0), Color(0.5, 0.38, 0.25, 1.0), Color(0.35, 0.27, 0.2, 0.0)])
	rocks.gravity = Vector2(0, 600)
	rocks.direction = Vector2.UP
	rocks.spread = 35.0
	rocks.initial_velocity_min = 180.0 * size
	rocks.initial_velocity_max = 320.0 * size
	rocks.scale_amount_min = 2.0
	rocks.scale_amount_max = 4.5
	rocks.emitting = true
	var dust := _smoke(at + Vector2(0, 12))
	dust.color_ramp = _ramp([Color(0.6, 0.5, 0.35, 0.0), Color(0.55, 0.45, 0.3, 0.6), Color(0.4, 0.35, 0.25, 0.0)])
	dust.emitting = true


## Light: golden sparks raining down in a flash.
func _holy_light(at: Vector2, size: float) -> void:
	var sparks := _embers(self, int(28 * size), 0.8, true)
	sparks.position = at + Vector2(0, -50)
	sparks.color_ramp = _ramp([Color(1.0, 1.0, 0.9, 1.0), Color(1.0, 0.85, 0.4, 0.9), Color(0.9, 0.6, 0.2, 0.0)])
	sparks.direction = Vector2.DOWN
	sparks.spread = 12.0
	sparks.gravity = Vector2(0, 160)
	sparks.initial_velocity_min = 80.0
	sparks.initial_velocity_max = 220.0
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 14.0
	sparks.emitting = true
	_flash(at, LIGHT_GLOW, 1.5 * size, 0.5)


## Nature: glowing green motes rising around a healed hero.
func _leaves(at: Vector2) -> void:
	var motes := _embers(self, 30, 1.3, true)
	motes.position = at + Vector2(0, 16)
	motes.color_ramp = _ramp([Color(0.8, 1.0, 0.6, 1.0), Color(0.4, 0.9, 0.3, 0.9), Color(0.2, 0.6, 0.2, 0.0)])
	motes.gravity = Vector2(0, -80)
	motes.spread = 25.0
	motes.initial_velocity_min = 30.0
	motes.initial_velocity_max = 90.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 20.0
	motes.emitting = true


# ---------------------------------------------------------------- basic attacks

## The small burst where a projectile lands.
func shot_hit(at: Vector2, color: Color) -> void:
	var sparks := _embers(self, 12, 0.35, true)
	sparks.position = at
	sparks.initial_velocity_min = 70.0
	sparks.initial_velocity_max = 170.0
	sparks.color_ramp = _ramp([Color.WHITE, color.lightened(0.3), Color(color, 0.0)])
	sparks.emitting = true


# ---------------------------------------------------------------- aimed spells

## An aimed attack or debuff lands: one effect of its element in the middle of the circle
## (`half` = its half axes on screen) and a small one on everyone it hit.
func impact(element: CardData.Element, center: Vector2, points: Array[Vector2], half: Vector2,
		debuff: bool) -> void:
	var size := clampf(half.x / 110.0, 0.8, 2.0)
	match element:
		CardData.Element.WATER:
			splash(center, 1.3)
			for offset: Vector2 in [Vector2(-half.x, 0), Vector2(half.x, 0), Vector2(0, -half.y), Vector2(0, half.y)]:
				splash(center + offset * 0.6, 0.8)
		CardData.Element.EARTH:
			_combo_sprite("plague" if debuff else "bloom", center, size, EARTH_GLOW)
			for p in points:
				if debuff:
					_motes(p, EARTH_GLOW.darkened(0.2))
				else:
					_rock_burst(p, 0.7)
					_leaves(p)
		CardData.Element.LIGHT:
			_holy_light(center, size)
			for p in points:
				_holy_light(p, 0.8)
		CardData.Element.LIGHTNING:
			_strike(center, size * 1.2, LIGHTNING_GLOW)
			for p in points:
				_strike(p, 0.7, LIGHTNING_GLOW)
		CardData.Element.DARK:
			_combo_sprite("drown", center, size, DARK_GLOW)
			_flash(center, DARK_GLOW, size, 0.6)
			for p in points:
				_motes(p, DARK_GLOW)
		CardData.Element.FIRE:
			# Fire without damage: it only smoulders.
			for p in points:
				_motes(p, FIRE_GLOW)
			_heat_haze(center, 160.0 * size, 0.8)
		_:
			for p in points:
				_motes(p, Color(0.9, 0.9, 0.85))


## Heals and buffs: a soft glow rising around a unit, no blast.
func rise(at: Vector2, color: Color) -> void:
	_motes(at, color)
	_flash(at, color, 0.9, 0.8)


func _motes(at: Vector2, color: Color) -> void:
	var motes := _embers(self, 24, 1.2, true)
	motes.position = at + Vector2(0, 20)
	motes.explosiveness = 0.5
	motes.color_ramp = _ramp([color.lightened(0.7), color.lightened(0.2), Color(color, 0.0)])
	motes.gravity = Vector2(0, -70)
	motes.spread = 15.0
	motes.initial_velocity_min = 20.0
	motes.initial_velocity_max = 60.0
	motes.damping_min = 0.0
	motes.damping_max = 20.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(22, 8)
	motes.emitting = true


# ---------------------------------------------------------------- building blocks

func _sprite(frames: SpriteFrames, scale_factor: float, loop: bool) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * scale_factor
	sprite.play(&"default")
	if not loop:
		sprite.animation_finished.connect(sprite.queue_free)
	return sprite


func _glow_material(color: Color, intensity: float, radius: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter(&"glow_color", color)
	material.set_shader_parameter(&"intensity", intensity)
	material.set_shader_parameter(&"radius", radius)
	return material


func _embers(parent: Node, amount: int, lifetime: float, burst: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = burst
	p.explosiveness = 0.92 if burst else 0.0
	p.emitting = false
	p.texture = _dot()
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, -140)
	p.damping_min = 60.0
	p.damping_max = 140.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	p.color_ramp = _ramp([Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.55, 0.1, 1.0), Color(0.7, 0.15, 0.05, 0.0)])
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = material
	parent.add_child(p)
	if burst:
		p.finished.connect(p.queue_free)
	return p


func _smoke(at: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = 16
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.75
	p.emitting = false
	p.texture = _soft_light()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 18.0
	p.direction = Vector2.UP
	p.spread = 40.0
	p.gravity = Vector2(0, -45)
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 60.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.45
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = grow
	p.color_ramp = _ramp([Color(0.3, 0.27, 0.27, 0.0), Color(0.25, 0.22, 0.22, 0.65), Color(0.15, 0.14, 0.15, 0.0)])
	add_child(p)
	p.finished.connect(p.queue_free)
	return p


func _light(color: Color, energy: float, texture_scale: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = _soft_light()
	light.color = color
	light.energy = energy
	light.texture_scale = texture_scale
	light.blend_mode = Light2D.BLEND_MODE_ADD
	return light


func _flash(at: Vector2, color: Color, texture_scale: float, duration: float) -> void:
	var light := _light(color, 0.0, texture_scale)
	light.position = at
	add_child(light)
	var tween := create_tween()
	tween.tween_property(light, "energy", 1.5, 0.06)
	tween.tween_property(light, "energy", 0.0, duration).set_ease(Tween.EASE_OUT)
	tween.tween_callback(light.queue_free)


func _heat_haze(at: Vector2, size: float, duration: float) -> void:
	var haze := ColorRect.new()
	haze.size = Vector2(size, size)
	haze.position = at - haze.size / 2.0
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = HAZE_SHADER
	haze.material = material
	add_child(haze)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: material.set_shader_parameter(&"strength", v), 1.6, 0.0, duration)
	tween.tween_callback(haze.queue_free)


func _ramp(colors: Array[Color]) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array()
	gradient.colors = PackedColorArray()
	for i in colors.size():
		gradient.add_point(float(i) / maxf(colors.size() - 1, 1), colors[i])
	return gradient


static func _soft_light() -> Texture2D:
	if _light_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 128
		texture.height = 128
		_light_texture = texture
	return _light_texture


## 2x2 pixel square, so embers stay crisp pixel art.
static func _dot() -> Texture2D:
	if _dot_texture == null:
		var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_dot_texture = ImageTexture.create_from_image(image)
	return _dot_texture
