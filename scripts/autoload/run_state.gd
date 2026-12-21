extends Node
## Everything about the current run: deck, board, HP, gold, relics, map and position.

signal changed

const MAX_NODES_PER_FLOOR := 4

var active: bool = false
var rules: GameRules
var hp: int = 0
var max_hp: int = 0
var gold: int = 0
var deck: Array[CardInstance] = []
## Heroes that stay on the board between fights: Vector2i -> CardInstance.
var board: Dictionary = {}
var relics: Array[RelicData] = []
## Negative lasting effects from elites. Removed at the shop (gold) or a campfire.
var afflictions: Array[RelicData] = []
## What the last elite did to you, shown on the reward screen ("" = nothing).
var last_curse_text: String = ""
## The character the player chose for this run ("you").
var player_class: PlayerClassData
## Cards that leveled up and still wait for the player to pick a perk.
## Each entry: {"card": CardInstance, "options": Array[PerkData]}.
var pending_level_ups: Array[Dictionary] = []
var map: Array[MapNode] = []
var current_node: int = -1
var last_gold_reward: int = 0
var pending_relic_choice: bool = false
var last_victory: bool = false
var gems_earned: int = 0
var seed_value: int = 0
var rng := RandomNumberGenerator.new()


func start_run(p_class: PlayerClassData, p_seed: int = 0) -> void:
	rules = CardDB.rules
	player_class = p_class
	seed_value = p_seed if p_seed != 0 else int(Time.get_unix_time_from_system())
	rng.seed = seed_value
	max_hp = player_class.max_hp
	hp = max_hp
	gold = player_class.starting_gold
	deck.clear()
	board.clear()
	relics.clear()
	afflictions.clear()
	last_curse_text = ""
	pending_level_ups.clear()
	for card in SaveManager.get_deck(player_class):
		_add_or_merge(card)
	current_node = -1
	gems_earned = 0
	pending_relic_choice = false
	_generate_map()
	active = true
	changed.emit()


## 1-based floor the player is on (or about to enter).
func floor_number() -> int:
	return 1 if current_node < 0 else map[current_node].floor_index + 1


## Relics plus the class passive: everything that gives the team a passive bonus.
func bonuses() -> Array[RelicData]:
	var list: Array[RelicData] = []
	if player_class != null and player_class.passive != null:
		list.append(player_class.passive)
	list.append_array(relics)
	list.append_array(afflictions)
	return list


func hand_size() -> int:
	var size := rules.hand_size(floor_number() - 1) + perk_bonus(&"draw_bonus")
	for relic in bonuses():
		for effect in relic.effects:
			if effect != null:
				size += effect.draw_bonus()
	return size


func energy_per_fight() -> int:
	var energy := rules.energy_per_round + perk_bonus(&"energy_bonus")
	for relic in bonuses():
		for effect in relic.effects:
			if effect != null:
				energy += effect.energy_bonus()
	return energy


# ---------------------------------------------------------------- map

func _generate_map() -> void:
	map.clear()
	var floors: Array = []
	for f in rules.map_floors:
		var count := rng.randi_range(2, MAX_NODES_PER_FLOOR)
		if f == rules.map_floors - 1:
			count = 1
		var row: Array[MapNode] = []
		for i in count:
			var node := MapNode.new()
			node.index = map.size()
			node.floor_index = f
			node.x = (i + 0.5) / count
			node.type = _node_type_for_floor(f)
			if node.is_battle():
				node.encounter = _pick_encounter(node.type, f + 1)
			map.append(node)
			row.append(node)
		floors.append(row)
	# Connect each node to the closest node(s) above it, and make sure every node is reachable.
	for f in rules.map_floors - 1:
		var here: Array[MapNode] = floors[f]
		var above: Array[MapNode] = floors[f + 1]
		for node in here:
			var sorted := above.duplicate()
			sorted.sort_custom(func(a: MapNode, b: MapNode) -> bool: return absf(a.x - node.x) < absf(b.x - node.x))
			node.next.append(sorted[0].index)
			if sorted.size() > 1 and rng.randf() < 0.5:
				node.next.append(sorted[1].index)
		for target in above:
			var reached := false
			for node in here:
				reached = reached or node.next.has(target.index)
			if not reached:
				var closest := here[0]
				for node in here:
					if absf(node.x - target.x) < absf(closest.x - target.x):
						closest = node
				closest.next.append(target.index)


