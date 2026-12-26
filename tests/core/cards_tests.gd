extends RefCounted
## Content, decks, classes, perks, curses, gear and spell upgrades. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_content_loads() -> void:
	t.check(t.lib.cards.size() >= 20, "at least 20 cards load")
	t.check(t.lib.relics.size() >= 5, "relics load")
	for c: CardData in t.lib.cards.values():
		match c.kind:
			CardData.Kind.HERO:
				t.check(c.unit != null, "hero card %s has a unit" % c.id)
			CardData.Kind.SPELL, CardData.Kind.PLAYER:
				t.check(not c.effects.is_empty() or not c.linger_effects.is_empty(), "castable %s has effects" % c.id)
	for kind in EncounterData.Kind.values():
		var found := false
		for e: EncounterData in t.lib.encounters.values():
			found = found or e.kind == kind
		t.check(found, "an encounter of kind %s exists" % EncounterData.Kind.keys()[kind])
	for e: EncounterData in t.lib.encounters.values():
		for s in e.enemies:
			t.check(s.cell.y < BattleSim.PLAYER_FIRST_ROW and BattleSim.is_on_board(s.cell), "%s enemy on enemy side" % e.id)


func test_default_deck() -> void:
	var warrior: PlayerClassData = t.lib.classes[&"warrior"]
	var twice: Array[CardData] = []
	twice.assign(warrior.starting_deck)
	var heroes: Array = range(twice.size()).filter(func(i: int) -> bool: return twice[i].kind == CardData.Kind.HERO)
	t.check(heroes.size() == 1, "the warrior's deck has one hero")
	twice[heroes[0] - 1] = twice[heroes[0]]
	t.check(t.lib.validate_deck(twice, warrior) != "", "two copies of a hero is rejected")


func test_classes() -> void:
	t.check(t.lib.classes.has(&"warrior") and t.lib.classes.has(&"mage"), "warrior and mage classes load")
	for player_class: PlayerClassData in t.lib.classes.values():
		var problem := t.lib.validate_deck(player_class.starting_deck, player_class)
		t.check(problem == "", "%s starting deck is valid: %s" % [player_class.id, problem])
		t.check(player_class.passive != null, "%s has a passive" % player_class.id)
		t.check(not t.lib.relics.values().has(player_class.passive), "%s passive is not in the relic pool" % player_class.id)
	var warrior: PlayerClassData = t.lib.classes[&"warrior"]
	var mage: PlayerClassData = t.lib.classes[&"mage"]
	var count_kind := func(deck: Array[CardData], kind: CardData.Kind) -> int:
		return deck.filter(func(c: CardData) -> bool: return c.kind == kind).size()
	t.check(count_kind.call(warrior.starting_deck, CardData.Kind.HERO) < count_kind.call(mage.starting_deck, CardData.Kind.HERO), "the warrior has one hero")
	t.check(count_kind.call(warrior.starting_deck, CardData.Kind.SKILL) == 1, "warrior deck has one skill")
	t.check(count_kind.call(mage.starting_deck, CardData.Kind.SPELL) >= 10, "mage deck is mostly spells")
	var passive: Array[RelicData] = [warrior.passive]
	var tough := t._sim([t._hero("thorn_archer", Vector2i(3, 9))], "slimes", 1, passive)
	t.check(tough.units[0].max_hp == 84, "warrior passive gives every hero +5%% HP: %d" % tough.units[0].max_hp)
	var energy := 0
	for effect in mage.passive.effects:
		energy += effect.energy_bonus()
	t.check(energy == 0, "every class gets the same energy per hand")
	t.check(warrior.enemy_hp_factor(1) == warrior.enemy_hp_per_act[0] and mage.enemy_hp_factor(9) == mage.enemy_hp_per_act[-1], "enemy HP per class, the last world holds")
	var mage_sim := BattleSim.new(t.lib.rules, 100, 100, [], t.lib.encounters[&"slimes"], 10, [], 1, 1, null, {}, null, 2.0)
	t.check(absi(mage_sim.units[0].max_hp - 2 * t._sim([], "slimes", 1, [], 10).units[0].max_hp) <= 1, "the class factor raises enemy HP")
	var fierce := BattleSim.new(t.lib.rules, 100, 100, [], t.lib.encounters[&"slimes"], 10, [], 1, 1, null, {}, null, 1.0, 2.0)
	t.check(absi(fierce.units[0].attack - 2 * t._sim([], "slimes", 1, [], 10).units[0].attack) <= 1, "the class factor raises enemy attack")
	t.check(warrior.enemy_attack_factor(1) == warrior.enemy_attack_per_act[0] and mage.enemy_attack_factor(9) == mage.enemy_attack_per_act[-1], "enemy attack per class")


