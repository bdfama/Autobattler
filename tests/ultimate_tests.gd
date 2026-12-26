extends RefCounted
## The own skills of the Player: the meter of the ultimate, the four ultimates at every stage (UltimateRules) and
## the signatures (PlayerSkillRules), with the bans and tricks. Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const CHAIN := CardData.ComboType.CHAIN
const BRIDGE := CardData.ComboType.BRIDGE
const DETONATE := CardData.ComboType.DETONATE
const HIGH := 1000000

var t ## The test run: check(), lib, _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Ultimates and signatures")
	_test_data()
	_test_meter()
	_test_meter_keeps()
	_test_quantum_restore()
	_test_dragonfall()
	_test_legion()
	_test_undying()
	_test_starfall()
	_test_oath()
	_test_war_horn()
	_test_come_at_me()
	_test_banner()
	_test_mirror()
	_test_mirror_boss_skills()
	_test_second_moon_and_totality()
	_test_eclipse()
	_test_bans()
	_test_jailer_and_hostage()
	_test_preview()
	_test_bot()
	_test_same_seed()


# ---------------------------------------------------------------- helpers

func _skills(ids: Array) -> Array[CardData]:
	var list: Array[CardData] = []
	for id: String in ids:
		list.append(t.lib.player_skills[StringName(id)])
	return list


## A started fight in which nobody falls by accident; `ids` are ready to play. Heroes stand in the front row.
func _fight(ids: Array, heroes: Array = [], act: int = 1, encounter: String = "slimes", bans: Array[Dictionary] = []) -> BattleSim:
	var team: Array = []
	for i in heroes.size():
		team.append(t._hero(heroes[i], Vector2i(1 + i * 2, 5)))
	var sim := BattleSim.new(t.lib.rules, 700, 700, team, t.lib.encounters[StringName(encounter)], 2, [] as Array[RelicData], 5, act)
	sim.hold_skills = true
	sim.use_player_skills(_skills(ids), 100.0)
	sim.use_bans(bans, 0)
	sim.start()
	for unit in sim.units:
		unit.max_hp = HIGH
		unit.hp = HIGH
		unit.block = 0
		unit.crit_chance = 0
		unit.element = CardData.Element.NEUTRAL
	for i in ids.size():
		sim._player_charge[i] = 100
	sim.take_events()
	return sim


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.PLAYER)


func _of(events: Array, type: String, key: String = "", value: Variant = null) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type and (key == "" or e[key] == value))


func _spell(element: int, type: int = CHAIN, damage: int = 100, target := Effect.Target.ENEMY) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_spell"
	data.kind = CardData.Kind.SPELL
	data.element = element
	data.combo_type = type
	data.cost = 1
	if damage > 0:
		var hit := DamageEffect.new()
		hit.amount = damage
		hit.target = target
		data.effects = [hit]
	return CardInstance.new(data)


## The base damage of a hit of a Detonate at x1.
func _hit_size(sim: BattleSim, damage: float) -> int:
	return roundi(damage * sim.rules.detonate_factor)


func _lost(unit: BattleUnit) -> int:
	return HIGH - unit.hp


func _effect(id: String) -> PlayerSkillEffect:
	return PlayerSkillRules.effect_of(t.lib.player_skills[StringName(id)])


# ---------------------------------------------------------------- data and meter

func _test_data() -> void:
	for player: PlayerClassData in t.lib.classes.values():
		t.check(not player.ultimate_gains.is_empty(), "%s fills a meter" % player.id)
		for card in player.skill_pool:
			t.check(card.cost == 0 and card.ultimate == (card.combo_type == DETONATE), "%s is free" % card.id)
			t.check(card.awakenings.size() == (3 if card.ultimate else 0), "%s awakens three times" % card.id)
			t.check(card.player_charge_turns() == (0 if card.ultimate else 3 if card.id == &"attunement" else 2), "%s: turns" % card.id)
			for level in [1, 2, 3, 4]:
				var text: String = card.build_description(level)
				t.check(text != "" and not text.contains("{") and not text.contains(".."), "%s L%d: %s" % [card.id, level, text])
				for stage in [1, 2, 3]:
					if card.ultimate:
						t.check(text.contains(card.awakening_text(stage)) == (stage < level), "%s shows awakening %d from world %d on" % [card.id, stage, stage + 1])
			t.check(card.awakening_text(0) == "" and card.awakening_text(4) == "", "no other stages")