func _node_type_for_floor(f: int) -> MapNode.Type:
	if f == 0:
		return MapNode.Type.FIGHT
	if f == rules.map_floors - 1:
		return MapNode.Type.BOSS
	if f == rules.map_floors - 2:
		return MapNode.Type.REST
	var roll := rng.randi_range(1, 100)
	if f >= 3 and roll <= 16:
		return MapNode.Type.ELITE
	if roll <= 62:
		return MapNode.Type.FIGHT
	if roll <= 78:
		return MapNode.Type.SHOP
	if roll <= 92:
		return MapNode.Type.REST
	return MapNode.Type.TREASURE


func _pick_encounter(type: MapNode.Type, floor_no: int) -> EncounterData:
	var kind := EncounterData.Kind.NORMAL
	if type == MapNode.Type.ELITE:
		kind = EncounterData.Kind.ELITE
	elif type == MapNode.Type.BOSS:
		kind = EncounterData.Kind.BOSS
	var options := CardDB.encounters_for(kind, floor_no)
	if options.is_empty():
		options = CardDB.encounters_for(EncounterData.Kind.NORMAL, floor_no)
	return options[rng.randi_range(0, options.size() - 1)]


func available_nodes() -> Array[int]:
	var result: Array[int] = []
	if current_node < 0:
		for node in map:
			if node.floor_index == 0:
				result.append(node.index)
	else:
		result.assign(map[current_node].next)
	return result


## Moves to a map node. Returns the screen to open.
func enter_node(index: int) -> String:
	current_node = index
	changed.emit()
	match map[index].type:
		MapNode.Type.SHOP:
			return "shop"
		MapNode.Type.REST:
			return "rest"
		MapNode.Type.TREASURE:
			pending_relic_choice = true
			return "reward"
	return "battle"


func current_encounter() -> EncounterData:
	return map[current_node].encounter if current_node >= 0 else null


## Called after a battle. Returns the next screen.
func finish_battle(winner: String, player_hp: int) -> String:
	hp = player_hp
	if hp <= 0:
		end_run(false)
		return "result"
	if winner != "player":
		# Retreated: keep going without a reward. Losing to the boss ends the run.
		if map[current_node].type == MapNode.Type.BOSS:
			end_run(false)
			return "result"
		changed.emit()
		return "map"
	var encounter := current_encounter()
	last_gold_reward = rng.randi_range(encounter.gold_min, encounter.gold_max) + perk_bonus(&"gold_per_win")
	gold += last_gold_reward
	if map[current_node].type == MapNode.Type.BOSS:
		end_run(true)
		return "result"
	pending_relic_choice = map[current_node].type == MapNode.Type.ELITE
	last_curse_text = apply_elite_curse() if pending_relic_choice else ""
	changed.emit()
	return "reward"


func end_run(victory: bool) -> void:
	last_victory = victory
	gems_earned = floor_number() * 2 + (25 if victory else 0)
	SaveManager.add_gems(gems_earned)
	SaveManager.record_run(victory, floor_number())
	active = false
	changed.emit()


# ---------------------------------------------------------------- deck and board

## Cards you can draw this fight: not on the board and not attached to a hero.
func draw_pile() -> Array[CardInstance]:
	var pile: Array[CardInstance] = []
	for card in deck:
		if not is_on_board(card) and not is_attached(card):
			pile.append(card)
	return pile


