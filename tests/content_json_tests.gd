extends RefCounted
## The JSON export and import of all content (ContentJson). Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var content: ContentJson
var tree: Dictionary


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	# A library of its own: the test run adds fixtures to the shared one.
	var lib := ContentLibrary.new()
	lib.load_all()
	content = ContentJson.new(lib)
	tree = _copy(content.build_tree())
	_test_complete(lib)
	_test_every_field_comes_back()
	_test_plan()
	_test_mistakes()
	_test_newer_game()
	_test_old_numbers()
	_test_guide()


## The tree after a trip through a file.
func _copy(value: Dictionary) -> Dictionary:
	return JSON.parse_string(ContentJson.to_text(value))


func _find(from: Dictionary, section: String, id: String) -> Dictionary:
	for entry: Dictionary in from[section]:
		if entry["id"] == id:
			return entry
	return {}


func _test_complete(lib: ContentLibrary) -> void:
	var cards := 0
	for section: String in ["heroes", "totems", "spells", "player_cards", "skill_cards", "curses"]:
		cards += tree[section].size()
	t.check(cards == lib.cards.size(), "export holds every card")
	for pair: Array in [["charms", lib.charms], ["relics", lib.relics], ["perks", lib.perks], ["buff_tiles", lib.buff_tiles],
			["skill_combos", lib.combos], ["encounters", lib.encounters], ["hero_classes", lib.hero_classes]]:
		t.check(tree[pair[0]].size() == pair[1].size(), "export holds every entry of %s" % pair[0])


## Decoding what was encoded gives the same again, for every resource.
func _test_every_field_comes_back() -> void:
	var wrong: PackedStringArray = []
	content.errors.clear()
	for pool: Dictionary in content._by_section.values():
		for res: Resource in pool.values():
			var parts: Array[Resource] = [res]
			if res is CardData and res.unit != null:
				parts.append(res.unit)
			for part in parts:
				var type := ContentJson.type_of(part)
				for prop in content.properties(type):
					if prop["name"] in ContentJson.HIDDEN.get(type, []):
						continue
					var before: Variant = content.encode(part.get(prop["name"]), prop, type)
					var made: Variant = content.decode(before, prop, type, part.get(prop["name"]), String(res.id))
					var twin := content.script_of(type).new() as Resource
					twin.set(prop["name"], made)
					if not ContentJson.same(before, content.encode(twin.get(prop["name"]), prop, type)):
						wrong.append("%s.%s" % [res.id, prop["name"]])
	t.check(wrong.is_empty(), "every field survives the trip: %s" % ", ".join(wrong.slice(0, 5)))
	t.check(content.errors.is_empty(), "no errors in exported values: %s" % ", ".join(content.errors.slice(0, 5)))


func _test_plan() -> void:
	t.check(content.plan(tree, _copy(tree)).is_empty() and content.errors.is_empty(), "an untouched file changes nothing")
	var edited := _copy(tree)
	_find(edited, "spells", "fireball")["cost"] = 3
	_find(edited, "spells", "fireball")["_text_per_level"] = ["Burns the moon"]
	_find(edited, "charms", "echo")["window_amount"] = 2.5
	_find(edited, "charms", "echo")["note"] = "Make it glow"
	_find(edited, "heroes", "briarwyn")["unit"]["skills"][1]["status"] = "Burn"
	_find(edited, "heroes", "briarwyn")["merge_skill"]["values"]["seconds"] = 8
	edited["rules"]["mult_same"] = 0.3
	edited["charms"].append({"id": "test_charm", "display_name": "Test", "charge_turns": 0.6, "add": 0.1, "text": "+{add}"})
	edited["relics"] = edited["relics"].slice(1)
	var steps := content.plan(tree, edited)
	var names: Array = steps.map(func(s: Dictionary) -> String: return "%s %s %s" % [s["action"], s["id"], s["field"]])
	names.sort()
	t.check(content.errors.is_empty(), "a good edit has no errors: %s" % ", ".join(content.errors))
	t.check(names == ["add test_charm ", "set  mult_same", "set briarwyn merge_skill.values", "set briarwyn unit.skills", "set echo window_amount", "set fireball cost"],
		"the plan has exactly the edits: %s" % ", ".join(names))
	var remarks := "\n".join(content.remarks)
	t.check(remarks.contains("Make it glow") and remarks.contains("Burns the moon") and remarks.contains("left as it is"),
		"notes, changed texts and missing entries are reported")


