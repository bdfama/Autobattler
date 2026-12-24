extends RefCounted
## The run of a class that places no heroes and merges spells (the Mage): totems, companions,
## offers, spell merging, uses, saves and the class unlock. Part of tests/run_tests.gd.

const TOTEMS: Array[StringName] = [&"test_totem_a", &"test_totem_b", &"test_totem_c", &"test_totem_late"]
const FLAGS: Array[String] = ["places_heroes", "merges_spells", "unlocked_by", "starting_extras", "starting_deck"]

var t ## The test run: check(), card() and lib.
var run_state: Node
var save: Node
var db: Node
var mage: PlayerClassData
var warrior: PlayerClassData
var totems: Array[CardData] = []


func _init(p_tests) -> void:
	t = p_tests
	run_state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")
	mage = db.library.classes[&"mage"]
	warrior = db.library.classes[&"warrior"]


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var flags := {}
	for flag in FLAGS:
		flags[flag] = mage.get(flag)
	save.saved_decks.clear()
	mage.places_heroes = false
	mage.merges_spells = true
	mage.unlocked_by = &"warrior"
	mage.starting_extras = [] as Array[CardData]
	for id in TOTEMS:
		totems.append(_totem(id))
	totems[3].min_act = 9
	_test_start()
	_test_totems()
	_test_companions()
	var hearts: bool = db.rules.hearts_enabled
	db.rules.hearts_enabled = true
	_test_hearts()
	db.rules.hearts_enabled = hearts
	_test_offers()
	_test_useless_offers()
	_test_totem_offer()
	_test_merge_rules()
	_test_merge_limit()
	_test_merge()
	_test_merged_upgrades()
	_test_uses()
	_test_saves()
	_test_old_save()
	_test_unlock()
	for id in TOTEMS:
		db.library.cards.erase(id)
	for flag in FLAGS:
		mage.set(flag, flags[flag])
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)
	save.won_classes.clear()
	save.saved_decks.clear()
	save.load_game()


## A totem card built in code, known to CardDB for the duration of these tests.
func _totem(id: StringName) -> CardData:
	var unit := UnitData.new()
	unit.id = id
	unit.totem = true
	var card := CardData.new()
	card.id = id
	card.display_name = String(id)
	card.kind = CardData.Kind.HERO
	card.unit = unit
	card.for_class = &"mage"
	db.library.cards[id] = card
	return card


func _fresh(ids: Array = [], player_class: PlayerClassData = mage) -> Array[CardInstance]:
	run_state.start_run(player_class, 11)
	run_state.merges_left = 1
	run_state.deck.clear()
	run_state.reserve.clear()
	run_state._companions.clear()
	run_state.pending_level_ups.clear()
	for id: Variant in ids:
		run_state._add_or_merge(id if id is CardData else t.card(id))
	return run_state.deck.duplicate()


func _node(type: MapNode.Type, last := false) -> void:
	run_state.current_node = 0
	var node: MapNode = run_state.map[0]
	node.type = type
	node.encounter = t.lib.encounters[&"slimes"]
	node.floor_index = run_state.act_floors() - 1 if last else 0


func _win(type := MapNode.Type.FIGHT, last := false) -> void:
	_node(type, last)
	run_state.finish_battle("player", 300)


func _test_start() -> void:
	mage.starting_extras = [totems[0], t.card("fireball")] as Array[CardData]
	run_state.start_run(mage, 5)
	var combat: int = mage.starting_deck.filter(func(c: CardData) -> bool: return c.is_combat_card()).size()
	t.check(run_state.draw_pile().size() == combat + 1 and run_state.totems().size() == 1, "extras come on top of the deck")
	t.check(run_state.heroes().is_empty(), "heroes are picked")
	while not run_state.next_pick().is_empty():
		run_state.take_pick(0)
	t.check(run_state.heroes().size() == 1 and run_state.heroes().all(
		func(c: CardInstance) -> bool: return c.offstage and c.item_slots() == 0), "picked heroes stay off the board")
	mage.starting_extras = [] as Array[CardData]
	var late: CardData = t.card("inferno")
	var foreign: CardData = t.card("judgement")
	late.min_act = 2
	foreign.for_class = &"warrior"
	run_state.deck.clear()
	run_state._deal_starting_cards([late, foreign] as Array[CardData])
	t.check(run_state.reserve == [late] and run_state.find_instance(late) == null and run_state.find_instance(foreign) == null,
		"cards of a later world wait, those of another class are gone")
	for i in 10:
		t.check(not run_state.reward_cards(4).has(late), "not offered before its world")
	t.check(not db.cards_for(mage).has(foreign) and db.cards_for(warrior).has(foreign) and not db.cards_for(mage).has(totems[0])
		and db.cards_for(mage).has(late), "cards to build a deck with")
	late.min_act = 1
	foreign.for_class = &""


