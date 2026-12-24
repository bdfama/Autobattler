class_name FightMarks
extends Node2D
## Marks above the board: a purple arrow over the prey of each Assassin, and the puff of dust
## where a jump lands.

const PREY := Color("c08bff")
const PUFF_SECONDS := 0.4

var board: BoardView
var tokens: Dictionary ## unit id -> UnitToken
var sim: BattleSim
var _puffs: Array = [] ## [position, age]
var _clock: float = 0.0


## Ids of the units that are some Assassin's prey.
func prey_ids() -> Array[String]:
	var ids: Array[String] = []
	if sim == null or sim.finished:
		return ids
	for unit in sim.units:
		var id: String = unit.flags.get("prey", "")
		if unit.is_alive() and id != "" and not ids.has(id):
			var prey := sim.find_unit(id)
			if prey != null and prey.is_alive():
				ids.append(id)
	return ids


func puff(at: Vector2) -> void:
	_puffs.append([at, 0.0])


func _process(delta: float) -> void:
	_clock += delta
	for puff_data: Array in _puffs:
		puff_data[1] += delta
	_puffs = _puffs.filter(func(p: Array) -> bool: return p[1] < PUFF_SECONDS)
	queue_redraw()


func _draw() -> void:
	for data: Array in _puffs:
		var share: float = data[1] / PUFF_SECONDS
		for i in 8:
			var out := Vector2.from_angle(TAU * i / 8.0) * Vector2(1.0, 0.5) * (12.0 + 34.0 * share)
			draw_circle(to_local(data[0]) + out, 7.0 * (1.0 - share), Color(0.93, 0.87, 0.74, 0.9 * (1.0 - share)))
	for id in prey_ids():
		var token: UnitToken = tokens.get(id)
		if token == null:
			continue
		var head := token.get_global_rect()
		var tip := to_local(Vector2(head.get_center().x, token.clear_top() - 24.0 + sin(_clock * 5.5) * 3.0))
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-13, -19), tip + Vector2(13, -19), tip + Vector2(0, 3)]), UiKit.OUTLINE)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-8, -16), tip + Vector2(8, -16), tip + Vector2(0, -2)]), PREY)
