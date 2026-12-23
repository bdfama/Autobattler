class_name BattleBot
extends RefCounted
## Plays cards like a sensible player, for headless runs. No rng.

## A skill card that neither raises nor lowers the Mult is played when this much fight time is left.
const LAST_SECONDS := 1.5
const EPSILON := 0.0001
## A Detonate is worth it from this Mult on, unless nothing else is left to raise it with.
const DETONATE_FROM := 2.5
## Your own Detonate charges again, so it is also used when only a combo shorter than this is lost.
const SHORT_COMBO := 3
## Seconds a companion's card that does not raise the Mult waits for a better moment.
const COMPANION_WAIT := 2.0
const COMPANION_WAIT_MAX := 6.0


## Plays the skill cards and your own skills worth playing now; call it after every step.
static func play_skills(sim: BattleSim) -> void:
	if sim.recipes.is_waiting():
		sim.recipes.brew()
	while true:
		var next := _raising(sim)
		if next == null:
			next = _expiring(sim)
		if next == null:
			next = _waiting(sim)
		if next == null or not sim.play_skill(next):
			break
	for row in sim.player_skill_cards():
		if not row["ready"] or sim.finished:
			continue
		var outlook := sim.outlook(row["card"])
		var cheap: bool = row["combo_type"] == CardData.ComboType.DETONATE and sim.mult.streak < SHORT_COMBO
		if cheap or worth(sim, row["combo_type"], outlook) > (EPSILON if row["combo_type"] != CardData.ComboType.BRIDGE else -EPSILON):
			sim.play_player_skill(row["index"])


## The affordable card that is worth the most (ties: first); null when none is.
## `energy` below 0 means the maximum.
static func pick_card(sim: BattleSim, cards: Array[CardInstance], energy: int = -1) -> CardInstance:
	var budget := sim.rules.max_energy if energy < 0 else energy
	var best: CardInstance = null
	var best_gain := -INF
	for card in cards:
		if not card.data.is_castable() or card.get_cost() > budget:
			continue
		var gain := worth(sim, card.data.combo_type, sim.outlook(card))
		if gain > best_gain + EPSILON:
			best = card
			best_gain = gain
	return best


## The card to put in the recipe slot: one that keeps a recipe possible, the best order first,
## then the highest worth; any card when none does. Null when nothing can go in.
static func pick_slot(sim: BattleSim, cards: Array[CardInstance]) -> CardInstance:
	if not sim.recipes.can_slot():
		return null
	var best: CardInstance = null
	var best_score: Array = []
	for card in cards:
		if not card.data.is_castable():
			continue
		var elements := sim.recipes.elements()
		elements.append(int(card.data.element))
		var right := -1
		for recipe in sim.recipes.list():
			if recipe.missing(elements) != null:
				right = maxi(right, recipe.right_count(elements))
		var score := [right, sim.recipes.card_worth(card)]
		if best == null or score > best_score:
			best = card
			best_score = score
	return best


## A Chain card is worth what it adds to the Mult, with a bit for the effect of a Bridge; a
## Bridge a little, when none is open yet; a Detonate nothing until the Mult is high.
static func worth(sim: BattleSim, type: int, outlook: Dictionary) -> float:
	match type:
		CardData.ComboType.BRIDGE:
			return 0.05 if sim.mult.last_element != CardData.Element.NEUTRAL and not sim.mult.bridged else 0.0
		CardData.ComboType.DETONATE:
			return 1.0 if sim.mult.value() >= DETONATE_FROM or (sim.boss_rules != null and sim.boss_rules.wants_detonate(sim)) else -1.0
	return outlook["gain"] + (0.1 if outlook["kind"] == &"bridge" else 0.0)


## The playable skill card with the highest gain, if any gains.
static func _raising(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	var best_gain := EPSILON
	for card in sim.ready_skills():
		var gain := worth(sim, card["combo_type"], sim.outlook_skill(card["unit"])) if card["playable"] else 0.0
		if gain > best_gain:
			best = card["unit"]
			best_gain = gain
	return best


## Cards of companions never run out, but a waiting one does not charge the next: soon it is played
## when that costs little Mult, and later in any case.
static func _waiting(sim: BattleSim) -> BattleUnit:
	for card in sim.ready_skills():
		if not card["companion"] or not card["playable"] or card["waited"] < COMPANION_WAIT:
			continue
		if card["waited"] >= COMPANION_WAIT_MAX or sim.mult.streak < SHORT_COMBO \
				or worth(sim, card["combo_type"], sim.outlook_skill(card["unit"])) > -EPSILON:
			return card["unit"]
	return null


## Of the cards about to run out, the one after which most of the others fit. A card that would
## break the combo is left to its hero, who casts it without touching the Mult.
static func _expiring(sim: BattleSim) -> BattleUnit:
	var waiting := sim.ready_skills()
	var best: BattleUnit = null
	var best_score := -1
	for card in waiting:
		if not card["playable"] or card["time_left"] * sim.rules.skill_card_seconds > LAST_SECONDS + EPSILON \
				or worth(sim, card["combo_type"], sim.outlook_skill(card["unit"])) < -EPSILON:
			continue
		var after := TeamMult.new(sim.rules, func(_type: String, _data: Dictionary) -> void: pass)
		after.last_element = sim.mult.last_element
		after.bridged = sim.mult.bridged
		after.count_card(card["element"], 0, card["combo_type"])
		var score := 0
		for other in waiting:
			score += int(other["unit"] != card["unit"] and after.fits(other["element"]))
		if score > best_score:
			best = card["unit"]
			best_score = score
	return best