func _test_mistakes() -> void:
	var edits: Array[Callable] = [
		func(e: Dictionary) -> void: _find(e, "spells", "fireball")["element"] = "Lava",
		func(e: Dictionary) -> void: _find(e, "spells", "fireball")["cost"] = 12,
		func(e: Dictionary) -> void: _find(e, "spells", "fireball")["cost"] = "two",
		func(e: Dictionary) -> void: _find(e, "spells", "fireball")["price"] = 2,
		func(e: Dictionary) -> void: _find(e, "spells", "fireball")["effects"][0]["type"] = "BoomEffect",
		func(e: Dictionary) -> void: _find(e, "spells", "fireball")["delete"] = true,
		func(e: Dictionary) -> void: _find(e, "heroes", "briarwyn")["unit"]["hero_class"] = "wizard",
		func(e: Dictionary) -> void: _find(e, "heroes", "briarwyn")["unit"]["skills"].pop_back(),
		func(e: Dictionary) -> void: e["charms"].append(e["charms"][0]),
		func(e: Dictionary) -> void: _find(e, "enemies", "slime")["delete"] = true,
	]
	for i in edits.size():
		var edited := _copy(tree)
		edits[i].call(edited)
		content.plan(tree, edited)
		t.check(content.errors.size() == 1, "mistake %d is refused: %s" % [i, ", ".join(content.errors)])


## The game moved on after the export: other changes stay, the same field is a conflict.
func _test_newer_game() -> void:
	var old := _copy(tree)
	_find(old, "charms", "echo")["window_amount"] = 1.5
	var edited := _copy(old)
	_find(edited, "charms", "spark")["add"] = 0.5
	var steps := content.plan(old, edited)
	t.check(steps.size() == 1 and steps[0]["id"] == "spark" and content.errors.is_empty(), "a newer change in the game stays")
	var old_names := old.duplicate(true)
	_find(old_names, "spells", "vine_snare")["element"] = "Nature"
	t.check(content.plan(old_names, old_names.duplicate(true)).is_empty() and content.errors.is_empty(), "a file with the old element names imports")
	_find(edited, "charms", "echo")["window_amount"] = 2.5
	content.plan(old, edited)
	t.check(content.errors.size() == 1, "a field that both sides changed is a conflict")


## A file without "scale" is converted once; the oldest ones (no player skills) from ten times smaller.
func _test_old_numbers() -> void:
	var base := {"spells": [{"id": "fireball", "effects": [{"type": "DamageEffect", "amount": 27.0, "target": "All Enemies"}]}],
		"buff_tiles": [{"id": "pebble_shield", "values": {"block": 50.0}}, {"id": "mana_crystal", "values": {"start": 50.0}}],
		"enemies": [{"id": "slime", "max_hp": 32.0, "crit_chance": 5.0}]}
	var before_division := base.duplicate(true)
	before_division["player_skills"] = []
	for i in 2: # The second time changes nothing.
		ContentJson._convert(base)
		t.check(base["spells"][0]["effects"][0]["amount"] == 54.0 and base["enemies"][0] == {"id": "slime", "max_hp": 64.0, "crit_chance": 5.0}
			and base["buff_tiles"][0]["values"]["block"] == 100.0 and base["buff_tiles"][1]["values"]["start"] == 50.0, "the oldest numbers count for two")
	ContentJson._convert(before_division)
	t.check(before_division["spells"][0]["effects"][0]["amount"] == 5.4 and before_division["enemies"][0]["max_hp"] == 6.0
		and before_division["buff_tiles"][0]["values"]["block"] == 10.0, "numbers from before the division count for a fifth")
	t.check(tree["scale"] == ContentJson.SCALE, "an export tells its scale")


func _test_guide() -> void:
	var guide := ContentGuide.new(content).build("test")
	t.check(guide["mult"]["gains"]["the opposite element (Fire and Water, Earth and Lightning, Light and Dark)"] == "+" + str(content.lib.rules.mult_opposite),
		"the guide shows the numbers of the rules")
	var missing: PackedStringArray = []
	_find_types(tree, guide["fields"], missing)
	t.check(missing.is_empty(), "the guide explains every type: %s" % ", ".join(missing))


func _find_types(value: Variant, known: Dictionary, missing: PackedStringArray) -> void:
	if value is Dictionary:
		if value.get("type") is String and not known.has(value["type"]) and not missing.has(value["type"]):
			missing.append(value["type"])
		value = value.values()
	if value is Array:
		for item: Variant in value:
			_find_types(item, known, missing)
