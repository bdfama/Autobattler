extends RefCounted
## The shop: offers, services and its screens. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


## Heroes, combat cards and gear keep their share, combat cards are drawn by rarity.
func test_spell_offers() -> void:
	var run := t._fresh_run()
	var db_lib: ContentLibrary = t.root.get_node("CardDB").library
	var fakes: Array[StringName] = []
	for i in 120:
		var fake := CardData.new()
		fake.id = StringName("fake_spell_%d" % i)
		fake.display_name = "Fake %d" % i
		fake.kind = CardData.Kind.SPELL
		fake.rarity = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE,
			CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY][i % 5]
		db_lib.cards[fake.id] = fake
		fakes.append(fake.id)
	var owned: CardData = db_lib.cards[&"fake_spell_0"] # A Common: the quota rarely holds that back.
	run.deck.assign([CardInstance.new(owned)])
	run.rng.seed = 7
	var heroes := 0
	var combat := 0
	var gear := 0
	var known := 0
	for i in 6000:
		var offer: CardData = run.random_cards(1)[0]
		heroes += int(offer.kind == CardData.Kind.HERO)
		gear += int(offer.is_gear())
		if offer.is_castable():
			combat += 1
			if offer == owned:
				known += 1
	t.check(absf(heroes / 6000.0 - t.lib.rules.hero_offer_share) < 0.03, "hero share of offers %d/6000" % heroes)
	t.check(absf(combat / float(combat + gear) - t.lib.rules.spell_offer_share) < 0.03, "combat card share %d, gear %d" % [combat, gear])
	t.check(absf(known / float(combat) - t.lib.rules.known_spell_share) < 0.04, "owned spell share %d/%d" % [known, combat])
	run.rng.seed = 21
	var first: Array[CardData] = run.random_cards(8)
	run.rng.seed = 21
	t.check(run.random_cards(8) == first, "card offers follow the run seed")
	run.rng.seed = 33
	var shop: Dictionary = run.shop_offers()
	run.rng.seed = 33
	t.check(run.shop_offers() == shop, "shop offers follow the run seed")
	for i in 200:
		shop = run.shop_offers()
		var all: Array = shop["heroes"] + shop["gear"] + shop["cards"]
		t.check(shop["heroes"].size() == t.lib.rules.shop_heroes and shop["gear"].size() == t.lib.rules.shop_gear \
				and shop["cards"].size() == t.lib.rules.shop_cards, "shop offers per kind")
		t.check(shop["heroes"].all(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO) \
				and shop["gear"].all(func(c: CardData) -> bool: return c.is_gear()) \
				and shop["cards"].all(func(c: CardData) -> bool: return c.is_castable()), "shop sections hold their kind")
		t.check(all.all(func(c: CardData) -> bool: return all.count(c) == 1), "shop offers have no duplicates")
	for id in fakes:
		db_lib.cards.erase(id)
	run.deck.clear()


