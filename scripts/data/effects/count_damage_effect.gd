class_name CountDamageEffect
extends DamageEffect
## Damage that grows with something you built up (FightCounts): the payoff card of a build.

@export var count: FightCounts.Kind = FightCounts.Kind.CARDS
## Extra damage for every `step` counted.
@export var per_count: float = 5.0
@export var per_count_level: float = 2.0
@export var step: int = 1
## The most that counts; 0 = no limit.
@export var most: int = 0


func get_per_count(level: int) -> float:
	return per_count + per_count_level * level


## What `sim` counts now against `target`, up to `most`.
func counted(sim: BattleSim, target: BattleUnit) -> float:
	var found := sim.counts.of(count, sim, target)
	return minf(found, most) if most > 0 else found


func amount_against(sim: BattleSim, target: BattleUnit, level: int) -> float:
	return super(sim, target, level) + get_per_count(level) * counted(sim, target) / step


## Damage now, without the Mult, scaled to the world like the card's hit in a fight. `level` is the
## bonus level (0 = level 1). BURN looks at the living enemy with the most.
func live_amount(sim: BattleSim, level: int) -> int:
	return roundi(unscaled_amount(sim, level) * sim.card_power)


## live_amount() before the card factors of the world.
func unscaled_amount(sim: BattleSim, level: int) -> float:
	var status := BattleUnit.Status.BURN
	var burning: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if burning == null or foe.get_status(status) > burning.get_status(status):
			burning = foe
	return exact_amount(level) + get_per_count(level) * counted(sim, burning) / step


func describe_in(level: int, circle: bool) -> String:
	var words: Array = FightCounts.WORDS[count]
	var per := "each %s" % words[0] if step == 1 else "every %d %s" % [step, words[1]]
	var limit := " (at most %d)" % most if most > 0 else ""
	return "%s, +%s for %s%s" % [super(level, circle), Effect.number(get_per_count(level)), per, limit]
