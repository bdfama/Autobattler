class_name ContentGuide
extends RefCounted
## The guide next to the content JSON: how the game works (docs/content_guide.json, with the
## numbers of GameRules filled in), how to edit the file, and every field with its type, default,
## allowed values and the comment from the code.

const TEXTS := "res://docs/content_guide.json"
const STATUS_AND_BUFF := "status and buff only exist in slots that use them."

var _content: ContentJson


func _init(content: ContentJson) -> void:
	_content = content


func build(commit: String) -> Dictionary:
	var guide := {"_about": {"game": "WispHalo", "what": "Explains the game and the fields of wisphalo_content.json.", "commit": commit},
		"how_to_edit": _how_to_edit()}
	var texts: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEXTS))
	guide.merge(_fill(texts, _numbers()))
	guide["hero_skill_slots"] = _slots()
	guide["sections"] = _sections()
	guide["fields"] = _all_fields()
	return guide


func _numbers() -> Dictionary:
	var numbers := {}
	for prop in _content.properties("GameRules"):
		var value: Variant = _content.lib.rules.get(prop["name"])
		if value is int or value is float:
			numbers[prop["name"]] = str(value).trim_suffix(".0")
	return numbers


## {{name}} stays {name}.
static func _fill(value: Variant, numbers: Dictionary) -> Variant:
	if value is Dictionary:
		var result := {}
		for key: String in value:
			result[key] = _fill(value[key], numbers)
		return result
	if value is Array:
		return value.map(func(item: Variant) -> Variant: return _fill(item, numbers))
	return value.format(numbers).replace("{{", "{").replace("}}", "}") if value is String else value


func _how_to_edit() -> Dictionary:
	return {
		"change": "Change the value of a field in wisphalo_content.json. Keep the ids: they tell which entry it is. The fields and their allowed values are under \"fields\" below.",
		"free_to_edit": "Names, texts, all numbers, rarity, element, cost, effects, statuses, buffs, decks, encounters and everything under rules.",
		"needs_code": "What a hero skill slot does, a new \"rule\" name, a new kind of effect, a merge_skill for a hero without one, and what an existing rule does. Write it as a \"note\".",
		"note": "Add \"note\": \"what you want\" to any entry (or at the top of the file) for wishes in your own words. Notes are read by Claude and are not put in the game.",
		"read_only": "Fields that start with _ are written by the game, for example _text. Changing them does nothing by itself: change the numbers they come from, or write a note.",
		"left_out_fields": "A field that is not shown has its default value. Add it to use it. Taking an optional field out puts the default back.",
		"add": "Add an object with a new id (small letters, digits and _) to the section. Copy a similar entry and change it. \"art\" is optional, it gets a placeholder. A new hero needs a unit with hero_class, hero_type and all 16 skills.",
		"remove": "Heroes, spells, skill cards, player cards and curses: set \"shelved\": true, and the card is no longer offered. Other entries: add \"delete\": true. An entry that is only missing from the file stays in the game, so half a file is safe.",
		"objects_in_lists": "Effects are objects with a \"type\". The types and their fields are under \"fields\". The order of effects is the order they happen in.",
		"ids": "Fields like hero_class, curse, starting_deck and the unit of an enemy in an encounter hold the id of another entry.",
		"give_back": "Send the whole edited file back. Claude compares it with the file you got, shows the list of changes, checks them and puts them in the game.",
	}


func _slots() -> Dictionary:
	var slots: Array = []
	for i in HeroSkill.TEMPLATES.size():
		var slot := {"slot": i, "level": ContentJson.skill_level(i), "has_status": ContentJson.uses_status(i), "has_buff": ContentJson.uses_buff(i)}
		slot["power"] = HeroSkill.TEMPLATES[i]
		slots.append(slot)
	var buffs := {}
	for buff: int in HeroSkill.BUFF_NAMES:
		buffs[String(HeroSkill.Buff.find_key(buff)).capitalize()] = "+%d%s %s %s, %d turns" % [HeroSkill.BUFF_AMOUNTS[buff], "%" if buff == HeroSkill.Buff.CRIT else "", HeroSkill.BUFF_NAMES[buff], "per level" if buff == HeroSkill.Buff.STRENGTH else "at level 1", HeroSkill.BUFF_TURNS]
	return {
		"what": "The 16 skill slots of the hero units, used by the heroes that lend Gwyn their skills (David's heroes have their own moves, not in this file). The numbers are fixed in the code, so write a note to change them. " + STATUS_AND_BUFF,
		"power": "damage and heal are times the skill power of the hero, shield is Block (skills stopped). status is turns, dot the strength of Burn. mana goes to the others. sap = turns of Weak. trigger = always sets off the mark, amplify = at full strength. area = uses area_reach of the class.",
		"slots": slots, "buffs": buffs,
	}