## Reroll, interest and surprise pack.
func test_shop_services() -> void:
	var run := t._fresh_run()
	var shop_node := MapNode.new()
	shop_node.type = MapNode.Type.SHOP
	var fight_node := MapNode.new()
	fight_node.index = 1
	fight_node.type = MapNode.Type.FIGHT
	fight_node.encounter = t.lib.encounters[&"slimes"]
	run.map.assign([shop_node, fight_node])
	run.shop_rerolls = 0
	run.enter_node(0)
	var base: int = t.lib.rules.reroll_price
	var step: int = t.lib.rules.reroll_price_step
	run.gold = base * 2 + step
	t.check(run.reroll_price() == base and run.reroll_shop() and run.reroll_price() == base + step, "a reroll raises the price")
	t.check(run.reroll_shop() and run.gold == 0 and run.shop_rerolls == 2, "each reroll is paid")
	run.gold = run.reroll_price() - 1
	t.check(not run.reroll_shop() and run.shop_rerolls == 2 and run.gold == run.reroll_price() - 1, "no reroll without the gold")
	run.enter_node(0)
	t.check(run.reroll_price() == base, "the reroll price resets at the next node")

	run.rng.seed = 41
	var shop: Dictionary = run.shop_offers()
	var relics: Array[RelicData] = run.random_relics(t.lib.rules.shop_relics)
	var repeats := 0
	var short := 0
	for i in 100:
		var shown: Array[CardData] = []
		shown.assign(shop["heroes"] + shop["gear"] + shop["cards"])
		shop = run.shop_offers(shown)
		var next_relics: Array[RelicData] = run.random_relics(t.lib.rules.shop_relics, relics)
		repeats += int((shop["heroes"] + shop["gear"] + shop["cards"]).any(func(c: CardData) -> bool: return shown.has(c)))
		repeats += int(next_relics.any(func(r: RelicData) -> bool: return relics.has(r)))
		short += int(shop["heroes"].size() != t.lib.rules.shop_heroes or shop["gear"].size() != t.lib.rules.shop_gear
				or shop["cards"].size() != t.lib.rules.shop_cards or next_relics.size() != t.lib.rules.shop_relics)
		relics = next_relics
	t.check(repeats == 0 and short == 0, "a reroll shows new offers (%d repeats, %d short)" % [repeats, short])
	var everything: Array[CardData] = []
	everything.assign(t.root.get_node("CardDB").reward_pool())
	shop = run.shop_offers(everything)
	t.check(shop["heroes"].size() == t.lib.rules.shop_heroes and shop["cards"].size() == t.lib.rules.shop_cards,
			"shown cards fill a short section")
	var all_relics: Array[RelicData] = run.random_relics(t.lib.relics.size())
	t.check(run.random_relics(t.lib.relics.size(), all_relics.slice(1)).size() == all_relics.size(), "shown relics fill up")

	for pair: Array in [[0, 0], [9, 0], [10, 1], [99, 9], [100, 10], [500, 10]]:
		run.gold = pair[0]
		t.check(run.interest() == pair[1], "interest on %d gold" % pair[0])
	run.current_node = 1
	run.gold = 99
	run.finish_battle("player", 50)
	t.check(run.last_interest == 9 and run.gold == 99 + 9 + run.last_gold_reward, "interest on the gold before the reward")

	for kind: StringName in [&"heroes", &"cards"]:
		run.gold = t.lib.rules.pack_price
		var pack: Array[CardData] = run.open_pack(kind)
		t.check(run.gold == 0 and pack.size() == t.lib.rules.pack_options, "the %s pack is paid" % kind)
		t.check(pack.all(func(c: CardData) -> bool: return pack.count(c) == 1 and run.can_acquire(c) \
				and (c.kind == CardData.Kind.HERO if kind == &"heroes" else c.is_castable())), "the %s pack holds its kind" % kind)
		run.gold = t.lib.rules.pack_price - 1
		t.check(run.open_pack(kind).is_empty() and run.gold == t.lib.rules.pack_price - 1, "no %s pack without the gold" % kind)
	run.player_class = t.lib.classes[&"warrior"] # Recipes are per Player.
	var kinds := {}
	for i in 50:
		var sold: Array[StringName] = run.shop_packs()
		t.check(sold.size() == 2 and sold[0] != sold[1], "two different packs in a shop")
		for kind: StringName in sold:
			kinds[kind] = true
	t.check(kinds.size() == 6 and ["heroes", "cards", "element", "combo", "gear", "recipes"].all(
			func(kind: String) -> bool: return kinds.has(StringName(kind))), "shops sell all packs")
	run.player_class = null
	run.map.clear()
	run.current_node = -1
	run.gold = 0


## The shop: everything shows and stays on the 1280x720 screen.
func test_place_screens() -> void:
	await t.process_frame
	var run := t._fresh_run()
	run.gold = 999
	run.current_node = -1
	run.fallen.clear() # Left by another test.
	run.deck.assign([CardInstance.new(t.card("warrior" if t.lib.cards.has(&"warrior") else "ember_knight"))])
	for affliction: RelicData in t.root.get_node("CardDB").all_afflictions():
		run.afflictions.append(affliction)
	var shop: Control = load("res://scenes/screens/shop.tscn").instantiate()
	t.root.add_child(shop)
	await t.process_frame
	await t.process_frame
	var offers: Dictionary = shop.get("_offers")
	for key: String in offers:
		if key == "fallen" and offers[key].is_empty():
			continue # Only shown once a hero has died.
		var section := shop.find_child("Section_" + key, true, false)
		t.check(section != null and offers[key].size() > 0 and range(offers[key].size()).all(
				func(i: int) -> bool: return _offer_tile(shop, "Offer_%s_%d" % [key, i]) != null),
				"shop section %s shows its offers" % key)
	t.check(range(t.lib.rules.shop_relics).all(func(i: int) -> bool: return _offer_tile(shop, "Offer_relics_%d" % i) != null),
			"shop shows its relics")
	shop.set("_service", &"remove")
	shop.call("_build")
	await t.process_frame
	t.check(shop.find_children("Service", "Control", true, false).size() == 1, "one service")
	t.check(shop.find_children("Cleanse_*", "Button", true, false).size() == run.afflictions.size(), "a cleanse per curse")
	t._check_on_screen(shop, "shop")
	var frames := shop.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/ui/offer_tile.gd"))
	t.check(frames.size() > 5 and frames.all(func(tile: Control) -> bool: return tile.size == Vector2(132, 132)), "all offers have one size")
	var places := shop.find_children("*", "Button", true, false).map(func(n: Control) -> Rect2: return n.get_global_rect())
	places.append_array(shop.find_children("Price", "PanelContainer", true, false).map(func(n: Control) -> Rect2: return n.get_global_rect()))
	var overlaps := 0
	for i in places.size():
		for j in range(i + 1, places.size()):
			# Header relic icons may carry marks over their edge; they are not shop places.
			if places[i].position.y > 60 and places[j].position.y > 60 and places[i].intersects(places[j]):
				overlaps += 1
	t.check(overlaps == 0, "tiles, prices and buttons do not overlap: %d" % overlaps)
	var gold: int = run.gold
	var deck: int = run.deck.size()
	var bought: CardData = offers["cards"][0]
	t.check(_open_offer(shop, "Offer_cards_0") != null and run.gold == gold, "a click only opens the close-up")
	t.check(t._press(shop.get_node("OfferPopup"), "Close") and run.gold == gold and run.deck.size() == deck, "closing buys nothing")
	await t.process_frame
	t.check(shop.get_node_or_null("OfferPopup") == null, "the close-up closes")
	t.check(_buy_offer(shop, "Offer_cards_0") and run.gold == gold - bought.get_shop_price() and run.deck.size() == deck + 1, "buying a card")
	gold = run.gold
	await t.process_frame
	var price_of_relic: int = run.relic_price(shop.get("_relics")[0])
	t.check(_buy_offer(shop, "Offer_relics_0") and run.gold == gold - price_of_relic \
			and run.relics.size() == 1, "buying a relic")
	await t.process_frame
	await t.process_frame
	t.check(shop.find_child("Offer_relics_0", true, false).find_child("Sold", true, false) != null \
			and shop.find_child("Offer_cards_0", true, false).find_child("Sold", true, false) != null, "sold places")
	t._check_on_screen(shop, "shop after buying")
	shop.free()
	run.afflictions.clear()
	run.deck.clear()


