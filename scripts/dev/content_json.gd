class_name ContentJson
extends RefCounted
## The content of the game (cards, skills, charms, relics...) as one JSON tree, and back.
## `build_tree` reads the resources in data/, `plan` compares an edited tree with the tree it
## started from and `apply` writes the changes to the .tres files. Command line:
## scripts/dev/content_json_cli.gd. What the fields mean: ContentGuide.
##
## Keys that start with "_" are for reading only. A field that is left out has its default value,
## except the ones in ALWAYS. "note" on an entry is a wish in words for whoever imports it.

const FORMAT := 1
## `kind`: CardData.Kind of the cards in the section. `new_folder`: where added entries go.
const SECTIONS: Array[Dictionary] = [
	{"name": "heroes", "folder": "res://data/cards/heroes", "type": "CardData", "kind": CardData.Kind.HERO},
	{"name": "totems", "folder": "res://data/cards/totems", "type": "CardData", "kind": CardData.Kind.HERO},
	{"name": "totem_units", "folder": "res://data/units/totems", "type": "UnitData"},
	{"name": "spells", "folder": "res://data/cards/spells", "type": "CardData", "kind": CardData.Kind.SPELL, "new_folder": "res://data/cards/spells/set"},
	{"name": "player_cards", "folder": "res://data/cards/players", "type": "CardData", "kind": CardData.Kind.PLAYER},
	{"name": "skill_cards", "folder": "res://data/cards/skills", "type": "CardData", "kind": CardData.Kind.SKILL},
	{"name": "player_skills", "folder": "res://data/player_skills", "type": "CardData", "kind": CardData.Kind.PLAYER},
	{"name": "curses", "folder": "res://data/cards/curses", "type": "CardData", "kind": CardData.Kind.CURSE},
	{"name": "charms", "folder": "res://data/charms", "type": "CharmData"},
	{"name": "skill_combos", "folder": "res://data/combos", "type": "SkillComboData"},
	{"name": "bridges", "folder": "res://data/bridges", "type": "SkillComboData"},
	{"name": "perks", "folder": "res://data/perks", "type": "PerkData"},
	{"name": "relics", "folder": "res://data/relics", "type": "RelicData"},
	{"name": "blessings", "folder": "res://data/blessings", "type": "RelicData"},
	{"name": "afflictions", "folder": "res://data/afflictions", "type": "RelicData"},
	{"name": "player_classes", "folder": "res://data/classes", "type": "PlayerClassData"},
	{"name": "hero_classes", "folder": "res://data/hero_classes", "type": "HeroClassData"},
	{"name": "enemies", "folder": "res://data/units/enemies", "type": "UnitData"},
	{"name": "boss_rules", "folder": "res://data/boss_rules", "type": "BossRuleData"},
	{"name": "boss_skills", "folder": "res://data/boss_skills", "type": "BossSkillData"},
	{"name": "bans", "folder": "res://data/bans", "type": "BanData"},
	{"name": "tricks", "folder": "res://data/tricks", "type": "TrickData"},
	{"name": "encounters", "folder": "res://data/encounters", "type": "EncounterData"},
]
## Not a list of entries but one object: data/rules.tres.
const RULES := "rules"
const HERO_UNITS := "res://data/units/heroes"
## Objects inside a hero that live in a file of their own.
const HERO_PARTS: Array[String] = ["unit", "merge_skill", "bond_skill"]
## Fields that are shown even when they have the default value. They can't be left out.
const ALWAYS := {
	"CardData": ["display_name", "element", "rarity", "cost"],
	"CharmData": ["display_name", "rarity", "charge_turns", "text"],
	"RelicData": ["display_name", "rarity"],
	"PerkData": ["display_name", "for_heroes", "for_items", "for_spells"],
	"SkillComboData": ["display_name", "element_a", "element_b"],
	"UnitData": ["display_name", "element"],
	"PlayerClassData": ["display_name", "max_hp", "starting_gold"],
	"EncounterData": ["display_name", "kind", "min_floor", "min_act"],
	"FusionSkillData": ["display_name"],
	"BondData": ["skill_name"],
}
## Not shown while they have the default value, although that value does something.
const QUIET: Array[String] = ["target_count", "hits", "aim_shape", "spell_group", "start_status", "in_reward_pool", "unlocked_by_default",
	"stackable", "board_scale", "on_dice", "when", "skill_mana", "romance", "unit_class"]
## Left out of the tree: set by the section, or lines of dialogue instead of numbers.
const HIDDEN := {
	"CardData": ["id", "kind", "unit", "granted_card"],
	"BondData": ["id", "chats", "love_line", "love_answer", "love_reply", "romance"],
	"UnitData": ["id", "skill_names", "skill_statuses", "skill_buffs"],
}
## Heroes take these from their class (UnitData.use_class), so their own files must not hold them.
const FROM_CLASS: Array[String] = ["unit_class", "preferred_zone", "max_hp", "attack", "attack_interval", "attack_range",
	"crit_chance", "block", "ability_mana"]
## Plain ints that stand for a name: "Class.field" -> names by value.
static var _int_names: Dictionary = {
	"CharmData.elements": CardData.Element, "CharmData.jump": CardData.Element, "CleanseEffect.only": BattleUnit.Status,
}
## Dictionaries with a rarity as key.
const RARITY_KEYS: Array[String] = ["relic_rarity_weights", "card_rarity_weights", "rating_rarity_weights", "relic_prices"]

