class_name BattleBot
extends RefCounted
## Plays cards like a sensible player, for headless runs. No rng.

const EPSILON := 0.0001
## A Detonate is worth it from this Mult on, unless nothing else is left to raise it with.
const DETONATE_FROM := 2.5
## Your own Detonate charges again, so it is also used when only a combo shorter than this is lost.
const SHORT_COMBO := 3
## A skill card that would hurt the combo is played anyway after this many turns: a waiting card
## does not charge the next.
const PATIENCE := 1


## Plays the skill cards and your own skills worth playing now; call it while planning. Your own
## skills are paid from `deck`, if given.
static func play_skills(sim: BattleSim, deck: FightDeck = null) -> void:
	brew_slot(sim)
	var refused := {}
	while not sim.finished and sim.planning:
		var next := _next_skill(sim, refused)
		if next == null:
			break
		if not sim.play_skill(next):
			refused[next] = true
	for row in sim.player_skill_cards():
		var cost: int = (row["card"] as CardInstance).get_cost()
		if not row["ready"] or sim.finished or sim.own_skill_refusal(row["index"]) != "" or (deck != null and cost > deck.energy):
			continue
		var outlook := sim.outlook(row["card"])
		var cheap: bool = row["combo_type"] == CardData.ComboType.DETONATE and sim.mult.streak < SHORT_COMBO
		if cheap or worth(sim, row["combo_type"], outlook) > (EPSILON if row["combo_type"] != CardData.ComboType.BRIDGE else -EPSILON):
			if sim.play_player_skill(row["index"]) and deck != null:
				deck.energy -= cost


## Brews a full or sealed slot; a full one is first put in the order of the recipe its elements
## make, if there is one.
static func brew_slot(sim: BattleSim) -> void:
	if sim.recipes.is_full() and sim.recipes.can_change():
		var key := RecipeData.key_of(sim.recipes.elements())
		for recipe in sim.recipes.list():
			if recipe.key() == key:
				for i in RecipeRules.SIZE:
					sim.recipes.move(sim.recipes.elements().find(recipe.order[i], i), i)
				break
	if sim.recipes.is_full() or sim.recipes.is_waiting():
		sim.recipes.brew()


## One whole planning phase and End turn: skill cards, own skills, affordable cards of `deck`,
## the leftovers into the recipe slot. The caller steps the sim until it plans again, handles the
## events and calls deck.new_hand() on "turn_start". Bans and tricks work on the deck too (FightDeck.bind).
static func play_turn(sim: BattleSim, deck: FightDeck = null) -> void:
	if sim.finished or not sim.planning:
		return
	if deck != null:
		deck.bind(sim)
		if sim.trick_rules != null:
			sim.trick_rules.freeze(deck.hand)
	play_skills(sim, deck)
	if deck != null:
		while not sim.finished:
			var card := pick_card(sim, deck.hand, deck.energy)
			if card == null:
				break
			# The hand stays: when the next draw would not fit any more, a poor card goes too.
			var crowded := deck.held() + deck.hand_size > sim.rules.max_hand_size
			if (not crowded and worth(sim, card.data.combo_type, sim.outlook(card)) < -0.35) or not deck.pay(card):
				break
			sim.play_spell(card, pick_focus(sim, card))
			deck.put_away(card)
			play_skills(sim, deck)
		while not sim.finished:
			var card := pick_slot(sim, deck.hand)
			if card == null or not sim.recipes.slot_card(card):
				break
			deck.take(card)
			# A curse burns in the slot: it does not go back into the deck.
			if card.data.kind != CardData.Kind.CURSE:
				deck.put_away(card)
			play_skills(sim, deck)
		deck.end_turn()
	sim.end_turn()


## The affordable card that is worth the most (ties: first); null when none is.
## `energy` below 0 means the maximum.
static func pick_card(sim: BattleSim, cards: Array[CardInstance], energy: int = -1) -> CardInstance:
	var budget := sim.rules.max_energy if energy < 0 else energy
	var best: CardInstance = null
	var best_gain := -INF
	for card in cards:
		if not card.data.is_castable() or card.get_cost() + sim.extra_cost(card) > budget or sim.card_refusal(card) != "":
			continue
		var gain := worth(sim, card.data.combo_type, sim.outlook(card))
		if gain > best_gain + EPSILON:
			best = card
			best_gain = gain
	return best


## The bomb or the leader of an Epic when this card kills it by itself; null leaves the choice to the card.
static func pick_focus(sim: BattleSim, card: CardInstance) -> BattleUnit:
	if sim.trick_rules == null:
		return null
	var picks := sim.card_picks(card)
	for unit in sim.trick_rules.prey():
		if picks.has(unit) and DamagePreview.card(sim, card, BattleSim.NO_AIM, unit).get(unit.id, {}).get("kills", false):
			return unit
	return null


## The card to put in the recipe slot: one that keeps a recipe possible, the best order first,
## then a curse that can burn, then the highest worth; any card when none does. Null when nothing
## can go in.
static func pick_slot(sim: BattleSim, cards: Array[CardInstance]) -> CardInstance:
	if not sim.recipes.can_slot():
		return null
	var best: CardInstance = null
	var best_score: Array = []
	for card in cards:
		var curse := sim.recipes.can_burn(card)
		if not (card.data.is_castable() or curse) or sim.slot_refusal(card) != "":
			continue
		var elements := sim.recipes.elements()
		elements.append(int(card.data.element))
		var right := -1
		for recipe in sim.recipes.list():
			if recipe.missing(elements) != null and not sim.recipes.eaten.has(recipe.id):
				right = maxi(right, recipe.right_count(elements))
		var score := [right, int(curse), sim.recipes.card_worth(card)]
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
			var answers: bool = (sim.boss_rules != null and sim.boss_rules.wants_detonate(sim)) \
				or (sim.boss_skills != null and sim.boss_skills.wants_detonate(sim))
			return 1.0 if sim.mult.value() >= DETONATE_FROM or answers else -1.0
	return outlook["gain"] + (0.1 if outlook["kind"] == &"bridge" else 0.0)


## The skill card to play next: the highest gain; else one that does not hurt the combo; else one
## whose combo is short or that has waited. Null when the rest is better kept.
static func _next_skill(sim: BattleSim, refused: Dictionary) -> BattleUnit:
	var best: BattleUnit = null
	var best_score := -INF
	for card in sim.ready_skills():
		if not card["playable"] or refused.has(card["unit"]):
			continue
		var gain := worth(sim, card["combo_type"], sim.outlook_skill(card["unit"]))
		if gain < -EPSILON and sim.mult.streak >= SHORT_COMBO and card["waited"] < PATIENCE:
			continue
		if gain > best_score:
			best = card["unit"]
			best_score = gain
	return best
