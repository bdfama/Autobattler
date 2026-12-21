class_name CardInstance
extends RefCounted
## A card owned during a run: the card data plus its level, uses left and attached items.

static var _next_uid: int = 1

var uid: int
var data: CardData
var level: int = 1
## For spells: uses left this run. -1 = unlimited.
var uses_left: int = -1
## For heroes on the board: attached item instances.
var items: Array[CardInstance] = []
## For heroes on the board: socketed skill cards.
var skills: Array[CardInstance] = []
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


func get_cost() -> int:
	return data.cost


func get_display_name() -> String:
	return data.display_name + (" Lv%d" % level if level > 1 else "")


func get_description() -> String:
	return data.build_description(level) + perk_text()


## "\nPerk: ..." lines for every picked perk, or "".
func perk_text() -> String:
	var text := ""
	for perk in perks:
		text += "\n%s: %s" % [perk.display_name, perk.build_description()]
	return text


## Sum of a run bonus field (gold_per_win, draw_bonus, energy_bonus) over the perks.
func perk_bonus(field: StringName) -> int:
	var total := 0
	for perk in perks:
		total += int(perk.get(field))
	return total


func item_slots() -> int:
	return level if data.kind == CardData.Kind.HERO else 0


## Skill sockets: 1 at level 1-2, 2 at level 3-4.
func socket_count() -> int:
	if data.kind != CardData.Kind.HERO:
		return 0
	return 1 if level <= 2 else 2


func has_free_socket() -> bool:
	return skills.size() < socket_count()


func has_free_item_slot() -> bool:
	return items.size() < item_slots()