var lib: ContentLibrary
var errors: PackedStringArray = []
## Things a person has to look at: notes, changed read-only texts, left out entries.
var remarks: PackedStringArray = []
var _scripts: Dictionary = {} ## class name -> Script
var _bases: Dictionary = {} ## class name -> name of its base class
var _defaults: Dictionary = {} ## class name -> fresh instance
var _by_section: Dictionary = {} ## section -> {id: Resource}


func _init(p_lib: ContentLibrary) -> void:
	lib = p_lib
	for entry in ProjectSettings.get_global_class_list():
		_scripts[String(entry["class"])] = entry["path"]
		_bases[String(entry["class"])] = String(entry["base"])
	for section in SECTIONS:
		var found := {}
		for pool: Dictionary in [lib.cards, lib.player_skills, lib.charms, lib.combos, lib.bridges, lib.perks, lib.relics, lib.blessings,
				lib.afflictions, lib.classes, lib.hero_classes, lib.units, lib.encounters, lib.boss_rules,
				lib.boss_skills, lib.bans, lib.tricks]:
			for res: Resource in pool.values():
				if res.resource_path.begins_with(section["folder"] + "/"):
					found[String(res.id)] = res
		_by_section[section["name"]] = found


# ---------------------------------------------------------------- export

func build_tree() -> Dictionary:
	var tree := {}
	for section in SECTIONS:
		var ids: Array = _by_section[section["name"]].keys()
		ids.sort()
		tree[section["name"]] = ids.map(func(id: String) -> Dictionary: return _entry(section, _by_section[section["name"]][id]))
	tree[RULES] = _fields(lib.rules, true)
	tree["scale"] = SCALE
	return tree


func _entry(section: Dictionary, res: Resource) -> Dictionary:
	var entry := {"id": String(res.id)}
	var fields := _fields(res)
	entry["display_name"] = fields["display_name"] if fields.has("display_name") else String(res.id)
	if res is HeroClassData:
		entry.erase("display_name")
	if res is CardData and res.kind == CardData.Kind.HERO:
		entry["shelved"] = res.shelved
	entry.merge(_texts(res))
	if res is CardData:
		if res.kind == CardData.Kind.SKILL:
			fields.erase("cost") # Skill cards are put in a slot for free.
			if not res.is_passive():
				entry["skill_mana"] = res.skill_mana
	entry.merge(fields)
	if section["name"] == "heroes":
		entry["unit"] = _hero_unit(res)
		var merge := FusionSkillData.of(res.unit)
		if merge != null:
			entry["merge_skill"] = {"display_name": merge.display_name, "_text_at_level_2": merge.describe(res.unit, 2)}
			entry["merge_skill"].merge(_fields(merge))
			entry["merge_skill"].erase("id")
		var bond := BondData.of(res.unit)
		if bond != null:
			entry["bond_skill"] = {"skill_name": bond.skill_name, "_text_at_level_1": bond.describe(res.unit.skill_power_at(1))}
			entry["bond_skill"].merge(_fields(bond))
	return entry


## Generated texts, as the game shows them.
func _texts(res: Resource) -> Dictionary:
	if res is CardData:
		match res.kind:
			CardData.Kind.HERO:
				return {}
			CardData.Kind.CURSE:
				return {"_text": res.build_description()}
		var levels: Array = range(1, lib.rules.max_level + 1)
		return {"_text_per_level": levels.map(func(level: int) -> String: return res.build_description(level))}
	if res is CharmData or res is PerkData or res is RelicData or res is SkillComboData:
		return {"_text": res.build_description()}
	if res is PlayerClassData:
		return {"_passive_text": res.passive_text()}
	if res is UnitData:
		return {"_ability_text": res.ability_text()} if res.has_ability() else {}
	if res is EncounterData:
		return {"_text": res.describe(), "_main_element": CardData.element_name(res.main_element())}
	return {}


func _hero_unit(card: CardData) -> Dictionary:
	var unit := card.unit
	var result := {"_role": "%s (%s)" % [UnitData.class_name_of(unit.unit_class), UnitData.zone_name(unit.preferred_zone).to_lower()]}
	var fields := _fields(unit)
	# The card and the unit have the same name and element; the ones of the card count.
	fields.erase("display_name")
	fields.erase("element")
	for field in FROM_CLASS:
		fields.erase(field)
	result.merge(fields)
	var stats: Array[String] = []
	for level in range(1, lib.rules.max_level + 1):
		stats.append("%d HP, %d attack" % [roundi(unit.hp_at(level, 1.0)), roundi(unit.attack_at(level, 1.0))])
	result["_stats_per_level"] = stats
	result["skills"] = hero_skills(unit)
	return result


## The 16 skills of a hero in a readable form; `level` is the hero level that offers them.
static func hero_skills(unit: UnitData) -> Array:
	var list: Array = []
	for index in mini(unit.skill_names.size(), HeroSkill.TEMPLATES.size()):
		var level := skill_level(index)
		var skill := {"_slot": index, "_level": level, "name": unit.skill_names[index]}
		if uses_status(index):
			var status := unit.skill_statuses[index]
			skill["status"] = null if status == HeroSkill.NO_STATUS else BattleUnit.STATUS_NAMES[status]
		if uses_buff(index):
			skill["buff"] = _name_of(HeroSkill.Buff, unit.skill_buffs[index])
		skill["_text"] = HeroSkill.describe(unit, index, level, unit.skill_power_at(level))
		list.append(skill)
	return list


static func skill_level(index: int) -> int:
	for tier in range(HeroSkill.FIRST_INDEX.size() - 1, -1, -1):
		if index >= HeroSkill.FIRST_INDEX[tier]:
			return tier + 1
	return 1


