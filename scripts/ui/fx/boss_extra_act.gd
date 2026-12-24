class_name BossExtraAct
extends BossSkillAct
## The short show of an extra boss skill (event `boss_skill`): the dressing of the signature, about
## 1 s to the impact and 0.5 s after. This base knows the targets and the shared shapes (pixel
## flames, slashes, element icons); one subclass per boss with a match on `kind`.

const HIT_AT := 1.0
const TAIL := 0.5
const WHITE_FIRE: Array[Color] = [Color("fffdf2"), Color("ffe9a0"), Color("ffab45")]
const FIRE: Array[Color] = [Color("fff2a0"), Color("ff8a1f"), Color("c8301c")]

var kind: StringName
var event: Dictionary = {}
## Middle and feet of the units in the event's `targets`; `heroes` / `chests` when it names none.
var marks: Array[Vector2] = []
var mark_feet: Array[Vector2] = []
var nothing: bool = false ## `result` none: it finds nothing to do.


static func create_for(boss_id: StringName) -> BossExtraAct:
	match boss_id:
		&"first_champion":
			return BossChampionExtra.new()
		&"worldeater":
			return BossWorldeaterExtra.new()
		&"hollow_queen":
			return BossQueenExtra.new()
	return BossEmpressExtra.new()


func start() -> void:
	super()
	impact = HIT_AT
	end = HIT_AT + TAIL
	nothing = event.get("result", &"") == &"none"
	for id: String in event.get("targets", []):
		marks.append(fx.center(id))
		mark_feet.append(fx.feet(id))
	if marks.is_empty():
		marks.assign(chests)
		mark_feet.assign(heroes)
	ready_up()


## After the targets are known.
func ready_up() -> void:
	pass


## Fades the whole show out after the impact.
func fade() -> float:
	return 1.0 - part(impact + 0.25, end)


static func element_texture(element: int) -> Texture2D:
	return load("res://art/cards/skill_icon_%s.png" % CardData.element_name(element as CardData.Element).to_lower())


func draw_element(c: CanvasItem, element: int, at: Vector2, side: float, tone: Color = Color.WHITE, squeeze: float = 1.0) -> void:
	var texture := element_texture(element)
	BossFx.sprite(c, texture, at, Vector2(squeeze, 1.0) * side / texture.get_width(), 0.0, tone)


## A tongue of pixel fire that stands on `foot`, in blocks of 8.
func flame(c: CanvasItem, foot: Vector2, wide: float, high: float, colors: Array[Color], salt: int, alpha: float = 1.0) -> void:
	for layer_at in 3:
		var height := high * (1.0 - layer_at * 0.24)
		var rows := int(height / 8.0)
		for row in rows:
			var up := row / float(maxi(rows, 1))
			var width := wide * (1.0 - layer_at * 0.32) * (1.0 - up * up) * (0.75 + 0.5 * BossFx.pick(row + int(t * 18.0) * 3, salt))
			width = snappedf(width, 4.0)
			if width <= 0.0:
				continue
			var sway := snappedf(8.0 * sin(t * 17.0 - row * 0.7 + salt) * up, 4.0)
			c.draw_rect(Rect2((foot + Vector2(sway - width / 2.0, -8.0 * (row + 1))).snapped(Vector2(2, 2)), Vector2(width, 8)),
				Color(colors[2 - layer_at], alpha))


## A cut of blocks through `at` along `way`, drawn from one end to the other (`grow` 0..1).
func slash(c: CanvasItem, at: Vector2, way: Vector2, reach: float, grow: float, rim: Color, left: float) -> void:
	for n in range(-13, 14):
		var u := n / 13.0
		if u > grow * 2.0 - 1.0:
			return
		var side := snappedf(26.0 * (1.0 - absf(n) / 15.0) * left, 2.0)
		BossFx.block(c, at + way * u * reach, side, Color(rim, 0.95 * left))
		BossFx.block(c, at + way * u * reach, side * 0.45, Color(1, 1, 1, left))
