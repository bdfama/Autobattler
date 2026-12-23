class_name BondEffect
extends Effect
## The bond card: casts the skill you share with your beloved (BondRules).

@export var bond_id: StringName


func apply(sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	if sim.bond_rules != null:
		sim.bond_rules.cast(sim, bond_id)


## The text of the bond card comes from BondData.
func describe(_level: int) -> String:
	var data := BondData.by_id(bond_id)
	return data.skill_name if data != null else ""