func _test_meter() -> void:
	var sim := _fight(["commanders_strike", "rally"], ["cryo_frame"])
	var gains: Dictionary = t.lib.classes[&"warrior"].ultimate_gains
	var cap: float = sim.rules.ultimate_turn_cap
	sim.ultimate_charge = 0.0
	var hero := _heroes(sim)[0]
	sim._held[hero] = {"saved": 0, "since": 1}
	sim.play_spell(_spell(FIRE, DETONATE))
	t.check(sim.ultimate_charge == 0.0, "a card fills nothing for David")
	t.check(sim.play_skill(hero) and is_equal_approx(sim.ultimate_charge, minf(gains["hero_skill"], cap)), "the skill card of a hero does")
	var event: Dictionary = _of(sim.take_events(), "ultimate_charge")[0]
	t.check(event["value"] == sim.ultimate_charge and event["gain"] == sim.ultimate_charge, "event with value and gain")
	var row := sim.player_skill_cards()[0]
	t.check(row["ultimate"] and row["awakening"] == 0 and row["turns"] == 0 and not row["ready"] and is_equal_approx(row["charge"], sim.ultimate_charge / 100.0), "row: %s" % row)
	for foe in _foes(sim).slice(1):
		sim.lose_hp(foe, foe.hp, "Test")
	t.check(is_equal_approx(sim.ultimate_charge, minf(gains["hero_skill"] + gains["kill"] * (sim.counts.enemy_deaths), cap)) and sim.ultimate_charge <= cap,
		"kills do too, up to the cap of a turn: %s" % sim.ultimate_charge)
	sim.run_turn()
	var before := sim.ultimate_charge
	sim.ultimates.gain(sim, &"kill")
	t.check(sim.ultimate_charge > before, "a new turn gives again")
	sim.ultimate_charge = 99.0
	sim.take_events()
	sim.ultimates.fill(sim, 25.0)
	t.check(sim.ultimate_charge == 100.0 and _of(sim.take_events(), "player_skill_ready", "index", 0).size() == 1 and sim.player_skill_cards()[0]["ready"], "full at 100")
	# Gwyn: cards, and Detonates on top.
	sim = _fight(["meteor", "echo"])
	gains = t.lib.classes[&"mage"].ultimate_gains
	sim.ultimate_charge = 0.0
	sim.play_spell(_spell(FIRE))
	t.check(is_equal_approx(sim.ultimate_charge, gains["card"]), "a card for Gwyn")
	sim.run_turn()
	sim.ultimate_charge = 0.0
	sim.play_spell(_spell(FIRE, DETONATE))
	t.check(is_equal_approx(sim.ultimate_charge, minf(gains["card"] + gains["detonate"], cap)), "a Detonate more")
	before = sim.ultimate_charge
	sim.play_player_skill(1)
	t.check(sim.ultimate_charge == before, "own skills fill nothing")


func _test_meter_keeps() -> void:
	var sim := _fight(["commanders_strike"], ["cryo_frame"])
	sim.use_player_skills(_skills(["commanders_strike"]), 40.0)
	t.check(sim.ultimate_charge == 40.0 and not sim.play_player_skill(0) and sim.ultimate_charge == 40.0, "it starts with what the last fight left, and can't be played yet")
	sim.ultimate_charge = 100.0
	for foe in _foes(sim):
		foe.hp = 1
	var events: Array = []
	t.check(sim.play_player_skill(0) and sim.finished and sim.ultimate_charge == 0.0, "playing it empties the meter, its own kills fill nothing")
	events = sim.take_events()
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	t.check(types.find("ultimate") == 0 and types.find("ultimate_end") > 0 and types.find("ultimate_end") < types.find("battle_end"), "ultimate first, its end before the end of the fight")
	sim = _fight(["commanders_strike"])
	sim.ultimate_charge = 0.0
	for foe in _foes(sim):
		sim.lose_hp(foe, foe.hp, "Test")
	t.check(sim.finished and sim.ultimate_charge > 0.0, "the last kill still counts")
	# A recipe that readies own skills.
	sim = _fight(["commanders_strike", "rally"], ["cryo_frame"])
	sim.ultimate_charge = 10.0
	sim._player_charge[1] = 0
	var recipe := RecipeData.new()
	recipe.charge_own_skills = true
	sim.recipes._help_your_side(sim, recipe)
	t.check(is_equal_approx(sim.ultimate_charge, 10.0 + sim.rules.ultimate_recipe_charge) and sim.player_skill_cards()[1]["ready"], "a recipe adds a part to the meter")


# ---------------------------------------------------------------- ultimates

func _test_dragonfall() -> void:
	var effect := _effect("commanders_strike")
	for act in [1, 2, 3, 4]:
		var sim := _fight(["commanders_strike"], ["cryo_frame", "briarwyn"], act)
		var foes := _foes(sim)
		var weak := foes[1]
		weak.max_hp = HIGH
		weak.hp = HIGH / 10
		foes[0].is_boss = true
		foes[0].hp = HIGH / 10
		for hero in _heroes(sim):
			hero.attack = 100
			hero.max_mana = 100
			hero.mana = 0
		t.check(sim.play_player_skill(0), "Dragonfall in world %d" % act)
		var events := sim.take_events()
		var kinds := _of(events, "ultimate_hit").map(func(e: Dictionary) -> StringName: return e["kind"])
		var blow := _hit_size(sim, effect.at("damage", act - 1))
		var times := 2 if act == 4 else 1
		t.check(_of(events, "ultimate")[0]["stage"] == act - 1 and kinds.count(&"blow") == times and kinds.count(&"hero") == times * 2, "world %d: %s" % [act, kinds])
		t.check(HIGH / 10 - foes[0].hp == blow * times, "the blow, and a boss is never executed: %d" % (HIGH / 10 - foes[0].hp))
		t.check(weak.is_alive() == (act < 2) and kinds.has(&"execute") == (act >= 2), "the execute from the first boss on")
		var strikes := _of(events, "damage").filter(func(e: Dictionary) -> bool: return e["source"] != "player")
		t.check(strikes.size() == times * 2 and strikes[0]["amount"] == _hit_size(sim, 100) and strikes[0]["element"] == FIRE, "every hero strikes for its attack: %s" % [strikes.size()])
		t.check(sim.ready_skills().size() == (1 if act >= 3 else 0), "a kill readies a skill from the second boss on: %d" % sim.ready_skills().size())
	# The strikes go for the most HP, a stopped enemy last.
	var sim := _fight(["commanders_strike"], ["cryo_frame"])
	_foes(sim)[1].hp -= 1000
	_foes(sim)[0].block = 1
	sim.play_player_skill(0)
	t.check(_of(sim.take_events(), "ultimate_hit", "kind", &"hero")[0]["targets"] != [_foes(sim)[0].id] and _lost(_foes(sim)[0]) == 0 and _foes(sim)[0].block == 0, "Block stops it for one enemy")


