extends RefCounted
## Boss bans (BanRules), Epic tricks (TrickRules) and hunting enemies in a fight.
## Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const CHAIN := CardData.ComboType.CHAIN
const BRIDGE := CardData.ComboType.BRIDGE
const DETONATE := CardData.ComboType.DETONATE
const BOSS := "worldeater"

var t ## The test run: check(), lib, _sim(), _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Bans, tricks and hunters")
	_test_element_lock()
	_test_no_bridge_and_book()
	_test_one_bang()
	_test_toll()
	_test_small_hand()
	_test_hostage()
	_test_breaker_and_boss_death()
	_test_leaders()
	_test_curses()
	_test_thief()
	_test_freezer()
	_test_jailer()
	_test_taxer()
	_test_bomber()
	_test_backline()
	_test_weakest()
	_test_player_hunter()
	_test_every_fight_ends()


# ---------------------------------------------------------------- helpers

func _bans(ids: Array, element: int = 0) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: String in ids:
		list.append({"id": StringName(id), "element": element})
	return list


## A boss fight in which nobody falls by accident.
func _boss(ids: Array, heroes: Array = [], element: int = 0, off_turns: int = 0) -> BattleSim:
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, heroes, t.lib.encounters[StringName(BOSS)], 4, [] as Array[RelicData], 3)
	sim.use_bans(_bans(ids, element), off_turns)
	return sim


func _epic(trick: String, heroes: Array = [], floor_number: int = 3) -> BattleSim:
	var encounter: EncounterData = t.lib.encounters[&"golem_pair"].duplicate()
	encounter.trick = t.lib.tricks[StringName(trick)]
	return BattleSim.new(t.lib.rules, 100000, 100000, heroes, encounter, floor_number, [] as Array[RelicData], 3)


## Nobody does anything but stand there.
func _calm(sim: BattleSim) -> void:
	for unit in sim.units:
		unit.max_hp = 1000000
		unit.hp = unit.max_hp
		unit.attack = 0
		unit.crit_chance = 0
		if unit.team == BattleSim.Team.ENEMY:
			unit.max_mana = 0


func _spell(element: int, type: int = CHAIN, damage: int = 100) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_spell"
	data.kind = CardData.Kind.SPELL
	data.element = element
	data.combo_type = type
	data.cost = 1
	if damage > 0:
		var hit := DamageEffect.new()
		hit.amount = damage
		data.effects = [hit]
	return CardInstance.new(data)


func _of(events: Array, type: String, step: String = "") -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type and (step == "" or String(e["step"]) == step))


func _lost(sim: BattleSim) -> int:
	var lost := 0
	for unit in sim.units:
		lost += unit.max_hp - unit.hp
	return lost


# ---------------------------------------------------------------- bans

func _test_element_lock() -> void:
	var losses: Array[int] = []
	for locked: bool in [false, true]:
		var sim := _boss(["element_lock"] if locked else [], [], FIRE)
		sim.start()
		_calm(sim)
		var card := _spell(FIRE)
		var preview := DamagePreview.card(sim, card)
		var outlook := sim.outlook(card)
		t.check(sim.play_spell(card), "a locked card still plays")
		losses.append(_lost(sim))
		var shown := 0
		for id: String in preview:
			shown += preview[id]["lost"]
		t.check(shown == losses.back() and is_equal_approx(sim.mult.value(), outlook["after"]), "preview and outlook come true: %d, %d" % [shown, losses.back()])
		t.check(is_equal_approx(sim.mult.value(), 1.0) == locked and sim.mult.streak == 1, "a locked card adds no Mult and is in the combo")
		sim.play_spell(_spell(WATER))
		t.check(sim.mult.broken_combos == 0 and sim.mult.value() > 1.0, "its opposite still fits and counts")
	# The free one also has the Mult of its own card.
	var free := _boss([])
	t.check(absi(losses[1] - roundi(losses[0] / (1.0 + free.mult._same) * 0.5)) <= 1, "half the damage: %s" % str(losses))
	# A hero: its skill is locked, its attacks are not.
	for basic: bool in [true, false]:
		var hits: Array[int] = []
		for locked: bool in [false, true]:
			var sim := _boss(["element_lock"] if locked else [], [t._hero("ember_knight", Vector2i(3, 5))], FIRE)
			sim.start()
			_calm(sim)
			var foe := sim.leader
			sim.deal_damage(sim.units[0], foe, 1000, basic)
			hits.append(foe.max_hp - foe.hp)
		t.check(hits[0] == hits[1] if basic else absi(hits[0] - hits[1] * 2) <= 1, "element lock on %s: %s" % ["attacks" if basic else "skills", str(hits)])