func draw_hand() -> Array[CardInstance]:
	var pile := draw_pile()
	for i in range(pile.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pile[i]
		pile[i] = pile[j]
		pile[j] = tmp
	var hand := pile.slice(0, mini(hand_size(), pile.size()))
	# With an empty board, make sure the hand has at least one hero (if the deck has one).
	if board.is_empty() and not hand.any(_is_hero):
		for card in pile.slice(hand.size()):
			if _is_hero(card):
				if hand.is_empty():
					hand.append(card)
				else:
					hand[hand.size() - 1] = card
				break
	return hand


func _is_hero(card: CardInstance) -> bool:
	return card.data.kind == CardData.Kind.HERO


func is_on_board(card: CardInstance) -> bool:
	return board.values().has(card)


func is_attached(card: CardInstance) -> bool:
	for hero: CardInstance in board.values():
		if hero.items.has(card):
			return true
	return false


func hero_cell(card: CardInstance) -> Vector2i:
	for cell in board:
		if board[cell] == card:
			return cell
	return Vector2i(-1, -1)


func place_hero(card: CardInstance, cell: Vector2i) -> bool:
	if card.data.kind != CardData.Kind.HERO or not BattleSim.is_player_cell(cell) or board.has(cell):
		return false
	board[cell] = card
	changed.emit()
	return true


## Moves (or swaps) heroes on the board during preparation.
func move_hero(from: Vector2i, to: Vector2i) -> void:
	if not board.has(from) or not BattleSim.is_player_cell(to) or from == to:
		return
	var other: CardInstance = board.get(to)
	board[to] = board[from]
	if other != null:
		board[from] = other
	else:
		board.erase(from)
	changed.emit()


func attach_item(item: CardInstance, hero: CardInstance) -> bool:
	if item.data.kind != CardData.Kind.ITEM or not hero.has_free_item_slot():
		return false
	hero.items.append(item)
	changed.emit()
	return true


## A spell was cast. Returns true if it used its last charge and left the deck.
func use_spell(card: CardInstance) -> bool:
	if card.uses_left < 0:
		return false
	card.uses_left -= 1
	if card.uses_left <= 0:
		deck.erase(card)
		changed.emit()
		return true
	return false


## Adds a card. Heroes and items with the same name merge into a higher level.
## Returns a short text for the UI.
func acquire(data: CardData) -> String:
	var text := _add_or_merge(data)
	changed.emit()
	return text


func _add_or_merge(data: CardData) -> String:
	if data.merges():
		var existing := find_instance(data)
		if existing != null:
			if existing.level >= rules.max_level:
				return "%s is already max level." % data.display_name
			existing.level += 1
			_queue_level_up(existing)
			if is_on_board(existing):
				# A leveled hero leaves the board and has to be played (paid) again.
				board.erase(hero_cell(existing))
				existing.items.clear()
			return "%s reached level %d!" % [data.display_name, existing.level]
	deck.append(CardInstance.new(data))
	return "%s added to your deck." % data.display_name


# ---------------------------------------------------------------- level-up perks

const PERK_CHOICES := 3


func _queue_level_up(card: CardInstance) -> void:
	var pool := CardDB.perks_for(card.data.kind).filter(func(p: PerkData) -> bool:
		return p.stackable or not card.perks.has(p))
	var options: Array[PerkData] = []
	while options.size() < PERK_CHOICES and not pool.is_empty():
		options.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	if not options.is_empty():
		pending_level_ups.append({"card": card, "options": options})


func has_pending_level_up() -> bool:
	return not pending_level_ups.is_empty()


## Pick option `index` for the oldest pending level-up.
func choose_perk(index: int) -> PerkData:
	if pending_level_ups.is_empty():
		return null
	var entry: Dictionary = pending_level_ups.pop_front()
	var options: Array[PerkData] = entry["options"]
	var perk := options[clampi(index, 0, options.size() - 1)]
	(entry["card"] as CardInstance).perks.append(perk)
	changed.emit()
	return perk


## Every card instance in the run (deck plus items attached to heroes), once.
func all_instances() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	for card in deck:
		if not list.has(card):
			list.append(card)
		for item in card.items:
			if not list.has(item):
				list.append(item)
	return list


func perk_bonus(field: StringName) -> int:
	var total := 0
	for card in all_instances():
		total += card.perk_bonus(field)
	return total


func find_instance(data: CardData) -> CardInstance:
	for card in deck:
		if card.data == data:
			return card
	return null


## Level you would get by taking this card now (1 = new card).
func level_after_acquire(data: CardData) -> int:
	var existing := find_instance(data) if data.merges() else null
	return existing.level + 1 if existing != null else 1


func can_acquire(data: CardData) -> bool:
	return level_after_acquire(data) <= rules.max_level


# ---------------------------------------------------------------- curses

## An elite curses you: a curse card in your deck or a lasting affliction.
## Returns the text for the player, or "" if there was nothing left to give.
func apply_elite_curse() -> String:
	var options: Array = []
	options.append_array(CardDB.curse_cards())
	options.append_array(CardDB.all_afflictions().filter(func(a: RelicData) -> bool: return not afflictions.has(a)))
	if options.is_empty():
		return ""
	var picked: Variant = options[rng.randi_range(0, options.size() - 1)]
	if picked is CardData:
		deck.append(CardInstance.new(picked))
		return "The elite cursed your deck: %s (%s)" % [picked.display_name, picked.build_description()]
	afflictions.append(picked)
	return "The elite cursed you: %s (%s)" % [picked.display_name, picked.build_description()]


func curse_cards_in_deck() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	list.assign(deck.filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.CURSE))
	return list


