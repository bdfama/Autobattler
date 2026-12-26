class_name FxList
extends RefCounted
## The list of every fight effect and how finished its picture is: data/effects.json. An effect is
## a "dummy" until it has real art; only then it is "final". `expected()` reads from the content and
## the code which effects exist, so a new one can't be forgotten: tests/fx_list_tests.gd fails until
## it is on the list. scripts/dev/fx_list_cli.gd adds it as a dummy and writes docs/effects.md.
## UI scripts are loaded at run time, they need the autoloads.

const FILE := "res://data/effects.json"
const OVERVIEW := "res://docs/effects.md"
const STATUSES: Array[String] = ["dummy", "final"]
## What you see now: nothing at all, ugly, plain (does the job) or good.
const LOOKS: Array[String] = ["none", "ugly", "plain", "good"]
## Borrowed = the picture of another effect; code = only drawn shapes and particles.
const MADE: Array[String] = ["nothing", "code", "borrowed", "aseprite", "pixellab"]
const REAL_ART: Array[String] = ["aseprite", "pixellab"]
const PRIORITIES := {1: "in almost every fight", 2: "often", 3: "now and then", 4: "not in the game now"}
const GROUPS := {
	"spell": "Spell cards", "player_skill": "Player skills", "skill": "Hero skills, combos and Bridges",
	"recipe": "Secret recipes", "surge": "Element surges", "fusion": "Skills of merged heroes", "move": "CARDs, SKILLs and ULTIMATEs of heroes",
	"ability": "Enemy skills", "totem": "Totems", "shot": "Projectiles", "boss": "Final bosses",
	"ban": "Boss bans", "trick": "Epic tricks",
	"zone": "Burning, thorny and wet cells", "other": "Other",
}
## A new effect costs about this many PixelLab generations, retries included.
const DEFAULT_COST := 6

var entries: Dictionary = {} ## id -> {"name", "status", "look", "made", "priority", "cost", "need"}
var _lib: ContentLibrary


func _init(lib: ContentLibrary) -> void:
	_lib = lib
	if FileAccess.file_exists(FILE):
		entries = JSON.parse_string(FileAccess.get_file_as_string(FILE))


# ---------------------------------------------------------------- what exists

## id -> name of every effect the game can play. The group before the "/" is one of GROUPS.
func expected() -> Dictionary:
	var ids := {}
	for card in _lib.active_cards():
		var id := spell_id(card)
		if id != "" and not ids.has(id):
			ids[id] = id.get_slice("/", 1).capitalize()
	for card: CardData in _lib.player_skills.values():
		if card.is_castable():
			ids["player_skill/%s" % card.id] = card.display_name
	for element in CardData.ELEMENTS:
		ids["skill/" + _element(element)] = _element(element).capitalize() + " skill"
	for fx: String in SkillComboData.Fx.keys():
		ids["skill/" + fx.to_lower()] = _combo_name(SkillComboData.Fx[fx])
	for recipe: RecipeData in _lib.recipes.values():
		if recipe.fx != &"":
			ids["recipe/%s" % recipe.fx] = "Pattern %s" % recipe.fx
		elif recipe.combo != null:
			ids["recipe/%s" % recipe.combo.id] = recipe.display_name
	for file in ResourceLoader.list_directory("res://data/fusion_skills"):
		var data: FusionSkillData = load("res://data/fusion_skills/" + file)
		ids["fusion/%s" % data.id] = data.display_name
	for move: HeroMoveData in HeroMoveData.all():
		if move.owner == &"" or not _shelved(move.owner):
			ids["move/%s" % move.id] = move.display_name
	for ban: BanData in _lib.bans.values():
		ids["ban/%s" % ban.id] = ban.title() if not ban.needs_element else "Element Lock"
	for trick: TrickData in _lib.tricks.values():
		ids["trick/%s" % trick.id] = trick.display_name
	ids["other/strip_blessings"] = "Strip Blessings (Elite Healer)" # Second skill of all six.
	ids["other/world_end"] = "WISPHALO" # A rule of every fight, not of any content.
	ids["other/round_start"] = "Round 2"
	ids["other/cheer"] = "Cheer" # One blow killed two or more enemies.
	ids["other/perfect"] = "PERFECT" # One card at the maximum on an Elite or boss.
	ids["other/detonate_say"] = "Detonate line" # HaloWisp says what a Detonate did.
	# The Legendary cards of LegendEffect, and the word a passive puts over its unit.
	for id: String in ["stolen_hour", "deja_vu", "prism_night", "army_of_the_fallen", "reckoning", "shared_fate"]:
		ids["other/" + id] = id.capitalize()
	ids["other/passive"] = "Enemy passive"
	for rule: Dictionary in ElementSurges.RULES.values():
		ids["surge/%s" % rule["id"]] = rule["name"]
	var bosses: GDScript = load("res://scripts/ui/fx/boss_fx.gd")
	for unit: UnitData in _lib.units.values():
		if unit.totem:
			ids["totem/%s" % unit.id] = unit.display_name
		elif unit.id in bosses.BOSSES:
			ids["boss/%s" % unit.id] = unit.ability_name
		elif unit.resource_path.contains("/enemies/") and not unit.ability_effects.is_empty():
			ids["ability/%s" % unit.id] = "%s (%s)" % [unit.ability_name, unit.display_name]
	for skill: BossSkillData in _lib.boss_skills.values():
		ids["boss/%s" % skill.id] = skill.display_name
	for kind: StringName in load("res://scripts/ui/fx/boss_small_act.gd").LENGTHS:
		var basic: bool = kind in bosses.BOSSES
		ids["boss/%s%s" % [kind, "_attack" if basic else ""]] = String(kind).capitalize() + (" attack" if basic else "")
	for file in ResourceLoader.list_directory("res://art/fx/shots"):
		if file.ends_with(".png"):
			ids["shot/" + file.get_basename()] = file.get_basename().capitalize()
	return ids


