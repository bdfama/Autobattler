class_name TutorialRun
extends RefCounted
## The tutorial on top of a normal run. One lives in RunState.tutorial and is saved with the run;
## `run` is always RunState. World 1 is one fixed run (TutorialPlan), the rest is normal.

## The hero you start with, instead of the one of the starting deck.
const START_HERO := &"cryo_frame"
## The hero the first shop always sells; it can merge with START_HERO.
const SHOP_HERO := &"bloom_engine"
const ACHIEVEMENT := &"tutorial"
const NO_SHOP := Vector2i(-1, -1)

var on: bool = false
## Step ids of the guide that were shown.
var seen: Array[StringName] = []
## Gold the last shop added so that the required buys can be paid, 0 if none.
var gift: int = 0
## The relic without an element that the first shop sells, &"" before that shop.
var relic_id: StringName = &""
## (act, node) of the last fixed shop, NO_SHOP before the first.
var shop_place := NO_SHOP
## The seed of the worlds after the first, 0 once they started.
var world_seed: int = 0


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


## The guide reached its end (not a skip). True when this earned the achievement.
func finish() -> bool:
	if not on:
		return false
	stop()
	return SaveManager.earn_achievement(ACHIEVEMENT)


## The fixed part of the tutorial is what is being played.
func fixes(run: Node) -> bool:
	return on and run.act == 1


## RunState.start_tutorial(): a warrior run with the guide on. Saved decks, own skills and earlier
## runs change nothing in world 1; `p_seed` (0 = the clock) only counts after it.
static func start(run: Node, p_seed: int) -> void:
	var warrior := CardDB.get_class_data(&"warrior")
	run.start_run(warrior, TutorialPlan.SEED, deck(warrior))
	var tutorial: TutorialRun = run.tutorial
	tutorial.on = true
	tutorial.world_seed = p_seed if p_seed != 0 else int(Time.get_unix_time_from_system())
	run.player_skills = warrior.skills.duplicate()
	tutorial._fix_map(run)
	tutorial._fix_start_relics(run)
	for card: CardInstance in run.heroes():
		tutorial.fix_level_choice(run, card)
	run.changed.emit()


## The class's own starting deck with START_HERO as its hero, and a card that can go on the Player.
static func deck(player_class: PlayerClassData) -> Array[CardData]:
	var cards: Array[CardData] = []
	for card in player_class.starting_deck:
		var is_hero := card.kind == CardData.Kind.HERO and not card.is_totem()
		cards.append(CardDB.get_card(START_HERO) if is_hero else card)
	cards.append(CardDB.get_card(TutorialPlan.CARD_FOR_YOU))
	return cards


## Call before the map of a new world is made.
func next_world(run: Node) -> void:
	if world_seed == 0:
		return
	run.seed_value = world_seed
	run.rng.seed = world_seed
	world_seed = 0


# ---------------------------------------------------------------- map, picks, rewards

func _fix_map(run: Node) -> void:
	var encounters: Dictionary = CardDB.library.encounters
	run.boss_ids.assign([TutorialPlan.BOSS])
	if run.final_boss_id == TutorialPlan.BOSS:
		var others := CardDB.final_bosses().filter(func(id: StringName) -> bool: return id != TutorialPlan.BOSS)
		run.final_boss_id = others[world_seed % others.size()]
	run.used_encounters.clear()
	run.used_tricks.clear()
	for node: MapNode in run.map:
		node.encounter = encounters[TutorialPlan.ENCOUNTERS[node.floor_index]]
		var opening := TutorialPlan.OPENINGS[node.floor_index]
		node.opening = null if opening == &"" else encounters[opening]
		for part: EncounterData in [node.encounter, node.opening]:
			if part == null:
				continue
			run.used_encounters.append(part.id)
			if part.trick != null:
				run.used_tricks.append(part.trick.id)
	for node: MapNode in run.map:
		RunPassives.draw(run, node) # The fixed ones of TutorialPlan.
	run.bans.assign([{"id": TutorialPlan.BAN, "element": 0}])


## The three options stand ready, without rerolls.
func _fix_start_relics(run: Node) -> void:
	for pick: Dictionary in run.pending_picks:
		if pick["kind"] != &"relic":
			continue
		var options: Array[RelicData] = _relics(TutorialPlan.START_RELICS.keys())
		var cards := {}
		for relic in options:
			cards[relic.id] = _cards(TutorialPlan.START_RELICS[relic.id])
		pick["options"] = options
		pick["cards"] = cards
		pick["rerolls"] = run.rules.start_relic_rerolls


## The card rewards of the first fight; empty when they are drawn as normal.
func rewards(run: Node) -> Array[CardData]:
	if not fixes(run) or run.current_node != 0:
		return [] as Array[CardData]
	return _cards(TutorialPlan.REWARDS).filter(run.can_acquire)


