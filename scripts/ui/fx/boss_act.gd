class_name BossAct
extends RefCounted
## One boss effect on its own clock. BossFx advances it and asks it to draw per layer.

var fx: BossFx
var unit_id: String = ""
var color: Color = Color.WHITE
var t: float = 0.0
var end: float = 0.6
## When a held act applies what waits for it.
var impact: float = 0.0
var held: bool = false
var on_impact: Callable
## How fast its clock runs.
var rate: float = 1.0
var _before: float = 0.0


func start() -> void:
	pass


func advance(delta: float) -> void:
	_before = t
	t += delta
	step(delta)


## True in the one step where the clock passes `at`.
func passed(at: float) -> bool:
	return _before < at and t >= at


func step(_delta: float) -> void:
	pass


## The moment of impact of a skill.
func hit() -> void:
	pass


func draw(_layer: StringName, _c: CanvasItem) -> void:
	pass


## 0 before `from`, 1 after `to`.
func part(from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)
