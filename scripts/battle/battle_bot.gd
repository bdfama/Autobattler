class_name BattleBot
extends RefCounted
## Plays cards like a sensible player, for headless runs. No rng.

const EPSILON := 0.0001
## A Detonate is worth it from this Mult on, unless nothing else is left to raise it with.
const DETONATE_FROM := 2.5
## A combo shorter than this is no reason to wait.
const SHORT_COMBO := 3
## So many enemies make a normal fight worth an ultimate, and Totality worth its card.
const CROWD := 3
## Late in a fight an ultimate is played without a high Mult too.
const ULTIMATE_FROM_TURN := 3
## Shares of your HP: Come at Me only above the first, Abyssal Oath above the second.
const TAUNT_ABOVE := 0.6
const OATH_ABOVE := 0.4
## A skill card that would hurt the combo is played anyway after this many turns: a waiting card
## does not charge the next.
const PATIENCE := 1
const WISP_FIRST := 0.3


## Plays the skill cards and your own skills worth playing now; call it while planning. Your own
## skills are paid from `deck`, if given.
static func play_skills(sim: BattleSim, deck: FightDeck = null) -> void:
	brew_slot(sim, deck)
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
		if wants_own_skill(sim, row, deck) and sim.play_player_skill(row["index"], BattleSim.NO_AIM, _own_focus(sim, row["card"])) \
				and deck != null:
			deck.energy -= cost


## Whether an own skill that is ready is worth playing now: an ultimate by the size of the fight and the Mult, a
## signature by what it is for and what it does to the combo.
static func wants_own_skill(sim: BattleSim, row: Dictionary, deck: FightDeck = null) -> bool:
	var card: CardInstance = row["card"]
	var enemies := sim.living(BattleSim.Team.ENEMY).size()
	var health := float(sim.commander.hp) / sim.commander.max_hp
	if card.data.ultimate:
		if sim._encounter_kind == EncounterData.Kind.NORMAL and enemies < CROWD:
			return false
		if PlayerSkillRules.mode_of(card.data) == PlayerSkillEffect.Mode.OATH and health < OATH_ABOVE:
			return false
		# The meter took fights to fill, so a short combo is only ended when the fight goes on for long.
		return worth(sim, row["combo_type"], sim.outlook(card)) > EPSILON \
			or (sim.turn >= ULTIMATE_FROM_TURN and sim.mult.streak < SHORT_COMBO)
	var choices := sim.own_skill_choices(row["index"])
	if not choices.is_empty():
		card = choices[PlayerSkillRules.auto_choice(sim, row["card"].data.choices)]
	var fits: bool = card.data.combo_type == CardData.ComboType.BRIDGE or sim.outlook(card)["gain"] > EPSILON \
		or (sim.mult.streak < SHORT_COMBO and not sim.outlook(card)["breaks"])
	match PlayerSkillRules.mode_of(card.data):
		PlayerSkillEffect.Mode.COME_AT_ME:
			return fits and health > TAUNT_ABOVE
		PlayerSkillEffect.Mode.BANNER:
			return sim.skill_rules.banner_cell == BattleSim.NOWHERE and sim._has_fighters()
		PlayerSkillEffect.Mode.TOTALITY:
			return fits and enemies >= CROWD and (deck == null or deck.hand.any(func(c: CardInstance) -> bool:
				return c.data.is_castable() and c.data.aims_at_enemies() and deck.cost_of(c) <= deck.energy and deck.refusal(c) == ""))
	return fits


## Abyssal Oath: the enemy with the most HP that it kills, else the one with the most HP. Null leaves the
## choice to the skill.
static func _own_focus(sim: BattleSim, card: CardInstance) -> BattleUnit:
	if PlayerSkillRules.mode_of(card.data) != PlayerSkillEffect.Mode.OATH:
		return null
	var best: BattleUnit = null
	var best_score: Array = []
	for foe in sim.living(BattleSim.Team.ENEMY):
		var seen: Dictionary = DamagePreview.card(sim, card, BattleSim.NO_AIM, foe).get(foe.id, {})
		var score := [int(seen.get("kills", false)), int(seen.get("lost", 0)), foe.hp]
		if best == null or score > best_score:
			best = foe
			best_score = score
	return best


