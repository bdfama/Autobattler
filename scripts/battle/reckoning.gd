class_name Reckoning
extends RefCounted
## Reckoning: damage to every enemy for each different status on it, then those statuses go; one per sim,
## in LegendCards. The hit is that of a card (Mult, card power, blow limit); DamagePreview runs hits().
## Emits `reckoning` {targets} after the statuses are gone.

const NOTHING := "No status on any enemy"
const DAMAGE := 20
## The bot plays it when the preview kills or does this much in all (times the card power).
const BOT_TOTAL := 60.0


## The different statuses on `unit` that count.
static func statuses(unit: BattleUnit) -> Array[int]:
	var found: Array[int] = []
	found.assign(BattleSim.DEBUFF_STATUSES.filter(func(s: int) -> bool: return unit.get_status(s as BattleUnit.Status) > 0))
	return found


## The hits now, in order: {"unit", "amount" (before the card factors), "statuses"}.
func hits(sim: BattleSim) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for foe in sim.living(BattleSim.Team.ENEMY):
		var found := statuses(foe)
		if not found.is_empty() and not foe.flags.has("wake"):
			result.append({"unit": foe, "amount": float(DAMAGE * found.size()), "statuses": found})
	return result


## DamageEffect.hit_options() of an all-enemy hit without anything special.
func options(sim: BattleSim) -> Dictionary:
	var effect := DamageEffect.new()
	effect.target = Effect.Target.ALL_ENEMIES
	return sim.hit_options(effect)


func refusal(sim: BattleSim) -> String:
	return NOTHING if hits(sim).is_empty() else ""


func play(sim: BattleSim) -> void:
	if sim.finished:
		return
	var targets: Array[String] = []
	# All counted before the first hit: a death can move statuses on.
	for hit in hits(sim):
		var foe: BattleUnit = hit["unit"]
		if sim.finished:
			return
		if not foe.is_alive():
			continue
		targets.append(foe.id)
		sim.deal_damage(sim.commander, foe, hit["amount"], false, options(sim))
		if foe.is_alive():
			_remove(sim, foe, hit["statuses"])
	sim._emit("reckoning", {"targets": targets})


func bot_wants(sim: BattleSim, card: CardInstance) -> bool:
	var total := 0
	for hit: Dictionary in DamagePreview.card(sim, card).values():
		if hit["kills"]:
			return true
		total += int(hit["damage"])
	return total >= BOT_TOTAL * sim.card_power


## Taken off outright: no card factor makes a removal smaller.
static func _remove(sim: BattleSim, unit: BattleUnit, found: Array[int]) -> void:
	for status: int in found:
		var stacks := unit.get_status(status as BattleUnit.Status)
		if status == BattleUnit.Status.STUN:
			unit.stun_ticks = 0
			sim._end_stun(unit)
		elif stacks > 0:
			unit.change_status(status as BattleUnit.Status, -stacks)
			sim._emit("status", {"target": unit.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": -stacks,
				"text": unit.status_text()})
	if unit.get_status(BattleUnit.Status.SILENCE) <= 0:
		unit.flags.erase(StatusRules.DARK_SILENCE)
