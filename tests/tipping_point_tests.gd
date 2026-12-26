extends RefCounted
## Tipping Point (TippingPoint) and the growing Moth Empress (BossGrowth). Part of tests/run_tests.gd.

const BURN := BattleUnit.Status.BURN
const THORNS := BattleUnit.Status.THORNS
const REGEN := BattleUnit.Status.REGEN
const STRENGTH := BattleUnit.Status.STRENGTH

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_highest()
	_test_burn()
	_test_card()
	_test_growth()
	_test_prism_burn()


func _sim(id: StringName, act: int) -> BattleSim:
	var none: Array[RelicData] = []
	var sim := BattleSim.new(t.lib.rules, 140, 140, [], t.lib.encounters[id], 10, none, 5, act)
	sim.start()
	# Only what a test gives counts.
	for unit in sim.units:
		unit.statuses.clear()
		unit.strength = 0
		unit.shield = 0
	sim.commander.strength = 0
	sim._take_events()
	return sim


func _card() -> CardInstance:
	var data := CardData.new()
	data.id = &"tipping_point"
	data.kind = CardData.Kind.SPELL
	data.combo_type = CardData.ComboType.BRIDGE
	data.element = CardData.Element.FIRE
	data.cost = 1
	var effects: Array[Effect] = [DoubleHighestEffect.new()]
	data.effects = effects
	return CardInstance.new(data)


func _test_highest() -> void:
	var sim := _sim(&"goblins", 1)
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	var you := sim.commander
	var card := _card()
	t.check(TippingPoint.find(sim).is_empty() and sim.card_refusal(card) == "No number to double yet"
		and sim.aim_targets(card, BattleSim.NO_AIM).is_empty() and not sim.play_spell(card), "nothing to double: refused")
	foe.change_status(THORNS, 4)
	you.change_status(REGEN, 4)
	var found := TippingPoint.find(sim)
	t.check(found["unit"] == foe and found["kind"] == &"thorns" and found["after"] == 8, "a tie goes to the enemy")
	t.check(not TippingPoint.helps_player(sim) and BattleBot.pick_card(sim, [card] as Array[CardInstance]) == null,
		"the bot does not feed the enemy")
	you.change_status(REGEN, 1)
	found = TippingPoint.find(sim)
	t.check(found["unit"] == you and found["amount"] == 5 and found["name"] == "Regen", "David counts, the highest wins")
	t.check(sim.aim_targets(card, BattleSim.NO_AIM) == [you] and sim.card_refusal(card) == "", "the board lights him")
	t.check(BattleBot.pick_card(sim, [card] as Array[CardInstance]) == card, "the bot takes his own")
	t.check(sim.play_spell(card) and you.get_status(REGEN) == 10 and foe.get_status(THORNS) == 4, "one stack is doubled")
	# All Strength is one number.
	you.strength = 7
	you.change_status(STRENGTH, 4)
	sim.card_power = 3.0
	sim.play_spell(card)
	t.check(you.strength_total() == 22 and you.get_status(REGEN) == 10, "Strength doubles as shown: %d" % you.strength_total())
	# David's Shield counts in HP.
	you.shield = 42
	t.check(TippingPoint.find(sim)["amount"] == 30, "Shield as shown")
	sim.play_spell(card)
	t.check(PlayerHp.to_hp(you.shield) == 60, "and doubles as shown")


func _test_burn() -> void:
	var sim := _sim(&"goblins", 1)
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	foe.block = 2
	foe.change_status(BURN, 30)
	sim.surges.active = true
	sim.play_spell(_card())
	t.check(foe.get_status(BURN) == 50 and foe.block == 2, "Burn stops at 50 and Block stays: %d" % foe.get_status(BURN))
	t.check(sim.surges.done(CardData.Element.FIRE), "and Firestorm goes off")
	var found := TippingPoint.find(sim)
	t.check(found["after"] == found["amount"] and not TippingPoint.helps_player(sim), "at 50 it can't grow")
	foe.change_status(BURN, 10)
	var at := foe.get_status(BURN)
	sim.play_spell(_card())
	t.check(foe.get_status(BURN) == at, "more than 50 stays as it is")


func _test_card() -> void:
	var text := _card().data.effects[0].describe(0)
	t.check(text.begins_with("Double the highest number") and text.ends_with("Burn stops at 50"), text)


func _next_turn(sim: BattleSim) -> Array[Dictionary]:
	sim.end_turn()
	var events: Array[Dictionary] = []
	while not sim.finished and not sim.planning:
		events.append_array(sim.step())
	return events


func _test_growth() -> void:
	for act in [1, 2, 3]:
		var sim := _sim(&"moth_empress", act)
		var rules := sim.boss_rules
		var boss := rules.boss
		var gains := BossGrowth.gains(rules)
		t.check(gains.size() == 3 and boss.get_status(THORNS) == 0 and rules.status(sim)["next"] == gains, "nothing in turn 1")
		# Only the turn hook: nobody fights.
		for turn in [2, 3]:
			sim.turn = turn
			rules.on_turn(sim)
		t.check(boss.get_status(THORNS) == 2 * gains["thorns"] and boss.get_status(REGEN) == 2 * gains["regen"]
			and boss.get_status(STRENGTH) == 2 * gains["strength"], "world %d grows by its form" % act)
		sim.round_start_turn = 3
		sim._take_events()
		rules.on_turn(sim)
		t.check(sim._take_events().is_empty(), "not in the first turn of a round")
	var sim := _sim(&"moth_empress", 1)
	sim.commander.hp = 100000
	var grown := _next_turn(sim).filter(func(e: Dictionary) -> bool: return e["type"] == "boss_rule" and e["step"] == &"grow")
	t.check(grown.size() == 1 and sim.boss_rules.boss.get_status(THORNS) == 1, "once when turn 2 starts")


func _test_prism_burn() -> void:
	var sim := _sim(&"moth_empress", 2)
	var boss := sim.boss_rules.boss
	var you := sim.commander
	var burn := BossGrowth.burn(sim.boss_rules)
	boss.mana = boss.max_mana
	var plans := EnemyPlans.all(sim)
	var skill: Dictionary = plans[boss.id]["skills"][0]
	var yours: Array = skill["targets"].filter(func(r: Dictionary) -> bool: return r["unit"] == you)
	t.check(yours.size() == 1 and yours[0]["burn"] == burn and skill["text"].contains("%d Burn" % burn), "the plan names the Burn")
	var on_you := EnemyPlans.on_you(plans, sim)
	t.check(on_you["burn"] == burn and on_you["loss"] >= BossGrowth.burn_loss(sim, burn), "and counts it: %s" % on_you)
	sim.cast_all(boss)
	t.check(you.get_status(BURN) == burn, "Prism Dust burns David: %d" % you.get_status(BURN))
	you.statuses.clear()
	you.block = 1
	boss.mana = boss.max_mana
	t.check(EnemyPlans.on_you(EnemyPlans.all(sim), sim)["burn"] == 0, "Block in the plan")
	sim.cast_all(boss)
	t.check(you.get_status(BURN) == 0 and you.block == 0, "Block stops it with the skill")