## The relics of the first boss chest; empty when they are drawn as normal.
func boss_relics(run: Node) -> Array[RelicData]:
	if not fixes(run) or run.map[run.current_node].type != MapNode.Type.BOSS:
		return [] as Array[RelicData]
	return _relics(TutorialPlan.BOSS_RELICS).filter(func(r: RelicData) -> bool: return not run.relics.has(r))


# ---------------------------------------------------------------- level choices

## Replaces what was just rolled for `card` by the choices of the plan.
func fix_level_choice(run: Node, card: CardInstance) -> void:
	if not fixes(run) or run.pending_level_ups.is_empty():
		return
	for entry: Dictionary in run.pending_level_ups:
		if entry["card"] != card or not entry.has("level") or entry.has("ultimate"):
			continue
		if entry.has("merged") and entry["level"] == 2:
			if entry.has("passive"):
				card.perks.erase(entry["passive"])
				var passives := _perks(TutorialPlan.MERGED_PASSIVES, card)
				if passives.is_empty():
					card.perks.append(entry["passive"])
				else:
					entry["passive"] = passives[0]
					card.perks.append(passives[0])
			_set_options(entry, _perks(TutorialPlan.MERGED_PERKS, card))
		elif entry["level"] == 1 and card.data.id == START_HERO and card.part == null:
			_set_options(entry, _perks(TutorialPlan.START_PERKS, card))


## A bought Bloom Engine asks nothing: its silent choice is fixed too.
func fix_arrival(run: Node, card: CardInstance) -> void:
	if not fixes(run) or card.data.id != SHOP_HERO:
		return
	card.perks.assign([CardDB.library.perks[TutorialPlan.SHOP_HERO_PERK]])


static func _set_options(entry: Dictionary, options: Array[PerkData]) -> void:
	if not options.is_empty():
		entry["options"] = options


static func _perks(ids: Array, card: CardInstance) -> Array[PerkData]:
	var list: Array[PerkData] = []
	for id: StringName in ids:
		var perk: PerkData = CardDB.library.perks[id]
		if not card.perks.has(perk):
			list.append(perk)
	return list


# ---------------------------------------------------------------- cards and fights

## The dice of a fight's deck, so reshuffles do not depend on the seed either.
func deck_rng(run: Node) -> RandomNumberGenerator:
	if not fixes(run) or run.current_node < 0:
		return run.rng
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("tutorial deck %d" % run.current_node)
	return dice


## Puts the hand and pile of a new fight in the planned order.
func order_deck(run: Node, fight: FightDeck) -> void:
	if not fixes(run) or run.current_node < 0:
		return
	var rest: Array[CardInstance] = fight.pile.duplicate()
	var opened: Array[CardInstance] = [] # Cards of worn skills stay where they are.
	var size := 0
	for card in fight.hand:
		if fight.granted.has(card) and card.hero == null:
			opened.append(card)
		else:
			rest.append(card)
			size += 1
	rest.sort_custom(func(a: CardInstance, b: CardInstance) -> bool: return a.uid < b.uid)
	var ordered: Array[CardInstance] = []
	for id: StringName in TutorialPlan.DRAW_ORDER[run.map[run.current_node].floor_index]:
		for card in rest:
			if card.data.id == id:
				rest.erase(card)
				ordered.append(card)
				break
	ordered.append_array(rest)
	fight.hand.assign(ordered.slice(0, size) + opened)
	fight.last_drawn.assign(fight.hand)
	var pile := ordered.slice(size)
	pile.reverse() # The pile is drawn from the back.
	fight.pile.assign(pile)


## The card to put in the recipe slot this turn: the cheapest in hand that fits the next place of
## Boiling Sea. Null when nothing can go in, the slot holds something else or nothing matches.
func recipe_card(sim: BattleSim, hand: Array[CardInstance]) -> CardInstance:
	if not sim.recipes.can_slot():
		return null
	var order: Array[int] = []
	for recipe: RecipeData in CardDB.recipes_of(&"warrior"):
		if recipe.id == TutorialPlan.RECIPE:
			order.assign(recipe.order)
	var held := sim.recipes.elements()
	if held.size() >= order.size() or held != order.slice(0, held.size()):
		return null
	var best: CardInstance = null
	for card in hand:
		if card.data.is_castable() and int(card.data.element) == order[held.size()] and sim.slot_refusal(card) == "" \
				and (best == null or sim.recipes.card_worth(card) < sim.recipes.card_worth(best)):
			best = card
	return best


## A hero that falls in a won fight of world 1 is wounded, not lost: a merge needs it.
func keeps_fallen(run: Node, winner: String) -> bool:
	return fixes(run) and winner == "player"


## True at the Epic while the two heroes can still be merged.
func must_merge(run: Node) -> bool:
	return fixes(run) and run.current_node >= 0 and run.map[run.current_node].type == MapNode.Type.ELITE \
			and not merge_pair(run).is_empty()