## The reroll button, the surprise pack and the interest chip of the shop.
func test_shop_reroll_and_pack() -> void:
	await t.process_frame
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 11)
	run.shop_rerolls = 0
	for affliction: RelicData in t.root.get_node("CardDB").all_afflictions().slice(0, 3):
		run.afflictions.append(affliction)
	run.gold = 999
	var shop: Control = load("res://scenes/screens/shop.tscn").instantiate()
	t.root.add_child(shop)
	await t.process_frame
	shop.set("_service", &"remove")
	shop._build()
	var before: Dictionary = shop.get("_offers").duplicate()
	var relics: Array = shop.get("_relics").duplicate()
	t.check(_buy_offer(shop, "Offer_cards_0"), "buy a card before the reroll")
	await t.process_frame
	t.check(_buy_offer(shop, "Offer_relics_0"), "buy a relic before the reroll")
	var gold: int = run.gold
	var price: int = run.reroll_price()
	t.check(t._press(shop, "Reroll") and run.gold == gold - price \
			and run.reroll_price() == price + t.lib.rules.reroll_price_step, "the reroll button pays and raises the price")
	await t.process_frame
	await t.process_frame
	var after: Dictionary = shop.get("_offers")
	var old: Array = before["heroes"] + before["gear"] + before["cards"]
	# Your own hero is the one a shop always has, so it stays.
	t.check((after["heroes"] + after["gear"] + after["cards"]).all(func(c: CardData) -> bool: return not old.has(c) or run.find_instance(c) != null) \
			and shop.get("_relics").all(func(r: RelicData) -> bool: return not relics.has(r)), "a reroll draws new offers")
	t.check(shop.get("_origins") == after["heroes"].map(func(c: CardData) -> int: return run.offered_origin(c)), "new hero origins")
	t.check(shop.find_child("Sold", true, false) == null and _offer_tile(shop, "Offer_cards_0") != null \
			and _offer_tile(shop, "Offer_relics_0") != null, "sold places are filled again")
	t.check((shop.find_child("Interest", true, false).find_child("Value", true, false) as Label).text == "+%d" % run.interest(),
			"the shop shows the interest")
	t._check_on_screen(shop, "shop with 3 curses")

	run.gold = 0
	shop._build()
	for place: String in ["Offer_heroes_0", "Offer_gear_0", "Offer_cards_0", "Offer_relics_0", "Pack_0"]:
		if shop.find_child("NoPack", true, false) != null and place == "Pack_0":
			continue
		var popup := _open_offer(shop, place)
		t.check(popup != null and (popup.find_child("Buy", true, false) as Button).disabled, "%s is too expensive" % place)
		t._check_on_screen(popup, "close-up of %s" % place)
		popup.free()
	t.check((shop.find_child("Remove", true, false) as Button).disabled
			and (shop.find_child("Cleanse_0", true, false) as Button).disabled, "no services when short of gold")
	run.gold = t.lib.rules.cleanse_price
	shop._build()
	var curses: int = run.afflictions.size()
	t.check(t._press(shop, "Cleanse_0") and run.afflictions.size() == curses - 1 and run.gold == 0, "cleansing")

	for kind: StringName in [&"heroes", &"cards"]:
		var packs: Array[StringName] = [kind]
		shop.set("_packs", packs)
		shop.get("_sold").erase("pack0")
		run.gold = t.lib.rules.pack_price - 1
		shop._build()
		var poor := _open_offer(shop, "Pack_0")
		t.check((poor.find_child("Buy", true, false) as Button).disabled, "no %s pack when short of gold" % kind)
		poor.free()
		run.gold = t.lib.rules.pack_price * 2
		shop._build()
		var deck: int = run.deck.size()
		var buy := _open_offer(shop, "Pack_0").find_child("Buy", true, false) as Button
		buy.pressed.emit()
		buy.pressed.emit()
		await t.process_frame
		var picker: Control = shop.get_node_or_null("PackPicker")
		t.check(picker != null and run.gold == t.lib.rules.pack_price \
				and picker.find_children("PackCard_*", "Control", true, false).size() == t.lib.rules.pack_options,
				"one %s pack is opened and paid once" % kind)
		var sold_pack := shop.find_child("Pack_0", true, false)
		t.check(_offer_tile(shop, "Pack_0") == null and sold_pack.find_child("Sold", true, false) != null, "the pack is sold")
		t._check_on_screen(shop, "%s pack" % kind)
		if kind == &"heroes":
			t.check(_take_offer(picker, "PackCard_0"), "a pack card has a close-up with Take")
			t.check(run.deck.size() + run.board.size() >= deck and str(shop.get("_message")) != "", "taking a card from the pack")
		else:
			t.check(t._press(picker, "Skip") and run.deck.size() == deck, "skipping a pack gains nothing")
		await t.process_frame
		run.pending_level_ups.clear()
		t.check(shop.get_node_or_null("PackPicker") == null, "the pack picker closes")

	run.gold = run.reroll_price() - 1
	shop._build()
	t.check((shop.find_child("Reroll", true, false) as Button).disabled, "no reroll when short of gold")
	shop.free()
	run.shop_rerolls = 0
	run.afflictions.clear()
	run.deck.clear()


