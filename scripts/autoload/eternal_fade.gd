class_name EternalFade
extends RefCounted
## Eternal switches off your relics (after fight 10, all from fight 20) and items (after fight 20,
## all from fight 30) for good, spread evenly. They move from RunState.relics to relics_off and
## from the deck to items_off; last_off names what the last win switched off. No state of its own.

const RELICS_AFTER := 10
const ITEMS_AFTER := 20
## Fights from the first one off until all are.
const SPREAD := 10


## How many of `owned` are off for Eternal fight `fight`, rounded up.
static func off_count(owned: int, fight: int, after: int) -> int:
	return mini((owned * maxi(fight - after, 0) + SPREAD - 1) / SPREAD, owned)


## The Eternal fight that comes next (in the shop and on the map); 0 before Eternal.
static func next_fight(run: Node) -> int:
	if not run.is_eternal():
		return 0
	if run.current_node < 0 or run.current_node >= run.map.size():
		return EternalPattern.fight_number(run, 0)
	return EternalPattern.fight_number(run, run.map[run.current_node].floor_index) + 1


## Offers never hold a relic that is off, and none at all once all are.
static func blocks_relic(run: Node, relic: RelicData) -> bool:
	return run.relics_off.has(relic) or next_fight(run) >= RELICS_AFTER + SPREAD


## Everything a hero wears or that waits in the bag: the items of the game are cards of kind SKILL.
static func is_item(data: CardData) -> bool:
	return data.is_gear()


## The same for items; spells and heroes are never blocked.
static func blocks_item(run: Node, data: CardData) -> bool:
	if not is_item(data):
		return false
	return next_fight(run) >= ITEMS_AFTER + SPREAD \
			or run.items_off.any(func(item: CardInstance) -> bool: return item.data == data or item.part == data)


## Call after a won Eternal fight; `fight` is the one that comes next. Random from the run's seed.
static func apply(run: Node, fight: int) -> void:
	run.last_off = PackedStringArray()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("fade:%d:%d" % [run.seed_value, fight])
	var relics_due := off_count(run.relics.size() + run.relics_off.size(), fight, RELICS_AFTER)
	while run.relics_off.size() < relics_due and not run.relics.is_empty():
		var relic: RelicData = run.relics.pop_at(dice.randi_range(0, run.relics.size() - 1))
		run.relics_off.append(relic)
		run.last_off.append(relic.display_name)
	var items: Array = run.deck.filter(func(c: CardInstance) -> bool: return is_item(c.data))
	var items_due := off_count(items.size() + run.items_off.size(), fight, ITEMS_AFTER)
	while run.items_off.size() < items_due and not items.is_empty():
		var item: CardInstance = items.pop_at(dice.randi_range(0, items.size() - 1))
		run.pending_level_ups = run.pending_level_ups.filter(func(e: Dictionary) -> bool: return e["card"] != item)
		run.remove_card(item) # Off its wearer or out of the bag.
		run.items_off.append(item)
		run.last_off.append(item.get_display_name())
	if not run.last_off.is_empty():
		run._granted.clear() # Cards that came with an item are gone with it.
		run._update_you_slots() # A relic may have given a slot.