func _test_legion() -> void:
	var effect := _effect("last_order")
	for act in [1, 2, 3, 4]:
		var sim := _fight(["last_order"], ["cryo_frame", "briarwyn", "wildspark"], act)
		var heroes := _heroes(sim)
		var speed := heroes[2].hits_per_turn()
		for hero in heroes.slice(0, 2):
			sim.lose_hp(hero, hero.hp, "Test")
		sim.take_events()
		t.check(sim.play_player_skill(0), "Legion in world %d" % act)
		var events := sim.take_events()
		t.check(_heroes(sim).size() == 3 and heroes[0].hp == HIGH / 2 and _of(events, "ultimate_hit", "kind", &"rise")[0]["targets"].size() == 2, "all fallen rise")
		t.check(_foes(sim).all(func(u: BattleUnit) -> bool: return _lost(u) == _hit_size(sim, effect.at("damage", act - 1))), "and all enemies are hit")
		t.check(sim.ready_skills().size() == (2 if act >= 2 else 0), "the risen are ready from the first boss on")
		t.check(is_equal_approx(heroes[2].hits_per_turn() - speed, 1.0 if act >= 3 else 0.0), "an attack more from the second on")
		var hero := heroes[2]
		sim.lose_hp(hero, HIGH * 2, "Test")
		t.check(hero.hp == 1, "nobody dies this turn")
		sim.run_turn()
		sim.lose_hp(hero, HIGH * 2, "Test")
		t.check(hero.is_alive() == (act == 4), "next turn only after the third boss")
		sim.run_turn()
		if hero.is_alive():
			sim.lose_hp(hero, HIGH * 2, "Test")
		t.check(not hero.is_alive(), "and then it is over")


func _test_undying() -> void:
	var sim := _fight(["last_order"], ["cryo_frame"])
	var hero := _heroes(sim)[0]
	var foe := _foes(sim)[0]
	sim.play_player_skill(0)
	sim.take_events()
	for unit: BattleUnit in [hero, sim.commander]:
		sim.deal_damage(foe, unit, HIGH * 10, true)
		t.check(unit.hp == 1, "a hit leaves 1 HP")
		sim.lose_hp(unit, HIGH, "Poison")
		t.check(unit.hp == 1, "so does losing HP")
	t.check(_of(sim.take_events(), "undying").map(func(e: Dictionary) -> String: return e["unit"]) == [hero.id, "player"], "told once per unit")
	# World End: the last step takes everybody.
	for last: bool in [false, true]:
		sim = _fight(["last_order"], ["cryo_frame"])
		sim.play_player_skill(0)
		sim.commander.hp = 2
		sim.turn = sim.world_end_start() + (sim.rules.world_end_steps.size() - 1 if last else 0)
		sim.ultimates._team_until = sim.turn
		sim.wisphalo.strike(sim)
		t.check(_heroes(sim).is_empty() == last and (last or sim.commander.hp == 1), "WISPHALO %d%%" % (100 if last else 25))


func _test_starfall() -> void:
	var effect := _effect("meteor")
	for played in [0, 6, 30]:
		var sim := _fight(["meteor"])
		for i in played:
			sim.play_spell(_spell(CardData.Element.NEUTRAL, CHAIN, 0))
		sim.take_events()
		sim.play_player_skill(0)
		var hits := _of(sim.take_events(), "ultimate_hit", "kind", &"meteor")
		t.check(hits.size() == clampi(played, 3, 20), "%d cards, %d meteors" % [played, hits.size()])
		var counts := _foes(sim).map(func(u: BattleUnit) -> int: return hits.filter(func(e: Dictionary) -> bool: return e["targets"] == [u.id]).size())
		t.check(counts.max() - counts.min() <= 1, "spread one by one: %s" % [counts])
		t.check(_lost(_foes(sim)[0]) == counts[0] * _hit_size(sim, effect.at("damage")), "each does its damage")
	for act in [2, 3, 4]:
		var sim := _fight(["meteor"], [], act)
		var foes := _foes(sim)
		sim.ultimates.cards = 6
		foes[1].hp = 1
		sim.play_player_skill(0)
		var events := sim.take_events()
		var meteors := _of(events, "ultimate_hit", "kind", &"meteor").size()
		t.check(foes[0].get_status(BattleUnit.Status.BURN) > 0, "Burn from the first boss on")
		t.check(meteors == 6 + (2 if act >= 3 else 0) - (1 if act == 4 else 0), "a kill brings more: %d" % meteors)
		var moon := _of(events, "ultimate_hit", "kind", &"moon")
		t.check(moon.size() == (1 if act == 4 else 0), "the moon comes last")
		if act == 4:
			var size := _hit_size(sim, effect.at("damage", 3) * effect.at("moon"))
			t.check(moon[0]["targets"].size() == _foes(sim).size() and _of(events, "damage", "amount", size).size() == _foes(sim).size(), "and hits everybody")