func test_perks() -> void:
	t.check(t.lib.perks.size() >= 9, "perks load: %d" % t.lib.perks.size())
	for perk: PerkData in t.lib.perks.values():
		t.check(perk.build_description().length() > 3, "perk %s has text" % perk.id)
	var archer := CardInstance.new(t.card("thorn_archer"), 2)
	archer.perks.append(t.lib.perks[&"toughness"])
	archer.perks.append(t.lib.perks[&"spiked_hide"])
	var sim := t._sim([{"card": archer, "cell": Vector2i(3, 9)}], "slimes")
	var unit := sim.units[0]
	var base := int(round(80 * t.lib.rules.level_multiplier(2)))
	t.check(unit.max_hp == base + 23 * 2, "toughness gives +23 HP per hero level: %d" % unit.max_hp)
	t.check(unit.get_status(BattleUnit.Status.THORNS) == 3, "spiked hide gives 3 thorns")
	var sword := CardInstance.new(t.card("flame_edge"), 2)
	sword.perks.append(t.lib.perks[&"treasure_hunter"])
	t.check(sword.perk_bonus(&"gold_per_win") == 8, "treasure hunter adds gold per win")


func test_curses() -> void:
	var curses := t.lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.CURSE)
	t.check(curses.size() >= 3, "curse cards load")
	t.check(t.lib.afflictions.size() >= 2, "afflictions load")
	for c: CardData in curses:
		t.check(not c.in_reward_pool and not c.merges() and not c.is_castable(), "curse %s is not a normal card" % c.id)
	t.check(t.card("cursed_blade").build_description() == "When drawn: Deal 12 damage to all heroes. Deal 12 damage to DAVID. Then it leaves your hand.", "curse text: " + t.card("cursed_blade").build_description())
	var sim := t._sim([t._hero("tide_guardian", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(3, 9))], "slimes")
	sim.start()
	for u in sim.units:
		t._clear_defenses(u)
	sim.trigger_curse(CardInstance.new(t.card("cursed_blade")))
	t.check(sim.units[0].hp == sim.units[0].max_hp - 12 and sim.units[1].hp == sim.units[1].max_hp - 12, "cursed blade hits every hero for 12")
	var lost := PlayerHp.to_hp(50) - PlayerHp.to_hp(sim.commander.hp)
	t.check(lost == 12, "cursed blade takes 12 HP from the player: %d" % lost)
	var bare := t._sim([], "slimes")
	bare.start()
	bare.commander.block = 2
	bare.trigger_curse(CardInstance.new(t.card("cursed_blade")))
	t.check(PlayerHp.to_hp(50) - PlayerHp.to_hp(bare.commander.hp) == 12 and bare.commander.block == 2, "only 12 HP without heroes, Block stays out of it")
	bare.commander.hp = 3
	bare.trigger_curse(CardInstance.new(t.card("cursed_blade")))
	t.check(bare.finished and bare.winner == "enemies", "cursed blade can end the fight")
	var wound: Array[RelicData] = [t.lib.afflictions[&"open_wound"]]
	var hurt := t._sim([], "slimes", 1, wound)
	hurt.start()
	t.check(hurt.commander.get_status(BattleUnit.Status.POISON) == 3, "open wound poisons the player at fight start")