## Brews a sealed slot, or a full one when a Detonate is worth it; that one is first put in the order
## of the recipe its elements make, if there is one. The brewed cards go to the discard of `deck`.
static func brew_slot(sim: BattleSim, deck: FightDeck = null) -> void:
	var fresh := sim.recipes.can_brew() and _detonate_now(sim)
	if not (fresh or sim.recipes.is_waiting()):
		return
	if fresh:
		var held := sim.recipes.elements()
		for recipe in sim.recipes.list():
			if recipe.fits(held):
				for i in RecipeRules.SIZE:
					var from := sim.recipes.elements().find(recipe.order[i], i)
					sim.recipes.move(from if from >= 0 else sim.recipes.elements().find(RecipeData.ANY, i), i)
				break
	var entries := sim.recipes.carried()
	if not sim.recipes.brew() or deck == null:
		return
	for entry in entries:
		var card: CardInstance = entry["card"]
		if card != null:
			deck.put_away(card)


## One whole planning phase and End turn: skill cards, own skills, affordable cards of `deck`,
## one leftover into the recipe slot. The caller steps the sim until it plans again, handles the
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
			var crowded := deck.held() + deck.hand_size > deck.hand_limit
			if (not crowded and worth(sim, card.data.combo_type, sim.outlook(card)) < -0.35) or not deck.pay(card):
				break
			sim.play_spell(card, pick_focus(sim, card))
			# The events stay for the caller; the deck acts on each one once.
			for event in sim._events:
				deck.wisp_event(event)
			deck.put_away(card)
			play_skills(sim, deck)
		var slotted := pick_slot(sim, deck.hand)
		if slotted != null and sim.recipes.slot_card(slotted):
			# Out of the deck until the brew.
			deck.take(slotted)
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
		if TippingPoint.is_card(card.data) and not TippingPoint.helps_player(sim):
			continue
		if UnitPassives.wasted(sim, card.data):
			continue
		var gain := worth(sim, card.data.combo_type, sim.outlook(card))
		if LegendCards.is_legend(card.data):
			var extra := sim.legends.bot_worth(sim, card, cards, budget)
			if extra < 0.0:
				continue
			gain += extra
		# A HaloWisp card goes first: it changes what the others are worth.
		if WispCards.is_wisp_card(card.data):
			gain += WISP_FIRST
		if gain > best_gain + EPSILON:
			best = card
			best_gain = gain
	return best


## A mob for a charm, David when he needs the heal most (DavidTarget), the bomb or the leader of an Epic when this card kills it by
## itself, or the hero a card asks for; null leaves the choice to the card.
static func pick_focus(sim: BattleSim, card: CardInstance) -> BattleUnit:
	if WispCards.is_charm(card):
		return sim.wisp_cards.best_charm(sim)
	if LegendCards.is_kind(card.data, LegendEffect.Kind.SHARED_FATE):
		return SharedFate.biggest(sim)
	if DavidTarget.takes(card.data) and DavidTarget.bot_wants(sim):
		return sim.commander
	if sim.trick_rules != null:
		var picks := sim.card_picks(card)
		for unit in sim.trick_rules.prey():
			if picks.has(unit) and DamagePreview.card(sim, card, BattleSim.NO_AIM, unit).get(unit.id, {}).get("kills", false):
				return unit
	return DavidTarget.bot_pick(sim, card.data)


## The card to put in the recipe slot: one that keeps a recipe possible, among those the best order,
## then the highest worth; any card when none does. No curses. Null when nothing can go in.
static func pick_slot(sim: BattleSim, cards: Array[CardInstance]) -> CardInstance:
	if not sim.recipes.can_slot():
		return null
	var best: CardInstance = null
	var best_score: Array = []
	for card in cards:
		if not card.data.is_castable() or LegendCards.is_legend(card.data) or sim.slot_refusal(card) != "":
			continue
		var elements := sim.recipes.elements()
		elements.append(sim.recipes.element_of(card))
		var right := -1
		for recipe in sim.recipes.list():
			if recipe.missing(elements) != null and not sim.recipes.eaten.has(recipe.id):
				right = maxi(right, recipe.right_count(elements))
		var score := [int(right >= 0), right, sim.recipes.card_worth(card)]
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
			return 1.0 if _detonate_now(sim) else -1.0
	return outlook["gain"] + (0.1 if outlook["kind"] == &"bridge" else 0.0)


## The Mult is high enough for a Detonate, or a boss wants one now.
static func _detonate_now(sim: BattleSim) -> bool:
	return sim.mult.value() >= DETONATE_FROM or (sim.boss_rules != null and sim.boss_rules.wants_detonate(sim)) \
		or (sim.boss_skills != null and sim.boss_skills.wants_detonate(sim))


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
