class_name TurnBlow
extends RefCounted
## PERFECT for a unit's turn (BlowLimit): the basic attacks of one unit of your side plus the Burn credited
## to it, added up per enemy over one turn. Only the show: it never touches damage. It also remembers which
## enemies showed a PERFECT this turn, so each shows one at most.

var _turn: int = -1
var _dealt: Dictionary = {} ## Enemy -> {unit of your side -> what it took this turn, also past the limit}.
var _shown: Dictionary = {} ## Enemy -> true once it showed its PERFECT this turn.


## Adds `loss` of `source` to `target`; returns what this source did to it this turn.
func add(turn: int, source: BattleUnit, target: BattleUnit, loss: int) -> int:
	_start(turn)
	var row: Dictionary = _dealt.get_or_add(target, {})
	row[source] = int(row.get(source, 0)) + loss
	return row[source]


## Whether `target` may show a PERFECT now; true at most once per turn.
func claim(turn: int, target: BattleUnit) -> bool:
	_start(turn)
	if _shown.has(target):
		return false
	_shown[target] = true
	return true


func clear() -> void:
	_turn = -1
	_dealt.clear()
	_shown.clear()


func _start(turn: int) -> void:
	if turn != _turn:
		clear()
		_turn = turn