func _test_totems() -> void:
	var cards := _fresh([totems[0], totems[1], "pyroclast", "fire_nova"])
	var totem := cards[0]
	var hero := cards[2]
	t.check(run_state.heroes() == [hero] and run_state.totems() == [totem, cards[1]] and run_state.bench() == [totem, cards[1]],
		"totems are no heroes, only they are placed")
	t.check(not run_state.place_hero(hero, Vector2i(3, 6)) and run_state.place_hero(totem, Vector2i(3, 6))
		and run_state.bench() == [cards[1]], "a hero can't be placed, a totem can")
	t.check(not run_state.equip(cards[3], totem) and not run_state.equip(cards[3], hero) and not run_state.equip(cards[3], hero, 0)
		and run_state.bag() == [cards[3]], "neither holds gear")
	run_state.move_hero(Vector2i(3, 6), Vector2i(2, 6))
	t.check(run_state.hero_cell(totem) == Vector2i(2, 6), "a totem moves")
	run_state.board = {Vector2i(30, 6): totem}
	run_state.settle_board()
	t.check(run_state.board_layout().has_cell(run_state.hero_cell(totem)), "a totem settles on the battlefield")
	t.check(run_state.preview_unit(totem) != null and run_state.preview_unit(cards[1]).card == cards[1]
		and run_state.preview_unit(hero).card == hero and not run_state.is_on_board(hero), "previews")
	_node(MapNode.Type.FIGHT)
	var fallen: Array[CardInstance] = [totem]
	run_state.finish_battle("player", 300, fallen, {cards[1]: 0.5, hero: 0.5})
	t.check(not run_state.is_on_board(totem) and totem.wound == run_state.rules.fallen_wound and cards[1].wound == 0.5
		and hero.wound == 0.0 and run_state.wounded_heroes() == 2, "totems are hurt, companions never")
	run_state.rest_heal()
	t.check(run_state.wounded_heroes() == 0, "rest heals totems")
	run_state.acquire(totems[0])
	run_state.acquire(totems[0])
	t.check(totem.level == 3 and run_state.totems().size() == 2 and run_state.pending_level_ups.is_empty(),
		"copies level a totem, without a perk")
	t.check(not run_state.can_merge_heroes(totem, hero), "totems don't merge")
	cards = _fresh(["bloom_engine", "aegis_01", "pyroclast", "briarwyn"])
	for a in cards:
		for b in cards:
			t.check(not run_state.can_merge_heroes(a, b), "heroes off the board don't merge")
	cards = _fresh([totems[0], "pyroclast"], warrior)
	t.check(run_state.bench() == cards and not cards[1].offstage and run_state.place_hero(cards[1], Vector2i(3, 6)), "other classes as before")


func _test_companions() -> void:
	var ids := ["pyroclast", "briarwyn", "aegis_01", "emberroot", "raincaller"]
	var cards := _fresh(ids)
	t.check(run_state.companion_limit() == 3 and run_state.companions() == cards.slice(0, 3), "new heroes come along while there is room")
	t.check(not run_state.set_companion(cards[4], true) and run_state.set_companion(cards[1], false)
		and run_state.set_companion(cards[4], true) and run_state.companions() == [cards[0], cards[2], cards[4]], "swap, in deck order")
	t.check(run_state.set_companion(cards[0], true) and not run_state.set_companion(CardInstance.new(t.card("fireball")), true),
		"already there is fine, no hero is not")
	run_state.remove_card(cards[0])
	t.check(run_state.companions() == [cards[2], cards[4]], "a removed hero is gone")
	run_state.start_next_act()
	t.check(run_state.companion_limit() == 4 and run_state.companions() == run_state.heroes(), "a new world fills the places")
	cards = _fresh(ids, warrior)
	t.check(run_state.companion_limit() == 0 and run_state.companions().is_empty() and not run_state.set_companion(cards[0], true),
		"none for other classes")