static func uses_status(index: int) -> bool:
	return HeroSkill.TEMPLATES[index].has("status") or HeroSkill.TEMPLATES[index].has("cleanse")


static func uses_buff(index: int) -> bool:
	return HeroSkill.TEMPLATES[index].has("buff")


## The fields of a resource that differ from the default or have a default that does something
## (or all of them).
func _fields(res: Resource, all: bool = false) -> Dictionary:
	var type := type_of(res)
	var fresh := default_of(type)
	var is_effect := res is Effect or res is RelicEffect
	var result := {}
	for prop in properties(type):
		var field: String = prop["name"]
		if field in HIDDEN.get(type, []):
			continue
		var value: Variant = encode(res.get(field), prop, type)
		var works := not field in QUIET and (_filled(fresh.get(field)) or (is_effect and not enum_of(prop, type).is_empty()))
		if all or works or field in ALWAYS.get(type, []) or not same(value, encode(fresh.get(field), prop, type)):
			result[field] = value
	return result


## Anything but 0, false, "", null or an empty list.
static func _filled(value: Variant) -> bool:
	return true if value else false


static func type_of(res: Resource) -> String:
	return String((res.get_script() as Script).get_global_name())


func script_of(type: String) -> Script:
	return load(_scripts[type]) as Script if _scripts.has(type) else null


func default_of(type: String) -> Resource:
	if not _defaults.has(type):
		_defaults[type] = script_of(type).new()
	return _defaults[type]


