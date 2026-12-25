extends RefCounted
## The twelve terms: every shown text uses only the words of Terms (no retired word, no "charge",
## no time in seconds),
## and no two cards of a kind have the same effect text, cost and element. Walks all real content.
## Part of tests/run_tests.gd.

const LEVELS := [1, 2, 3, 4]

var t ## The test run: check().


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var lib := ContentLibrary.new()
	lib.load_all()  # Real content only: no test fixtures.
	var texts := _all_texts(lib)
	t.check(texts.size() > 500, "the terms walk reads every content text (%d)" % texts.size())
	var names := _names(lib)
	for entry: Array in texts:
		var shown: String = entry[1].replace("\n", " ").replace("MAGIC damage", "damage")  # MAGIC is a stat, "magic damage" is not.
		for name: String in names:
			shown = shown.replace(name, "")  # Names of cards, skills and abilities are not checked.
		var word := _retired_word(shown)
		t.check(word == "", "%s has the retired word '%s': %s" % [entry[0], word, entry[1]])
	_test_no_duplicate_cards(lib)


## [label, text] for every text the player can see: cards, heroes, skills, perks, relics and more.
func _all_texts(lib: ContentLibrary) -> Array:
	var out: Array = []
	for id: StringName in lib.cards:
		var card: CardData = lib.cards[id]
		for level: int in LEVELS:
			_add(out, "card %s L%d" % [id, level], card.build_description(level))
	for id: StringName in lib.units:
		var unit: UnitData = lib.units[id]
		_add(out, "unit %s" % id, unit.describe())
		if unit.totem:
			for level: int in LEVELS:
				_add(out, "totem %s L%d" % [id, level], unit.describe_totem(level))
		if unit.hero_type != UnitData.HeroType.NONE:
			for index in range(unit.skill_names.size()):
				for level: int in LEVELS:
					_add(out, "hero %s skill %d L%d" % [id, index, level],
						HeroSkill.describe(unit, index, level, 1.0))
			var bond := BondData.of(unit)
			if bond != null:
				_add(out, "bond %s" % id, bond.describe(1.0))
			var fusion := FusionSkillData.of(unit)
			if fusion != null:
				for level: int in LEVELS:
					_add(out, "fusion %s L%d" % [id, level], fusion.describe(unit, level))
		else:
			for level: int in LEVELS:
				_add(out, "ability %s L%d" % [id, level], unit.ability_text(level))
	for id: StringName in lib.perks:
		_add(out, "perk %s" % id, lib.perks[id].build_description())
	for id: StringName in lib.relics:
		_add(out, "relic %s" % id, lib.relics[id].build_description())
	for id: StringName in lib.afflictions:
		_add(out, "affliction %s" % id, lib.afflictions[id].build_description())
	for id: StringName in lib.blessings:
		_add(out, "blessing %s" % id, lib.blessings[id].build_description())
	for id: StringName in lib.buff_tiles:
		_add(out, "tile %s" % id, lib.buff_tiles[id].describe())
	for id: StringName in lib.combos:
		for level: int in LEVELS:
			_add(out, "combo %s L%d" % [id, level], lib.combos[id].build_description(level))
	for id: StringName in lib.bridges:
		for level: int in LEVELS:
			_add(out, "bridge %s L%d" % [id, level], lib.bridges[id].build_description(level))
	for id: StringName in lib.charms:
		_add(out, "charm %s" % id, lib.charms[id].build_description())
	for id: StringName in lib.recipes:
		_add(out, "recipe %s" % id, lib.recipes[id].text)
	for id: StringName in lib.boss_rules:
		for act in range(1, 4):
			_add(out, "boss rule %s act %d" % [id, act], lib.boss_rules[id].text(act))
	for id: StringName in lib.player_skills:
		for level: int in LEVELS:
			_add(out, "player skill %s L%d" % [id, level], lib.player_skills[id].build_description(level))
	return out


## Every display name in the content, longest first (they are removed before the word check).
func _names(lib: ContentLibrary) -> Array[String]:
	var out: Array[String] = []
	for card: CardData in lib.cards.values():
		out.append(card.display_name)
	for unit: UnitData in lib.units.values():
		out.append(unit.display_name)
		out.append(unit.ability_name)
		out.append_array(Array(unit.skill_names))
	for group: Dictionary in [lib.perks, lib.relics, lib.afflictions, lib.blessings, lib.buff_tiles,
			lib.combos, lib.bridges, lib.charms, lib.recipes, lib.boss_rules, lib.player_skills]:
		for item: Resource in group.values():
			out.append(str(item.get("display_name")))
	out.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	return out


func _add(out: Array, label: String, text: String) -> void:
	if text != "":
		out.append([label, text])


## The first retired word in the text (whole word, any case), or "".
func _retired_word(text: String) -> String:
	for word: String in Terms.RETIRED + ["charge", "seconds", "per second", "every second", "each second", "a moment", "short time",
			"times per turn"]:
		var rx := RegEx.create_from_string("(?i)\\b%s\\b" % word)
		if rx.search(text) != null:
			return word
	return ""


func _test_no_duplicate_cards(lib: ContentLibrary) -> void:
	var seen := {}
	for id: StringName in lib.cards:
		var card: CardData = lib.cards[id]
		if card.unit != null:
			continue  # Heroes are told by their skills, not by a card text.
		var text := card.build_description(1)
		if text == "":
			continue
		var key := "%d|%d|%d|%s" % [card.kind, card.cost, card.element, text]
		if seen.has(key):
			t.check(false, "%s and %s have the same effect text, cost and element: %s" % [seen[key], id, text])
		else:
			seen[key] = id
	t.check(seen.size() > 100, "the duplicate check looks at every card text (%d)" % seen.size())