func _test_oath() -> void:
	var effect := _effect("blood_magic")
	for act in [1, 2, 3, 4]:
		var sim := _fight(["blood_magic"], [], act)
		var target := _foes(sim)[1]
		t.check(sim.card_picks(sim.player_skills[0]).size() == _foes(sim).size(), "you choose the enemy")
		sim.play_player_skill(0, BattleSim.NO_AIM, target)
		var paid := 700 - sim.commander.hp
		t.check(paid == 350 and _lost(target) == _hit_size(sim, effect.at("damage", act - 1) * PlayerHp.to_hp(paid)), "half your HP, %d damage" % _lost(target))
		sim.lose_hp(sim.commander, HIGH, "Test")
		t.check(sim.commander.is_alive() == (act >= 2), "you can't die from the first boss on")
		# A kill.
		sim = _fight(["blood_magic"], [], act)
		var foes := _foes(sim)
		foes[1].hp = 10
		sim.play_player_skill(0, BattleSim.NO_AIM, foes[1])
		t.check(not foes[1].is_alive() and sim.commander.hp == (700 if act >= 3 else 350), "HP back on a kill from the second boss on")
		var rest := foes.filter(func(u: BattleUnit) -> bool: return u.is_alive() and u.hp < HIGH)
		t.check(rest.size() == (1 if act == 4 else 0), "the rest goes on after the third")
		if act == 4:
			t.check(absi(_lost(rest[0]) - (_hit_size(sim, effect.at("damage", 3) * 250) - 10)) <= 2, "all of it: %d" % _lost(rest[0]))
	# The kill that ends the fight.
	var sim := _fight(["blood_magic"], [], 3)
	for foe in _foes(sim).slice(1):
		sim.lose_hp(foe, foe.hp, "Test")
	_foes(sim)[0].hp = 5
	sim.play_player_skill(0)
	var events := sim.take_events()
	t.check(sim.finished and sim.commander.hp == 700 and _of(events, "battle_end")[0]["player_hp"] == 700, "HP back before the fight ends")
	sim = _fight(["blood_magic"])
	sim.commander.hp = 1
	t.check(sim.play_player_skill(0) and sim.commander.hp == 1, "it never kills you")


# ---------------------------------------------------------------- signatures

func _test_war_horn() -> void:
	for held: bool in [true, false]:
		var sim := _fight(["commanders_strike", "rally"], ["cryo_frame", "briarwyn", "wildspark"])
		sim.hold_skills = held
		var heroes := _heroes(sim)
		for hero in heroes:
			hero.max_mana = 200
			hero.mana = 100
		heroes[1].mana = 0
		t.check(sim.card_picks(sim.player_skills[1]) == heroes, "a hero can be chosen")
		if held:
			sim.play_player_skill(1, BattleSim.NO_AIM, heroes[2])
			t.check(sim.is_holding(heroes[2]) and sim.ready_skills()[0]["playable"], "its card is there at once, while planning")
			sim._player_charge[1] = 2
			t.check(not sim.play_player_skill(1, BattleSim.NO_AIM, heroes[2]) and sim.player_skill_cards()[1]["ready"], "not again for the same hero")
			sim.play_player_skill(1)
			t.check(sim.is_holding(heroes[1]), "without a choice the one that waits longest")
			sim._player_charge[1] = 2
			sim.play_player_skill(1)
			sim._player_charge[1] = 2
			t.check(sim.own_skill_refusal(1) != "" and not sim.play_player_skill(1), "nobody left to call")
		else:
			sim.play_player_skill(1)
			var events := sim.run_turn()
			t.check(events.any(func(e: Dictionary) -> bool: return e["type"] in ["skill", "ability", "fusion", "cast_walk"] and e["unit"] == heroes[1].id), "without cards it casts when the turn runs")


func _test_come_at_me() -> void:
	var effect := _effect("iron_thorns")
	# A hunter that goes for the backline, one that walks and a hero in the way.
	var sim := _fight(["commanders_strike", "iron_thorns"], ["cryo_frame"], 2, "tidal_ambush")
	sim.commander.max_hp = HIGH
	sim.commander.hp = HIGH
	var hero := _heroes(sim)[0]
	hero.attack = 0
	hero.max_mana = 0
	for foe in _foes(sim):
		foe.attack = 100
		foe.max_mana = 0
		foe.on_hit_effects.clear()
	var hunters := _foes(sim).filter(func(u: BattleUnit) -> bool: return sim.is_hunter(u)).size()
	t.check(hunters > 0 and sim.play_player_skill(1) and _of(sim.take_events(), "taunt_you", "on", true).size() == 1, "come at me")
	t.check(_foes(sim).all(func(u: BattleUnit) -> bool: return EnemyPlans.of(sim, u)["target"] == sim.commander), "the plans show it")
	var expected := {}
	for foe in _foes(sim):
		var plan := EnemyPlans.of(sim, foe)
		expected[foe] = plan
	var events := sim.run_turn()
	var attacks := _of(events, "attack").filter(func(e: Dictionary) -> bool: return e["unit"] != hero.id)
	t.check(attacks.size() >= _foes(sim).size() and attacks.all(func(e: Dictionary) -> bool: return e["target"] == "player") and hero.hp == HIGH, "all attacks of the turn are on You: %d" % attacks.size())
	var foe := _foes(sim)[0]
	var hit: Dictionary = _of(events, "damage", "source", foe.id)[0]
	t.check(hit["amount"] == expected[foe]["damage"] and hit["amount"] == roundi(100 * sim.damage_taken * 0.4) + foe.strength_total(), "60%% less: %d" % hit["amount"])
	var back := _of(events, "lose_hp", "target", foe.id)
	t.check(back.size() == _of(attacks, "attack", "unit", foe.id).size() and back[0]["amount"] == roundi(100 * effect.at("back", 1) / 100.0 * sim.mult.value()), "each comes back in full: %s" % back[0]["amount"])
	t.check(_of(events, "taunt_you", "on", false).size() == 1 and not sim.skill_rules.taunting, "one turn")
	events = sim.run_turn()
	t.check(_of(events, "attack").any(func(e: Dictionary) -> bool: return e["target"] == hero.id), "then they go for the heroes again")
	# David in world 1 lives through it.
	var player: PlayerClassData = t.lib.classes[&"warrior"]
	for id: StringName in t.lib.encounters:
		var encounter: EncounterData = t.lib.encounters[id]
		if encounter.kind != EncounterData.Kind.NORMAL or encounter.min_act > 1:
			continue
		var points := PlayerHp.to_points(player.max_hp)
		var fight := BattleSim.new(t.lib.rules, points, points, [], encounter, 2, [] as Array[RelicData], 5, 1, null, {}, null, 1.0, player.enemy_attack_factor(1))
		fight.damage_taken = player.damage_taken
		fight.use_player_skills(_skills(["commanders_strike", "iron_thorns"]))
		fight.start()
		fight._player_charge[1] = 2
		fight.play_player_skill(1)
		fight.run_turn()
		t.check(fight.commander.hp * 2 > points, "%s leaves David more than half his HP: %d of %d" % [id, fight.commander.hp, points])


