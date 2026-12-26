class_name VictoryJudge
extends RefCounted
## Which damage sources of a fight worked and which did not, for the Sources tab of
## VictoryPanel. No nodes.

const WORKED_ROWS := 4
const FAILED_ROWS := 3
## A source did "almost nothing" below this share of the average of all sources that did
## something.
const POOR_SHARE := 0.25
## Sources that can be called bad when they did (almost) nothing.
const JUDGED_KINDS: Array[StringName] = [&"spell", &"skill", &"hero_skill", &"relic"]


static func total(row: Dictionary) -> int:
	return int(row["damage"]) + int(row["healing"]) + int(row["shield"])


## One row for all basic attacks and one per reaction, whoever did them: a row per hero
## would only repeat the team list.
static func pooled(rows: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var shared: Dictionary = {}
	for row in rows:
		if row["kind"] not in [&"attack", &"reaction"]:
			result.append(row)
			continue
		var key := "%s|%s" % [row["kind"], row["id"] if row["kind"] == &"reaction" else &""]
		if not shared.has(key):
			var first := row.duplicate()
			first["by_type"] = row["by_type"].duplicate()
			if row["kind"] == &"attack":
				first["name"] = "Basic attacks"
			shared[key] = first
			result.append(first)
			continue
		var into: Dictionary = shared[key]
		for number: String in ["damage", "healing", "shield", "uses", "strong", "weak"]:
			into[number] += row[number]
		for type: StringName in row["by_type"]:
			into["by_type"][type] = int(into["by_type"].get(type, 0)) + int(row["by_type"][type])
	return result


## True when the effects only damage, heal or shield, so zeros mean they did nothing.
static func intends_numbers(effects: Array) -> bool:
	return not effects.is_empty() and effects.all(func(effect: Effect) -> bool:
		if effect is DamageEffect or effect is HealEffect or effect is BlockEffect:
			return true
		var status := effect as ApplyStatusEffect
		return status != null and status.status in [BattleUnit.Status.BURN, BattleUnit.Status.REGEN])


## Whether this source should have shown numbers. Buffs, debuffs, energy and draws don't.
static func should_have_numbers(row: Dictionary, library: ContentLibrary) -> bool:
	var id: StringName = row["id"]
	match row["kind"]:
		&"spell":
			var spell: CardData = library.card_or_player_skill(id)
			return spell != null and intends_numbers(spell.effects)
		&"skill":
			var skill: CardData = library.card_or_player_skill(id)
			if skill != null:
				return intends_numbers(skill.effects) or intends_numbers(skill.item_on_hit_effects) or skill.nth_attack_damage > 0
			var combo: SkillComboData = library.combos.get(id)
			return combo != null and intends_numbers(combo.effects)
		&"hero_skill":
			# A hero rotates through its skills: one that had no turn yet did nothing wrong.
			if int(row["uses"]) <= 0:
				return false
			var unit: BattleUnit = row["unit"]
			if id == &"ability":
				return intends_numbers(unit.ability_effects)
			if id == &"part_ability":
				return intends_numbers(unit.part_ability.get("effects", []))
			var index := String(id).get_slice("_", String(id).get_slice_count("_") - 1).to_int()
			if index < 0 or index >= HeroSkill.TEMPLATES.size():
				return false
			var template: Dictionary = HeroSkill.TEMPLATES[index]
			return template.has("damage") or (template.has("shield") and not template.has("buff"))
		&"relic":
			var relic := _relic(id, library)
			return relic != null and relic.effects.any(func(effect: RelicEffect) -> bool:
				var triggered := effect as TriggerRelicEffect
				return triggered != null and intends_numbers(triggered.effects))
	return false


static func _relic(id: StringName, library: ContentLibrary) -> RelicData:
	return SourceIcon.relic_of(id, library)


## Less than POOR_SHARE of the average of the sources that did something.
static func poor_limit(rows: Array[Dictionary]) -> float:
	var sum := 0
	var count := 0
	for row in rows:
		if row["kind"] != &"other" and total(row) > 0:
			sum += total(row)
			count += 1
	return POOR_SHARE * sum / maxi(count, 1)


static func is_poor(row: Dictionary, limit: float, library: ContentLibrary) -> bool:
	return row["kind"] in JUDGED_KINDS and (total(row) == 0 or total(row) < limit) and should_have_numbers(row, library)


## Most of its damage was lowered by the element wheel, and it stayed under the average.
static func is_resisted(row: Dictionary, limit: float) -> bool:
	return row["kind"] not in [&"other", &"attack"] and total(row) * POOR_SHARE < limit and int(row["damage"]) > 0 and int(row["weak"]) * 2 > int(row["damage"])


## The best sources by damage + healing + shield, without those listed as not working.
static func worked(rows: Array[Dictionary], library: ContentLibrary) -> Array[Dictionary]:
	var limit := poor_limit(rows)
	var listed := failed(rows, library).map(func(entry: Dictionary) -> Dictionary: return entry["row"])
	var best: Array[Dictionary] = []
	for row in rows:
		if total(row) > 0 and not is_poor(row, limit, library) and not listed.any(func(r: Dictionary) -> bool: return is_same(r, row)):
			best.append(row)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return total(a) > total(b))
	return best.slice(0, WORKED_ROWS)


## [{"row", "resisted"}]: first what did (almost) nothing, then what was mostly resisted.
static func failed(rows: Array[Dictionary], library: ContentLibrary) -> Array[Dictionary]:
	var limit := poor_limit(rows)
	var poor: Array[Dictionary] = []
	var resisted: Array[Dictionary] = []
	for row in rows:
		if is_poor(row, limit, library):
			poor.append(row)
		elif is_resisted(row, limit):
			resisted.append(row)
	poor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return total(a) < total(b))
	resisted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["weak"]) > int(b["weak"]))
	var result: Array[Dictionary] = []
	for row in poor:
		result.append({"row": row, "resisted": false})
	for row in resisted:
		result.append({"row": row, "resisted": true})
	return result.slice(0, FAILED_ROWS)


## The element most of the row's elemental damage had, NEUTRAL if none.
static func main_element(row: Dictionary) -> CardData.Element:
	var element := CardData.Element.NEUTRAL
	var most := 0
	for type: StringName in FightStatsPanel.ELEMENT_TYPES:
		if int(row["by_type"].get(type, 0)) > most:
			most = int(row["by_type"][type])
			element = FightStatsPanel.ELEMENT_TYPES[type]
	return element


## The element the row attacked with: of its elemental damage, else its unit's (basic attacks).
static func attack_element(row: Dictionary) -> CardData.Element:
	var element := main_element(row)
	if element == CardData.Element.NEUTRAL and row["kind"] == &"attack":
		element = (row["unit"] as BattleUnit).element
	return element


## The enemy element that lowered this damage, NEUTRAL if unknown.
static func resisting(row: Dictionary, enemy_elements: Array, rules: GameRules) -> CardData.Element:
	var attack := attack_element(row)
	for element: int in enemy_elements:
		if BattleSim.element_factor(rules, attack, element) < 1.0:
			return element as CardData.Element
	return CardData.Element.NEUTRAL
