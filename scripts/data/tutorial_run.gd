class_name TutorialRun
extends RefCounted
## The tutorial on top of a normal run (docs/handoff/tutorial.md). One lives in RunState.tutorial
## and is saved with the run; `run` is always RunState.

## The hero you start with, instead of the one of the starting deck.
const START_HERO := &"cryo_frame"
## The hero the first shop always sells; it can merge with START_HERO.
const SHOP_HERO := &"bloom_engine"
const NO_SHOP := Vector2i(-1, -1)

var on: bool = false
## Step ids of the guide that were shown.
var seen: Array[StringName] = []
## Gold the first shop added so that both offers can be paid, 0 if none.
var gift: int = 0
## The relic without an element that the first shop sells, &"" before that shop.
var relic_id: StringName = &""
## (act, node) of the first shop, NO_SHOP before it.
var shop_place := NO_SHOP


func mark(id: StringName) -> void:
	if not has_seen(id):
		seen.append(id)


func has_seen(id: StringName) -> bool:
	return seen.has(id)


## Skip or end of the guide; the run goes on.
func stop() -> void:
	on = false
	SaveManager.tutorial_done = true
	SaveManager.save_game()


## The class's own starting deck with START_HERO as its hero.
static func deck(player_class: PlayerClassData) -> Array[CardData]:
	var cards: Array[CardData] = []
	for card in player_class.starting_deck:
		var is_hero := card.kind == CardData.Kind.HERO and not card.is_totem()
		cards.append(CardDB.get_card(START_HERO) if is_hero else card)
	return cards


## Puts SHOP_HERO and a neutral relic in the first shop's offers (ShopStock.open) and pays the
## gift. Opening that shop again gives no second gift.
func stock_shop(run: Node, offers: Dictionary) -> void:
	var place := Vector2i(run.act, run.current_node)
	if not on or (shop_place != NO_SHOP and shop_place != place):
		return
	var price := _stock_hero(run, offers["heroes"]) + _stock_relic(run, offers["relics"])
	if shop_place != NO_SHOP:
		return
	shop_place = place
	gift = maxi(price - run.gold, 0)
	run.gold += gift
	run.changed.emit()


## Returns the price of SHOP_HERO, 0 if it can't be bought (fallen or merged).
func _stock_hero(run: Node, heroes: Array) -> int:
	var hero := CardDB.get_card(SHOP_HERO)
	if not run.can_acquire(hero):
		return 0
	if not heroes.has(hero):
		if heroes.size() < run.rules.shop_heroes - run._shop_fallen().size() or heroes.is_empty():
			heroes.append(hero)
		else:
			# A copy of your own hero stays for sale if there is another place.
			var index := heroes.size() - 1
			while index > 0 and run._is_known_hero(heroes[index]):
				index -= 1
			heroes[index] = hero
	return hero.get_shop_price()


## Returns the price of the neutral relic, 0 without one.
func _stock_relic(run: Node, relics: Array) -> int:
	var neutral := func(r: RelicData) -> bool: return r.element == CardData.Element.NEUTRAL
	var found := relics.filter(neutral)
	if found.is_empty():
		var pool: Array = run._relic_pool().filter(neutral)
		if pool.is_empty():
			return 0
		var relic: RelicData = pool[run.rng.randi_range(0, pool.size() - 1)]
		if relics.size() < run.rules.shop_relics:
			relics.append(relic)
		else:
			# A relic that fits the build stays for sale if there is another place.
			var index := relics.size() - 1
			while index > 0 and run.fits_build(relics[index]):
				index -= 1
			relics[index] = relic
		found = [relic]
	relic_id = found[0].id
	return run.relic_price(found[0])
