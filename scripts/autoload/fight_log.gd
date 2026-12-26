class_name FightLog
extends RefCounted
## A small log on disk of the last fights, to look up what killed a hero. Kept after the run ends,
## not part of the run save. Fed by BattleSim.recorder with every batch of events.
## A fight is {time, seed, world, floor, encounter, won (null while it runs), david: {hp, max_hp},
## board: [[hero, level, "x,y"]], relics, turns: [{turn, hits: [[target, source, cause, amount, hp, basic]]}],
## deaths: [{turn, who, by, cause}]}.

const DEFAULT_PATH := "user://fights.json"
const KEEP := 10
const KEYS: Array[String] = ["time", "seed", "world", "floor", "encounter", "won", "david", "board", "relics",
	"turns", "deaths"]
## Cause of a hit by a basic attack.
const ATTACK := "attack"

## Tests point this somewhere else.
static var file_path: String = DEFAULT_PATH


## Starts the entry of the fight `sim` of the current run. Call before sim.start().
## Headless runs (tests, bots) never write the real file.
static func watch(sim: BattleSim) -> void:
	if file_path == DEFAULT_PATH and DisplayServer.get_name() == "headless":
		return
	var board: Array = []
	for cell: Vector2i in RunState.board:
		var card: CardInstance = RunState.board[cell]
		board.append([card.data.unit.display_name, card.level, "%d,%d" % [cell.x, cell.y]])
	var relics: Array = []
	for relic in RunState.relics:
		relics.append(relic.display_name)
	var encounter := RunState.current_encounter() if RunState.current_node < RunState.map.size() else null
	var fight := {"time": Time.get_datetime_string_from_system(false, true), "seed": sim.rng.seed,
		"world": RunState.act, "floor": RunState.floor_number(),
		"encounter": encounter.display_name if encounter != null else "", "won": null,
		"david": {"hp": RunState.hp, "max_hp": RunState.max_hp}, "board": board, "relics": relics,
		"turns": [], "deaths": []}
	# Only a weak reference to the sim: it holds the callable, so a strong one would be a cycle.
	# `state` is what the recorder remembers between batches.
	sim.recorder = _record.bind(weakref(sim), fight, {"turn": 1, "skills": {}, "blows": {}})


## The logged fights, oldest first. Empty without a file or with a broken one.
static func fights() -> Array:
	if not FileAccess.file_exists(file_path):
		return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Array:
		return []
	return (json.data as Array).filter(func(fight: Variant) -> bool:
		return fight is Dictionary and fight.has_all(KEYS) and fight["turns"] is Array and fight["deaths"] is Array
	).map(_whole)


## The newest fight with only its last `turns` turns, {} without one. For the F1 notes.
static func last_fight(turns: int = 2) -> Dictionary:
	var all := fights()
	if all.is_empty():
		return {}
	var fight: Dictionary = all.back()
	fight["turns"] = (fight["turns"] as Array).slice(-turns)
	return fight


static func _record(events: Array, sim_ref: WeakRef, fight: Dictionary, state: Dictionary) -> void:
	var sim := sim_ref.get_ref() as BattleSim
	if sim == null or sim.get(&"forecasting"): # A dry run of the turn (TurnForecast) never happened.
		return
	var write := false
	for event: Dictionary in events:
		match event["type"]:
			"turn_start":
				state["turn"] = event["turn"]
			"ability", "boss_skill":
				state["skills"][event["unit"]] = event["name"]
			"damage":
				var source := sim.find_unit(event["source"])
				var basic: bool = event.get("basic", false)
				var cause: String = ATTACK if basic else state["skills"].get(event["source"], "")
				_hit(sim, fight, state, event, source.display_name if source != null else "", cause, basic)
			"lose_hp":
				# "Skipped" is the sum of what skip_to_end() already ran turn by turn.
				if event["cause"] != "Skipped":
					_hit(sim, fight, state, event, "", event["cause"], false)
			"died":
				var unit := sim.find_unit(event["unit"])
				if _is_yours(unit):
					var blow: Array = state["blows"].get(unit.id, ["", ""])
					_death(fight, state, unit.display_name, event.get("by", blow[0]), event.get("cause", blow[1]))
					write = true
			"battle_end":
				fight["won"] = event["winner"] == "player" and event["player_hp"] > 0
				var you := sim.commander
				if event["player_hp"] <= 0 and not fight["deaths"].any(func(death: Dictionary) -> bool:
						return death["who"] == you.display_name):
					var blow: Array = state["blows"].get(you.id, ["", ""])
					if sim.lost_to_world_end:
						blow = ["", "WISPHALO"]
					_death(fight, state, you.display_name, blow[0], blow[1])
				write = true
	if write:
		_save(fight)


static func _is_yours(unit: BattleUnit) -> bool:
	if unit == null:
		return false
	return unit.is_commander or (unit.team == BattleSim.Team.PLAYER and unit.card != null
		and not unit.summoned and not unit.companion and not unit.is_totem())


static func _hit(sim: BattleSim, fight: Dictionary, state: Dictionary, event: Dictionary, source: String,
		cause: String, basic: bool) -> void:
	var target := sim.find_unit(event["target"])
	if not _is_yours(target) or event["amount"] <= 0:
		return
	var turns: Array = fight["turns"]
	if turns.is_empty() or turns.back()["turn"] != state["turn"]:
		turns.append({"turn": state["turn"], "hits": []})
	turns.back()["hits"].append([target.display_name, source, cause, event["amount"], event["hp"], basic])
	state["blows"][target.id] = [source, cause]


static func _death(fight: Dictionary, state: Dictionary, who: String, by: String, cause: String) -> void:
	fight["deaths"].append({"turn": state["turn"], "who": who, "by": by, "cause": cause})


## Writes `fight` as the newest entry. It takes the place of its own older copy and of a fight that
## never ended with the same seed (the one a resumed run plays again).
static func _save(fight: Dictionary) -> void:
	var all := fights().filter(func(old: Dictionary) -> bool:
		var same: bool = old["seed"] == fight["seed"] and old["world"] == fight["world"] and old["floor"] == fight["floor"]
		return not (same and (old["won"] == null or old["time"] == fight["time"])))
	all.append(fight)
	all = all.slice(-KEEP)
	# Written next to the log and then renamed, so a crash never ruins the old one.
	var temp := file_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the fight log: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(all, "", false))
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp, file_path)
	if error != OK:
		push_warning("Could not write the fight log: %s" % error_string(error))


## JSON reads every number as float.
static func _whole(value: Variant) -> Variant:
	if value is float:
		return int(value) if value == floorf(value) else value
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = _whole(value[key])
		return out
	return value