func _sections() -> Dictionary:
	var result := {}
	for section in ContentJson.SECTIONS:
		result[section["name"]] = "List of %s, see fields" % section["type"]
	result["heroes"] = "List of CardData, each with a unit (UnitData, plus its 16 skills), and merge_skill (FusionSkillData)"
	result[ContentJson.RULES] = "One object with all general numbers of the game (GameRules)"
	return result


func _all_fields() -> Dictionary:
	var types: Array[String] = ["CardData", "UnitData", "FusionSkillData"]
	for section in ContentJson.SECTIONS:
		if not types.has(section["type"]):
			types.append(section["type"])
	types.append("GameRules")
	# Grows while it runs: the objects that the fields hold.
	var result := {}
	while not types.is_empty():
		var type: String = types.pop_front()
		if result.has(type):
			continue
		result[type] = _type_fields(type)
		for prop in _content.properties(type):
			var inner := ContentJson.object_type(prop)
			if inner != "" and _content.is_type(inner, inner):
				types.append_array(_content.types_of(inner))
	return result


func _type_fields(type: String) -> Dictionary:
	var script := _content.script_of(type)
	var comments := _comments(script)
	var result := {}
	var about: String = comments.get("", "")
	if about != "":
		result["_about"] = about
	for prop in _content.properties(type):
		var field: String = prop["name"]
		if field in ContentJson.HIDDEN.get(type, []):
			continue
		var info := {"type": _type_name(prop, type)}
		var names := ContentJson.enum_of(prop, type)
		if not names.is_empty():
			info["allowed"] = names.keys()
		elif prop["hint"] == PROPERTY_HINT_RANGE:
			var limits := String(prop["hint_string"]).split(",")
			info["allowed"] = "%s to %s" % [limits[0].trim_suffix(".0"), limits[1].trim_suffix(".0")]
		if type != "GameRules":
			info["default"] = _content.encode(_content.default_of(type).get(field), prop, type)
		if type == "UnitData" and field in ContentJson.FROM_CLASS:
			info["note"] = "Enemies only. Heroes get it from their hero_class."
		if comments.has(field):
			info["about"] = comments[field]
		result[field] = info
	return result


func _type_name(prop: Dictionary, type: String) -> String:
	var inner := ContentJson.object_type(prop)
	if inner != "":
		var what := "path of a %s (res://...)" % inner
		var section_names := ContentJson.SECTIONS.filter(func(s: Dictionary) -> bool: return s["type"] == inner) \
			.map(func(s: Dictionary) -> String: return s["name"])
		if type == "PlayerClassData" and inner == "RelicData":
			what = "object of type RelicData"
		elif not section_names.is_empty():
			what = "id from " + " / ".join(section_names)
		elif _content.is_type(inner, inner):
			what = "object of type " + " / ".join(_content.types_of(inner))
		return "list of: " + what if prop["type"] == TYPE_ARRAY else what
	if not ContentJson.enum_of(prop, type).is_empty():
		return "list of names" if prop["type"] == TYPE_ARRAY else "name"
	match prop["type"]:
		TYPE_BOOL:
			return "true or false"
		TYPE_INT:
			return "whole number"
		TYPE_FLOAT:
			return "number"
		TYPE_VECTOR2I:
			return "[column, row]"
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return "list"
		TYPE_DICTIONARY:
			return "object with names and values"
	return "text"


## The ## comments of a script (and its bases) by field; "" = the class.
static func _comments(script: Script) -> Dictionary:
	var result := {}
	while script != null:
		var before: PackedStringArray = []
		var header := true
		for line in script.source_code.split("\n"):
			var text := line.strip_edges()
			if text.begins_with("##"):
				before.append(text.trim_prefix("##").strip_edges())
				continue
			if header and not before.is_empty():
				if not result.has(""):
					result[""] = " ".join(before)
				header = false
				if text == "":
					before.clear()
					continue
			if text.begins_with("@export") and text.contains("var "):
				var field := text.get_slice("var ", 1).get_slice(":", 0).strip_edges()
				if text.contains(" ## "):
					before.append(text.get_slice(" ## ", 1))
				if not before.is_empty() and not result.has(field):
					result[field] = " ".join(before)
			before.clear()
		script = script.get_base_script()
	return result
