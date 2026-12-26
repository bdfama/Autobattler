class_name HauntedGroveEffect
extends Effect
## Haunted Grove: for the rest of the turn every Earth card or SKILL you play from your hand calls a
## Spirit. Not a Haunted Grove itself; a second one does not add up.


func _init() -> void:
	target = Target.YOU # Nothing to aim at or click.


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	sim.counts.grove_turn = sim.turn
	sim.counts.grove_level = level
	sim.counts.grove_source = sim.current_source()


## A card of `element` from your hand resolved (SpellPlay, SkillCards); `data` is null for a SKILL.
static func on_card(sim: BattleSim, element: int, data: CardData = null) -> void:
	if sim.counts.grove_turn != sim.turn or element != CardData.Element.EARTH or sim.finished \
			or (data != null and data.effects.any(func(e: Effect) -> bool: return e is HauntedGroveEffect)):
		return
	SpiritEffect.new().summon(sim, sim.counts.grove_level, sim.counts.grove_source, CardData.Element.EARTH)
	BuildRelics.flush(sim) # A Spirit that made room may have something to say.


func describe(level: int) -> String:
	var spirit := SpiritEffect.new()
	return "This turn, each Earth card you play calls a Spirit for %d turns: %d HP, %d ATTACK" % [spirit.turns,
		roundi(spirit.hp + spirit.hp_per_level * level), roundi(spirit.attack + spirit.attack_per_level * level)]
