class_name CombatSim
extends RefCounted
## Pure combat logic. Runs a whole fight at once and returns a list of events.
## No nodes, no timers: the same seed always gives the same fight.
## CombatView plays the events back with animations.
##
## Turn order: hero turn (draw, auto-play cards left to right while energy lasts),
## then every living enemy does its next action.

const MAX_TURNS := 40

var hero: Combatant
var enemies: Array[Combatant] = []
var hero_data: HeroData
var draw_pile: Array[CardInstance] = []
var discard_pile: Array[CardInstance] = []
var hand: Array[CardInstance] = []
var energy: int = 0
var turn: int = 0
var events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()


func _init(p_hero: HeroData, hero_hp: int, deck: Array[CardInstance], enemy_list: Array[EnemyData], seed_value: int) -> void:
	rng.seed = seed_value
	hero_data = p_hero
	hero = Combatant.new()
	hero.id = "hero"
	hero.display_name = p_hero.display_name
	hero.is_player = true
	hero.max_hp = p_hero.max_hp
	hero.hp = clampi(hero_hp, 1, p_hero.max_hp)
	for i in enemy_list.size():
		var data := enemy_list[i]
		var enemy := Combatant.new()
		enemy.id = "enemy_%d" % i
		enemy.display_name = data.display_name
		enemy.enemy_data = data
		enemy.max_hp = data.max_hp
		enemy.hp = data.max_hp
		enemies.append(enemy)
	draw_pile = deck.duplicate()
	_shuffle(draw_pile)


## Runs the whole fight. Result is the last event: {"type": "combat_end", "winner": ...}.
func run() -> Array[Dictionary]:
	for enemy in enemies:
		_choose_next_action(enemy, 0)
	_emit("combat_start", {})
	while turn < MAX_TURNS:
		turn += 1
		_emit("turn_start", {"turn": turn})
		_hero_turn()
		if _is_over():
			break
		_enemy_turn()
		if _is_over():
			break
	var winner := "draw"
	if not hero.is_alive():
		winner = "enemies"
	elif _living(enemies).is_empty():
		winner = "hero"
	_emit("combat_end", {"winner": winner, "hero_hp": hero.hp, "turns": turn})
	return events


# ---------------------------------------------------------------- turns

func _hero_turn() -> void:
	hero.block = 0
	_tick_statuses(hero)
	if not hero.is_alive():
		return
	energy = hero_data.energy_per_turn
	draw_cards(hero_data.cards_per_turn)
	while not _is_over():
		var card := _next_playable_card()
		if card == null:
			break
		hand.erase(card)
		energy -= card.get_cost()
		_emit("card_played", {
			"card_id": String(card.data.id),
			"name": card.get_display_name(),
			"level": card.level,
			"energy_left": energy,
		})
		for effect in card.data.effects:
			if effect != null:
				effect.apply(self, hero, card.level)
		discard_pile.append(card)
	discard_pile.append_array(hand)
	hand.clear()


func _enemy_turn() -> void:
	for i in enemies.size():
		var enemy := enemies[i]
		if not enemy.is_alive() or not hero.is_alive():
			continue
		enemy.block = 0
		_tick_statuses(enemy)
		if not enemy.is_alive() or enemy.next_action == null:
			continue
		var action := enemy.next_action
		_emit("enemy_action", {"actor": enemy.id, "name": action.display_name})
		for effect in action.effects:
			if effect != null:
				effect.apply(self, enemy, 0)
		_choose_next_action(enemy, turn)


func _next_playable_card() -> CardInstance:
	for card in hand:
		if card.get_cost() <= energy:
			return card
	return null


func _choose_next_action(enemy: Combatant, turn_index: int) -> void:
	var actions := enemy.enemy_data.actions
	if actions.is_empty():
		enemy.next_action = null
	elif enemy.enemy_data.random_order:
		enemy.next_action = actions[rng.randi_range(0, actions.size() - 1)]
	else:
		enemy.next_action = actions[turn_index % actions.size()]