func test_skills_and_combos() -> void:
	t.check(t.lib.combos.size() == 15, "a combo for every pair of elements")
	var hero := t._hero("thorn_archer", Vector2i(3, 8), 3)
	var archer: CardInstance = hero["card"]
	t.check(archer.item_slots() == 3, "a Lv3 hero has three gear slots")
	archer.items.append(CardInstance.new(t.card("fire_nova")))
	archer.items.append(CardInstance.new(t.card("test_spike")))
	var sim := t._sim([hero], "golem_march")
	var unit := sim.units[0]
	t.check(unit.skill_casts.size() == 1 and unit.skill_casts[0]["name"] == "Molten Rift", "Fire + Earth skills fuse into Molten Rift")
	sim.start()
	var cast := false
	for i in 900:
		for event in t.step(sim):
			cast = cast or (event["type"] == "skill" and event["combo"])
		if sim.finished:
			break

	t.check(cast, "the hero casts its combo skill when its mana is full")
	var single := t._hero("ember_knight", Vector2i(3, 5))
	single["card"].items.append(CardInstance.new(t.card("frost_shard")))
	var single_sim := t._sim([single], "slimes")
	t.check(single_sim.units[0].skill_casts.size() == 1 and not single_sim.units[0].skill_casts[0]["combo"], "one skill stays a normal skill")


## Heroes and gear are not drawn; gear moves for free between the bag and heroes.
func test_bench_and_bag() -> void:
	var run: Node = t.root.get_node("RunState")
	run.rules = t.lib.rules
	run.deck.clear()
	run.board.clear()
	var ids := ["ember_knight", "thorn_archer", "flame_edge", "concussion", "fire_nova", "war_cry", "war_cry", "dead_weight"]
	var c: Array[CardInstance] = []
	for id: String in ids:
		c.append(CardInstance.new(t.card(id)))
	c[3] = CardInstance.new(t._plain_gear(0, 30))
	run.deck.assign(c)
	var knight := c[0]
	var archer := c[1]
	t.check(run.draw_pile().size() == 3, "only combat cards are drawn")
	t.check(run.bench().size() == 2 and run.bag().size() == 3, "heroes start on the bench, gear in the bag")
	run.place_hero(knight, Vector2i(3, 5))
	t.check(run.equip(c[2], knight) and run.bag().size() == 2, "the sword is equipped")
	t.check(run.equip(c[4], knight) and knight.items == [c[4]], "a skill replaces the sword in a full hero")
	t.check(run.bag().has(c[2]), "the replaced sword is back in the bag")
	run.equip(c[3], archer)
	run.equip(c[4], archer)
	t.check(archer.items == [c[4]] and knight.items == [c[3]], "two full heroes swap gear")
	t.check(not run.equip(c[5], knight), "spells can't be equipped")
	run.bench_hero(knight)
	t.check(run.bench().size() == 2 and run.holder_of(c[3]) == knight, "a benched hero keeps its gear")
	var player_class: PlayerClassData = run.player_class
	run.player_class = null # No class bonus on top.
	t.check(run.preview_unit(knight).max_hp == t.card("ember_knight").unit.max_hp + 30, "the preview shows stats with gear")
	run.player_class = player_class
	run.remove_card(knight)
	t.check(run.bag().has(c[3]), "gear of a removed hero goes to the bag")
	run.deck.clear()
	run.board.clear()

	# A run starts with all combat cards; heroes and gear wait for the picks, gear also comes in shops.
	var cards: Array[CardData] = t.lib.classes[&"warrior"].starting_deck
	run.rng.seed = 1
	run.deck.clear()
	run._deal_starting_cards(cards)
	t.check(run.heroes().is_empty() and run.bag().is_empty(), "no heroes or gear at the start")
	t.check(run.deck.size() + run.reserve.size() == cards.size(), "no cards are lost")
	var offer: Array[CardData] = run.reward_cards(4)
	t.check(offer.size() == 4 and offer.all(func(c: CardData) -> bool: return c.is_castable()), "rewards hold deck cards only")
	run.reserve.clear()
	t.check(run.reward_cards(4).size() == 4, "rewards stay full when the reserve is empty")
	run.deck.clear()


