class_name Matchup
extends RefCounted
## Which element is strong against which, as the screens say it before a fight. The rule is
## BattleSim.element_factor(); a Prismatic Paradox of the run turns it around.


static func factor(sim: BattleSim, attack: int, defense: int) -> float:
	var made := BattleSim.element_factor(sim.rules, attack, defense)
	if made != 1.0 and sim.relic_rules != null and sim.relic_rules.has(&"paradox"):
		return sim.rules.element_weak if made > 1.0 else sim.rules.element_strong
	return made


## Elements whose hits are strong on this unit; none for a neutral one.
static func weak_to(sim: BattleSim, unit: BattleUnit) -> Array[int]:
	var result: Array[int] = []
	for element in range(1, CardData.Element.size()):
		if factor(sim, element, unit.defense_element()) > 1.0:
			result.append(element)
	return result


## How a basic attack of `hero` does on `enemy`: 1 strong, -1 weak, 0 as usual.
static func of_hero(sim: BattleSim, hero: BattleUnit, enemy: BattleUnit) -> int:
	var attack := hero.element_of_hit(-1, true)
	var made := sim.relic_rules.wheel(sim, hero, enemy, attack) if sim.relic_rules != null \
			else BattleSim.element_factor(sim.rules, attack, enemy.defense_element())
	return 1 if made > 1.0 else (-1 if made < 1.0 else 0)


## The elements most enemies of these fights have (more than one on a tie) and how many of all.
static func world_elements(encounters: Array) -> Dictionary:
	var counts := {}
	var total := 0
	for encounter: EncounterData in encounters:
		for slot in encounter.enemies:
			if slot != null and slot.unit != null:
				total += 1
				var element := int(slot.unit.element)
				if element != CardData.Element.NEUTRAL:
					counts[element] = counts.get(element, 0) + 1
	var best := 0
	for element: int in counts:
		best = maxi(best, counts[element])
	return {"elements": counts.keys().filter(func(e: int) -> bool: return counts[e] == best), "count": best, "total": total}