## Exported variables, those of the class itself before those of its base.
func properties(type: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for prop in default_of(type).get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and prop["usage"] & PROPERTY_USAGE_STORAGE:
			list.append(prop)
	return list


## Names by value of an enum field: {"Fire": 3}. Empty when it is not one.
static func enum_of(prop: Dictionary, type: String) -> Dictionary:
	var key := "%s.%s" % [type, prop["name"]]
	var result := {}
	if _int_names.has(key):
		for each: String in _int_names[key]:
			result[each.capitalize()] = _int_names[key][each]
		return result
	var hint := String(prop["hint_string"])
	if prop["type"] == TYPE_ARRAY:
		# "2/2:Water:1,Fire:3" = an array of an enum.
		if not hint.begins_with("%d/%d:" % [TYPE_INT, PROPERTY_HINT_ENUM]):
			return result
		hint = hint.get_slice(":", 1) + ":" + hint.split(":", true, 2)[2]
	elif prop["type"] != TYPE_INT or prop["hint"] != PROPERTY_HINT_ENUM:
		return result
	var next := 0
	for part in hint.split(","):
		var pair := part.split(":")
		if pair.size() > 1:
			next = int(pair[1])
		result[pair[0]] = next
		next += 1
	return result


## Class of the objects in a field, "" when it holds none.
static func object_type(prop: Dictionary) -> String:
	if prop["type"] == TYPE_OBJECT:
		return String(prop["class_name"]) if String(prop["class_name"]) != "" else String(prop["hint_string"])
	if prop["type"] == TYPE_ARRAY and String(prop["hint_string"]).begins_with("%d/" % TYPE_OBJECT):
		return String(prop["hint_string"]).get_slice(":", 1)
	return ""


static func _name_of(names: Dictionary, value: int) -> String:
	var key: Variant = names.find_key(value)
	return String(key).capitalize() if key != null else str(value)


func encode(value: Variant, prop: Dictionary, type: String) -> Variant:
	var names := enum_of(prop, type)
	if value is Array or value is PackedStringArray:
		var list: Array = []
		for item: Variant in value:
			if item is Dictionary and prop["name"] in RARITY_KEYS:
				list.append(_encode_weights(item))
			else:
				list.append(_name_of(names, item) if not names.is_empty() else _encode_value(item))
		return list
	if not names.is_empty():
		return _name_of(names, value)
	if value is Dictionary and prop["name"] in RARITY_KEYS:
		return _encode_weights(value)
	return _encode_value(value)


## Weights per rarity, with the names of the rarities as keys.
func _encode_weights(value: Dictionary) -> Dictionary:
	var result := {}
	for key: int in value:
		result[_name_of(CardData.Rarity, key)] = value[key]
	return result


func _encode_value(value: Variant) -> Variant:
	if value is Resource:
		var path: String = value.resource_path
		if path != "" and not path.contains("::"):
			return path if not "id" in value else String(value.id)
		var object := {"type": type_of(value)}
		if "id" in value:
			object["id"] = String(value.id)
		object.merge(_fields(value))
		return object
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[String(key)] = _encode_value(value[key])
		return result
	if value is Array:
		return value.map(_encode_value)
	if value is Vector2i:
		return [value.x, value.y]
	if value is StringName:
		return String(value)
	return value


## Equal apart from int or float, the order of keys and everything read only.
static func same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if a is Dictionary and b is Dictionary:
		for key: String in a:
			if not _read_only(key) and (not b.has(key) or not same(a[key], b[key])):
				return false
		for key: String in b:
			if not _read_only(key) and not a.has(key):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not same(a[i], b[i]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b


static func _read_only(key: String) -> bool:
	return key.begins_with("_") or key == "scale"


# ---------------------------------------------------------------- text form

## JSON with short lists and objects on one line, so the file stays readable.
static func to_text(value: Variant, indent: int = 0) -> String:
	const WIDTH := 110
	var flat := _flat(value)
	if not (value is Dictionary or value is Array) or (indent > 1 and flat.length() <= WIDTH):
		return flat
	var pad := "  ".repeat(indent + 1)
	var lines: PackedStringArray = []
	if value is Dictionary:
		for key: Variant in value:
			lines.append("%s%s: %s" % [pad, JSON.stringify(String(key)), to_text(value[key], indent + 1)])
	else:
		for item: Variant in value:
			lines.append(pad + to_text(item, indent + 1))
	if lines.is_empty():
		return flat
	var ends := "{}" if value is Dictionary else "[]"
	return "%s\n%s\n%s%s" % [ends[0], ",\n".join(lines), "  ".repeat(indent), ends[1]]


static func _flat(value: Variant) -> String:
	var parts: PackedStringArray = []
	if value is Dictionary:
		for key: Variant in value:
			parts.append("%s: %s" % [JSON.stringify(String(key)), _flat(value[key])])
		return "{%s}" % ", ".join(parts)
	if value is Array:
		for item: Variant in value:
			parts.append(_flat(item))
		return "[%s]" % ", ".join(parts)
	if value is float and value == floorf(value):
		return str(int(value))
	return JSON.stringify(value)


# ---------------------------------------------------------------- import

## Files exported before 2026-12-23 use the old names of two elements.
const OLD_ELEMENTS := {"Nature": "Earth", "Shadow": "Dark"}
const ELEMENT_FIELDS: Array[String] = ["element", "element_a", "element_b"]


static func _rename_elements(value: Variant) -> void:
	if value is Array:
		for each: Variant in value:
			_rename_elements(each)
	elif value is Dictionary:
		for key: Variant in value:
			var inner: Variant = value[key]
			if key in ELEMENT_FIELDS and inner is String:
				value[key] = OLD_ELEMENTS.get(inner, inner)
			elif key == "elements" and inner is Array:
				value[key] = inner.map(func(each: Variant) -> Variant: return OLD_ELEMENTS.get(each, each))
			else:
				_rename_elements(inner)


## Flat fight numbers were divided by this; exports say so with "scale". A file without it is older
## and gets converted. Files exported before the player skills are from before those numbers
## became ten times as big.
const SCALE := 5
const OLD_NUMBERS := 10
const FLAT_FIELDS: Array[String] = ["max_hp", "attack", "bonus_attack", "bonus_hp", "nth_attack_damage", "start_block",
	"you_attack", "recipe_card_worth", "recipe_card_worth_per_level"]
const FLAT_EFFECTS := {
	"DamageEffect": ["amount", "per_level"], "BlockEffect": ["amount", "per_level", "per_armor"],
	"HealEffect": ["amount", "per_level"], "ReviveEffect": ["fallback_heal", "fallback_per_level"],
}
const FLAT_VALUES := {
	"reactive_nanobloom": ["block"], "shifting_sands_module": ["block"], "static_overgrowth": ["damage"],
	"bomb_totem": ["damage", "damage_up"], "thorn_totem": ["damage", "damage_up"],
}


static func _scale_numbers(value: Variant, factor: float, id: String = "") -> void:
	if value is Array:
		for each: Variant in value:
			_scale_numbers(each, factor, id)
	elif value is Dictionary:
		var inside := str(value.get("id", id))
		for key: Variant in value:
			var inner: Variant = value[key]
			if key == "stats" or key == "mods":
				continue # Percentages.
			if (key == "values" or key == "totem_values") and inner is Dictionary:
				for flat: String in FLAT_VALUES.get(inside, []):
					if inner.get(flat) is float:
						inner[flat] = _scaled_number(inner[flat] * factor, false)
			elif inner is float and key in FLAT_EFFECTS.get(value.get("type", ""), []):
				value[key] = _scaled_number(inner * factor, true)
			elif inner is float and key in FLAT_FIELDS:
				value[key] = roundf(inner * factor)
			else:
				_scale_numbers(inner, factor, inside)


## The rounding of the one-off division of the game's own data: effect amounts keep a decimal
## where a whole number would be more than 5% off.
static func _scaled_number(number: float, keep_decimal: bool) -> float:
	if keep_decimal and absf(roundf(number) - number) > 0.05 * absf(number):
		return snappedf(number, 0.1)
	return roundf(number) if keep_decimal else number


## Brings a file from before "scale" to the game's numbers, once.
static func _convert(file: Dictionary) -> void:
	if file.has("scale") or file.is_empty():
		return
	_scale_numbers(file, 1.0 / SCALE if file.has("player_skills") else float(OLD_NUMBERS) / SCALE)
	file["scale"] = SCALE


## Compares `edited` with `base` (the export it was made from) and returns what has to change:
## {"section", "id", "field", "old", "new", "action": "set" / "add" / "delete", ...}.
## Problems land in `errors`, things for a person in `remarks`. Changes nothing.
func plan(base: Dictionary, edited: Dictionary) -> Array[Dictionary]:
	_rename_elements(base)
	_rename_elements(edited)
	if base.has("scale"):
		edited["scale"] = base["scale"] # It may be left out by hand.
	_convert(base)
	_convert(edited)
	errors.clear()
	remarks.clear()
	var steps: Array[Dictionary] = []
	var current := build_tree()
	var known: Array = SECTIONS.map(func(s: Dictionary) -> String: return s["name"])
	for key: String in edited:
		if key == RULES:
			_plan_rules(base.get(RULES, {}), edited[RULES], current[RULES], steps)
		elif not _read_only(key) and key != "note" and not known.has(key):
			errors.append("Unknown section \"%s\"" % key)
	if edited.has("note"):
		remarks.append("Note: %s" % edited["note"])
	for section in SECTIONS:
		var section_name: String = section["name"]
		if not edited.has(section_name):
			remarks.append("Section \"%s\" is not in the file: left as it is" % section_name)
		elif not edited[section_name] is Array:
			errors.append("%s: must be a list" % section_name)
		else:
			_plan_section(section, _by_id(base.get(section_name, []), section_name), _by_id(edited[section_name], section_name),
				_by_id(current[section_name], section_name), steps)
	return steps


func _by_id(list: Array, section: String) -> Dictionary:
	var result := {}
	for entry: Variant in list:
		if not entry is Dictionary or not entry.get("id") is String:
			errors.append("%s: an entry without an id" % section)
		elif result.has(entry["id"]):
			errors.append("%s/%s: this id is there twice" % [section, entry["id"]])
		else:
			result[entry["id"]] = entry
	return result


func _plan_rules(base: Dictionary, edited: Variant, current: Dictionary, steps: Array[Dictionary]) -> void:
	if not edited is Dictionary:
		errors.append("rules: must be an object")
		return
	_plan_fields(RULES, "", "", lib.rules, base, edited, current, steps)


func _plan_section(section: Dictionary, base: Dictionary, edited: Dictionary, current: Dictionary, steps: Array[Dictionary]) -> void:
	var section_name: String = section["name"]
	for id: String in base:
		if not edited.has(id):
			remarks.append("%s/%s is not in the file: left as it is (use \"delete\": true to remove it)" % [section_name, id])
	for id: String in edited:
		var entry: Dictionary = edited[id]
		var where := "%s/%s" % [section_name, id]
		if entry.has("note"):
			remarks.append("%s: note: %s" % [where, entry["note"]])
		if entry.get("delete", false) == true:
			_plan_delete(section, id, steps)
			continue
		if not current.has(id):
			if base.has(id):
				errors.append("%s: was removed from the game since this export" % where)
			else:
				_plan_new(section, id, entry, steps)
			continue
		var res: Resource = _by_section[section_name][id]
		var old: Dictionary = base.get(id, current[id])
		_find_text_edits(old, entry, where)
		if section_name != "heroes":
			_plan_fields(section_name, id, "", res, old, entry, current[id], steps)
			continue
		var targets := {"unit": res.unit, "merge_skill": FusionSkillData.of(res.unit), "bond_skill": BondData.of(res.unit)}
		_plan_fields(section_name, id, "", res, old, entry, current[id], steps)
		for part in HERO_PARTS:
			if not entry.has(part):
				if old.has(part):
					remarks.append("%s: %s is not in the file: left as it is" % [where, part])
			elif targets[part] == null:
				errors.append("%s: a %s needs code first, describe it in \"note\"" % [where, part])
			elif not entry[part] is Dictionary:
				errors.append("%s: %s must be an object" % [where, part])
			else:
				_plan_fields(section_name, id, part, targets[part], old.get(part, {}), entry[part], current[id].get(part, {}), steps)


func _plan_delete(section: Dictionary, id: String, steps: Array[Dictionary]) -> void:
	var res: Resource = _by_section[section["name"]].get(id)
	var where := "%s/%s" % [section["name"], id]
	if res == null:
		remarks.append("%s: already gone" % where)
	elif section["type"] == "CardData":
		# Saved decks and runs load cards by id.
		errors.append("%s: cards are switched off with \"shelved\": true, not deleted" % where)
	else:
		var users := _users_of(res.resource_path)
		if not users.is_empty():
			errors.append("%s: can't be deleted, it is used by %s" % [where, ", ".join(users)])
			return
		steps.append({"action": "delete", "section": section["name"], "id": id, "field": "", "resource": res})


static func _users_of(path: String, folder: String = ContentLibrary.DATA_ROOT) -> PackedStringArray:
	var users: PackedStringArray = []
	for sub in DirAccess.get_directories_at(folder):
		users.append_array(_users_of(path, folder.path_join(sub)))
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".tres") and FileAccess.get_file_as_string(folder.path_join(file)).contains("\"%s\"" % path):
			users.append(file)
	return users


func _plan_new(section: Dictionary, id: String, entry: Dictionary, steps: Array[Dictionary]) -> void:
	var where := "%s/%s" % [section["name"], id]
	if RegEx.create_from_string("^[a-z][a-z0-9_]*$").search(id) == null:
		errors.append("%s: an id has only small letters, digits and _" % where)
		return
	for other in SECTIONS:
		if other["type"] == section["type"] and _by_section[other["name"]].has(id):
			errors.append("%s: this id is already used in %s" % [where, other["name"]])
			return
	if section["type"] == "UnitData" and lib.units.has(StringName(id)):
		errors.append("%s: this id is already used by a hero" % where)
		return
	var res: Resource = script_of(section["type"]).new()
	res.id = StringName(id)
	var folder: String = section.get("new_folder", section["folder"])
	if res is CardData:
		res.kind = section["kind"]
	var step := {"action": "add", "section": section["name"], "id": id, "field": "", "resource": res, "sets": []}
	var fields: Array[Dictionary] = []
	_plan_fields(section["name"], id, "", res, {}, entry, {}, fields, true)
	step["path"] = folder.path_join(id + ".tres")
	if section["name"] == "heroes":
		if entry.has("merge_skill") or entry.has("bond_skill"):
			errors.append("%s: a merge_skill and bond_skill of a new hero need code first, describe them in \"note\"" % where)
		if not entry.get("unit") is Dictionary or not entry["unit"].has("hero_class") or not entry["unit"].has("skills"):
			errors.append("%s: a new hero needs a unit with hero_class, hero_type and 16 skills" % where)
			return
		var unit := UnitData.new()
		unit.id = StringName(id)
		unit.skill_statuses.resize(HeroSkill.TEMPLATES.size())
		unit.skill_statuses.fill(HeroSkill.NO_STATUS)
		unit.skill_buffs.resize(HeroSkill.TEMPLATES.size())
		step["unit"] = unit
		step["unit_path"] = HERO_UNITS.path_join(id + ".tres")
		_plan_fields(section["name"], id, "unit", unit, {}, entry["unit"], {}, fields, true)
	step["sets"] = fields
	steps.append(step)
	if entry.get("art", entry.get("icon")) == null and (section["name"] != "heroes" or entry["unit"].get("art") == null):
		remarks.append("%s: new, without a picture" % where)


## The changed fields of one resource. `part`: "" or one of HERO_PARTS.
func _plan_fields(section: String, id: String, part: String, res: Resource, base: Dictionary, edited: Dictionary,
		current: Dictionary, steps: Array[Dictionary], is_new: bool = false) -> void:
	var type := type_of(res)
	var where := "/".join([section, id, part].filter(func(s: String) -> bool: return s != ""))
	var props := {}
	for prop in properties(type):
		if not prop["name"] in HIDDEN.get(type, []):
			props[prop["name"]] = prop
	if part == "unit":
		for field: String in ["display_name", "element"] + FROM_CLASS:
			props.erase(field)
	var shown := base.keys()
	for field: String in edited:
		if not shown.has(field):
			shown.append(field)
	for field: String in shown:
		if _read_only(field) or field in ["id", "note", "delete"] or (part == "" and section == "heroes" and field in HERO_PARTS):
			continue
		var is_skills := part == "unit" and field == "skills"
		if not is_skills and not props.has(field):
			# A field the game dropped since the export only matters when it was edited.
			if not same(base.get(field), edited.get(field)):
				errors.append("%s: unknown field \"%s\"" % [where, field])
			continue
		var fallback: Variant = null if is_skills else encode(default_of(type).get(field), props[field], type)
		if not edited.has(field) and (section == RULES or is_skills or field in ALWAYS.get(type, []) or field == "shelved"):
			remarks.append("%s: %s is not in the file: left as it is" % [where, field])
			continue
		var old: Variant = base.get(field, fallback)
		var new: Variant = edited.get(field, fallback)
		if same(old, new):
			continue
		var now: Variant = current.get(field, fallback)
		if not is_new and same(now, new):
			continue
		if not is_new and not same(now, old):
			errors.append("%s: %s was changed in the game since this export (%s -> %s), the file wants %s" % [where, field,
				_flat(old), _flat(now), _flat(new)])
			continue
		var found := errors.size()
		var step := {"action": "set", "section": section, "id": id, "field": (part + "." if part != "" else "") + field,
			"old": old, "new": new, "resource": res, "property": field}
		if is_skills:
			step["value"] = _decode_skills(new, res, where)
		else:
			step["value"] = decode(new, props[field], type, res.get(field), "%s: %s" % [where, field])
		if errors.size() == found:
			_check_rule_name(section, field, new, where)
			steps.append(step)


## Rule names are switches in the code; a new one does nothing until someone builds it.
func _check_rule_name(section: String, field: String, value: Variant, where: String) -> void:
	if field == "rule" and value != "" and _by_section.has(section):
		if not _by_section[section].values().any(func(r: Resource) -> bool: return String(r.get("rule")) == value):
			remarks.append("%s: rule \"%s\" does not exist yet and does nothing until it is built" % [where, value])
	elif field == "for_class" and value != "" and not lib.classes.has(StringName(value)):
		errors.append("%s: there is no player class \"%s\"" % [where, value])
	elif field == "effects" and value is Array:
		for effect: Variant in value:
			if effect is Dictionary and effect.get("type") == "RuleRelicEffect" and effect.get("rule", "") != "" and not _relic_rules().has(effect["rule"]):
				remarks.append("%s: rule \"%s\" does not exist yet and does nothing until it is built" % [where, effect["rule"]])


func _relic_rules() -> Dictionary:
	var found := {}
	for relic: RelicData in lib.relics.values():
		for effect in relic.effects:
			if effect is RuleRelicEffect:
				found[String(effect.rule)] = true
	return found


## Read-only texts can't be imported, so a change in one is a wish for a person.
func _find_text_edits(old: Variant, new: Variant, where: String) -> void:
	if old is Dictionary and new is Dictionary:
		for key: String in new:
			if _read_only(key):
				if old.has(key) and not same(old[key], new[key]):
					remarks.append("%s: %s is generated, but was changed to: %s" % [where, key, _flat(new[key])])
			elif old.has(key):
				_find_text_edits(old[key], new[key], where + "/" + key)
	elif old is Array and new is Array and old.size() == new.size():
		for i in old.size():
			_find_text_edits(old[i], new[i], "%s[%d]" % [where, i])


func _decode_skills(list: Variant, unit: UnitData, where: String) -> Variant:
	var count := HeroSkill.TEMPLATES.size()
	if not list is Array or list.size() != count or not list.all(func(s: Variant) -> bool: return s is Dictionary):
		errors.append("%s: skills must be a list of %d skills, in slot order" % [where, count])
		return null
	var names: PackedStringArray = []
	var statuses := unit.skill_statuses.duplicate()
	var buffs := unit.skill_buffs.duplicate()
	for i in count:
		var skill: Dictionary = list[i]
		var at := "%s: skills[%d]" % [where, i]
		for key: String in skill:
			if not _read_only(key) and not key in ["name", "status", "buff"]:
				errors.append("%s: unknown field \"%s\"" % [at, key])
		if int(skill.get("_slot", i)) != i:
			errors.append("%s: skills must stay in slot order, what a slot does is fixed" % at)
		if not skill.get("name") is String or skill["name"] == "":
			errors.append("%s: needs a name" % at)
			continue
		names.append(skill["name"])
		if skill.has("status"):
			if not uses_status(i):
				errors.append("%s: this slot has no status" % at)
			elif skill["status"] == null:
				statuses[i] = HeroSkill.NO_STATUS
			else:
				statuses[i] = _enum_value(_int_enum(BattleUnit.Status), skill["status"], at + " status")
		if skill.has("buff"):
			if not uses_buff(i):
				errors.append("%s: this slot has no buff" % at)
			else:
				buffs[i] = _enum_value(_int_enum(HeroSkill.Buff), skill["buff"], at + " buff")
	return {"skill_names": names, "skill_statuses": statuses, "skill_buffs": buffs}


static func _int_enum(names: Dictionary) -> Dictionary:
	var result := {}
	for key: String in names:
		result[key.capitalize()] = names[key]
	return result


func _enum_value(names: Dictionary, value: Variant, where: String) -> int:
	for key: String in names:
		if value is String and key.to_lower() == value.strip_edges().to_lower():
			return names[key]
	errors.append("%s: %s is not one of %s" % [where, _flat(value), ", ".join(names.keys())])
	return 0


## The value of a field from its JSON form. `existing` keeps ids and number types.
func decode(value: Variant, prop: Dictionary, type: String, existing: Variant, where: String) -> Variant:
	var names := enum_of(prop, type)
	match prop["type"]:
		TYPE_BOOL:
			if value is bool:
				return value
		TYPE_INT, TYPE_FLOAT:
			if not names.is_empty():
				return _enum_value(names, value, where)
			if value is int or value is float:
				return _number(value, prop, where)
		TYPE_STRING, TYPE_STRING_NAME:
			if value is String:
				return StringName(value) if prop["type"] == TYPE_STRING_NAME else value
		TYPE_VECTOR2I:
			if value is Array and value.size() == 2 and value.all(func(n: Variant) -> bool: return n is int or n is float):
				return Vector2i(int(value[0]), int(value[1]))
		TYPE_PACKED_STRING_ARRAY:
			if value is Array:
				return PackedStringArray(value)
		TYPE_DICTIONARY:
			if value is Dictionary and prop["name"] in RARITY_KEYS:
				return _decode_weights(value, existing, where)
			if value is Dictionary:
				return _loose(value, existing)
		TYPE_OBJECT:
			return _decode_object(value, object_type(prop), existing, where)
		TYPE_ARRAY:
			if value is Array:
				return _decode_array(value, prop, names, existing, where)
	errors.append("%s: %s has the wrong type" % [where, _flat(value).left(80)])
	return null


func _number(value: float, prop: Dictionary, where: String) -> Variant:
	if prop["type"] == TYPE_INT and value != floorf(value):
		errors.append("%s: %s must be a whole number" % [where, _flat(value)])
	if prop["hint"] == PROPERTY_HINT_RANGE:
		var limits := String(prop["hint_string"]).split(",")
		if value < float(limits[0]) or value > float(limits[1]):
			errors.append("%s: %s must be from %s to %s" % [where, _flat(value), limits[0], limits[1]])
	return int(value) if prop["type"] == TYPE_INT else value


func _decode_array(value: Array, prop: Dictionary, names: Dictionary, existing: Variant, where: String) -> Variant:
	# A copy of the field keeps the type of the array.
	var list: Array = (existing as Array).duplicate()
	list.clear()
	var inner := object_type(prop)
	var element := int(String(prop["hint_string"]).get_slice(":", 0).get_slice("/", 0))
	for i in value.size():
		var before: Variant = existing[i] if i < existing.size() else null
		var at := "%s[%d]" % [where, i]
		if not names.is_empty():
			list.append(_enum_value(names, value[i], at))
		elif inner != "":
			var object: Variant = _decode_object(value[i], inner, before, at)
			if object != null:
				list.append(object)
		elif element in [TYPE_INT, TYPE_FLOAT]:
			if value[i] is int or value[i] is float:
				list.append(_number(value[i], {"type": element, "hint": PROPERTY_HINT_NONE}, at))
			else:
				errors.append("%s: must be a number" % at)
		elif element == TYPE_DICTIONARY and value[i] is Dictionary and prop["name"] in RARITY_KEYS:
			list.append(_decode_weights(value[i], before if before is Dictionary else {}, at))
		elif element == TYPE_DICTIONARY and not value[i] is Dictionary or element == TYPE_STRING and not value[i] is String:
			errors.append("%s: has the wrong type" % at)
		else:
			list.append(_loose(value[i], before))
	return list


func _decode_weights(value: Dictionary, existing: Dictionary, where: String) -> Dictionary:
	var weights := {}
	for key: String in value:
		weights[_enum_value(_int_enum(CardData.Rarity), key, where)] = _loose(value[key], existing.get(CardData.Rarity.get(key.to_upper())))
	return weights


## Values without a declared type: numbers stay int or float as they were.
func _loose(value: Variant, existing: Variant) -> Variant:
	if value is Dictionary:
		var result := {}
		var before: Dictionary = existing if existing is Dictionary else {}
		for key: String in value:
			var old_key: Variant = StringName(key) if before.keys().any(func(k: Variant) -> bool: return k is StringName and k == key) else key
			result[old_key] = _loose(value[key], before.get(old_key))
		return result
	if value is Array:
		return value.map(func(item: Variant) -> Variant: return _loose(item, null))
	if value is float or value is int:
		if existing is float or value != floorf(value):
			return float(value)
		return int(value)
	return StringName(value) if value is String and existing is StringName else value


## An object is a file path (pictures), the id of other content, or an object with a "type".
func _decode_object(value: Variant, type: String, existing: Variant, where: String) -> Variant:
	if value == null:
		return null
	if value is String and not _scripts.has(type):
		if ResourceLoader.exists(value) and ClassDB.is_parent_class(load(value).get_class(), type):
			return load(value)
		errors.append("%s: there is no %s at %s" % [where, type, value])
		return null
	if value is String:
		for section in SECTIONS:
			if section["type"] == type and _by_section[section["name"]].has(value):
				return _by_section[section["name"]][value]
		errors.append("%s: there is no %s with id \"%s\"" % [where, type, value])
		return null
	if not value is Dictionary or not value.get("type") is String or not is_type(value["type"], type):
		errors.append("%s: needs an object with a \"type\", one of %s" % [where, ", ".join(types_of(type))])
		return null
	var actual: String = value["type"]
	var fresh := script_of(actual).new() as Resource
	var from: Resource = existing if existing is Resource and type_of(existing) == actual else fresh
	if from != fresh:
		fresh.resource_scene_unique_id = from.resource_scene_unique_id
	if "id" in fresh:
		fresh.id = StringName(str(value.get("id", "")))
	var props := {}
	for prop in properties(actual):
		props[prop["name"]] = prop
	for field: String in value:
		if field in ["type", "id"] or _read_only(field):
			continue
		if not props.has(field):
			errors.append("%s: %s has no field \"%s\"" % [where, actual, field])
			continue
		var made: Variant = decode(value[field], props[field], actual, from.get(field), "%s.%s" % [where, field])
		if made != null or props[field]["type"] == TYPE_OBJECT:
			fresh.set(field, made)
	return fresh


func is_type(type: String, parent: String) -> bool:
	while type != "" and _scripts.has(type):
		if type == parent:
			return true
		type = _bases[type]
	return false


## The classes that can be used where `parent` is asked: the base class itself does nothing.
func types_of(parent: String) -> Array[String]:
	var list: Array[String] = []
	for type: String in _scripts:
		if type != parent and is_type(type, parent):
			list.append(type)
	if list.is_empty():
		list.append(parent)
	list.sort()
	return list


# ---------------------------------------------------------------- write

## Writes the steps of `plan` to the .tres files and returns the changed paths. Load the content
## again afterwards.
func apply(steps: Array[Dictionary]) -> PackedStringArray:
	var changed := {} ## path -> Resource
	var done: PackedStringArray = []
	var plan_path := RunPlan.path_of(lib.rules.worlds_per_run) # Of the export, also if the number changes.
	for step in steps:
		var res: Resource = step["resource"]
		match step["action"]:
			"delete":
				DirAccess.remove_absolute(ProjectSettings.globalize_path(res.resource_path))
				done.append(res.resource_path)
			"set":
				_set_value(step)
				if res is GameRules and StringName(step["property"]) in RunPlan.FIELDS:
					var run_plan: RunPlan = load(plan_path)
					run_plan.set(step["property"], step["value"])
					changed[plan_path] = run_plan
					continue
				changed[res.resource_path] = res
				_sync_hero(res, changed)
			"add":
				for field: Dictionary in step["sets"]:
					_set_value(field)
				if step.has("unit"):
					res.unit = step["unit"]
					res.unit.display_name = res.display_name
					res.unit.element = res.element
					res.unit.take_over_path(step["unit_path"])
					changed[step["unit_path"]] = res.unit
				changed[step["path"]] = res
	# Units first: a card file points at the file of its unit.
	var paths := changed.keys()
	paths.sort_custom(func(a: String, b: String) -> bool: return a.begins_with(HERO_UNITS) and not b.begins_with(HERO_UNITS))
	for path: String in paths:
		var problem := ResourceSaver.save(_without_filled(changed[path]), path)
		if problem != OK:
			errors.append("Could not write %s: %s" % [path, error_string(problem)])
		done.append(path)
	return done


func _set_value(step: Dictionary) -> void:
	var res: Resource = step["resource"]
	if step["property"] == "skills" and res is UnitData:
		for field: String in step["value"]:
			res.set(field, step["value"][field])
	else:
		res.set(step["property"], step["value"])


## The unit of a hero has the name and element of its card.
func _sync_hero(res: Resource, changed: Dictionary) -> void:
	var card := res as CardData
	if card == null or card.unit == null:
		return
	if card.unit.display_name != card.display_name or card.unit.element != card.element:
		card.unit.display_name = card.display_name
		card.unit.element = card.element
		changed[card.unit.resource_path] = card.unit


## A copy without what the game fills in at load: hero class stats and the numbers of the run plan.
func _without_filled(res: Resource) -> Resource:
	if res is GameRules:
		var rules: GameRules = res.duplicate()
		var fresh := GameRules.new()
		for field in RunPlan.FIELDS:
			rules.set(field, fresh.get(field))
		return rules
	if not res is UnitData or res.hero_class == null:
		return res
	var clean := UnitData.new()
	for prop in properties("UnitData"):
		if not prop["name"] in FROM_CLASS:
			clean.set(prop["name"], res.get(prop["name"]))
	return clean