func _test_banner() -> void:
	var sim := _fight(["commanders_strike", "shield_wall"], ["cryo_frame", "briarwyn", "wildspark"])
	var heroes := _heroes(sim) # On x 1, 3 and 5 of row 5.
	for foe in _foes(sim):
		foe.attack = 0
	var speed := heroes.map(func(u: BattleUnit) -> float: return u.hits_per_turn())
	t.check(not sim.play_player_skill(1, Vector2(-1, 2)) and sim.player_skill_cards()[1]["ready"], "only on the board")
	heroes[0].stun_ticks = 30
	heroes[0].statuses[BattleUnit.Status.STUN] = 1
	t.check(sim.play_player_skill(1, Vector2(2, 6)), "planted between two heroes")
	var event: Dictionary = _of(sim.take_events(), "banner")[0]
	t.check(event["cell"] == Vector2i(2, 6) and event["cells"].size() == 9, "3 by 3 cells")
	t.check(is_equal_approx(heroes[0].hits_per_turn(), speed[0] + 1.0) and is_equal_approx(heroes[1].hits_per_turn(), speed[1] + 1.0)
		and is_equal_approx(heroes[2].hits_per_turn(), speed[2]), "an attack more for who stands there")
	t.check(heroes[0].stun_ticks == 0, "and no Stun")
	sim.stun(heroes[0], 20)
	sim.stun(heroes[2], 20)
	t.check(heroes[0].stun_ticks == 0 and heroes[2].stun_ticks > 0, "never Stunned near it")
	sim.place_unit(heroes[0], Vector2i(6, 9))
	sim.skill_rules.on_tick(sim)
	t.check(is_equal_approx(heroes[0].hits_per_turn(), speed[0]), "gone when it walks away")
	sim._player_charge[1] = 2
	var row: Dictionary = sim.player_skill_cards()[1]
	t.check(row["spent"] and not row["ready"] and sim.own_skill_refusal(1) == "Already planted", "once per fight")
	t.check(not sim.play_player_skill(1, Vector2(heroes[2].cell)) and sim.skill_rules.banner_cell == Vector2i(2, 6), "it never moves")
	sim = _fight(["commanders_strike", "shield_wall"], ["cryo_frame", "briarwyn", "wildspark"])
	t.check(sim.play_player_skill(1, Vector2(2, 2)) and sim.skill_rules.banner_cell == Vector2i(2, 2), "also on their half")
	sim = _fight(["commanders_strike", "shield_wall"], ["cryo_frame", "briarwyn", "wildspark"])
	sim.place_unit(_heroes(sim)[2], Vector2i(2, 6))
	sim.play_player_skill(1)
	t.check(_heroes(sim).all(func(u: BattleUnit) -> bool: return sim.skill_rules.banner_cells.has(u.cell)), "without an aim where most heroes are")


func _caster(sim: BattleSim, effects: Array[Effect]) -> BattleUnit:
	var foe := _foes(sim)[0]
	foe.ability_effects = effects
	foe.ability_name = "Test"
	foe.attack = 50
	return foe


func _test_mirror() -> void:
	var hit := DamageEffect.new()
	hit.target = Effect.Target.ALL_ENEMIES
	hit.amount = 100
	var weak := ApplyStatusEffect.new()
	weak.target = Effect.Target.ALL_ENEMIES
	weak.status = BattleUnit.Status.WEAK
	weak.turns = 2.0
	for act in [1, 3]:
		var sim := _fight(["meteor", "arcane_barrier"], ["cryo_frame", "briarwyn"], act)
		var foe := _caster(sim, [hit, weak])
		foe.level = 1
		foe.block = 2
		for hero in _heroes(sim):
			hero.block = 1
		t.check(sim.play_player_skill(1) and _of(sim.take_events(), "mirror", "step", &"armed").size() == 1, "the mirror hangs")
		sim._player_charge[1] = 2
		t.check(sim.own_skill_refusal(1) != "" and not sim.play_player_skill(1), "one at a time")
		sim.run_turn()
		t.check(sim.skill_rules.is_mirror_up(), "attacks don't break it, it waits")
		foe.hp = HIGH
		var heroes := _heroes(sim)
		var before := heroes.map(func(u: BattleUnit) -> int: return u.hp)
		sim.take_events()
		var each := EnemyPlans.hit(sim, foe, heroes[0], 100, false) + EnemyPlans.hit(sim, foe, heroes[1], 100, false)
		sim.cast_all(foe)
		var events := sim.take_events()
		t.check(heroes.map(func(u: BattleUnit) -> int: return u.hp) == before and heroes.all(func(u: BattleUnit) -> bool: return u.block == 1 and u.get_status(BattleUnit.Status.WEAK) == 0),
			"it does nothing to your side and takes no Block")
		t.check(absi(_lost(foe) - roundi(each * _effect("arcane_barrier").at("percent", act - 1) / 100.0 * sim.mult.value())) <= 2, "its caster takes %d for %d" % [_lost(foe), each])
		t.check(_lost(foe) >= 600 and foe.block == 2 and foe.get_status(BattleUnit.Status.WEAK) == 2, "with the Weak: %d, %d" % [_lost(foe), foe.get_status(BattleUnit.Status.WEAK)])
		t.check(_of(events, "mirror", "step", &"returned")[0]["caster"] == foe.id and not sim.skill_rules.is_mirror_up(), "used up")
		sim.cast_all(foe)
		t.check(heroes.all(func(u: BattleUnit) -> bool: return u.block == 0), "the next one lands")
	# You alone, and skills that only help the enemy.
	var sim := _fight(["meteor", "arcane_barrier"])
	var help := HealEffect.new()
	help.target = Effect.Target.SELF
	var healer := _caster(sim, [help])
	sim.play_player_skill(1)
	sim.cast_all(healer)
	t.check(sim.skill_rules.is_mirror_up(), "a skill that leaves you alone doesn't use it")
	sim.cast_all(_caster(sim, [hit]))
	t.check(sim.commander.hp == 700 and _lost(_foes(sim)[0]) >= 300, "for You too: %d" % _lost(_foes(sim)[0]))


