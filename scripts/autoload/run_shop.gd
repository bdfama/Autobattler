class_name RunShop
extends RefCounted
## The shop of a run: free offers, leaving, buying, rerolls, interest, services and recipe packs.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## Gold the gold you hold now earns when you win a fight.
static func interest(run: Node) -> int:
	if run.rules.interest_step <= 0:
		return 0
	return mini(run.gold / run.rules.interest_step, run.rules.interest_max)


## What the won fight of this node gives away, in this order and only what there is:
## {"kind": &"totem" | &"relic" | &"card", "options": Array, "picks": int}.
## Empty in Eternal and on a node without a fight (the SHOP nodes of old saves). Picks (next_pick) are not in it.
static func free_offers(run: Node) -> Array[Dictionary]:
	var free: Array[Dictionary] = []
	if run.is_eternal() or run.current_node < 0 or not run.map[run.current_node].is_battle():
		return free
	var add := func(kind: StringName, options: Array, picks: int) -> void:
		if not options.is_empty():
			free.append({"kind": kind, "options": options.duplicate(), "picks": picks})
	add.call(&"totem", run.totem_offer, 1)
	var chest: Dictionary = run.boss_chest if run.map[run.current_node].type == MapNode.Type.BOSS else {}
	if run.pending_relic_choice:
		add.call(&"relic", run.chest_relics() if run.map[run.current_node].type == MapNode.Type.BOSS else RunOffers.random_relics(run, 3), 1)
	# The elite pays in bonus gold instead; after a boss, classes that place heroes only get the CardRaise.
	if not (run.is_elite_node() or (run.places_heroes() and run.map[run.current_node].type == MapNode.Type.BOSS)):
		var picks := 1
		var count: int = run.rules.reward_options
		if not chest.is_empty():
			picks = int(chest["card_picks"])
			count = int(chest["card_options"])
		var cards: Array[CardData] = run.reward_cards(count)
		add.call(&"card", cards, mini(picks, cards.size()))
	return free


## Leaves the shop. `unsold` (the keys of open_shop(), only what is still for sale) is kept if the
## shop is locked; a lock lasts one shop. Free offers still open are gone (pending picks stay).
## After a world's boss the next world starts now.
static func leave_shop(run: Node, unsold: Dictionary = {}) -> void:
	run.shop_kept = {}
	if run.shop_locked:
		for key: String in ["heroes", "gear", "cards"]:
			var cards: Array[CardData] = []
			cards.assign(unsold.get(key, []))
			run.shop_kept[key] = cards
		var relic_list: Array[RelicData] = []
		relic_list.assign(unsold.get("relics", []))
		run.shop_kept["relics"] = relic_list
		var packs: Array[StringName] = []
		packs.assign(unsold.get("packs", []))
		run.shop_kept["packs"] = packs
	run.shop_locked = false
	run._drop_free_offers()
	if run.pending_next_act:
		run.start_next_act()
	else:
		run.changed.emit()


## Shop price of the next level of a spell: that of its lowest copy.
static func upgrade_price(run: Node, data: CardData) -> int:
	var level: int = run.copies_of(data).map(func(c: CardInstance) -> int: return c.level).min()
	return run.rules.upgrade_spell_prices[clampi(level, 1, run.rules.upgrade_spell_prices.size()) - 1]


## 0 when there is nothing to upgrade.
static func cheapest_upgrade(run: Node) -> int:
	var prices: Array = run.upgradable_spells().map(func(c: CardInstance) -> int: return upgrade_price(run, c.data))
	return 0 if prices.is_empty() else prices.min()


static func reroll_price(run: Node) -> int:
	return run.rules.reroll_price + run.rules.reroll_price_step * run.shop_rerolls


## Pays for new offers; the shop screen then draws them. False when short of gold.
static func reroll_shop(run: Node) -> bool:
	var price := reroll_price(run)
	if run.gold < price:
		return false
	run.shop_locked = false # New offers were asked for.
	run.shop_rerolls += 1 # Before paying, so `changed` already sees the new price.
	return run.spend_gold(price)