func _test_no_bridge_and_book() -> void:
	var sim := _boss(["no_bridge", "closed_book"])
	var recipes: Array[RecipeData] = []
	recipes.assign(t.lib.recipes.values())
	sim.use_recipes(recipes)
	var own := CardData.new()
	own.id = &"own_bridge"
	own.kind = CardData.Kind.PLAYER
	own.combo_type = BRIDGE
	sim.use_player_skills([own] as Array[CardData])
	sim.start()
	sim._player_charge[0] = own.player_charge_turns()
	var bridge := _spell(FIRE, BRIDGE, 0)
	t.check(sim.card_refusal(bridge) == "Broken Bridges" and not sim.play_spell(bridge) and sim.cards_played == 0, "no Bridge cards")
	t.check(sim.own_skill_refusal(0) == "Broken Bridges" and not sim.play_player_skill(0) and sim.player_skill_cards()[0]["ready"],
		"no own Bridge skill, and it stays charged")
	t.check(sim.card_refusal(_spell(FIRE)) == "" and sim.play_spell(_spell(FIRE)), "other cards are fine")
	t.check(sim.slot_refusal(null) == "Closed Book" and not sim.recipes.can_slot() and not sim.recipes.slot_card(_spell(FIRE)), "no recipes")
	t.check(BattleBot.pick_card(sim, [bridge] as Array[CardInstance]) == null and BattleBot.pick_slot(sim, [bridge] as Array[CardInstance]) == null,
		"the bot leaves them alone")
	var full: Array[Dictionary] = []
	for i in RecipeRules.SIZE:
		full.append({"name": "", "element": FIRE, "worth": 100, "art": null, "card": null})
	sim.recipes.load_slot(full)
	t.check(not sim.recipes.can_brew() and not sim.recipes.seal() and not sim.recipes.brew() and sim.recipes.slot.size() == 4
		and not sim.recipes.holds_fight(), "a full slot can't be brewed under Closed Book")
	var status := sim.ban_rules.status()
	t.check(status.size() == 2 and status[0]["name"] == "Broken Bridges" and not status[0]["off"], "the screen can show both")
	t.check(sim.nothing_left_to_do([] as Array[CardInstance]) == false, "own skills keep it going")
	var bare := _boss(["no_bridge"])
	bare.start()
	t.check(bare.nothing_left_to_do([bridge] as Array[CardInstance]) and not bare.nothing_left_to_do([_spell(FIRE)] as Array[CardInstance]),
		"a hand of Bridges is nothing to do")


func _test_one_bang() -> void:
	var sim := _boss(["one_bang"], [t._hero("nullwing", Vector2i(3, 8))])
	sim.hold_skills = true
	sim.start()
	_calm(sim)
	var hero := sim.units[0]
	hero.hero_skills[0]["index"] = range(HeroSkill.TEMPLATES.size()).filter(func(i: int) -> bool:
		return HeroSkill.combo_type(i) == DETONATE)[0]
	hero.next_skill = 0
	t.check(sim.next_cast(hero)["combo_type"] == DETONATE, "the first Detonate is one")
	t.check(sim.play_spell(_spell(FIRE, DETONATE)), "one Detonate card")
	t.check(not sim.play_spell(_spell(FIRE, DETONATE)) and sim.card_refusal(_spell(FIRE, DETONATE)) == "One Bang", "no second one")
	t.check(sim.next_cast(hero)["combo_type"] == CHAIN, "a hero's Detonate is a Chain now")
	sim._held[hero] = {"saved": 0, "since": 1}
	t.check(sim.ready_skills()[0]["combo_type"] == CHAIN, "in every row")
	var outlook := sim.outlook_skill(hero)
	t.check(is_equal_approx(outlook["mult"], outlook["after"]) and sim.play_skill(hero), "and it plays")
	t.check(is_equal_approx(sim.mult.value(), outlook["after"]) and sim.mult.streak == 1, "as a Chain in the combo")


