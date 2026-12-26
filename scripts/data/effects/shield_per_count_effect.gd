class_name ShieldPerCountEffect
extends ShieldEffect
## `amount` of Shield for every one of something counted in the fight (FightCounts).

@export var count: FightCounts.Kind = FightCounts.Kind.OPEN_PLACES


func amount_in(sim: BattleSim, level: int) -> float:
	return exact_amount(level) * sim.counts.of(count, sim, null)


func describe_in(level: int, circle: bool) -> String:
	return "%s for each %s" % [super(level, circle), FightCounts.WORDS[count][0]]