## The one service this shop offers, out of those of use now: &"remove", &"upgrade", &"heal", &"retrain" or &"".
## Always the healing while you have less than half your HP.
static func shop_service(run: Node) -> StringName:
	if run.hp * 2 < run.max_hp:
		return &"heal"
	var of_use: Array[StringName] = []
	if run.deck.size() > 1:
		of_use.append(&"remove")
	if not run.upgradable_spells().is_empty():
		of_use.append(&"upgrade")
	if run.needs_healing():
		of_use.append(&"heal")
	if not Retrain.heroes(run).is_empty():
		of_use.append(&"retrain")
	return &"" if of_use.is_empty() else of_use[run.rng.randi_range(0, of_use.size() - 1)]


## Pays for a pack and returns its cards; the player takes one with acquire() for free.
## Empty and nothing paid when short of gold or of cards. Recipe packs: open_recipe_pack().
static func open_pack(run: Node, kind: StringName) -> Array[CardData]:
	var cards: Array[CardData] = []
	if kind != &"recipes":
		cards.assign(run.pack_state.open(run, kind))
	return cards


## Up to `count` pages of the shop pack: unknown recipes only.
static func random_recipes(run: Node, count: int) -> Array[RecipeData]:
	var picked: Array[RecipeData] = []
	var unknown: Array = run._recipe_pack_pool()
	for i in mini(count, unknown.size()):
		picked.append(unknown.pop_at(run.rng.randi_range(0, unknown.size() - 1)))
	return picked


## Pays for a recipe pack and returns its pages; the player takes one with apply_recipe_page()
## for free. Empty and nothing paid when short of gold or recipes are off.
static func open_recipe_pack(run: Node) -> Array[RecipeData]:
	var pages: Array[RecipeData] = []
	pages.assign(run.pack_state.open(run, &"recipes"))
	return pages


## Card price, more for every level above 1 that the hero comes back with.
static func buy_back_price(run: Node, hero: CardInstance) -> int:
	return hero.data.get_shop_price() + run.rules.buy_back_level_price * (_return_level(hero) - 1)


## Room in the roster for this fallen hero, who was not bought back before.
static func can_buy_back(run: Node, hero: CardInstance) -> bool:
	return run.places_heroes() and run.fallen.has(hero) and not hero.bought_back and run.heroes().size() < run.roster_limit()


## Pays for a fallen hero, who returns to the bench one level lower (lower()). "" if that can't be done.
static func buy_back(run: Node, hero: CardInstance) -> String:
	var price := buy_back_price(run, hero) # Before the level drops.
	if not can_buy_back(run, hero) or run.gold < price:
		return ""
	run.fallen.erase(hero)
	lower(hero)
	run.deck.append(hero)
	run.spend_gold(price) # Emits `changed`.
	return "%s joins your bench." % hero.data.display_name


static func _return_level(hero: CardInstance) -> int:
	return maxi(hero.level - 1, 1)


## What coming back costs a hero: a level, and from level 2 its newest perk while it has another.
static func lower(hero: CardInstance) -> void:
	if hero.level == 2 and hero.perks.size() > 1:
		hero.perks.pop_back()
	hero.level = _return_level(hero)
	if hero.uses_kit():
		hero.part_level = hero.level
	hero.bought_back = true


## A throwaway copy of a fallen hero as it would come back. Changes nothing.
static func returning_hero(hero: CardInstance) -> CardInstance:
	var copy := CardInstance.new(hero.data, hero.level)
	copy.part = hero.part
	copy.part_level = hero.part_level
	copy.origin = hero.origin
	copy.perks = hero.perks.duplicate()
	copy.skill_picks = hero.skill_picks.duplicate()
	copy.scars = hero.scars
	lower(copy)
	return copy


## The fallen heroes a shop sells, highest level first; never one that was bought back before.
static func shop_fallen(run: Node) -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	if run.places_heroes():
		list.assign(run.fallen.filter(func(c: CardInstance) -> bool: return not c.bought_back))
		list.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
			return a.level > b.level or (a.level == b.level and a.uid < b.uid))
	return list.slice(0, run.SHOP_FALLEN)


## Pay gold to heal yourself and all heroes, in any shop and as often as you like. False when
## short of gold or nobody is hurt.
static func buy_heal(run: Node) -> bool:
	if not run.needs_healing() or not run.spend_gold(run.rules.heal_price):
		return false
	run.hp = mini(run.hp + int(run.max_hp * run.rules.heal_percent / 100.0), run.max_hp)
	run.heal_heroes(run.rules.heal_percent / 100.0)
	run.changed.emit()
	return true