func _test_toll() -> void:
	var sim := _boss(["toll"])
	sim.use_purse(3)
	sim.start()
	sim.take_events()
	for i in 3:
		sim.play_spell(_spell(FIRE))
	t.check(sim.purse == 0 and sim.gold_lost() == 3, "2 gold per card as long as there is any: %d" % sim.gold_lost())
	t.check(_of(sim.take_events(), "ban", "toll").map(func(e: Dictionary) -> int: return e["amount"]) == [2, 1], "events with what was paid")
	sim = _boss(["toll"])
	sim.use_purse(10)
	sim.start()
	t.check(sim.spend_purse(4) and not sim.spend_purse(7) and sim.purse == 6 and sim.gold_lost() == 0, "gold you spend yourself is not lost")


func _deck(sim: BattleSim, count: int = 20) -> FightDeck:
	var cards: Array[CardInstance] = []
	for i in count:
		cards.append(_spell(FIRE))
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var deck := FightDeck.new(t.lib.rules, cards, 5, 3, dice)
	deck.bind(sim)
	return deck


func _test_small_hand() -> void:
	var sim := _boss(["small_hand"])
	var deck := _deck(sim)
	t.check(sim.ban_rules.draw_less() == 1 and deck.hand.size() == 4 and deck.last_drawn.size() == 4 and deck.pile.size() == 16, "four cards in the first hand")
	deck.bind(sim)
	t.check(deck.hand.size() == 4, "binding again changes nothing")
	sim.start()
	_calm(sim)
	deck.end_turn()
	sim.run_turn()
	deck.discard.append_array(deck.hand) # An empty hand, so the draw is not stopped by the limit.
	deck.hand.clear()
	deck.new_hand()
	t.check(deck.last_drawn.size() == 4, "and four new ones each turn")
	sim.leader.hp = 0
	sim._on_died(sim.leader)
	deck.new_hand()
	t.check(deck.last_drawn.size() <= 5 and sim.ban_rules.draw_less() == 0, "five once the boss is down")
	var known := FightDeck.new(t.lib.rules, deck.all_cards(), 5, 3, RandomNumberGenerator.new(), 1)
	t.check(known.hand.size() == 4, "a deck can know it beforehand")
	known.bind(_boss([]))
	t.check(known.hand.size() == 5, "and is filled up when it does not hold")


func _test_hostage() -> void:
	var team := [t._hero("ember_knight", Vector2i(3, 5), 1), t._hero("thorn_archer", Vector2i(2, 9), 3)]
	var sim := _boss(["hostage"], team)
	sim.start()
	var held := sim.ban_rules.hostage
	t.check(held == sim.units[1] and not sim.can_act(held) and sim.skill_refusal(held) == "Hostage", "the highest level sits out")
	_calm(sim)
	sim.run_turn()
	t.check(sim.ban_rules.hostage == held and held.attacks_made == 0 and sim.units[0].attacks_made >= 0, "still in turn 2")
	var events := sim.run_turn()
	t.check(sim.turn == 3 and sim.can_act(held) and not _of(events, "ban", "free").is_empty(), "back in turn 3")
	# Alone: the enemies go for You, with skills too, and the fight ends.
	sim = _boss(["hostage"], [t._hero("ember_knight", Vector2i(3, 5))])
	sim.start()
	for foe in sim.living(BattleSim.Team.ENEMY):
		t.check(EnemyPlans.of(sim, foe)["target"] == sim.commander, "%s goes for You" % foe.id)
		t.check(sim.get_targets(foe, Effect.Target.ALL_ENEMIES) == ([sim.commander] as Array[BattleUnit]), "its skills too")
	t.check(sim.get_targets(sim.commander, Effect.Target.WEAKEST_ALLY).has(sim.commander), "and you are your own ally")
	sim.run_turn()
	sim.run_turn()
	t.check(sim.commander.hp < sim.commander.max_hp, "You are hit")
	sim = _boss(["hostage"], [t._hero("ember_knight", Vector2i(3, 5))])
	sim.run_to_end()
	t.check(sim.finished, "a fight with only a hostage ends")