## Spell upgrades work on every copy; passive skills change stats and hits.
func test_spell_upgrades_and_passives() -> void:
	var run: Node = t.root.get_node("RunState")
	run.rules = t.lib.rules
	var played: PlayerClassData = run.player_class
	run.player_class = t.lib.classes[&"mage"] # Only Gwyn picks spell perks.
	run.deck.clear()
	run.board.clear()
	run.pending_level_ups.clear()
	for i in 3:
		run.deck.append(CardInstance.new(t.card("fireball")))
	run.acquire(t.card("fireball"))
	t.check(run.deck.size() == 3 and run.deck.all(func(c: CardInstance) -> bool: return c.level == 2),
		"a new copy upgrades all copies")
	t.check(run.pending_level_ups.size() == 1 and run.pending_level_ups[0]["options"].size() == 3, "a spell upgrade offers 3 perks")
	run.pending_level_ups[0]["options"][0] = t.lib.perks[&"spell_insight"]
	run.choose_perk(0)
	t.check(run.deck.all(func(c: CardInstance) -> bool: return c.perks.size() == 1), "a spell perk works on every copy")
	run.player_class = t.lib.classes[&"warrior"]
	run.acquire(t.card("fireball"))
	t.check(run.deck.all(func(c: CardInstance) -> bool: return c.level == 3 and c.perks.size() == 1) and run.pending_level_ups.is_empty(),
		"David: a new copy only raises the numbers")
	run.player_class = played
	run.deck.clear()

	var damage := func(perk_ids: Array) -> int:
		var spell := CardInstance.new(t.card("fireball"))
		for id: String in perk_ids:
			spell.perks.append(t.lib.perks[StringName(id)])
		var sim := t._sim([t._hero("ember_knight", Vector2i(3, 9))], "golem_pair")
		sim.play_spell(spell)
		var total := 0
		for event in sim.take_events():
			if event["type"] == "damage":
				total += event["amount"] + event["blocked"]
		return total
	var base: int = damage.call([])
	t.check(damage.call(["spell_echo"]) == base * 2, "echo casts the spell twice")
	t.check(damage.call(["spell_empowered"]) > base, "empowered raises the damage")
	var cheap := CardInstance.new(t.card("fireball"))
	cheap.perks.append(t.lib.perks[&"spell_quick_cast"])
	t.check(cheap.get_cost() == t.card("fireball").cost - 1, "quick cast lowers the cost")

	var plain := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "slimes").units[0]
	var skilled := t._hero("ember_knight", Vector2i(3, 5))
	skilled["card"].items.append(CardInstance.new(t.card("swift_strikes")))
	skilled["card"].items.append(CardInstance.new(t.card("flame_edge"), 2))
	var unit := t._sim([skilled], "slimes").units[0]
	t.check(unit.hits_per_turn() > plain.hits_per_turn(), "Swift Strikes makes the hero attack faster")
	t.check(unit.skill_casts.is_empty(), "passive skills are not cast or fused")
	t.check(unit.item_on_hit.size() == 1 and unit.item_on_hit[0]["level"] == 2 and unit.item_on_hit[0]["element"] == CardData.Element.FIRE,
		"Flame Edge hits with its own level and element")
	t.check(t.card("flame_edge").build_description(1) == "+2 ATTACK per hero level, on attack: Apply 2 Burn", "flame edge text: " + t.card("flame_edge").build_description(1))


## Cards never run out: what you play goes to the discard and is dealt again, the whole fight.
func test_deck_comes_back() -> void:
	var run: Node = t.root.get_node("RunState")
	run.rules = t.lib.rules
	run.deck.clear()
	for i in 6:
		run.deck.append(CardInstance.new(t.card("fireball")))
	var owned: Array = run.deck.duplicate()
	var fight: FightDeck = run.fight_deck()
	var played: Dictionary = {}
	for turn in 12:
		for c: CardInstance in fight.hand.duplicate():
			if fight.pay(c):
				fight.put_away(c)
				played[c] = int(played.get(c, 0)) + 1
		fight.end_turn()
		fight.new_hand()
	t.check(played.size() == 6 and played.values().min() >= 4, "every card comes back several times: %s" % [played.values()])
	t.check(fight.all_cards().size() == 6 and run.deck == owned, "and none leaves the deck")
	run.deck.clear()


func test_descriptions() -> void:
	t.check(t.card("fireball").build_description(1) == "Deal 25 damage to enemies in the circle.", "fireball text: " + t.card("fireball").build_description(1))
	t.check(t.card("fireball").build_description(2) == "Deal 34 damage to enemies in the circle. Bonus: marks react +6 damage.", "fireball Lv2 text")
	t.check(t._plain_gear(4, 0).build_description(2) == "+8 attack", "passive skill Lv2 text")
	t.check(t.card("healing_potion").build_description(1).contains("DAVID heals 10"), "potion says who it heals")
