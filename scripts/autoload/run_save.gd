class_name RunSave
extends RefCounted
## Autosave of the running run: one checkpoint per screen, written before the screen opens.
## Every script variable of RunState (and of the script objects it holds) is saved by reflection.
## Values are tagged, so types survive JSON: {"i": int}, {"n": StringName}, {"v": Vector2i},
## {"a": Array, "t": element type}, {"d": [[key, value]]}, {"p": PackedStringArray},
## {"r": resource path}, {"m": paths of the two halves of a merged spell}, {"e": paths of the parts of a composed encounter}, {"o": index in "objects"}, {"g": rng seed and state}.

const VERSION := 3
## Saves of version 1 come from before all HP and damage became ten times as big.
const OLD_HP_FACTOR := 10
## Saves before version 3 keep damage, healing and block five times as big (the fight log).
const OLD_SCALE := 5
## Points per HP back then, for saves that keep the Player's HP in points.
const OLD_POINTS_PER_HP := 7
## Screens that start from a checkpoint; "rest" and "well" only come from old saves and open the map.
const SCREENS: Array[String] = ["map", "battle", "rewards", "shop", "rest", "well", "reward"]
## Script variables that are not saved: computed, static, or set again on load.
const SKIP: Array[String] = ["skills", "_next_uid", "rules", "owns_save", "_granted", "new_unlocks", "_fight_sim"]

## Tests point this somewhere else.
static var file_path: String = "user://run.json"
## Only runs saved here count for the final boss rotation, so tests never change it.
static var game_path: String = "user://run.json"
## Encoding: objects seen so far (instance -> index) and their entries.
static var _ids: Dictionary = {}
static var _entries: Array = []
## Decoding: the created objects, and whether the content turned out to be broken.
static var _objects: Array = []
static var _broken: bool = false
## Stands for something that left the game (a data file that is gone): dropped from the save.
static var _gone: RefCounted = RefCounted.new()


## A save with the right version and shape exists. Cheap and silent.
static func has_run() -> bool:
	return not _read().is_empty()


## {"class_name", "place", "floor"} of the saved run, {} without one.
static func summary() -> Dictionary:
	var data := _read()
	if data.is_empty():
		return {}
	var info: Dictionary = data["summary"]
	return {
		"class_name": str(info.get("class_name", "")),
		"place": str(info.get("place", "")),
		"floor": int(str(info.get("floor", 0))),
	}


## Final boss id of the saved run, &"" without a run or in an old save.
static func saved_boss() -> StringName:
	var data := _read()
	if data.is_empty():
		return &""
	var saved: Variant = data["state"].get("final_boss_id")
	return StringName(str(saved.get("n", ""))) if saved is Dictionary else &""


## Saves the run as it is right before `screen` opens.
static func checkpoint(screen: String) -> void:
	if not RunState.active or screen not in SCREENS:
		return
	_ids = {}
	_entries = []
	var state := _encode_fields(RunState)
	var text := JSON.stringify({
		"version": VERSION,
		"screen": screen,
		"summary": {
			"class_name": RunState.player_class.display_name,
			"place": RunState.act_name(),
			"floor": RunState.floor_number(),
		},
		"state": state,
		"objects": _entries,
	}, "", false, true)
	_ids = {}
	_entries = []
	# Written next to the save and then renamed, so a crash never ruins the old one.
	var temp := file_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_error("Could not write the run save: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(_to_ascii(text))
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temp, file_path)
	if error != OK:
		push_error("Could not write the run save: %s" % error_string(error))
		return
	RunState.owns_save = true
	if RunState.tracks_bosses():
		SaveManager.assign_boss(RunState.final_boss_id)


## Loads the saved run into RunState and returns the screen to open. "" if that failed;
## then the save is deleted and RunState is inactive.
static func resume() -> String:
	var data := _read()
	_reset()
	if not data.is_empty() and _load(data):
		RunState.rules = CardDB.rules
		RunState.owns_save = true
		_lower_player_hp()
		var won_now := RunState.settle_worlds() # Before the boss is placed.
		RunState.ensure_final_boss() # Old saves have none.
		RunState.ensure_player_skills()
		RunState.settle_class()
		var rerouted := RunState.settle_route() # A map from older rules.
		RunState.ensure_bans() # Old saves have none.
		RunState.settle_slots()
		if not RunState.chooses_cards:
			LevelChoice.grant_old_cards(RunState.heroes() + RunState.fallen, CardDB.library)
			RunState.chooses_cards = true
		var screen: String = data["screen"]
		if rerouted or screen in ["rest", "well"]:
			screen = "map"
		# A won fight's rewards come before its shop, also in saves from before they had a screen.
		if screen in ["shop", "reward"] and not RunState.rewards_done \
				and RunState.map[RunState.current_node].is_battle():
			screen = "rewards"
		RunMap.ensure_openings(RunState, screen == "battle") # Old saves have none.
		if won_now:
			checkpoint(screen) # At once, so the win is paid only once.
		RunState.changed.emit()
		return screen
	_reset()
	clear()
	RunState.changed.emit()
	return ""