## The effect of a spell card, as BattleStage._spell_fx picks it; "" for other cards.
func spell_id(card: CardData) -> String:
	if not card.is_castable():
		return ""
	var group: CardData.SpellGroup = load("res://scripts/ui/ui_kit.gd").spell_group_of(card)
	if group == CardData.SpellGroup.HEALING:
		return "spell/heal"
	if group == CardData.SpellGroup.BUFF:
		return "spell/buff"
	var element := _element(card.element)
	if group == CardData.SpellGroup.DEBUFF:
		return "spell/%s_debuff" % element
	return "spell/" + element + ("" if card.is_aimed() else "_strike")


## id -> how many cards use it, only for spell effects.
func users() -> Dictionary:
	var counts := {}
	for card in _lib.active_cards():
		var id := spell_id(card)
		if id != "":
			counts[id] = counts.get(id, 0) + 1
	return counts


static func _element(element: CardData.Element) -> String:
	return String(CardData.Element.keys()[element]).to_lower()


func _combo_name(fx: SkillComboData.Fx) -> String:
	for combo: SkillComboData in _lib.combos.values():
		if combo.fx == fx:
			return combo.display_name
	return String(SkillComboData.Fx.keys()[fx]).capitalize()


# ---------------------------------------------------------------- the list

## Adds what is missing as a dummy and drops what no longer exists. Returns the ids it touched.
func _shelved(hero: StringName) -> bool:
	var card: CardData = _lib.cards.get(hero)
	return card == null or card.shelved


func sync() -> Array[String]:
	var touched: Array[String] = []
	var now := expected()
	for id: String in now:
		if not entries.has(id):
			entries[id] = {"name": now[id], "status": "dummy", "look": "ugly", "made": "code", "priority": 3,
				"cost": DEFAULT_COST, "need": ""}
			touched.append("+ " + id)
	for id: String in entries.keys():
		if not now.has(id) and not _is_free(id):
			entries.erase(id)
			touched.append("- " + id)
	return touched


