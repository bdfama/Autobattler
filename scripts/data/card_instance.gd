class_name CardInstance
extends RefCounted
## A card owned during a run: the card data plus its level, uses left and attached items.

static var _next_uid: int = 1

var uid: int
var data: CardData
var level: int = 1
## For spells: uses left this run. -1 = unlimited.
var uses_left: int = -1
## For heroes: equipped gear (items and skills share the same slots, see item_slots()).
var items: Array[CardInstance] = []
## The equipped gear that is a skill (read only, equip through `items`).
var skills: Array[CardInstance]:
	get:
		var list: Array[CardInstance] = []
		for item in items:
			if item.data.kind == CardData.Kind.SKILL:
				list.append(item)
		return list
## Perks picked on level-ups (heroes and items).
var perks: Array[PerkData] = []
## Heroes: fraction of max HP missing, carried between fights (0 = healthy).
## Campfires and wells heal it.
var wound: float = 0.0


func _init(p_data: CardData = null, p_level: int = 1) -> void:
	uid = _next_uid
	_next_uid += 1
	data = p_data
	level = p_level
	if data != null and data.is_castable() and data.max_uses > 0:
		uses_left = data.max_uses


## Uses a fully refilled copy has: base, +1 per level and perk uses. -1 = unlimited.
func max_uses_now() -> int:
	if data == null or not data.is_castable() or data.max_uses <= 0:
		return -1
	return data.max_uses + level - 1 + perk_bonus(&"spell_uses")


func get_cost() -> int:
	return maxi(data.cost + perk_bonus(&"spell_cost"), 0)


## Level of the effects: the card level plus spell perks.
func effect_level() -> int:
	return level + perk_bonus(&"spell_levels")


func get_display_name() -> String:
	return data.display_name + (" Lv%d" % level if level > 1 else "")


func get_description() -> String:
	return data.build_description(effect_level()) + perk_text()


## "\nPerk: ..." lines for every picked perk, or "".
func perk_text() -> String:
	var text := ""
	for perk in perks:
		text += "\n%s: %s" % [perk.display_name, perk.build_description()]
	return text


## Sum of a run bonus field (gold_per_win, draw_bonus, energy_bonus, spell_uses) over the perks.
func perk_bonus(field: StringName) -> int:
	var total := 0
	for perk in perks:
		total += int(perk.get(field))
	return total


## Gear slots of a hero (items and skills): one per level.
func item_slots() -> int:
	return level if data.kind == CardData.Kind.HERO else 0


func has_free_item_slot() -> bool:
	return items.size() < item_slots()