static func clear() -> void:
	for path: String in [file_path, file_path + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


## The parsed save, or {} if there is none or it is unusable.
static func _read() -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var bytes := FileAccess.get_file_as_bytes(file_path)
	# The file is pure ASCII; anything else would make the string conversion complain.
	for byte in bytes:
		if byte == 0 or byte > 127:
			return {}
	var json := JSON.new()
	if json.parse(bytes.get_string_from_ascii()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var version: Variant = data.get("version")
	var screen: Variant = data.get("screen")
	if not version is float or version not in [1.0, 2.0, float(VERSION)] or not screen is String or screen not in SCREENS:
		return {}
	if not data.get("summary") is Dictionary or not data.get("state") is Dictionary or not data.get("objects") is Array:
		return {}
	if version == 1.0:
		_raise_hp(data["state"])
	if version < 3.0:
		_lower_fight_log(data["state"])
	return data


## Saves from before the Player had about 100 HP count in fight points.
static func _lower_player_hp() -> void:
	if RunState.max_hp > 200:
		RunState.hp = ceili(float(RunState.hp) / OLD_POINTS_PER_HP)
		RunState.max_hp = ceili(float(RunState.max_hp) / OLD_POINTS_PER_HP)


## The only HP a run keeps is yours; heroes keep theirs as a share.
static func _raise_hp(state: Dictionary) -> void:
	for key: String in ["hp", "max_hp"]:
		var saved: Variant = state.get(key)
		if saved is Dictionary and saved.get("i") is String:
			saved["i"] = str((saved["i"] as String).to_int() * OLD_HP_FACTOR)


static func _lower_fight_log(state: Dictionary) -> void:
	var saved: Variant = state.get("fight_log")
	if not saved is Dictionary or not saved.get("p") is Array:
		return
	saved["p"] = saved["p"].map(func(text: Variant) -> String: return _lower_fight(str(text)))


static func _lower_fight(text: String) -> String:
	var fight := RunLog.unpack(text)
	if fight.is_empty():
		return text
	fight["biggest"] = roundi(float(fight["biggest"]) / OLD_SCALE)
	for unit: Dictionary in fight["units"]:
		for key: String in ["taken", "blocked", "shield", "healing", "damage"]:
			unit[key] = roundi(float(unit[key]) / OLD_SCALE)
	for source: Array in fight["sources"]:
		for type: String in source[4]:
			source[4][type] = roundi(float(source[4][type]) / OLD_SCALE)
		for i: int in [5, 6]: # Healing and shield.
			source[i] = roundi(float(source[i]) / OLD_SCALE)
	return RunLog.pack(fight)


static func _to_ascii(text: String) -> String:
	var parts := PackedStringArray()
	var start := 0
	for i in text.length():
		var code := text.unicode_at(i)
		if code < 128:
			continue
		parts.append(text.substr(start, i - start))
		if code > 0xFFFF:
			code -= 0x10000
			parts.append("\\u%04x\\u%04x" % [0xD800 + (code >> 10), 0xDC00 + (code & 0x3FF)])
		else:
			parts.append("\\u%04x" % code)
		start = i + 1
	parts.append(text.substr(start))
	return "".join(parts)


## Every run field back to its default: an inactive run.
static func _reset() -> void:
	var fresh: Node = (RunState.get_script() as GDScript).new()
	for property in _fields(fresh):
		RunState.set(property["name"], fresh.get(property["name"]))
	RunState.rules = CardDB.rules
	RunState.owns_save = false
	RunState._fight_sim = null
	fresh.free()


static func _fields(object: Object) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for property: Dictionary in (object.get_script() as Script).get_script_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["name"] not in SKIP:
			list.append(property)
	return list


# ---------------------------------------------------------------- encoding

static func _encode_fields(object: Object) -> Dictionary:
	var out := {}
	for property in _fields(object):
		out[property["name"]] = _encode(object.get(property["name"]))
	return out


static func _encode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_FLOAT, TYPE_STRING:
			return value
		TYPE_INT:
			return {"i": str(value)}
		TYPE_STRING_NAME:
			return {"n": String(value)}
		TYPE_VECTOR2I:
			return {"v": [value.x, value.y]}
		TYPE_PACKED_STRING_ARRAY:
			return {"p": Array(value)}
		TYPE_ARRAY:
			var list: Array = value
			var out := {"a": list.map(_encode)}
			if list.is_typed():
				var script: Script = list.get_typed_script()
				out["t"] = [list.get_typed_builtin(), String(list.get_typed_class_name()), script.resource_path if script else ""]
			return out
		TYPE_DICTIONARY:
			var pairs: Array = []
			for key: Variant in value:
				pairs.append([_encode(key), _encode(value[key])])
			return {"d": pairs}
		TYPE_OBJECT:
			return _encode_object(value)
	push_error("RunSave can't save a %s" % type_string(typeof(value)))
	return null


static func _encode_object(object: Object) -> Variant:
	if object == null:
		return null
	if object is RandomNumberGenerator:
		return {"g": [str(object.seed), str(object.state)]}
	if object is Resource and object.resource_path != "":
		return {"r": object.resource_path}
	if object is EncounterData and not object.parts.is_empty():
		return {"e": object.parts.map(func(part: EncounterData) -> String: return part.resource_path),
			"mobs": object.with_mobs}
	if object is CardData and object.is_merged_spell():
		return {"m": object.halves.map(func(half: CardData) -> String: return half.resource_path),
			"detonate": String(object.id).ends_with("!")}
	var script := object.get_script() as Script
	if script == null or not object is RefCounted or object is Resource:
		push_error("RunSave can't save this object: %s" % object)
		return null
	if not _ids.has(object):
		var index := _entries.size()
		var entry := {"s": script.resource_path}
		_ids[object] = index
		_entries.append(entry) # Before the fields, so cycles end here.
		entry["f"] = _encode_fields(object)
	return {"o": _ids[object]}


# ---------------------------------------------------------------- decoding

static func _load(data: Dictionary) -> bool:
	_broken = false
	_objects = []
	var entries: Array = data["objects"]
	# All objects first, so references between them resolve to the same instance.
	for entry: Variant in entries:
		var object: Object = null
		if entry is Dictionary and entry.get("f") is Dictionary and str(entry.get("s")).begins_with("res://scripts/") \
				and ResourceLoader.exists(str(entry["s"])):
			var script := load(str(entry["s"])) as GDScript
			if script != null:
				object = script.new()
		if object == null:
			return false
		_objects.append(object)
	# Cards whose data is gone, before anything can refer to them.
	for i in entries.size():
		if _objects[i] is CardInstance and _is_gone(entries[i]["f"].get("data")):
			_objects[i] = _gone
	for i in entries.size():
		if is_same(_objects[i], _gone):
			continue
		var fields: Dictionary = entries[i]["f"]
		if fields.has("unlimited"): # The name before cards lost their number of uses.
			fields["own_card"] = fields["unlimited"]
		_decode_fields(_objects[i], fields)
	_decode_fields(RunState, data["state"])
	if data["state"].has("spent"): # Cards without uses left; they belong to the deck again.
		RunState.deck.append_array(_decode(data["state"]["spent"]))
	var highest := 0
	for object: Object in _objects:
		if object is CardInstance:
			highest = maxi(highest, object.uid)
	CardInstance._next_uid = maxi(CardInstance._next_uid, highest + 1)
	_objects = []
	return not _broken and RunState.active and RunState.player_class != null and RunState.you != null \
			and RunState.current_node >= (-1 if data["screen"] == "map" else 0) and RunState.current_node < RunState.map.size() \
			and not RunState.map.is_empty()


## Fields missing from the save keep their default; unknown ones are ignored.
static func _decode_fields(object: Object, saved: Dictionary) -> void:
	for property in _fields(object):
		var name: String = property["name"]
		if not saved.has(name):
			continue
		var value: Variant = _decode(saved[name])
		if is_same(value, _gone):
			continue
		var wanted: int = property["type"]
		var fits := wanted == TYPE_NIL or typeof(value) == wanted or (wanted == TYPE_OBJECT and value == null)
		if fits and wanted == TYPE_ARRAY:
			fits = (object.get(name) as Array).is_same_typed(value)
		if fits:
			object.set(name, value)
		else:
			_broken = true


static func _decode(value: Variant) -> Variant:
	if not value is Dictionary:
		if value is Array:
			_broken = true
			return null
		return value
	var tagged: Dictionary = value
	if tagged.get("i") is String:
		return (tagged["i"] as String).to_int()
	if tagged.get("n") is String:
		return StringName(tagged["n"])
	if _is_pair(tagged.get("v")) and tagged["v"][0] is float and tagged["v"][1] is float:
		return Vector2i(int(tagged["v"][0]), int(tagged["v"][1]))
	if tagged.get("p") is Array and tagged["p"].all(func(s: Variant) -> bool: return s is String):
		return PackedStringArray(tagged["p"])
	if tagged.get("a") is Array:
		return _decode_array(tagged["a"], tagged.get("t"))
	if tagged.get("d") is Array:
		var out := {}
		for pair: Variant in tagged["d"]:
			if not _is_pair(pair):
				_broken = true
				continue
			var key: Variant = _decode(pair[0])
			var entry: Variant = _decode(pair[1])
			if not is_same(key, _gone) and not is_same(entry, _gone):
				out[key] = entry
			elif key is String and key in ["card", "relic"]: # A waiting level up or blessing of it goes whole.
				return _gone
		return out
	if tagged.get("o") is float and tagged["o"] >= 0 and tagged["o"] < _objects.size():
		return _objects[int(tagged["o"])]
	if tagged.get("r") is String:
		var path: String = tagged["r"]
		if path.begins_with("res://") and ResourceLoader.exists(path):
			return load(path)
	if _is_gone(tagged):
		return _gone
	if tagged.get("e") is Array:
		var parts: Array[EncounterData] = []
		for path: Variant in tagged["e"]:
			var part: Variant = _decode({"r": path})
			if part is EncounterData:
				parts.append(part)
		return _gone if parts.is_empty() else EternalSquad.compose(parts, tagged.get("mobs") == true)
	if _is_pair(tagged.get("m")):
		var halves: Array = tagged["m"].map(func(path: Variant) -> CardData: return _decode({"r": path}) as CardData)
		if not halves.has(null):
			return CardData.merge_of(halves[0], halves[1], tagged.get("detonate") == true)
	if _is_pair(tagged.get("g")) and tagged["g"][0] is String and tagged["g"][1] is String:
		var rng := RandomNumberGenerator.new()
		rng.seed = (tagged["g"][0] as String).to_int()
		rng.state = (tagged["g"][1] as String).to_int() # After the seed, which resets it.
		return rng
	_broken = true
	return null


static func _is_pair(value: Variant) -> bool:
	return value is Array and value.size() == 2


## True for a saved data file that left the game, or a merged spell with such a half.
static func _is_gone(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var paths: Array = value["m"] if _is_pair(value.get("m")) else [value.get("r")]
	return paths.any(func(path: Variant) -> bool:
		return path is String and path.begins_with("res://data/") and not ResourceLoader.exists(path))


static func _decode_array(items: Array, type: Variant) -> Array:
	var values: Array = items.map(_decode).filter(func(v: Variant) -> bool: return not is_same(v, _gone))
	if type == null:
		return values
	if not type is Array or type.size() != 3 or not type[0] is float or not type[1] is String or not type[2] is String:
		_broken = true
		return []
	var builtin := int(type[0])
	var script: Script = null
	if type[2] != "":
		if str(type[2]).begins_with("res://") and ResourceLoader.exists(type[2]):
			script = load(type[2]) as Script
		if script == null:
			_broken = true
			return []
	var native := StringName(type[1])
	if builtin <= TYPE_NIL or builtin >= TYPE_MAX or (builtin == TYPE_OBJECT) != (native != &"") \
			or (script != null and builtin != TYPE_OBJECT):
		_broken = true
		return []
	var out := Array([], builtin, native, script)
	for item: Variant in values:
		var fits := typeof(item) == builtin
		if builtin == TYPE_OBJECT:
			fits = item == null or (typeof(item) == TYPE_OBJECT and item.is_class(native) and (script == null or is_instance_of(item, script)))
		if fits:
			out.append(item)
		else:
			_broken = true
	return out