func _test_breaker_and_boss_death() -> void:
	var sim := _boss(["toll", "hostage", "element_lock"], [t._hero("ember_knight", Vector2i(3, 5))], FIRE, 2)
	sim.use_purse(50)
	sim.start()
	_calm(sim)
	var row: Dictionary = sim.ban_rules.status()[0]
	t.check(row["off"] and row["turns_left"] == 2 and sim.mult.muted_element == -1, "the Ban Breaker holds them off")
	sim.play_spell(_spell(FIRE))
	t.check(sim.gold_lost() == 0 and sim.mult.value() > 1.0, "nothing works yet")
	sim.run_turn()
	var events := sim.run_turn()
	t.check(sim.turn == 3 and _of(events, "ban", "on").size() == 2 and sim.ban_rules.hostage == null, "they start in turn 3, the hostage time is over")
	sim.play_spell(_spell(FIRE))
	t.check(sim.gold_lost() == 2 and sim.mult.muted_element == FIRE, "now they work")
	sim.leader.hp = 0
	sim._on_died(sim.leader)
	sim.play_spell(_spell(FIRE))
	t.check(sim.gold_lost() == 2 and sim.mult.muted_element == -1 and (sim.finished or sim.ban_rules.status()[0]["off"]), "the boss is dead: no more bans")


# ---------------------------------------------------------------- tricks

func _test_leaders() -> void:
	for encounter: EncounterData in t.lib.encounters.values():
		var sim := BattleSim.new(t.lib.rules, 50, 50, [], encounter, 1, [] as Array[RelicData], 2, 3)
		var epic := encounter.kind == EncounterData.Kind.ELITE
		t.check((sim.trick_rules != null) == epic, "%s: only Epics have a trick" % encounter.id)
		if not epic:
			continue
		var leader := sim.trick_rules.leader
		var plain := sim._make_unit(leader.data, leader.level, BattleSim.Team.ENEMY, leader.cell)
		var factor: float = 1.0 if encounter.champion else t.lib.rules.trick_leader_hp
		t.check(leader.display_name.ends_with(" the " + encounter.trick.display_name) and leader.max_hp == roundi(plain.max_hp * factor),
			"%s: %s leads" % [encounter.id, leader.display_name])


func _test_curses() -> void:
	for id: String in ["hexer", "trapper"]:
		var sim := _epic(id, [t._hero("ember_knight", Vector2i(3, 5))])
		t.check(_of(sim.start(), "add_curse").is_empty(), "%s: nothing in turn 1" % id)
		_calm(sim)
		var count := 0
		for i in 8:
			for event: Dictionary in _of(sim.run_turn(), "add_curse"):
				count += int(event["fight_only"] and event["card_id"] == String(t.lib.tricks[StringName(id)].curse.id))
		t.check(count == 5 and sim.added_curses.is_empty(), "%s: one per turn, five at most: %d" % [id, count])
	var dead := _epic("hexer")
	dead.start()
	_calm(dead)
	dead.leader.hp = 0
	dead._on_died(dead.leader)
	t.check(_of(dead.run_turn(), "add_curse").is_empty() and not dead.trick_rules.status()["active"], "it stops with its leader")
	var sim := _epic("trapper", [t._hero("ember_knight", Vector2i(3, 5))])
	sim.start()
	var hero := sim.units[0]
	sim.trigger_curse(CardInstance.new(t.lib.tricks[&"trapper"].curse))
	t.check(hero.max_hp - hero.hp == roundi(hero.max_hp * 0.15), "a Trap costs 15% of its HP")