func _test_mirror_boss_skills() -> void:
	for skill: BossSkillData in t.lib.boss_skills.values():
		var sim := _fight(["meteor", "arcane_barrier"], ["cryo_frame", "briarwyn"], 3, String(skill.boss))
		var recipes: Array[RecipeData] = []
		recipes.assign(t.lib.recipes.values())
		sim.use_recipes(recipes)
		sim.recipes.known.append(recipes[0].id)
		sim.boss_skills._played = {FIRE: 1}
		sim.mult.add(4.0, &"test")
		sim.mult.last_element = FIRE
		for hero in _heroes(sim):
			hero.change_status(BattleUnit.Status.POISON, 3)
		var boss := sim.boss_skills.boss
		sim.play_player_skill(1)
		sim.take_events()
		var value := sim.mult.value()
		sim.boss_skills._cast(sim, skill)
		var events := sim.take_events()
		var harmless := skill.id in [&"burning_wings", &"metamorphosis"] or (skill.id == &"last_toll" and sim.boss_rules.closed_hands() == 0)
		t.check(sim.skill_rules.is_mirror_up() == harmless, "%s meets the mirror" % skill.id)
		t.check(_of(events, "boss_skill").size() == 1 and _of(events, "boss_skill_end").size() == 1, "%s still tells what it is" % skill.id)
		t.check(_heroes(sim).all(func(u: BattleUnit) -> bool: return u.hp == HIGH and u.stun_ticks == 0 and u.get_status(BattleUnit.Status.WEAK) == 0)
			and sim.mult.value() == value and sim.mult.last_element == FIRE and sim.mult.sealed_element == CardData.Element.NEUTRAL and sim.recipes.eaten.is_empty(),
			"%s does nothing to your side" % skill.id)
		if not harmless:
			t.check(_of(events, "damage", "target", boss.id).size() == 1 and _lost(boss) > 0, "%s comes back: %d" % [skill.id, _lost(boss)])
		if skill.id == &"cold_grip":
			t.check(boss.stun_ticks > 0, "the Stun too")


func _test_second_moon_and_totality() -> void:
	var bridge_card: float = t.lib.rules.mult_bridge_card
	t.lib.rules.mult_bridge_card = 0.0 # Both skills are Bridges; here only their own share counts.
	var losses := {}
	for id in ["", "echo", "attunement"]:
		var sim := _fight(["meteor", id] if id != "" else ["meteor"])
		if id != "":
			t.check(sim.play_player_skill(1), "%s plays" % id)
		var base := sim.mult.value()
		var card := _spell(CardData.Element.NEUTRAL)
		var preview := DamagePreview.card(sim, card)
		sim.play_spell(card)
		var lost := _foes(sim).map(func(u: BattleUnit) -> int: return _lost(u))
		losses[id] = lost
		for foe in _foes(sim):
			t.check(int(preview.get(foe.id, {}).get("lost", 0)) == _lost(foe), "the preview of %s holds" % id)
		sim.play_spell(_spell(CardData.Element.NEUTRAL))
		var second := _foes(sim).map(func(u: BattleUnit) -> int: return _lost(u))
		if id == "echo":
			t.check(second.max() == lost.max() + roundi(100 * base), "Second Moon is for one card")
		if id == "attunement":
			t.check(second.min() > lost.min(), "Totality for all cards of the turn")
			sim.run_turn()
			var before := _foes(sim).map(func(u: BattleUnit) -> int: return u.hp)
			sim.play_spell(_spell(CardData.Element.NEUTRAL))
			var after := _foes(sim).map(func(u: BattleUnit) -> int: return u.hp)
			t.check(range(before.size()).filter(func(i: int) -> bool: return before[i] != after[i]).size() == 1, "and only of the turn")
	t.check(losses["echo"].max() == losses[""].max() * 2 and losses["attunement"].min() == roundi(losses[""].max() * 1.2), "twice, and everybody: %s" % losses)
	# Together: both copies are wide, also of a random or an aimed one. An ultimate uses neither.
	var sim := _fight(["blood_magic", "attunement", "echo"])
	sim.play_player_skill(1)
	sim.play_player_skill(2)
	sim.play_player_skill(0)
	t.check(_foes(sim).filter(func(u: BattleUnit) -> bool: return _lost(u) > 0).size() == 1 and sim.skill_rules.is_echo_armed(), "an ultimate stays as it is")
	var had := _foes(sim).map(func(u: BattleUnit) -> int: return u.hp)
	sim.play_spell(_spell(CardData.Element.NEUTRAL, CHAIN, 100, Effect.Target.RANDOM_ENEMY))
	for i in had.size():
		t.check(had[i] - _foes(sim)[i].hp == 200, "twice on everybody")
	had = _foes(sim).map(func(u: BattleUnit) -> int: return u.hp)
	sim.play_spell(CardInstance.new(t.card("fireball")), null, Vector2(0, 0))
	t.check(range(had.size()).all(func(i: int) -> bool: return _foes(sim)[i].hp < had[i]), "an aimed card has no edge")
	t.lib.rules.mult_bridge_card = bridge_card