func _test_hearts() -> void:
	var cards := _fresh(["pyroclast", "briarwyn", "aegis_01", "emberroot", totems[0]])
	run_state.place_hero(cards[4], Vector2i(3, 6))
	_win(MapNode.Type.ELITE)
	t.check(run_state.last_bond_gains == cards.slice(0, 3) and cards[3].bond == 0 and cards[4].bond == 0, "companions grow hearts, totems don't")
	_node(MapNode.Type.REST)
	t.check(run_state.can_talk(cards[3]) and not run_state.can_talk(cards[4]), "talk to heroes, not to totems")
	cards[0].bond = BondData.LOVE
	t.check(run_state.beloved() == cards[0] and run_state.bond_card() == null, "no bond card off the board")


func _test_offers() -> void:
	_fresh(["pyroclast", totems[0]])
	var seen := {}
	for i in 60:
		var offers: Array[CardData] = run_state.random_cards(5)
		var sections: Dictionary = run_state.shop_offers()
		var heroes: Array[CardData] = sections["heroes"]
		t.check(heroes.size() == run_state.rules.shop_heroes and heroes.any(func(c: CardData) -> bool: return c.is_totem())
			and heroes.any(func(c: CardData) -> bool: return not c.is_totem()), "the shop has a hero and a totem")
		run_state.gold = 999
		offers.append_array(run_state.reward_cards(4) + heroes + sections["gear"] + sections["cards"]
			+ run_state.open_pack(&"heroes") + run_state.open_pack(&"cards"))
		for card in offers:
			seen[card] = int(seen.get(card, 0)) + 1
	t.check(seen.keys().all(func(c: CardData) -> bool: return c.fits_class(&"mage") and c.min_act <= 1 and not c.only_buffs_hero_attacks()),
		"offers fit the class and the world")
	t.check(seen.has(totems[0]) and seen.has(totems[1]) and not seen.has(totems[3]), "totems are offered")
	_fresh([], warrior)
	for i in 30:
		var offers: Array[CardData] = run_state.random_cards(8) + run_state.shop_offers()["heroes"] + run_state.open_pack(&"heroes")
		t.check(not offers.any(func(c: CardData) -> bool: return c.is_totem()), "no totems for the Warrior")


func _test_useless_offers() -> void:
	var had_charms_enabled: bool = t.lib.rules.charms_enabled
	t.lib.rules.charms_enabled = true
	t.check(t.card("war_cry").only_buffs_hero_attacks(), "War Cry only helps heroes")
	for id: String in ["fireball", "healing_potion", "mending_light", "barrier", "focus", "spiked_armor", "second_skin"]:
		t.check(not t.card(id).only_buffs_hero_attacks(), "%s is useful" % id)
	_fresh(["pyroclast", "aegis_01"])
	var relics: Array[RelicData] = run_state.random_relics(200)
	t.check(relics.size() > 5 and relics.all(func(r: RelicData) -> bool: return not r.needs_heroes and r.effects.all(
		func(e: RelicEffect) -> bool: return not e is RuleRelicEffect or e.needs == "")), "no relics for board heroes")
	t.check(run_state.random_charms(200).all(func(c: CharmData) -> bool: return not c.needs_heroes), "no charms for board heroes")
	t.lib.rules.charms_enabled = had_charms_enabled


func _test_totem_offer() -> void:
	_fresh([totems[0]])
	for boss in 4:
		_win(MapNode.Type.BOSS)
		t.check(run_state.tile_offer.is_empty(), "no tiles")
		var offer: Array[CardData] = run_state.totem_offer
		t.check(offer.size() == (3 if boss < 3 else 0) and offer.all(func(c: CardData) -> bool:
			return c.is_totem() and offer.count(c) == 1 and c != totems[3]), "totems after boss %d" % (boss + 1))
		if boss == 3:
			break
		var picked := offer[1]
		var level: int = run_state.level_after_acquire(picked)
		t.check(not run_state.take_totem_offer(3) and run_state.take_totem_offer(1) and run_state.totem_offer.is_empty()
			and run_state.find_instance(picked).level == level, "take one for free")
	_fresh([], warrior)
	_win(MapNode.Type.BOSS)
	t.check(run_state.totem_offer.is_empty() and run_state.tile_offer.size() == 3, "tiles for the Warrior")