func _test_thief() -> void:
	for in_time: bool in [true, false]:
		var sim := _epic("thief", [t._hero("ember_knight", Vector2i(3, 5))])
		sim.use_purse(100)
		sim.start()
		_calm(sim)
		for i in (3 if in_time else 5):
			sim.run_turn()
		t.check(sim.gold_lost() == (15 if in_time else 25) and sim.purse == 100 - sim.gold_lost(), "5 gold a turn: %d" % sim.gold_lost())
		sim.take_events()
		sim.leader.hp = 0
		sim._on_died(sim.leader)
		t.check(sim.gold_lost() == (0 if in_time else 25) and (sim.purse == 100) == in_time, "back in time or lost")
		t.check(_of(sim.take_events(), "trick", "return").size() == int(in_time), "the return is an event")
	var poor := _epic("thief", [t._hero("ember_knight", Vector2i(3, 5))])
	poor.use_purse(7)
	poor.start()
	_calm(poor)
	for i in 3:
		poor.run_turn()
	t.check(poor.gold_lost() == 7 and poor.purse == 0, "no more than there is")


func _test_freezer() -> void:
	var sim := _epic("freezer", [t._hero("ember_knight", Vector2i(3, 5))])
	sim.start()
	_calm(sim)
	var curse := CardInstance.new(t.lib.tricks[&"trapper"].curse)
	var heavy := _spell(FIRE)
	heavy.data.cost = 9
	var card := _spell(WATER)
	var hand: Array[CardInstance] = [curse, heavy, card]
	t.check(sim.trick_rules.freeze(hand) == ([card] as Array[CardInstance]) and sim.trick_rules.freeze(hand).size() == 1, "one card you could play, once a turn")
	t.check(sim.card_refusal(card) == "Frozen this turn" and not sim.play_spell(card) and sim.slot_refusal(card) != "", "it can't be used")
	t.check(sim.play_spell(heavy), "the others can")
	sim.run_turn()
	t.check(sim.card_refusal(card) == "", "it thaws")
	t.check(sim.trick_rules.freeze([curse] as Array[CardInstance]).is_empty(), "curses don't freeze")


func _test_jailer() -> void:
	var sim := _epic("jailer", [t._hero("ember_knight", Vector2i(3, 5), 1), t._hero("nullwing", Vector2i(2, 8), 3)])
	sim.hold_skills = true
	var strong := sim.units[1]
	var other := sim.units[0]
	sim._held[strong] = {"saved": 0, "since": 1}
	sim.start()
	_calm(sim)
	t.check(sim.trick_rules.jailed == strong and sim.skill_refusal(strong) == "Locked by the Jailer" and not sim.play_skill(strong)
		and not sim.ready_skills()[0]["playable"], "a ready skill can't be played")
	sim._held.clear()
	strong.mana = 0
	sim.gain_mana(strong, 500)
	sim.add_mana(strong, 50)
	sim.run_turn()
	t.check(strong.mana == 0 and other.mana + int(sim.is_holding(other)) > 0, "its bar stands still, the other one charges")
	strong.hp = 0
	sim._on_died(strong)
	t.check(sim.trick_rules.jailed == other, "the next strongest")
	sim.leader.hp = 0
	sim._on_died(sim.leader)
	t.check(sim.trick_rules.jailed == null and sim.skill_refusal(other) == "", "free with the leader gone")
	var alone := _epic("jailer")
	var own: Array[CardData] = []
	own.assign(t.lib.player_skills.values().slice(0, 2))
	alone.use_player_skills(own)
	alone.start()
	var charge := alone._player_charge.duplicate()
	_calm(alone)
	alone.run_turn()
	t.check(alone.own_skill_refusal(0) != "" and alone._player_charge[0] == charge[0] and alone._player_charge[1] > charge[1],
		"without heroes your first own skill")


func _test_taxer() -> void:
	var sim := _epic("taxer")
	var deck := _deck(sim)
	sim.start()
	_calm(sim)
	var card := deck.hand[0]
	t.check(sim.extra_cost(card) == 1 and deck.cost_of(card) == 2, "the first card costs one more")
	deck.energy = 1
	t.check(deck.is_spent() and not deck.pay(card) and BattleBot.pick_card(sim, deck.hand, 1) == null, "one energy is not enough")
	deck.energy = 3
	t.check(deck.pay(card) and deck.energy == 1 and sim.play_spell(card), "it is paid with it")
	t.check(sim.extra_cost(deck.hand[0]) == 0 and deck.pay(deck.hand[0]) and deck.energy == 0, "the second one is normal")
	sim.run_turn()
	t.check(sim.extra_cost(deck.hand[0]) == 1, "every turn again")