func _test_eclipse() -> void:
	var sun := 0
	var moon := 1
	for choice in [sun, moon, -1]:
		for low: bool in [false, true]:
			var sim := _fight(["meteor", "eclipse_form"])
			if low:
				sim.commander.hp = 200
			var choices := sim.own_skill_choices(1)
			t.check(choices.size() == 2 and sim.is_own_skill(choices[0]) and sim.extra_cost(choices[0]) == 0, "two forms")
			var played: int = choice if choice >= 0 else sun if low else moon
			var element: int = choices[played].data.element
			t.check(sim.play_player_skill(1, BattleSim.NO_AIM, null, choice) and sim.mult.last_element == element, "the element of the form counts in the combo")
			var events := sim.take_events()
			var form: Dictionary = _of(events, "form")[0]
			t.check(form["id"] == choices[played].data.id and form["turns"] == 2.0 and _of(events, "spell")[0]["card_id"] == String(form["id"]), "form %s" % form)
			t.check(sim.commander.mod_of("taken") == (-50.0 if played == sun else 0.0) and sim.commander.strength_total() == (0 if played == sun else 22), "sun or moon")
			t.check(sim.ultimates.cards == 0 and not sim.player_skill_cards()[1]["ready"] and not sim.play_player_skill(1), "an own skill that charges again")
	var sim := _fight(["meteor", "eclipse_form"])
	t.check(not sim.play_player_skill(1, BattleSim.NO_AIM, null, 2) and sim.player_skill_cards()[1]["ready"], "no third form")


# ---------------------------------------------------------------- bans, tricks, preview, bot

func _ban(id: String, element: int = 0) -> Array[Dictionary]:
	return [{"id": StringName(id), "element": element}]


func _test_bans() -> void:
	var pair := ["commanders_strike", "rally"]
	var sim := _fight(pair, ["cryo_frame"], 1, "worldeater", _ban("one_bang"))
	t.check(sim.play_spell(_spell(FIRE, DETONATE)) and sim.own_skill_refusal(0) == "One Bang" and not sim.play_player_skill(0) and sim.ultimate_charge == 100.0,
		"One Bang: the second Detonate is refused, the meter stays")
	sim = _fight(pair, ["cryo_frame"], 1, "worldeater", _ban("one_bang"))
	t.check(sim.play_player_skill(0) and sim.card_refusal(_spell(FIRE, DETONATE)) == "One Bang", "the ultimate is the one Detonate")
	sim = _fight(pair, ["cryo_frame"], 1, "worldeater", _ban("no_bridge"))
	t.check(sim.own_skill_refusal(1) == "Broken Bridges" and not sim.play_player_skill(1) and sim.player_skill_cards()[1]["ready"] and sim.own_skill_refusal(0) == "", "no Bridge signatures")
	var lost: Array[int] = []
	for bans: Array[Dictionary] in [[] as Array[Dictionary], _ban("element_lock", FIRE), _ban("element_lock", WATER)]:
		sim = _fight(["commanders_strike"], ["cryo_frame"], 1, "worldeater", bans)
		sim.play_player_skill(0)
		lost.append(_lost(sim.leader))
	t.check(absi(lost[1] * 2 - lost[0]) <= 2 and lost[2] == lost[0], "the lock halves its element, strikes of heroes too: %s" % [lost])
	for id in ["closed_book", "small_hand", "toll"]:
		sim = _fight(pair, ["cryo_frame"], 1, "worldeater", _ban(id))
		sim.use_purse(50)
		t.check(sim.play_player_skill(1) and sim.play_player_skill(0) and sim.gold_lost() == 0, "%s leaves own skills alone" % id)
	sim = _fight(["meteor", "eclipse_form"], [], 1, "worldeater", _ban("element_lock", CardData.Element.DARK))
	sim.play_player_skill(1, BattleSim.NO_AIM, null, 1)
	t.check(sim.mult.value() == 1.0 and sim.commander.strength_total() == 22, "a locked form adds no Mult")


func _test_jailer_and_hostage() -> void:
	var encounter: EncounterData = t.lib.encounters[&"golem_pair"].duplicate()
	encounter.trick = t.lib.tricks[&"jailer"]
	var sim := BattleSim.new(t.lib.rules, 700, 700, [], encounter, 3, [] as Array[RelicData], 3)
	sim.use_player_skills(_skills(["meteor", "echo"]), 90.0)
	sim.start()
	t.check(sim.is_own_skill_locked(0), "without heroes the ultimate is locked")
	for i in 3:
		sim.play_spell(_spell(FIRE, DETONATE, 1))
	t.check(sim.ultimate_charge == 100.0 and sim.own_skill_refusal(0) != "" and not sim.play_player_skill(0) and sim.ultimate_charge == 100.0, "the meter still fills and stays")
	sim.leader.hp = 0
	sim._on_died(sim.leader)
	t.check(sim.play_player_skill(0), "free with the jailer gone")
	sim = _fight(["commanders_strike", "rally"], ["cryo_frame", "briarwyn"], 1, "worldeater", _ban("hostage"))
	var held := sim.ban_rules.hostage
	t.check(held != null and not sim.card_picks(sim.player_skills[1]).has(held) and not sim.play_player_skill(1, BattleSim.NO_AIM, held), "the Horn does not reach a hostage")
	sim.take_events()
	sim.play_player_skill(0)
	var strikes := _of(sim.take_events(), "ultimate_hit", "kind", &"hero")
	t.check(strikes.size() == 1 and strikes[0]["source"] != held.id, "and it does not strike along")


