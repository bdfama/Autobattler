class_name CardInstance
extends RefCounted
## A card owned during a run: the card data plus its level, uses left and attached items.

## Every hero is born Natural or Mechanic. Merging one of each makes a Hybrid.
enum Origin { NONE, NATURAL, MECHANIC, HYBRID }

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
var origin: Origin = Origin.NONE
## Hybrid heroes and fused skills: the card that was merged into this one, and its level.
## A hybrid adds rules.hybrid_stat_share of that hero's stats plus its whole ability and
## passives; a fused skill does the work of both skills in one slot.
var part: CardData
var part_level: int = 1
## Gear: stuck on its holder since a fight started. Freed at some campfires and after each world.
var locked: bool = false
## The player as a gear holder (RunState.you). Has `slots` gear slots and no unit.
var is_you: bool = false
var slots: int = 0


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
	if is_you:
		return "You"
	# A combo is as strong as its weakest half.
	var shown_level := mini(level, part_level) if fused_combo() != null else level
	return base_name() + (" Lv%d" % shown_level if shown_level > 1 else "")


## The name without the level; a fused skill has its combo's name or both names.
func base_name() -> String:
	var combo := fused_combo()
	if combo != null:
		return combo.display_name
	if part != null and data.kind == CardData.Kind.SKILL:
		return data.display_name + " + " + part.display_name
	return data.display_name


## The combo a fused skill casts: two active skills of different elements. Null otherwise.
func fused_combo() -> SkillComboData:
	if part == null or data.kind != CardData.Kind.SKILL or data.is_passive() or part.is_passive():
		return null
	if data.element == part.element:
		return null
	for combo: SkillComboData in BattleSim.combos:
		if combo.matches(data.element, part.element):
			return combo
	return null


func origin_name() -> String:
	return "Natural Mechanic" if origin == Origin.HYBRID else String(Origin.keys()[origin]).capitalize()


func get_description() -> String:
	if is_you:
		return ""
	if part == null:
		return data.build_description(effect_level()) + perk_text()
	if data.kind == CardData.Kind.HERO:
		return _hybrid_text() + perk_text()
	return _fused_text() + perk_text()


## A hybrid does both heroes' abilities and on-hit passives.
func _hybrid_text() -> String:
	var lines: PackedStringArray = [data.build_description(level)]
	# Generated hero texts hold no ability, custom descriptions do.
	if data.description == "" and data.unit != null and data.unit.has_ability():
		lines.append(data.unit.ability_text(level))
	if part.description != "" or part.unit == null:
		lines.append(part.build_description(part_level))
	else:
		if part.unit.has_ability():
			lines.append(part.unit.ability_text(part_level))
		for effect in part.unit.on_hit_effects:
			if effect != null:
				lines.append("On hit: " + effect.describe(0))
	return "\n".join(lines)


## Two active skills of different elements read as their combo, others as both texts.
func _fused_text() -> String:
	var combo := fused_combo()
	if combo != null:
		return "Full mana: %s. %s\n%s + %s" % [combo.display_name, combo.build_description(mini(effect_level(), part_level)),
			data.display_name, part.display_name]
	return data.build_description(effect_level()) + "\n" + part.build_description(part_level)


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
	if is_you:
		return slots
	return level if data.kind == CardData.Kind.HERO else 0


func has_free_item_slot() -> bool:
	return items.size() < item_slots()