func _test_merge_rules() -> void:
	var cards := _fresh(["fireball", "fireball", "tidal_wave", "pyroclast", "fire_nova"])
	var fire := cards[0]
	t.check(run_state.can_merge_spells(fire, cards[1]) and run_state.can_merge_spells(fire, cards[2]), "equal and different spells")
	t.check(not run_state.can_merge_spells(fire, fire) and not run_state.can_merge_spells(fire, cards[3])
		and not run_state.can_merge_spells(cards[4], fire), "not itself, no hero, no gear")
	var curse: CardInstance = run_state.add_curse_card(db.curse_cards()[0])
	t.check(not run_state.can_merge_spells(fire, curse) and not run_state.can_merge_spells(fire, CardInstance.new(t.card("fireball"))),
		"no curse, only cards of the deck")
	cards[2].uses_left = 1
	run_state.use_spell(cards[2])
	t.check(not run_state.can_merge_spells(fire, cards[2]), "no spent card")
	var own := _add("light_ray")
	own.unlimited = true
	t.check(not run_state.are_mergeable_spells(fire, own) and not run_state.are_mergeable_spells(own, fire), "not the Player's own cards")
	run_state.merge_spells(fire, cards[1])
	run_state.merges_left = 1
	t.check(not run_state.can_merge_spells(fire, _add("inferno")), "a merged spell doesn't merge again")
	cards = _fresh(["fireball", "fireball"], warrior)
	t.check(not run_state.can_merge_spells(cards[0], cards[1]) and run_state.spell_merge_preview(cards[0], cards[1]) == null, "only some classes")
	var text: String = run_state.merge_spells(cards[0], cards[1])
	t.check(run_state.deck.size() == 2 and text != "", "refused")


func _test_merge_limit() -> void:
	var cards := _fresh(["fireball", "tidal_wave", "inferno", "judgement"])
	run_state.merge_spells(cards[0], cards[1])
	t.check(run_state.merges_left == 0 and not run_state.can_merge_spells(cards[2], cards[3])
		and run_state.are_mergeable_spells(cards[2], cards[3]), "only one before each fight")
	run_state.merge_spells(cards[2], cards[3])
	t.check(run_state.deck.size() == 3, "the second merge is refused")
	_with_save(func(saver: GDScript) -> void:
		saver.checkpoint("map")
		saver.resume())
	t.check(run_state.merges_left == 0, "loading a run gives no extra merge")
	_win()
	_win()
	t.check(run_state.merges_left == 1, "a new one after a fight, unused ones don't add up")
	for player_class: PlayerClassData in [mage, warrior]:
		run_state.start_run(player_class, 11)
		t.check(run_state.merges_left == 0, "no merge before the first fight")
	run_state._add_or_merge(t.card("aegis_01"))
	var mech: CardInstance = run_state.deck.back()
	run_state._add_or_merge(t.card("briarwyn"))
	var nature: CardInstance = run_state.deck.back()
	t.check(run_state.are_mergeable_heroes(nature, mech) and not run_state.can_merge_heroes(nature, mech), "nor for heroes")
	_win()
	t.check(run_state.can_merge_heroes(nature, mech), "after it the heroes can merge")
	run_state.merge_heroes(nature, mech)
	t.check(run_state.merges_left == 0, "one merge of heroes per fight")


func _add(id: String) -> CardInstance:
	run_state._add_or_merge(t.card(id))
	return run_state.deck.back()