func cleanse_affliction(affliction: RelicData) -> void:
	afflictions.erase(affliction)
	changed.emit()


## Campfire purify: removes every affliction and every curse card.
func purify() -> int:
	var count := afflictions.size()
	afflictions.clear()
	for card in curse_cards_in_deck():
		deck.erase(card)
		count += 1
	changed.emit()
	return count


func has_curses() -> bool:
	return not afflictions.is_empty() or not curse_cards_in_deck().is_empty()


func remove_card(card: CardInstance) -> void:
	if is_on_board(card):
		board.erase(hero_cell(card))
	for hero: CardInstance in board.values():
		hero.items.erase(card)
	deck.erase(card)
	changed.emit()


func random_cards(count: int) -> Array[CardData]:
	var pool := CardDB.reward_pool().filter(can_acquire)
	var picked: Array[CardData] = []
	while picked.size() < count and not pool.is_empty():
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return picked


func random_relics(count: int) -> Array[RelicData]:
	var pool := CardDB.all_relics().filter(func(r: RelicData) -> bool: return not relics.has(r))
	var picked: Array[RelicData] = []
	while picked.size() < count and not pool.is_empty():
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return picked


func add_relic(relic: RelicData) -> void:
	relics.append(relic)
	changed.emit()


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	changed.emit()
	return true


func rest_heal() -> void:
	hp = mini(hp + int(max_hp * rules.rest_heal_percent / 100.0), max_hp)
	changed.emit()


func next_battle_seed() -> int:
	return rng.randi()


## Short description of the run, used by the DevChat.
func summary() -> Dictionary:
	if not active:
		return {"active": false}
	var cards: PackedStringArray = []
	for card in deck:
		cards.append(card.get_display_name() + (" (%d uses)" % card.uses_left if card.uses_left >= 0 else ""))
	var board_text: PackedStringArray = []
	for cell in board:
		board_text.append("%s@%d,%d" % [board[cell].get_display_name(), cell.x, cell.y])
	var relic_names: PackedStringArray = []
	for relic in relics:
		relic_names.append(relic.display_name)
	var encounter := current_encounter()
	return {
		"active": active,
		"class": String(player_class.id) if player_class else "",
		"hp": hp,
		"max_hp": max_hp,
		"gold": gold,
		"floor": floor_number(),
		"node": map[current_node].label() if current_node >= 0 else "",
		"encounter": String(encounter.id) if encounter else "",
		"deck": cards,
		"board": board_text,
		"relics": relic_names,
		"afflictions": afflictions.map(func(a: RelicData) -> String: return a.display_name),
		"seed": seed_value,
	}
