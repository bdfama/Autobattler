class_name HeroLoss
extends RefCounted
## What your side loses in the turn being planned (TurnForecast), for the screen: worked out again only when
## something of the fight changed, and turned into the tag over a hero, the faces in the enemy list and the
## "This turn" list of the details.

var data: Dictionary = {} ## TurnForecast.of(), {} while the turn runs.
var _cache: Dictionary = {}
var _key: int = 0


## `planning` false empties `data` but keeps what was worked out.
func update(sim: BattleSim, planning: bool) -> void:
	if not planning or sim.finished:
		data = {}
		return
	var key := _state(sim)
	if key != _key:
		_key = key
		_cache = TurnForecast.of(sim)
	data = _cache


func of(unit_id: String) -> Dictionary:
	return data.get(unit_id, {})


## Ids of who the enemy takes HP from, the one it takes most from first.
func hit_by(enemy_id: String) -> Array[String]:
	var damage := {}
	for id: String in data:
		for source: Dictionary in data[id]["sources"]:
			if source["unit"] == enemy_id:
				damage[id] = damage.get(id, 0) + source["damage"]
	var ids: Array[String] = []
	ids.assign(damage.keys())
	ids.sort_custom(func(a: String, b: String) -> bool: return damage[a] > damage[b])
	return ids


## The one tag over a unit of yours: what it loses, or that it falls. With nothing to lose, the shield of
## the skills Block stops (`incoming` of EnemyPlans.skills_on) or "!" for a skill that takes no HP.
static func tag_of(entry: Dictionary, incoming: Dictionary) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	if entry.get("falls", false):
		parts.append({"icon": "boss", "text": _fall_text(entry["sources"]), "color": Color.WHITE, "alarm": true})
	elif entry.get("total", 0) > 0:
		parts.append({"icon": _icon_of(entry["sources"]), "text": "-%s" % UiKit.number(entry["total"]), "color": IntentTag.DANGER})
	elif not incoming.is_empty():
		var quiet := incoming.duplicate()
		if quiet["damage"] > 0: # Shield or DEFENSE takes it all.
			quiet["stopped"] = quiet["count"]
		parts = IntentTag.of_incoming(quiet)
	return parts


## "Falls", with the skill that takes at least half of what it loses: one big blow has a name.
static func _fall_text(sources: Array) -> String:
	var total := 0
	var big := {}
	for source: Dictionary in sources:
		total += source["damage"]
		if big.is_empty() or source["damage"] > big["damage"]:
			big = source
	if big.is_empty() or big["kind"] != &"skill" or big["name"] == "" or big["damage"] * 2 < total:
		return "Falls"
	return "Falls: %s" % big["name"]


## The list of the details: one line per source, then the sum.
static func list_of(entry: Dictionary, sim_names: Dictionary, in_points: int = -1) -> Control:
	var box := VBoxContainer.new()
	box.name = "ThisTurn"
	box.add_theme_constant_override("separation", 0)
	box.add_child(UiKit.heading("This turn", 17, UiKit.GOLD))
	for source: Dictionary in entry["sources"]:
		var who: String = sim_names.get(source["unit"], "")
		var words: String = source["name"] if who == "" else "%s: %s" % [who, source["name"]]
		if source["hits"] > 1:
			words += " x%d" % source["hits"]
		var line := UiKit.label("%s, %s" % [words, UiKit.number(_shown(source["damage"], in_points))], 15, UiKit.INK)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 150
		box.add_child(line)
	var total := UiKit.label("Falls this turn" if entry["falls"] else "Loses %s HP" % UiKit.number(_shown(entry["total"], in_points)),
		15, IntentTag.DANGER)
	total.name = "Total"
	box.add_child(total)
	return box


## `in_points` >= 0: David's HP in sim points, shown in his own HP.
static func _shown(amount: int, in_points: int) -> int:
	if in_points < 0:
		return amount
	return maxi(PlayerHp.to_hp(in_points) - PlayerHp.to_hp(maxi(in_points - amount, 0)), 1)


static func _icon_of(sources: Array) -> String:
	for kind: StringName in [&"skill", &"attack"]:
		if sources.any(func(source: Dictionary) -> bool: return source["kind"] == kind):
			return "skill" if kind == &"skill" else "sword"
	match sources[0]["name"]:
		"Burn":
			return "status/fire"
		"Poison":
			return "status/poison"
	return "skill"


static func _state(sim: BattleSim) -> int:
	var state: Array = [sim.get_instance_id(), sim.turn, sim.tick, sim.command_log.size(), sim.mult.value()]
	var all: Array[BattleUnit] = sim.units.duplicate()
	all.append(sim.commander)
	for unit in all:
		state.append([unit.id, unit.hp, unit.max_hp, unit.block, unit.shield, unit.mana, unit.stun_ticks, unit.cell,
			unit.attack, unit.strength_total(), UnitToken.badges_of(unit)])
	return hash(state)
