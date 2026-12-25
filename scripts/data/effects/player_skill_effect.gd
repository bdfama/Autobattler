class_name PlayerSkillEffect
extends Effect
## The own skills with a rule of their own. The rules are in UltimateRules (the first four) and
## PlayerSkillRules (the signatures); every number is in `values`.

enum Mode {
	DRAGONFALL, ## Ultimate of David: a blow on everybody, then every hero strikes.
	LEGION, ## Ultimate of David: the fallen rise and nobody can die.
	STARFALL, ## Ultimate of Gwyn: a meteor per card played.
	OATH, ## Ultimate of Gwyn: HP for a blow on one enemy.
	WAR_HORN, ## The skill of the chosen hero is ready.
	COME_AT_ME, ## All enemies attack You and get their hits back.
	BANNER, ## A banner on a cell for the whole fight.
	MIRROR, ## The next enemy skill goes back to its caster.
	ECHO, ## The next card from the hand goes off twice.
	TOTALITY, ## Cards from the hand hit the whole field this turn.
}

@export var mode: Mode = Mode.ECHO
## What it says, with {placeholders} of `values`.
@export_multiline var text: String = ""
## Numbers by name; "<name>_per_level" comes on top per level above 1.
@export var values: Dictionary = {}


func _init() -> void:
	target = Target.SELF


func at(key: String, level: int = 0) -> float:
	return float(values.get(key, 0.0)) + float(values.get(key + "_per_level", 0.0)) * level


## `values` at a level, as texts show them.
func filled(level: int) -> Dictionary:
	var out := {}
	for key: String in values:
		if not key.ends_with("_per_level"):
			out[key] = number(at(key, level))
	return GameRules.attack_placeholders(out, values)


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	if mode <= Mode.OATH:
		sim.ultimates.resolve(sim, self, level)
	else:
		sim.skill_rules.use(sim, self, level)


func describe(level: int) -> String:
	return text.format(filled(level))


func describe_in(level: int, _circle: bool) -> String:
	return describe(level)