## What is wrong with the list; empty = fine.
func problems() -> Array[String]:
	var found: Array[String] = []
	var now := expected()
	for id: String in now:
		if not entries.has(id):
			found.append("%s is not in data/effects.json" % id)
	for id: String in entries:
		var entry: Dictionary = entries[id]
		if not now.has(id) and not _is_free(id):
			found.append("%s is on the list but not in the game" % id)
		if not GROUPS.has(id.get_slice("/", 0)):
			found.append("%s: unknown group" % id)
		if not entry.get("status") in STATUSES or not entry.get("look") in LOOKS or not entry.get("made") in MADE \
				or not PRIORITIES.has(int(entry.get("priority", 0))):
			found.append("%s: unknown status, look, made or priority" % id)
		elif entry["status"] == "final" and not entry["made"] in REAL_ART:
			found.append("%s is final without real art" % id)
	return found


## Effects that no content or code list names; whoever makes one adds it by hand.
static func _is_free(id: String) -> bool:
	return id.begins_with("other/") or id.begins_with("zone/")


func save() -> void:
	var sorted := entries.duplicate()
	sorted.sort()
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	# One line per effect, so that two branches seldom touch the same line.
	var lines: PackedStringArray = []
	for id: String in sorted:
		var entry: Dictionary = sorted[id]
		for key: String in ["priority", "cost"]:
			entry[key] = int(entry[key])
		lines.append("%s: %s" % [JSON.stringify(id), JSON.stringify(entry, "", false)])
	file.store_string("{\n" + ",\n".join(lines) + "\n}\n")


func dummies() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(entries.keys().filter(func(id: String) -> bool: return entries[id]["status"] == "dummy"))
	ids.sort_custom(_before)
	return ids


## The most seen first, then the ugliest.
func _before(a: String, b: String) -> bool:
	var x: Dictionary = entries[a]
	var y: Dictionary = entries[b]
	if int(x["priority"]) != int(y["priority"]):
		return int(x["priority"]) < int(y["priority"])
	if x["look"] != y["look"]:
		return LOOKS.find(x["look"]) < LOOKS.find(y["look"])
	return a < b


func overview() -> String:
	var used := users()
	var waiting := dummies()
	var lines: PackedStringArray = ["# Fight effects: what still needs real art", "",
		"Written by `scripts/dev/fx_list_cli.gd` from `data/effects.json`; don't edit it here.", "",
		"%d effects: %d final, %d dummy (about %d PixelLab generations)." % [entries.size(),
			entries.size() - waiting.size(), waiting.size(), _cost(waiting)], "",
		"| Group | Final | Dummy | Shows nothing | Ugly | Cost |", "|---|---|---|---|---|---|"]
	for group: String in GROUPS:
		var all := entries.keys().filter(func(id: String) -> bool: return id.get_slice("/", 0) == group)
		var open := waiting.filter(func(id: String) -> bool: return id.get_slice("/", 0) == group)
		if all.is_empty():
			continue
		lines.append("| %s | %d | %d | %d | %d | %d |" % [GROUPS[group], all.size() - open.size(), open.size(),
			_looks(open, "none"), _looks(open, "ugly"), _cost(open)])
	for priority: int in PRIORITIES:
		var part := waiting.filter(func(id: String) -> bool: return int(entries[id]["priority"]) == priority)
		if part.is_empty():
			continue
		lines.append_array(["", "## Priority %d: %s (%d, about %d generations)" % [priority, PRIORITIES[priority],
			part.size(), _cost(part)], "", "| Effect | Name | Now | Made with | Cost | To draw |", "|---|---|---|---|---|---|"])
		for id: String in part:
			var entry: Dictionary = entries[id]
			var cards := " (%d cards)" % used[id] if used.has(id) else ""
			lines.append("| `%s` | %s%s | %s | %s | %d | %s |" % [id, entry["name"], cards, entry["look"], entry["made"],
				int(entry["cost"]), entry["need"]])
	var done := entries.keys().filter(func(id: String) -> bool: return entries[id]["status"] == "final")
	done.sort()
	lines.append_array(["", "## Final (%d)" % done.size(), "", ", ".join(done.map(func(id: String) -> String: return "`%s`" % id)), ""])
	return "\n".join(lines)


func _cost(ids: Array) -> int:
	return ids.reduce(func(sum: int, id: String) -> int: return sum + int(entries[id]["cost"]), 0)


func _looks(ids: Array, look: String) -> int:
	return ids.filter(func(id: String) -> bool: return entries[id]["look"] == look).size()
