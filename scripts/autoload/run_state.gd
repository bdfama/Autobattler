extends Node
## Everything about the current run: hero, deck, HP, gold, map and position.

signal changed

enum NodeType { FIGHT, ELITE, SHOP, REST, BOSS }

const NODE_NAMES := {
	NodeType.FIGHT: "Fight",
	NodeType.ELITE: "Elite",
	NodeType.SHOP: "Shop",
	NodeType.REST: "Rest",
	NodeType.BOSS: "Boss",
}
const FLOOR_COUNT := 8
const REMOVE_PRICE := 60
const UPGRADE_PRICE := 50
const REST_HEAL_PERCENT := 30

var active: bool = false
var hero: HeroData
var hp: int = 0
var max_hp: int = 0
var gold: int = 0
var deck: Array[CardInstance] = []
## One entry per floor: an Array of NodeType choices.
var map: Array = []
var floor_index: int = 0
var current_node: NodeType = NodeType.FIGHT
var current_encounter: EncounterData
var last_gold_reward: int = 0
var last_victory: bool = false
var gems_earned: int = 0
var seed_value: int = 0
var rng := RandomNumberGenerator.new()


func start_run(p_hero: HeroData, p_seed: int = 0) -> void:
	seed_value = p_seed if p_seed != 0 else int(Time.get_unix_time_from_system())
	rng.seed = seed_value
	hero = p_hero
	max_hp = hero.max_hp
	hp = max_hp
	gold = hero.starting_gold
	deck.clear()
	for card in hero.starting_deck:
		deck.append(CardInstance.new(card))
	floor_index = 0
	gems_earned = 0
	_generate_map()
	active = true
	changed.emit()


func _generate_map() -> void:
	map.clear()
	for f in FLOOR_COUNT:
		if f == 0:
			map.append([NodeType.FIGHT])
		elif f == FLOOR_COUNT - 1:
			map.append([NodeType.BOSS])
		elif f == FLOOR_COUNT - 2:
			map.append([NodeType.REST, NodeType.SHOP])
		else:
			var choices := []
			for i in rng.randi_range(2, 3):
				choices.append(_random_node_type(f))
			map.append(choices)


func _random_node_type(floor_number: int) -> NodeType:
	var roll := rng.randi_range(1, 100)
	if floor_number >= 3 and roll <= 15:
		return NodeType.ELITE
	if roll <= 60:
		return NodeType.FIGHT
	if roll <= 80:
		return NodeType.SHOP
	return NodeType.REST


func current_choices() -> Array:
	return map[floor_index] if floor_index < map.size() else []


## Called when the player clicks a node on the map. Returns the screen to open.
func enter_node(node_type: NodeType) -> String:
	current_node = node_type
	match node_type:
		NodeType.FIGHT:
			current_encounter = _pick_encounter(EncounterData.Kind.NORMAL)
		NodeType.ELITE:
			current_encounter = _pick_encounter(EncounterData.Kind.ELITE)
		NodeType.BOSS:
			current_encounter = _pick_encounter(EncounterData.Kind.BOSS)
		NodeType.SHOP:
			return "shop"
		NodeType.REST:
			return "rest"
	return "combat"


func _pick_encounter(kind: EncounterData.Kind) -> EncounterData:
	var options := CardDB.encounters_of(kind)
	if options.is_empty():
		options = CardDB.encounters_of(EncounterData.Kind.NORMAL)
	return options[rng.randi_range(0, options.size() - 1)]


func next_combat_seed() -> int:
	return rng.randi()


## Called by the combat screen when the fight is over. Returns the next screen.
func finish_combat(winner: String, hero_hp: int) -> String:
	hp = hero_hp
	if winner != "hero":
		end_run(false)
		return "result"
	last_gold_reward = rng.randi_range(current_encounter.gold_min, current_encounter.gold_max)
	gold += last_gold_reward
	changed.emit()
	if current_node == NodeType.BOSS:
		end_run(true)
		return "result"
	return "reward"


## Called when a map node is done (after reward, shop or rest).
func advance_floor() -> void:
	floor_index += 1
	changed.emit()


func end_run(victory: bool) -> void:
	last_victory = victory
	gems_earned = floor_index * 2 + (25 if victory else 0)
	SaveManager.add_gems(gems_earned)
	SaveManager.record_run(victory, floor_index + 1)
	active = false
	changed.emit()


# ---------------------------------------------------------------- deck changes

func random_cards(count: int) -> Array[CardData]:
	var pool := CardDB.reward_pool()
	var picked: Array[CardData] = []
	while picked.size() < count and not pool.is_empty():
		var card: CardData = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		picked.append(card)
	return picked


func add_card(card: CardData) -> void:
	deck.append(CardInstance.new(card))
	changed.emit()


func remove_card(index: int) -> void:
	deck.remove_at(index)
	changed.emit()


func upgrade_card(index: int) -> void:
	if deck[index].can_upgrade():
		deck[index].level += 1
	changed.emit()


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	changed.emit()
	return true


func rest_heal() -> void:
	hp = mini(hp + int(max_hp * REST_HEAL_PERCENT / 100.0), max_hp)
	changed.emit()


## Short description of the run, used by the DevChat.
func summary() -> Dictionary:
	if not active and hero == null:
		return {"active": false}
	var cards: PackedStringArray = []
	for card in deck:
		cards.append(card.get_display_name())
	return {
		"active": active,
		"hero": String(hero.id) if hero else "",
		"hp": hp,
		"max_hp": max_hp,
		"gold": gold,
		"floor": floor_index + 1,
		"node": NODE_NAMES.get(current_node, ""),
		"encounter": String(current_encounter.id) if current_encounter else "",
		"deck": cards,
		"seed": seed_value,
	}
