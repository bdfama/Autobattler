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


func describe_in(level: int, circle: bool) -> String:
	var words: Array = FightCounts.WORDS[count]
	var per := "each %s" % words[0] if step == 1 else "every %d %s" % [step, words[1]]
	return "%s, +%s for %s" % [super(level, circle), Effect.number(get_per_count(level)), per]