func _test_merge() -> void:
	var cards := _fresh(["fireball", "tidal_wave", "tidal_wave"])
	var a := cards[0]
	var b := cards[1]
	var deep: PerkData = t.lib.perks[&"spell_deep_reserves"]
	b.level = 2
	b.perks.append(deep)
	b.uses_left = 1
	run_state._queue_level_up(b, [b, cards[2]] as Array[CardInstance])
	var preview: CardInstance = run_state.spell_merge_preview(a, b)
	var perks: Array[PerkData] = run_state.spell_merge_perks(a, b)
	var dice: int = run_state.rng.state
	t.check(perks.size() == 3 and run_state.spell_merge_perks(b, a) == perks and run_state.rng.state == dice, "the same perks every time you look")
	t.check(preview.level == 3 and preview.data.is_merged_spell() and preview.perks == [deep, perks[0]] and a.level == 1
		and a.data == t.card("fireball") and run_state.deck.size() == 3 and run_state.pending_level_ups.size() == 1, "the preview changes nothing")
	preview = run_state.spell_merge_preview(a, b, 1)
	run_state.merge_spells(a, b, 1)
	t.check(a.data == CardData.merge_of(t.card("fireball"), t.card("tidal_wave")) and a.level == 3 and a.perks == [deep, perks[1]]
		and a.uses_left == a.max_uses_now() and a.uses_left == preview.uses_left and run_state.deck == [a, cards[2]], "one card with both")
	var pending: Array[Dictionary] = run_state.pending_level_ups
	t.check(pending.size() == 1 and pending[0]["card"] == a, "a waiting level-up moves along, the merge adds none")
	pending[0]["options"][0] = deep
	run_state.choose_perk(0)
	t.check(a.perks.size() == 3 and cards[2].perks == [deep], "the old level-up still counts for the other copy")

	cards = _fresh(["fireball", "tidal_wave"])
	cards[1].level = run_state.rules.max_level
	run_state.merge_spells(cards[0], cards[1])
	t.check(cards[0].level == run_state.rules.max_level and cards[0].perks.size() == 1, "at the highest level still a perk")


func _test_merged_upgrades() -> void:
	var cards := _fresh(["fireball", "tidal_wave", "fireball", "tidal_wave", "fireball"])
	run_state.merge_spells(cards[0], cards[1])
	cards[2].level = 3
	run_state.merges_left = 1
	run_state.merge_spells(cards[2], cards[3])
	run_state.pending_level_ups.clear()
	var merged := cards[0].data
	t.check(cards[2].data == merged and run_state.copies_of(merged).size() == 2 and run_state.copies_of(t.card("fireball")) == [cards[4]],
		"equal merges are copies, the halves are not")
	t.check(run_state.level_after_acquire(merged) == 3 and run_state.can_acquire(merged) and run_state.upgradable_spells() == [cards[0], cards[4]],
		"the lowest copy counts")
	run_state.acquire(merged)
	t.check(cards[0].level == 3 and cards[2].level == 4 and cards[4].level == 1 and run_state.deck.size() == 3, "upgraded on its own")
	run_state.choose_perk(0)
	t.check(cards[0].perks.size() == 2 and cards[2].perks.size() == 1, "a copy at the maximum gets no perk")
	run_state.acquire(t.card("fireball"))
	t.check(cards[4].level == 2 and cards[0].level == 3, "its half levels alone")
	run_state.acquire(merged)
	t.check(not run_state.can_acquire(merged) and not run_state.upgradable_spells().has(cards[0]), "done at the maximum")
	var offered := false
	cards[0].level = 1
	for i in 30:
		offered = offered or run_state.reward_cards(4).has(merged)
	t.check(offered, "rewards can upgrade a merged spell")
	var finisher := CardData.merge_of(t.card("fireball"), t.card("tidal_wave"), true)
	t.check(finisher != merged and finisher.combo_type == CardData.ComboType.DETONATE and db.get_card(finisher.id) == finisher
		and CardData.merge_of(t.card("focus"), t.card("focus"), true).combo_type != CardData.ComboType.DETONATE, "damage can become a Detonate")
	t.check(db.get_card(merged.id) == merged and db.get_card(&"fireball+nothing") == null, "found by id")