func _test_preview() -> void:
	for id in ["commanders_strike", "last_order", "meteor", "blood_magic"]:
		for act in [1, 2, 3, 4]:
			var sim := _fight([id], ["cryo_frame", "briarwyn"] if id in ["commanders_strike", "last_order"] else [], act)
			sim.card_power = 1.5
			sim.ultimates.cards = 7
			var foes := _foes(sim)
			foes[1].hp = 40
			foes[2 % foes.size()].block = 1 if foes.size() > 2 else 0
			var hp := foes.map(func(u: BattleUnit) -> int: return u.hp)
			var focus: BattleUnit = foes[1] if id == "blood_magic" else null
			var preview := DamagePreview.card(sim, sim.player_skills[0], BattleSim.NO_AIM, focus)
			t.check(not preview.is_empty() and foes.map(func(u: BattleUnit) -> int: return u.hp) == hp and sim.commander.hp == 700 and sim.ultimate_charge == 100.0
				and sim.take_events().is_empty(), "the preview of %s changes nothing" % id)
			sim.play_player_skill(0, BattleSim.NO_AIM, focus)
			for i in foes.size():
				var shown: Dictionary = preview.get(foes[i].id, {"lost": 0, "kills": false})
				t.check(absi(hp[i] - foes[i].hp - shown["lost"]) <= 2 and shown["kills"] == not foes[i].is_alive(), "%s in world %d: shown %s, lost %d" % [id, act, shown, hp[i] - foes[i].hp])


func _test_bot() -> void:
	var sim := _fight(["commanders_strike", "shield_wall"], ["cryo_frame"])
	for foe in _foes(sim).slice(1):
		sim.lose_hp(foe, foe.hp, "Test")
	sim.turn = 5
	BattleBot.play_skills(sim)
	t.check(sim.ultimate_charge == 100.0 and sim.skill_rules.banner_cell != BattleSim.NOWHERE, "the bot keeps an ultimate for a bigger fight, plants the banner")
	sim._player_charge[1] = 2
	t.check(not BattleBot.wants_own_skill(sim, sim.player_skill_cards()[1]), "once")
	sim = _fight(["commanders_strike"], ["cryo_frame"], 1, "worldeater")
	BattleBot.play_skills(sim)
	t.check(sim.ultimate_charge == 100.0, "it waits for a Mult")
	sim.mult.add(4.0, &"test")
	BattleBot.play_skills(sim)
	t.check(sim.ultimate_charge == 0.0, "and plays it on a boss then")
	sim = _fight(["commanders_strike", "iron_thorns"], ["cryo_frame"])
	sim.commander.hp = 300
	t.check(not BattleBot.wants_own_skill(sim, sim.player_skill_cards()[1]), "Come at Me not when You are low")
	sim.commander.hp = 700
	t.check(BattleBot.wants_own_skill(sim, sim.player_skill_cards()[1]), "but with HP to spare")


## The same seed gives the same fight, with every pair, also with the bot.
func _test_same_seed() -> void:
	for ids: Array in [["commanders_strike", "rally"], ["last_order", "iron_thorns"], ["commanders_strike", "shield_wall"], ["meteor", "arcane_barrier"],
			["blood_magic", "attunement"], ["meteor", "echo"], ["blood_magic", "eclipse_form"]]:
		var alone: bool = ids[0] in ["meteor", "blood_magic"]
		var results: Array = []
		for _i in 2:
			var team: Array = [] if alone else [t._hero("cryo_frame", Vector2i(2, 5)), t._hero("briarwyn", Vector2i(3, 8))]
			var sim := BattleSim.new(t.lib.rules, 700, 700, team, t.lib.encounters[&"witch_coven"], 3, [] as Array[RelicData], 11, 3)
			sim.hold_skills = true
			sim.use_player_skills(_skills(ids), 100.0)
			sim.start()
			var dice := RandomNumberGenerator.new()
			dice.seed = 4
			var cards: Array[CardInstance] = []
			for id in ["fireball", "dark_strike", "light_strike", "strike", "fire_strike", "inferno"]:
				cards.append(CardInstance.new(t.card(id)))
				cards.append(CardInstance.new(t.card(id)))
			var deck := FightDeck.new(t.lib.rules, cards, 4, 3, dice)
			var log: Array = []
			while not sim.finished:
				BattleBot.play_turn(sim, deck)
				while not sim.finished and not sim.planning:
					log.append_array(sim.step())
				if not sim.finished:
					deck.new_hand()
			log.append_array(sim.take_events())
			results.append([sim.winner, sim.tick, sim.commander.hp, sim.ultimate_charge, str(log).hash(), sim.command_log.map(func(c: Dictionary) -> String: return c.get("card", ""))])
		t.check(results[0] == results[1], "same seed, same fight with %s" % [ids])
		t.check(results[0][5].has(ids[0]) or results[0][5].has(ids[1]) or ids[1] == "eclipse_form", "the bot uses %s: %s" % [ids, results[0][5]])


## Davy, 26 Dec: heals all heroes and the Player, and fills the ultimate by 20.
func _test_quantum_restore() -> void:
	var sim := _fight(["commanders_strike"], ["cryo_frame", "briarwyn"])
	sim.ultimate_charge = 30.0
	sim.commander.hp = 100
	for hero in _heroes(sim):
		hero.hp = 1
	sim.play_spell(CardInstance.new(t.lib.cards[&"quantum_restore"]))
	t.check(sim.commander.hp > 100 and _heroes(sim).all(func(u: BattleUnit) -> bool: return u.hp > 1), "Quantum Restore heals every hero and the Player")
	t.check(is_equal_approx(sim.ultimate_charge, 50.0), "and fills the ultimate by 20 (%.1f)" % sim.ultimate_charge)