func _tick_statuses(unit: Combatant) -> void:
	var burn := unit.get_status(Combatant.Status.BURN)
	if burn > 0:
		lose_hp(unit, burn, "Burn")
		unit.change_status(Combatant.Status.BURN, -1)
	var poison := unit.get_status(Combatant.Status.POISON)
	if poison > 0 and unit.is_alive():
		lose_hp(unit, poison, "Poison")
		unit.change_status(Combatant.Status.POISON, -1)
	var regen := unit.get_status(Combatant.Status.REGEN)
	if regen > 0 and unit.is_alive():
		heal(unit, regen)
		unit.change_status(Combatant.Status.REGEN, -1)
	if unit.get_status(Combatant.Status.WEAK) > 0:
		unit.change_status(Combatant.Status.WEAK, -1)


# ---------------------------------------------------------------- API for effects

func get_targets(source: Combatant, target: Effect.Target) -> Array[Combatant]:
	var opponents: Array[Combatant] = _living(enemies) if source.is_player else _living([hero] as Array[Combatant])
	var allies: Array[Combatant] = _living([hero] as Array[Combatant]) if source.is_player else _living(enemies)
	var result: Array[Combatant] = []
	match target:
		Effect.Target.ENEMY:
			if not opponents.is_empty():
				result.append(opponents[0])
		Effect.Target.RANDOM_ENEMY:
			if not opponents.is_empty():
				result.append(opponents[rng.randi_range(0, opponents.size() - 1)])
		Effect.Target.ALL_ENEMIES:
			result = opponents
		Effect.Target.SELF:
			if source.is_alive():
				result.append(source)
		Effect.Target.ALL_ALLIES:
			result = allies
	return result


func deal_damage(source: Combatant, target: Combatant, amount: int) -> void:
	if not target.is_alive():
		return
	var damage := amount + source.get_status(Combatant.Status.STRENGTH)
	if source.get_status(Combatant.Status.WEAK) > 0:
		damage = int(floor(damage * 0.75))
	damage = maxi(damage, 0)
	var blocked := mini(target.block, damage)
	target.block -= blocked
	var hp_loss := damage - blocked
	target.hp = maxi(target.hp - hp_loss, 0)
	_emit("damage", {"source": source.id, "target": target.id, "amount": hp_loss, "blocked": blocked})
	if not target.is_alive():
		_emit("died", {"target": target.id})


## HP loss that ignores block (Burn, Poison).
func lose_hp(target: Combatant, amount: int, cause: String) -> void:
	if not target.is_alive():
		return
	target.hp = maxi(target.hp - amount, 0)
	_emit("lose_hp", {"target": target.id, "amount": amount, "cause": cause})
	if not target.is_alive():
		_emit("died", {"target": target.id})


func gain_block(target: Combatant, amount: int) -> void:
	target.block += amount
	_emit("block", {"target": target.id, "amount": amount})


func heal(target: Combatant, amount: int) -> void:
	var before := target.hp
	target.hp = mini(target.hp + amount, target.max_hp)
	_emit("heal", {"target": target.id, "amount": target.hp - before})


func add_status(target: Combatant, status: Combatant.Status, stacks: int) -> void:
	target.change_status(status, stacks)
	_emit("status", {"target": target.id, "status": Combatant.STATUS_NAMES[status], "stacks": stacks})


func draw_cards(count: int) -> void:
	var drawn: PackedStringArray = []
	for i in count:
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile = discard_pile.duplicate()
			discard_pile.clear()
			_shuffle(draw_pile)
			_emit("reshuffle", {})
		var card: CardInstance = draw_pile.pop_back()
		hand.append(card)
		drawn.append(card.get_display_name())
	_emit("draw", {"cards": drawn})


func gain_energy(amount: int) -> void:
	energy += amount
	_emit("energy", {"amount": amount, "energy": energy})


# ---------------------------------------------------------------- helpers

func _is_over() -> bool:
	return not hero.is_alive() or _living(enemies).is_empty()


func _living(units: Array[Combatant]) -> Array[Combatant]:
	var alive: Array[Combatant] = []
	for unit in units:
		if unit.is_alive():
			alive.append(unit)
	return alive


## Fisher-Yates with our own RNG, so the shuffle follows the seed.
func _shuffle(cards: Array[CardInstance]) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


## Every event carries a snapshot of all units, so the view never has to recompute state.
func _emit(type: String, data: Dictionary) -> void:
	data["type"] = type
	var units := {"hero": hero.snapshot()}
	for enemy in enemies:
		units[enemy.id] = enemy.snapshot()
	data["units"] = units
	data["energy"] = energy
	events.append(data)
