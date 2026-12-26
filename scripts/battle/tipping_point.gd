class_name TippingPoint
extends RefCounted
## The rule of Tipping Point: the highest Burn, Thorns, Regen, Shield or Strength of any living unit is doubled,
## compared as the screen shows the numbers. The effect, the refusal, aim_targets and the screen all ask find().
## A tie goes to the enemy's side, then to the first unit and the first kind. No rng.

const NAMES := {&"burn": "Burn", &"thorns": "Thorns", &"regen": "Regen", &"shield": "Shield", &"strength": "Strength"}
const STATUSES := {&"burn": BattleUnit.Status.BURN, &"thorns": BattleUnit.Status.THORNS,
	&"regen": BattleUnit.Status.REGEN, &"strength": BattleUnit.Status.STRENGTH}


## {"unit", "kind" (key of NAMES), "name", "amount", "after"} in shown numbers; empty if there is nothing.
## `after` equals `amount` for Burn that is at the cap already.
static func find(sim: BattleSim) -> Dictionary:
	var best := {}
	var units: Array[BattleUnit] = sim.units.duplicate()
	units.append(sim.commander)
	# Enemies first, so that only a higher number takes their place.
	for team: int in [BattleSim.Team.ENEMY, BattleSim.Team.PLAYER]:
		for unit in units:
			if unit.team != team or not unit.is_alive() or unit.companion or unit.flags.has("wake") or unit.flags.has("ashes"):
				continue
			for kind: StringName in NAMES:
				var amount := shown(unit, kind)
				if amount > 0 and (best.is_empty() or amount > int(best["amount"])):
					best = {"unit": unit, "kind": kind, "name": NAMES[kind], "amount": amount, "after": _after(kind, amount)}
	return best


## The number the player sees on `unit`: all Strength in one, and David's Shield in HP.
static func shown(unit: BattleUnit, kind: StringName) -> int:
	match kind:
		&"shield":
			return PlayerHp.to_hp(unit.shield) if unit.is_commander else unit.shield
		&"strength":
			return unit.strength_total()
	return unit.get_status(STATUSES[kind])


## The bot only doubles what helps your side.
static func helps_player(sim: BattleSim) -> bool:
	var found := find(sim)
	if found.is_empty() or int(found["after"]) <= int(found["amount"]):
		return false
	var unit: BattleUnit = found["unit"]
	return (unit.team == BattleSim.Team.ENEMY) == (found["kind"] == &"burn")


## Whether this card doubles the highest number.
static func is_card(data: CardData) -> bool:
	return data.effects.any(func(e: Effect) -> bool: return e is DoubleHighestEffect)


## Doubles what find() gives. Never scaled, and neither Block nor a relic touches it.
static func double(sim: BattleSim) -> void:
	var found := find(sim)
	if found.is_empty():
		return
	var unit: BattleUnit = found["unit"]
	var kind: StringName = found["kind"]
	var extra: int = int(found["after"]) - int(found["amount"])
	if extra <= 0:
		return
	sim._emit("tipping_point", {"target": unit.id, "kind": kind, "name": found["name"], "amount": found["amount"],
		"after": found["after"]})
	if kind == &"burn":
		# Without a caster it is no debuff of a skill: Block stays and no bonus is added.
		var before := [sim._caster, sim._repeat_factor, sim._reacting]
		sim._caster = null
		sim._repeat_factor = 1.0
		sim._reacting = false
		StatusRules.double_burn(sim, unit, extra)
		sim._caster = before[0]
		sim._repeat_factor = before[1]
		sim._reacting = before[2]
	elif kind == &"shield":
		var points: int = PlayerHp.to_points(found["after"]) - unit.shield if unit.is_commander else extra
		unit.shield += points
		sim._emit("shield", {"target": unit.id, "amount": points, "shield": unit.shield})
		sim.legends.shared.on_shield(sim, unit, points)
	else:
		var status: BattleUnit.Status = STATUSES[kind]
		unit.change_status(status, extra)
		sim._emit("status", {"target": unit.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": extra,
			"text": unit.status_text()})
		sim.legends.shared.on_status(sim, unit, status, extra)


static func _after(kind: StringName, amount: int) -> int:
	return maxi(amount, mini(amount * 2, BattleUnit.BURN_DOUBLE_CAP)) if kind == &"burn" else amount * 2