func _test_uses() -> void:
	for player_class: PlayerClassData in [mage, warrior]:
		var cards := _fresh(["fireball", "tidal_wave", "focus"], player_class)
		var back: int = run_state.rules.spell_uses_per_win if player_class == mage else 0
		cards[0].uses_left = 1
		run_state.use_spell(cards[0])
		_win()
		t.check(cards[0].uses_left == back and run_state.deck.has(cards[0]) == (back > 0) and run_state.spent.has(cards[0]) == (back == 0)
			and cards[1].uses_left == cards[1].max_uses_now(), "uses back after a win: %s" % player_class.id)


func _with_save(action: Callable) -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = "user://test_mage_run.json"
	action.call(saver)
	saver.clear()
	saver.file_path = real_path


func _test_saves() -> void:
	# Totems built in code have no file, so none in this deck.
	var cards := _fresh(["fireball", "tidal_wave", "pyroclast", "briarwyn", "aegis_01", "emberroot"])
	run_state.merge_spells(cards[0], cards[1], 0, true)
	run_state._queue_level_up(cards[0], [cards[0]] as Array[CardInstance])
	run_state.set_companion(cards[2], false)
	run_state.last_unlocked_class = &"mage"
	var merged := cards[0].data
	var uses := cards[0].uses_left
	_with_save(func(saver: GDScript) -> void:
		saver.checkpoint("map")
		t.check(saver.resume() == "map", "the run resumes"))
	var deck: Array[CardInstance] = run_state.deck
	t.check(deck.size() == 5 and deck[0].data == merged and deck[0].level == 2 and deck[0].uses_left == uses, "a merged spell survives")
	t.check(run_state.companions() == [deck[2], deck[3]] and deck[1].offstage and run_state.last_unlocked_class == &"mage", "companions survive")
	var pending: Array[Dictionary] = run_state.pending_level_ups
	t.check(pending.size() == 1 and pending[0]["card"] == deck[0] and pending[0]["copies"] == [deck[0]], "so does its level-up")
	run_state.choose_perk(0)
	t.check(deck[0].perks.size() == 2, "and it can be picked")


## A run from when the Mage still placed heroes.
func _test_old_save() -> void:
	mage.places_heroes = true
	var cards := _fresh(["pyroclast", "briarwyn", "fire_nova"])
	run_state.place_hero(cards[0], Vector2i(3, 8))
	run_state.equip(cards[2], cards[0])
	run_state.lock_gear()
	cards[0].wound = 0.4
	_with_save(func(saver: GDScript) -> void:
		saver.checkpoint("map")
		mage.places_heroes = false
		t.check(saver.resume() == "map", "an old run resumes"))
	var deck: Array[CardInstance] = run_state.deck
	t.check(run_state.board.is_empty() and deck[0].offstage and deck[0].items.is_empty() and deck[0].wound == 0.0
		and run_state.bag() == [deck[2]] and not deck[2].locked and run_state.companions() == deck.slice(0, 2), "its heroes leave the board")


func _test_unlock() -> void:
	var locks: bool = save.ignore_locks
	var last: String = save.last_class
	var played: String = save.last_played
	save.won_classes.clear()
	t.check(save.is_class_unlocked(mage) or not locks, "debug builds ignore the lock")
	save.ignore_locks = false
	t.check(save.is_class_unlocked(warrior) and not save.is_class_unlocked(mage), "the Mage starts locked")
	save.last_class = "mage"
	save.last_played = "mage"
	t.check(save.default_class() == warrior, "defaults are unlocked")
	save.settle_last_class()
	t.check(save.last_class == "warrior" and save.last_played == "warrior", "menus start on an unlocked class")
	for win in 2:
		_fresh([], warrior)
		_win(MapNode.Type.BOSS, true)
		t.check(not run_state.cleared_all_acts and run_state.last_unlocked_class == &"", "act 1 is no win")
		run_state.act = run_state.rules.bosses_per_act.size()
		_win(MapNode.Type.BOSS, true)
		t.check(run_state.cleared_all_acts and run_state.active and save.is_class_unlocked(mage)
			and run_state.last_unlocked_class == (&"mage" if win == 0 else &""), "win %d" % (win + 1))
	save.won_classes.clear()
	save.load_game()
	t.check(save.won_classes == PackedStringArray(["warrior"]), "wins are saved")
	save.won_classes.clear()
	save.ignore_locks = locks
	save.last_class = last
	save.last_played = played