func _test_bomber() -> void:
	var team := [t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(2, 9))]
	var sim := _epic("bomber", team)
	sim.start()
	var bomb := sim.trick_rules.bomb
	t.check(bomb != null and bomb.max_hp == roundi(sim.leader.max_hp * 0.3) and bomb.cell.y < BattleSim.PLAYER_FIRST_ROW and sim.find_unit(bomb.id) == bomb,
		"a bomb lies on their side")
	_calm(sim)
	sim.units[1].block = 1
	var cell := bomb.cell
	sim.run_turn()
	sim.run_turn()
	t.check(bomb.cell == cell and bomb.attacks_made == 0 and sim.trick_rules.turns_to_blast(sim) == 1, "it only lies there")
	var plan: Dictionary = EnemyPlans.all(sim)[bomb.id]
	t.check(plan["skills"].size() == 1 and plan["target"] == null and plan["skills"][0]["targets"].map(func(row: Dictionary) -> bool:
		return row["stopped"]) == [false, true], "the blast is announced")
	sim.units[0].hp = sim.units[0].max_hp
	var events := sim.run_turn()
	t.check(sim.units[0].max_hp - sim.units[0].hp == plan["skills"][0]["targets"][0]["damage"] and sim.units[1].hp == sim.units[1].max_hp
		and sim.units[1].block == 0, "35% for everybody, Block stops it")
	t.check(not _of(events, "trick", "explode").is_empty() and not bomb.is_alive() and sim.trick_rules.bomb == null and not sim.finished, "and it is gone")
	t.check(sim.turn == 4, "turn %d" % sim.turn)
	sim.run_turn()
	bomb = sim.trick_rules.bomb
	t.check(bomb != null, "the next one comes a turn later")
	# Your kill, then the leader's death: no bomb keeps the fight going.
	bomb.hp = 0
	sim._on_died(bomb)
	t.check(sim.trick_rules.bomb == null and not sim.finished, "you can destroy it")
	sim.run_turn()
	sim.run_turn()
	t.check(sim.trick_rules.bomb != null, "and one more")
	for unit in sim.living(BattleSim.Team.ENEMY):
		if not unit.flags.has(TrickRules.BOMB) and not sim.finished:
			unit.hp = 0
			sim._on_died(unit)
	t.check(sim.finished and sim.winner == "player" and sim.trick_rules.bomb == null, "a bomb left over is no enemy")
	var alone := _epic("bomber")
	alone.start()
	t.check(alone.trick_rules.blast_hits(alone) == [[alone.commander, roundi(alone.commander.max_hp * 0.35)]], "without heroes it hits You")


# ---------------------------------------------------------------- hunters

func _hunt_sim(encounter: String, heroes: Array, relics: Array[RelicData] = []) -> BattleSim:
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, heroes, t.lib.encounters[StringName(encounter)], 1, relics, 7)
	sim.start()
	for unit in sim.units:
		unit.max_hp = 1000000
		unit.hp = unit.max_hp
	return sim


## The announced target of a hunter is the one it attacks; returns the first hunter.
func _check_plans(sim: BattleSim, label: String) -> void:
	var plans := EnemyPlans.all(sim)
	var hunters := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return sim.is_hunter(u))
	t.check(not hunters.is_empty(), "%s: there is a hunter" % label)
	var events := sim.run_turn()
	for foe: BattleUnit in hunters:
		var hits := _of(events, "attack").filter(func(e: Dictionary) -> bool: return e["unit"] == foe.id)
		t.check(not hits.is_empty() or plans[foe.id]["hits"] == 0, "%s: %s attacks as announced" % [label, foe.id])
		t.check(hits.all(func(e: Dictionary) -> bool: return e["target"] == plans[foe.id]["target"].id),
			"%s: %s goes for %s" % [label, foe.id, plans[foe.id]["target"].id])


