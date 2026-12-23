class_name CharmRules
extends RefCounted
## The timed charms of a fight: charges them one at a time (CharmSequence) and does what the
## fields of a full one say (CharmData). Windows and guards live in TeamMult, because cards use
## them. No rng. Empty without charms.

## Burn of the `burn` special: what a common Fire spell that burns all enemies would give.
const BURN_STACKS := 3
const BURN_PER_LEVEL := 1
## How long a reaction counts for the `reaction` special.
const REACTION_SECONDS := 3.0

## Which seat charges and how far it is.
var sequence: CharmSequence

var _charms: Array[CharmData] = []
var _mult: TeamMult
var _facts: Dictionary = {}
var _fired: Array[int] = [] ## Times each seat went off.
var _cards: Array[int] = [] ## Cards played since each seat last went off.
var _used_cards: Array[int] = [] ## That count when it last went off.
var _timed: Array[int] = [] ## Combo (TeamMult.combo) in which each seat multiplied, -1 = none.
var _reaction_tick: int = -1


func _init() -> void:
	sequence = CharmSequence.new([], 0.0)


## Seats the charms, left to right; call before the fight starts. `facts` describes the board:
## heroes, elements (distinct), element (of one of them), neutral, front, front_units, merged,
## gold, bosses.
func setup(charms: Array[CharmData], facts: Dictionary, mult: TeamMult, rules: GameRules) -> void:
	_charms = charms.duplicate()
	_facts = facts
	_mult = mult
	var seconds: Array[float] = []
	_fired.clear()
	_cards.clear()
	_used_cards.clear()
	_timed.clear()
	for charm in _charms:
		seconds.append(charm.charge_seconds if charm != null else 0.0)
		_fired.append(0)
		_cards.append(0)
		_used_cards.append(0)
		_timed.append(-1)
	sequence = CharmSequence.new(seconds, rules.charm_lap_seconds)


func on_tick(sim: BattleSim) -> void:
	sim.mult.tick_windows()
	var seat := sequence.advance()
	if seat >= 0:
		_go_off(sim, seat)


func on_card() -> void:
	for i in _cards.size():
		_cards[i] += 1


func on_reaction(tick: int) -> void:
	_reaction_tick = tick


## Whether this attack is the sure crit a charm gave the hero.
func takes_crit(unit: BattleUnit, basic_attack: bool) -> bool:
	return basic_attack and unit.flags.erase("charm_crit")


## Whether the condition of the charm in seat `index` holds right now.
func would_work(index: int) -> bool:
	var source := _source_seat(index)
	if source < 0:
		return false
	# A Mirror behind a charm that went off already sees what that one saw.
	var behind := index != source and _fired[source] > _fired[index]
	var first := _fired[source] == 0 or (behind and _fired[source] == 1)
	return _holds(_charms[source], first, _used_cards[source] if behind else _cards[source])


## Open windows: {"kind", "index", "id", "seconds_left", "amount", "elements", "need"}.
func windows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _mult != null:
		for window in _mult.windows:
			result.append({"kind": window["kind"], "index": window["index"], "id": window["id"],
				"seconds_left": float(window["ticks"]) / BattleSim.TICKS_PER_SECOND, "amount": window["amount"],
				"elements": window["elements"], "need": window["need"]})
	return result


## Guards, like windows(); "seconds_left" is -1: they stay until used.
func guards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _mult != null:
		for guard in _mult.guards:
			result.append({"kind": guard["kind"], "index": guard["index"], "id": guard["id"], "seconds_left": -1.0,
				"amount": guard["amount"], "elements": [] as Array[int], "need": 0})
	return result


## The seat whose charm `index` does: itself, or for a Mirror the first one to its left that is
## no Mirror. -1 = none.
func _source_seat(index: int) -> int:
	if index < 0 or index >= _charms.size():
		return -1
	while index >= 0 and _charms[index] != null and _charms[index].special == &"repeat":
		index -= 1
	return index if index >= 0 and _charms[index] != null else -1


func _holds(charm: CharmData, first: bool, cards: int) -> bool:
	match charm.condition:
		&"":
			return true
		&"first":
			return first
		&"cards":
			return cards >= charm.need
		&"heroes":
			return _facts["heroes"] >= charm.need
		&"front":
			return _facts["front"] >= charm.need
		&"merged":
			return _facts["merged"] >= charm.need
		&"unmerged":
			return _facts["heroes"] >= charm.need and _facts["merged"] == 0
		&"mono":
			return _facts["heroes"] >= charm.need and _facts["elements"] == 1 and _facts["neutral"] == 0
	return false


