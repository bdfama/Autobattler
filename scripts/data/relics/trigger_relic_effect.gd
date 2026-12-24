class_name TriggerRelicEffect
extends RelicEffect
## Runs a list of Effects when something happens in the fight. Effect levels rise by one
## per world, so amounts with `per_level` keep up with the enemies.

enum Trigger {
	FIGHT_START,
	FIRST_ATTACK, ## The first basic attack of each hero and of You.
	EARLY_ATTACK, ## Every basic attack in the first `seconds` seconds.
	AT_TIME, ## Once, `seconds` seconds into the fight.
	EVERY, ## Every `seconds` seconds.
	ENEMY_DIED,
	HALF_HP, ## The first time each hero or You drops below half HP; that unit is the source.
	CARD_PLAYED,
}

@export var trigger: Trigger = Trigger.FIRST_ATTACK
@export var seconds: int = 5
@export var element: CardData.Element = CardData.Element.NEUTRAL
## Every hero and You run the effects (use target SELF). Otherwise You are the source.
@export var for_everyone: bool = false
@export var effects: Array[Effect] = []
## Mana for every hero and You.
@export var mana: int = 0


func on_battle_start(sim: BattleSim) -> void:
	if trigger == Trigger.FIGHT_START:
		_run(sim)


func on_second(sim: BattleSim, second: int) -> bool:
	if (trigger == Trigger.AT_TIME and second == seconds) or (trigger == Trigger.EVERY and second % seconds == 0):
		return _run(sim)
	return false


func on_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> bool:
	if trigger == Trigger.FIRST_ATTACK and unit.attacks_made == 1:
		return sim.apply_relic_effects(effects, unit, element, foe)
	if trigger == Trigger.EARLY_ATTACK and sim.tick <= seconds * BattleSim.TICKS_PER_SECOND:
		return sim.apply_relic_effects(effects, unit, element, foe)
	return false


func on_enemy_died(sim: BattleSim) -> bool:
	return trigger == Trigger.ENEMY_DIED and _run(sim)


func on_half_hp(sim: BattleSim, unit: BattleUnit) -> bool:
	return trigger == Trigger.HALF_HP and sim.apply_relic_effects(effects, unit, element)


func on_card_played(sim: BattleSim) -> bool:
	return trigger == Trigger.CARD_PLAYED and _run(sim)


func _run(sim: BattleSim) -> bool:
	var sources: Array[BattleUnit] = [sim.commander]
	if for_everyone:
		sources = sim.everyone()
	for source in sources:
		sim.apply_relic_effects(effects, source, element)
	if mana > 0:
		for unit in sim.everyone():
			sim.gain_mana(unit, GameRules.charge_share(mana))
	return true


func describe() -> String:
	var parts: PackedStringArray = []
	for effect in effects:
		if effect == null:
			continue
		var text := effect.describe(0)
		if element != CardData.Element.NEUTRAL:
			text = text.replace(" damage", " %s damage" % CardData.element_name(element))
		var growth: Variant = effect.get("per_level")
		if growth != null and growth > 0:
			text += " (+%d per world)" % growth
		parts.append(text)
	if mana > 0:
		parts.append("Everyone is %s closer to their next skill" % GameRules.charge_text(GameRules.charge_share(mana)))
	return "%s: %s" % [_when(), ", ".join(parts)]


func _when() -> String:
	var who := ", for everyone" if for_everyone else ""
	match trigger:
		Trigger.FIGHT_START:
			return "Start of the fight" + who
		Trigger.FIRST_ATTACK:
			return "Everyone's first attack"
		Trigger.EARLY_ATTACK:
			return "Every attack in the first %s" % GameRules.turns_text(seconds)
		Trigger.AT_TIME:
			return "After %s%s" % [GameRules.turns_text(seconds), who]
		Trigger.EVERY:
			return "Every %s%s" % [GameRules.turns_text(seconds), who]
		Trigger.ENEMY_DIED:
			return "When an enemy dies" + who
		Trigger.HALF_HP:
			return "The first time a hero or You drops below half HP"
	return "When you play a card" + who
