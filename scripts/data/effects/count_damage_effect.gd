class_name CountDamageEffect
extends DamageEffect
## Damage that grows with something you built up (FightCounts): the payoff card of a build.

@export var count: FightCounts.Kind = FightCounts.Kind.CARDS
## Extra damage for every `step` counted.
@export var per_count: float = 5.0
@export var per_count_level: float = 2.0
@export var step: int = 1


func get_per_count(level: int) -> float:
	return per_count + per_count_level * level


func amount_against(sim: BattleSim, target: BattleUnit, level: int) -> float:
	return super(sim, target, level) + get_per_count(level) * sim.counts.of(count, sim, target) / step


## Damage now, without the Mult, scaled to the world like the card's hit in a fight. `level` is the
## bonus level (0 = level 1). BURN and POISON look at the living enemy with the most.
func live_amount(sim: BattleSim, level: int) -> int:
	return roundi(unscaled_amount(sim, level) * sim.card_power)


## live_amount() before the card factors of the world.
func unscaled_amount(sim: BattleSim, level: int) -> float:
	var status := BattleUnit.Status.POISON if count == FightCounts.Kind.POISON else BattleUnit.Status.BURN
	var most: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if most == null or foe.get_status(status) > most.get_status(status):
			most = foe
	return exact_amount(level) + get_per_count(level) * sim.counts.of(count, sim, most) / step


func describe_in(level: int, circle: bool) -> String:
	var words: Array = FightCounts.WORDS[count]
	var per := "each %s" % words[0] if step == 1 else "every %d %s" % [step, words[1]]
	return "%s, +%s for %s" % [super(level, circle), Effect.number(get_per_count(level)), per]
