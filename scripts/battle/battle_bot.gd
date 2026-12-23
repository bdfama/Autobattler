class_name BattleBot
extends RefCounted
## Plays cards like a sensible player, for headless runs. No rng.

## A skill card that neither raises nor lowers the Mult is played when this much fight time is left.
const LAST_SECONDS := 1.5
const EPSILON := 0.0001


## Plays the skill cards worth playing now; call it after every step.
static func play_skills(sim: BattleSim) -> void:
	while true:
		var next := _raising(sim)
		if next == null:
			next = _expiring(sim)
		if next == null or not sim.play_skill(next):
			return


## The affordable card that adds the most to the Mult (ties: first); null when none is.
## `energy` below 0 means the maximum.
static func pick_card(sim: BattleSim, cards: Array[CardInstance], energy: int = -1) -> CardInstance:
	var budget := sim.rules.max_energy if energy < 0 else energy
	var best: CardInstance = null
	var best_gain := -INF
	for card in cards:
		if not card.data.is_castable() or card.get_cost() > budget:
			continue
		var gain := sim.mult_gain(card)
		if gain > best_gain + EPSILON:
			best = card
			best_gain = gain
	return best


## The playable skill card with the highest gain, if any gains.
static func _raising(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	var best_gain := EPSILON
	for card in sim.ready_skills():
		var gain := sim.mult_gain_skill(card["unit"]) if card["playable"] else 0.0
		if gain > best_gain:
			best = card["unit"]
			best_gain = gain
	return best


## Of the cards about to run out, the one after which most of the others fit. A card that would
## break the combo is left to its hero, who casts it without touching the Mult.
static func _expiring(sim: BattleSim) -> BattleUnit:
	var waiting := sim.ready_skills()
	var best: BattleUnit = null
	var best_score := -1
	for card in waiting:
		if not card["playable"] or card["time_left"] * sim.rules.skill_card_seconds > LAST_SECONDS + EPSILON \
				or sim.mult_gain_skill(card["unit"]) < -EPSILON:
			continue
		var after := TeamMult.new(sim.rules, func(_type: String, _data: Dictionary) -> void: pass)
		after.last_element = sim.mult.last_element
		after.count_card(card["element"], 0)
		var score := 0
		for other in waiting:
			score += int(other["unit"] != card["unit"] and after.fits(other["element"]))
		if score > best_score:
			best = card["unit"]
			best_score = score
	return best
