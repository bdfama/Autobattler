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


func _init(p_data: CardData = null, p_level: int = 1) -> void:
	uid = _next_uid
	_next_uid += 1
	data = p_data
	level = p_level
	if data != null and data.kind == CardData.Kind.SPELL and data.max_uses > 0:
		uses_left = data.max_uses


func get_cost() -> int:
	return data.cost


func get_display_name() -> String:
	return data.display_name + (" Lv%d" % level if level > 1 else "")


func get_description() -> String:
	return data.build_description(level)


func item_slots() -> int:
	return level if data.kind == CardData.Kind.HERO else 0


func has_free_item_slot() -> bool:
	return items.size() < item_slots()
