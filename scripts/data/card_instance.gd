class_name CardInstance
extends RefCounted
## A card in the player's run deck: the card data plus its upgrade level.

var data: CardData
var level: int = 0


func _init(p_data: CardData = null, p_level: int = 0) -> void:
	data = p_data
	level = p_level


func get_cost() -> int:
	return data.cost


func get_display_name() -> String:
	return data.display_name + "+".repeat(level)


func get_description() -> String:
	return data.build_description(level)


func can_upgrade() -> bool:
	return level < data.max_level


func to_dict() -> Dictionary:
	return {"id": String(data.id), "level": level}