func _go_off(sim: BattleSim, seat: int) -> void:
	_fired[seat] += 1
	_used_cards[seat] = _cards[seat]
	_cards[seat] = 0
	var own := _charms[seat]
	var source := _source_seat(seat)
	var worked := source >= 0 and _holds(_charms[source], _fired[source] == 1, _used_cards[source])
	var charm: CharmData = _charms[source] if source >= 0 else null
	var element := _jump_of(charm, source) if worked else int(CardData.Element.NEUTRAL)
	sim._emit("charm", {"index": seat, "id": own.id, "worked": worked, "repeats": source if source != seat else -1,
		"element": element})
	if not worked:
		return
	_team_effects(sim, charm, own)
	var amount := charm.add * _count(charm, source)
	if charm.special == &"reaction" and _reaction_tick >= 0 \
			and sim.tick - _reaction_tick <= int(REACTION_SECONDS * BattleSim.TICKS_PER_SECOND):
		amount += charm.special_amount
	if amount > 0.0:
		_mult.add(snappedf(amount, 0.0001), own.id, seat)
	if charm.times != 1.0 and _timed[seat] != _mult.combo:
		_timed[seat] = _mult.combo
		_mult.multiply(charm.times, own.id, seat)
	if element != CardData.Element.NEUTRAL:
		_mult.jump(element)
	if charm.window != &"":
		_mult.open_window(charm.window, seat, own.id, roundi(charm.window_seconds * BattleSim.TICKS_PER_SECOND),
			charm.window_amount, charm.elements, charm.window_need)
	if charm.guard != &"":
		_mult.set_guard(charm.guard, seat, own.id, charm.guard_amount)


func _jump_of(charm: CharmData, source: int) -> int:
	if charm.jump_to_heroes and _facts["elements"] == 1:
		return _facts["element"]
	if charm.jump.is_empty():
		return CardData.Element.NEUTRAL
	return charm.jump[(_fired[source] - 1) % charm.jump.size()]


## What `add` is multiplied by.
func _count(charm: CharmData, source: int) -> int:
	match charm.per:
		&"card":
			return _used_cards[source]
		&"gold":
			return int(_facts["gold"]) / maxi(charm.per_amount, 1)
		&"elements":
			return _facts["elements"]
		&"bosses":
			return _facts["bosses"]
		&"laps":
			return _fired[source]
	return 1


## Shield, healing and the special effect. Numbers they make are booked on the charm `own`.
func _team_effects(sim: BattleSim, charm: CharmData, own: CharmData) -> void:
	var heroes := sim.living(BattleSim.Team.PLAYER)
	var team := heroes.duplicate()
	team.append(sim.commander)
	var booked := charm.shield > 0.0 or charm.heal > 0.0 or charm.special == &"burn"
	sim._caster = sim.commander
	sim._source = FightSources.source(&"charm", own.id, own.display_name, sim.commander)
	if booked:
		sim._row(sim._source)["uses"] += 1
	if charm.shield > 0.0:
		for unit: BattleUnit in team:
			if not charm.shield_front_only or unit in _facts["front_units"]:
				sim.gain_block(unit, roundi(unit.max_hp * charm.shield))
	if charm.heal > 0.0:
		for unit: BattleUnit in team:
			sim.heal(unit, roundi(unit.max_hp * charm.heal), sim.commander)
	match charm.special:
		&"crit":
			for unit in heroes:
				unit.flags["charm_crit"] = true
		&"burn":
			sim._current_element = CardData.Element.FIRE
			for foe in sim.living(BattleSim.Team.ENEMY):
				sim.add_status(foe, BattleUnit.Status.BURN, BURN_STACKS + BURN_PER_LEVEL * (sim._pair_level() - 1))
			sim._current_element = -1
		&"cleanse":
			for unit: BattleUnit in team:
				sim.cleanse(unit)
		&"hurry":
			sequence.hurry_next(charm.special_amount)
		&"pain":
			var you := sim.commander
			var lost := mini(roundi(you.max_hp * charm.special_amount), you.hp - 1)
			if lost > 0:
				you.hp -= lost
				sim.report_hp(you, own.display_name, -lost)
				sim._check_half_hp(you)
	sim._caster = null
	sim._source = {}
	# Last: a full bar casts at once, with its own caster and source.
	if charm.special == &"mana":
		for unit in heroes:
			if unit.merged:
				sim.gain_mana(unit, roundi(unit.max_mana * charm.special_amount))
