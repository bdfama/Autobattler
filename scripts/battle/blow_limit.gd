class_name BlowLimit
extends RefCounted
## A boss or Elite never dies in one blow: one blow takes at most a share of its max HP
## (GameRules.blow_limit_boss / blow_limit_elite), up to the last world of the run. The numbers stay
## whole, only the HP loss stops (DeathRules._hp_floor). The player is never told about the limit; a blow
## that reaches it gives one `perfect` event.
## A blow is everything between open() and close(): a card, SKILL, own skill or recipe; blows inside
## it belong to it. Outside of one every hit is its own blow.
## Outside of a blow, the basic attacks and Burn of one unit also add up over a turn for the PERFECT only
## (TurnBlow). An enemy shows one PERFECT per turn at most.

var _shares: Dictionary = {} ## Unit -> the most of its max HP one blow takes.
var _start: Dictionary = {} ## Unit -> HP when the open blow began.
var _dealt: Dictionary = {} ## Unit -> what the open blow did to it, also past the limit.
var _told: bool = false ## The open blow showed its PERFECT.
var _depth: int = 0
var _turns := TurnBlow.new()
var _deaths: int = -1 ## Enemy deaths when a blow of your side opened; -1 = not counted.
var _cheered: bool = false ## `big_play` once per fight; setup() of round 2 keeps it.


## After the units are placed (and the bosses marked).
func setup(sim: BattleSim, encounter: EncounterData) -> void:
	_shares.clear()
	_turns.clear()
	if sim.world > sim.rules.worlds_per_run or encounter.kind == EncounterData.Kind.NORMAL:
		return
	if encounter.kind == EncounterData.Kind.BOSS:
		for unit in sim.units:
			if unit.is_boss:
				_limit(unit, sim.rules.blow_limit_boss)
	elif (encounter.champion or encounter.trick != null) and sim.leader != null:
		_limit(sim.leader, sim.rules.blow_limit_elite)
	else:
		var toughest: UnitData = null
		for unit in sim.units:
			if unit.team == BattleSim.Team.ENEMY and (toughest == null or unit.data.max_hp > toughest.max_hp):
				toughest = unit.data
		for unit in sim.units:
			if unit.team == BattleSim.Team.ENEMY and unit.data == toughest:
				_limit(unit, sim.rules.blow_limit_elite)


## `yours` is the fight when the blow is one of your side, null for an enemy blow or a dry run.
func open(yours: BattleSim = null) -> void:
	if _depth == 0:
		_begin(_hp_now(), {}, false)
		_deaths = yours.counts.enemy_deaths if yours != null else -1
	_depth += 1


## The outermost blow of your side that killed 2 or more enemies without a PERFECT is a `big_play`.
func close(sim: BattleSim) -> void:
	if _depth == 1:
		BuildRelics.flush(sim) # Still part of this blow.
	_depth -= 1
	if _depth == 0:
		var kills := sim.counts.enemy_deaths - _deaths
		if _deaths >= 0 and kills >= 2 and not _told and not _cheered:
			_cheered = true
			sim._emit("big_play", {"kills": kills})
		_begin({}, {}, false)


## `loss` hits `unit`, before the limit. The first time a blow reaches the limit it is PERFECT.
func note(sim: BattleSim, unit: BattleUnit, loss: int) -> void:
	if _depth == 0 or not _shares.has(unit):
		return
	_dealt[unit] = int(_dealt.get(unit, 0)) + loss
	if not _told and _dealt[unit] >= _most(unit) and _turns.claim(sim.turn, unit):
		_told = true
		sim._emit("perfect", {"target": unit.id})


## A basic attack or Burn tick of `source` on `unit`, before the limit. Inside a blow it does not count.
func note_turn(sim: BattleSim, source: BattleUnit, unit: BattleUnit, loss: int) -> void:
	if _depth > 0 or loss <= 0 or not _shares.has(unit) or source == null or source.team != BattleSim.Team.PLAYER:
		return
	if _turns.add(sim.turn, source, unit, loss) >= _most(unit) and _turns.claim(sim.turn, unit):
		sim._emit("perfect", {"target": unit.id})


## A PERFECT recipe says so itself, also without a limit; the open blow tells it once.
func say_perfect(sim: BattleSim, unit: BattleUnit) -> void:
	if not _told:
		_told = true
		if not _turns.claim(sim.turn, unit):
			return
		sim._emit("perfect", {"target": unit.id})


## Whether the open blow is not part of another one.
func is_outermost() -> bool:
	return _depth == 1


## For a part of a blow that comes a moment later: give it to resume(), then close().
func snapshot() -> Array:
	return [_start.duplicate(), _dealt.duplicate(), _told] if _depth > 0 else [_hp_now(), {}, false]


func resume(from: Array, yours: BattleSim = null) -> void:
	if _depth == 0:
		_begin(from[0].duplicate(), from[1].duplicate(), from[2])
		_deaths = yours.counts.enemy_deaths if yours != null else -1
	_depth += 1


## The HP `unit` can't go below now; 0 = no limit.
func floor_of(unit: BattleUnit) -> int:
	if not _shares.has(unit):
		return 0
	var start: int = _start.get(unit, unit.hp) if _depth > 0 else unit.hp
	return clampi(start - _most(unit), 0, maxi(unit.hp, 0))


## The open blow, for a dry run that has to leave it as it was.
func save() -> Array:
	return [_depth, _start.duplicate(), _dealt.duplicate(), _told]


func restore(saved: Array) -> void:
	_depth = saved[0]
	_begin(saved[1], saved[2], saved[3])


func _begin(start: Dictionary, dealt: Dictionary, told: bool) -> void:
	_start = start
	_dealt = dealt
	_told = told


func _most(unit: BattleUnit) -> int:
	return maxi(floori(unit.max_hp * float(_shares[unit])), 1)


func _limit(unit: BattleUnit, share: float) -> void:
	if share < 1.0:
		_shares[unit] = share


func _hp_now() -> Dictionary:
	var result := {}
	for unit: BattleUnit in _shares:
		result[unit] = unit.hp
	return result
