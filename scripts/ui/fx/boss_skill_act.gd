class_name BossSkillAct
extends BossAct
## The cinematic of a boss skill: anticipation until IMPACT, then the aftermath. This base draws
## what all four share (the glow around the boss); one subclass per boss.

const IMPACT := 1.9
const END := 2.75
const DIM := 0.62

var boss: Vector2 ## Middle of the boss.
var ground: Vector2 ## Its feet.
var heroes: Array[Vector2] = [] ## Feet of who it hits.
var chests: Array[Vector2] = []
var middle: Vector2 ## Middle of the heroes' feet.


static func create(boss_id: StringName) -> BossSkillAct:
	match boss_id:
		&"first_champion":
			return BossChampionAct.new()
		&"worldeater":
			return BossWorldeaterAct.new()
		&"hollow_queen":
			return BossQueenAct.new()
	return BossEmpressAct.new()


func start() -> void:
	impact = IMPACT
	end = END
	boss = fx.center(unit_id)
	ground = fx.feet(unit_id)
	var sum := Vector2.ZERO
	for id in fx.hero_ids():
		heroes.append(fx.feet(id))
		chests.append(fx.center(id))
		sum += fx.feet(id)
	middle = sum / heroes.size()
	prepare()


func prepare() -> void:
	pass


func dim() -> float:
	var after := lerpf(DIM * 0.55, 0.0, part(IMPACT + 0.2, END - 0.05))
	return DIM * part(0.0, 0.3) if t < IMPACT else after


func advance(delta: float) -> void:
	var casting := t < IMPACT - 0.4
	super(delta)
	# The body strikes again right before the impact.
	if casting and t >= IMPACT - 0.4:
		var token: UnitToken = fx.tokens.get(unit_id)
		if token != null:
			token.play_cast(Vector2i(-1, -1), 0.8)


func draw(layer: StringName, c: CanvasItem) -> void:
	if layer == &"back_glow":
		var strength := part(0.0, 0.4) * (1.0 - part(IMPACT + 0.3, END))
		var pulse := 1.0 + 0.1 * sin(t * 14.0)
		BossFx.glow(c, boss, 130.0 * pulse, Color(color, 0.55 * strength))
		BossFx.glow(c, ground, 90.0, Color(color.lightened(0.3), 0.5 * strength))
		# Chunky sparks of power climbing around him.
		for i in 14:
			var rise := fposmod(t * (0.9 + BossFx.pick(i, 1)) + BossFx.pick(i, 2), 1.0)
			var at := ground + Vector2((BossFx.pick(i, 3) - 0.5) * 110.0, -rise * 140.0)
			BossFx.block(c, at, 4.0 if i % 3 else 8.0, Color(color.lightened(0.4), strength * (1.0 - rise)))