func _team() -> Array:
	return [t._hero("ember_knight", Vector2i(3, 5)), t._hero("tide_guardian", Vector2i(2, 5)), t._hero("thorn_archer", Vector2i(4, 9))]


func _test_backline() -> void:
	var sim := _hunt_sim("coil_works", _team())
	var back := sim.units[2]
	for foe in sim.living(BattleSim.Team.ENEMY):
		if sim.is_hunter(foe):
			t.check(EnemyPlans.of(sim, foe)["target"] == back and EnemyPlans.of(sim, foe)["hits"] > 0, "it announces the back row in turn 1")
	_check_plans(sim, "backline")
	var hunter: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return sim.is_hunter(u))[0]
	t.check(BattleSim.cells_apart(hunter.cell, back.cell) == 1, "it jumped there")
	back.hp = 0
	sim._on_died(back)
	sim.run_turn()
	t.check(hunter.target in sim.living(BattleSim.Team.PLAYER) and BattleSim.cells_apart(hunter.cell, hunter.target.cell) == 1, "and on to the next one after a kill")


func _test_weakest() -> void:
	var sim := _hunt_sim("dawn_watch", _team())
	sim.units[1].hp = 500000
	_check_plans(sim, "weakest")
	sim.units[1].hp = sim.units[1].max_hp
	sim.units[2].hp = 400000
	_check_plans(sim, "weakest, looked up again")


func _test_player_hunter() -> void:
	var sim := _hunt_sim("imps", _team())
	for i in 5:
		_check_plans(sim, "player %d" % i)
	t.check(sim.commander.hp < sim.commander.max_hp, "it gets to You past the heroes")
	# Any totem draws all of them.
	for encounter: String in ["coil_works", "dawn_watch", "imps"]:
		var unit := UnitData.new()
		unit.id = &"test_totem"
		unit.totem = true
		unit.max_hp = 500
		var card := CardData.new()
		card.kind = CardData.Kind.HERO
		card.unit = unit
		sim = _hunt_sim(encounter, _team() + [{"card": CardInstance.new(card), "cell": Vector2i(6, 6)}])
		var totem := sim.units[3]
		for foe in sim.living(BattleSim.Team.ENEMY):
			if sim.is_hunter(foe):
				t.check(EnemyPlans.of(sim, foe)["target"] == totem, "%s: a totem draws %s" % [encounter, foe.id])
		_check_plans(sim, "%s with a totem" % encounter)


# ---------------------------------------------------------------- whole fights

func _test_every_fight_ends() -> void:
	var team := [t._hero("ember_knight", Vector2i(3, 5), 3), t._hero("nullwing", Vector2i(2, 8), 3)]
	var setups: Array = []
	for id: StringName in t.lib.bans:
		setups.append(id)
	setups.append_array(t.lib.tricks.keys())
	for id: StringName in setups:
		for heroes: Array in [[], team]:
			var logs: Array[String] = []
			for again in 2:
				var sim := _boss([String(id)], heroes, FIRE) if t.lib.bans.has(id) else _epic(String(id), heroes)
				sim.commander.hp = 400
				sim.commander.max_hp = 400
				sim.use_purse(60)
				sim.hold_skills = true
				var deck := _deck(sim)
				var events := sim.start()
				while not sim.finished and sim.turn < 30:
					BattleBot.play_turn(sim, deck)
					while not sim.finished and not sim.planning:
						events.append_array(sim.step())
					deck.new_hand()
				t.check(sim.finished, "%s with %d heroes ends" % [id, heroes.size()])
				t.check(sim.gold_lost() + sim.purse == 60, "%s: no gold appears or vanishes" % id)
				logs.append(str(events))
			t.check(logs[0] == logs[1], "%s: the same seed, the same fight" % id)
			var skipped := _boss([String(id)], heroes, FIRE) if t.lib.bans.has(id) else _epic(String(id), heroes)
			skipped.start()
			for i in 40:
				if not skipped.finished:
					skipped.skip_to_end()
			t.check(skipped.finished, "%s can be skipped" % id)