## [keep, other] that can be merged now, SHOP_HERO as the one to keep; [] without a pair.
func merge_pair(run: Node) -> Array[CardInstance]:
	var heroes: Array[CardInstance] = run.heroes()
	heroes.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
		return int(a.data.id == SHOP_HERO) > int(b.data.id == SHOP_HERO))
	for first_only: bool in [true, false]:
		for keep in heroes:
			for other in heroes:
				var planned: bool = keep.data.id in [SHOP_HERO, START_HERO] and other.data.id in [SHOP_HERO, START_HERO]
				if (planned or not first_only) and run.can_merge_heroes(keep, other):
					return [keep, other] as Array[CardInstance]
	return [] as Array[CardInstance]


# ---------------------------------------------------------------- shops

## ShopStock.open() of a world 1 shop: fixed offers and the gift, once per shop.
func shop(run: Node) -> Dictionary:
	var plan: Dictionary = TutorialPlan.SHOPS[run.current_node]
	var heroes: Array[CardData] = _cards(plan["heroes"])
	var merged := _merged_hero(run)
	if run.current_node == 1:
		heroes.push_front(merged.data if merged != null else CardDB.get_card(START_HERO))
	run.pack_state.element = TutorialPlan.PACK_ELEMENT
	run.shop_kept = {}
	var offers := {
		"fallen": RunShop.shop_fallen(run),
		"heroes": heroes.filter(run.can_acquire),
		"gear": _cards(plan["gear"]).filter(run.can_acquire),
		"cards": _cards(plan["cards"]).filter(run.can_acquire),
		"relics": _relics(plan["relics"]).filter(func(r: RelicData) -> bool: return not run.relics.has(r)),
		"packs": TutorialPlan.SHOP_PACKS.duplicate(),
		"service": run.shop_service(),
	}
	if run.current_node == 0:
		relic_id = TutorialPlan.SHOPS[0]["relics"][0]
	var place := Vector2i(run.act, run.current_node)
	if shop_place != place:
		shop_place = place
		var price := 0
		for thing in _wanted(run):
			price += _price(run, thing)
		gift = maxi(price - run.gold, 0)
		run.gold += gift
		run.changed.emit()
	return offers


## What must still be bought in this shop, in order; only what the gold can pay.
func required(run: Node) -> Array[Resource]:
	var list: Array[Resource] = []
	var total := 0
	for thing in _wanted(run):
		if total + _price(run, thing) <= run.gold:
			total += _price(run, thing)
			list.append(thing)
	return list


## Why `price` can't be paid for `thing` (null: a reroll, pack or service) now; "" when it can.
func buy_refusal(run: Node, price: int, thing: Resource) -> String:
	var needed := required(run)
	if needed.is_empty() or needed.has(thing):
		return ""
	var total := 0
	for wanted in needed:
		total += _price(run, wanted)
	return "" if run.gold - price >= total else "Keep %d gold for %s." % [total, _names(needed)]


func leave_refusal(run: Node) -> String:
	var needed := required(run)
	return "" if needed.is_empty() else "Buy %s first." % _names(needed)


## A reroll keeps the required offers, each first in its section.
func keep_required(run: Node, list: Array, relics: bool) -> void:
	for thing in required(run):
		if (thing is RelicData) != relics or list.has(thing):
			continue
		if list.is_empty():
			list.append(thing)
		else:
			list[0] = thing


func _wanted(run: Node) -> Array[Resource]:
	var list: Array[Resource] = []
	if not fixes(run) or shop_place != Vector2i(run.act, run.current_node):
		return list
	if run.current_node == 0:
		var hero := CardDB.get_card(SHOP_HERO)
		if run.find_instance(hero) == null and run.can_acquire(hero) \
				and not run.deck.any(func(c: CardInstance) -> bool: return c.part == hero):
			list.append(hero)
	elif run.current_node == 1:
		var merged := _merged_hero(run)
		if merged != null and merged.level < 2 and run.can_acquire(merged.data):
			list.append(merged.data)
		var relic: RelicData = _relics([TutorialPlan.SHOPS[1]["relics"][0]])[0]
		if not run.relics.has(relic):
			list.append(relic)
	return list


static func _merged_hero(run: Node) -> CardInstance:
	for card: CardInstance in run.heroes():
		if card.part != null:
			return card
	return null


static func _price(run: Node, thing: Resource) -> int:
	return run.relic_price(thing) if thing is RelicData else (thing as CardData).get_shop_price()


static func _names(things: Array[Resource]) -> String:
	return " and ".join(things.map(func(r: Resource) -> String: return r.display_name))


static func _cards(ids: Array) -> Array[CardData]:
	var list: Array[CardData] = []
	for id: StringName in ids:
		list.append(CardDB.get_card(id))
	return list


static func _relics(ids: Array) -> Array[RelicData]:
	var all := {}
	for relic in CardDB.all_relics():
		all[relic.id] = relic
	var list: Array[RelicData] = []
	for id: StringName in ids:
		list.append(all[id])
	return list
