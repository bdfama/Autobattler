class_name AddCurseCardEffect
extends Effect
## Enemy effect: shuffles a curse card into your deck. It stays there (also after the
## fight) until you remove it at a shop or campfire.

@export var curse: CardData
@export var copies: int = 1


func apply(sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	if curse == null:
		return
	for i in copies:
		sim.add_curse_card(curse)


func describe(_level: int) -> String:
	if curse == null:
		return ""
	return "Add %s%s to your deck" % ["%d " % copies if copies > 1 else "", curse.display_name]