## Every hero, card, gear and relic text fits the close-up without scrolling.
func test_offer_popup_texts() -> void:
	await t.process_frame
	var script: GDScript = load("res://scripts/ui/offer_popup.gd")
	var infos := {}
	for content: CardData in t.root.get_node("CardDB").library.cards.values():
		if content.kind != CardData.Kind.CURSE and not content.shelved: # Shelved cards are never offered.
			for level: int in [1, t.lib.rules.max_level]:
				infos["%s Lv%d" % [content.id, level]] = script.card_info(content, level)
	for relic: RelicData in t.root.get_node("CardDB").all_relics():
		infos[String(relic.id)] = script.relic_info(relic)
	var long: PackedStringArray = []
	for id: String in infos:
		var popup: Control = script.new().setup(infos[id])
		t.root.add_child(popup)
		await t.process_frame
		if not popup.fits() and not _is_kit_offer(id): # The three CARDs of a hero may scroll.
			long.append(id)
		popup.free()
	t.check(infos.size() > 200 and long.is_empty(), "texts too long for the close-up (%d of %d): %s" % [long.size(), infos.size(), ", ".join(long)])


func _is_kit_offer(id: String) -> bool:
	var content: CardData = t.lib.cards.get(StringName(id.get_slice(" ", 0)))
	return content != null and content.kind == CardData.Kind.HERO and HeroMoveData.has_kit(content.unit)


func _offer_tile(shop: Node, place: String) -> Button:
	var slot := shop.find_child(place, true, false)
	if slot != null:
		for child in slot.get_children():
			if child is Button:
				return child
	return null


## Clicks the tile of an offer; returns the close-up.
func _open_offer(shop: Node, place: String) -> Control:
	var tile := _offer_tile(shop, place)
	if tile == null or tile.disabled:
		return null
	tile.pressed.emit()
	var popups := shop.find_children("*", "Control", false, false).filter(func(n: Node) -> bool:
		return n.name.contains("OfferPopup") and not n.is_queued_for_deletion())
	return popups.back() if not popups.is_empty() else null


## Opens the close-up of an `OfferTile.slot` and presses Take.
func _take_offer(host: Node, place: String) -> bool:
	if not t._press(host.find_child(place, true, false), "Tile"):
		return false
	var popup := host.get_node_or_null("OfferPopup")
	return popup != null and t._press(popup, "Take")


func _buy_offer(shop: Node, place: String) -> bool:
	var popup := _open_offer(shop, place)
	return popup != null and t._press(popup, "Buy")
