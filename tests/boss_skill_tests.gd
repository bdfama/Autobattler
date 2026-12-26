extends RefCounted
## The extra skills of the bosses (BossSkills): each one, the rotation, and what they take from you.
## Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const EARTH := CardData.Element.EARTH
const CHAIN := CardData.ComboType.CHAIN
const BOSSES: Array[StringName] = [&"first_champion", &"worldeater", &"hollow_queen", &"moth_empress"]

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_rotation()
	_test_champion()
	_test_spirits()
	_test_spirits_cast()
	_test_worldeater()
	_test_queen()
	_test_who_felled()
	_test_empress()
	_test_no_heroes_and_stun()
	_test_same_seed()


## `heroes` warriors in the front rows, the second one the strongest.
func _sim(id: StringName, act: int, heroes: int = 2) -> BattleSim:
	var none: Array[RelicData] = []
	var team: Array = []
	var cards: Array = t.lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO and not c.shelved)
	for i in heroes:
		team.append({"card": CardInstance.new(cards[i]), "cell": Vector2i(2 + i, 6 + i * 2)})
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, team, t.lib.encounters[id], 10, none, 5, act)
	sim.start()
	for unit in sim.living(BattleSim.Team.PLAYER):
		unit.max_hp = 1000000
		unit.hp = unit.max_hp
		unit.block = 0
	if heroes > 1:
		sim.living(BattleSim.Team.PLAYER)[1].attack = 99999
	return sim


## Casts the skill `id` right now and returns its events.
func _cast(sim: BattleSim, id: StringName) -> Array:
	var skill: BossSkillData = t.lib.boss_skills[id]
	sim._take_events()
	sim.boss_skills._cast(sim, skill)
	return sim._take_events()


func _first(events: Array, type: String) -> Dictionary:
	for event in events:
		if event["type"] == type:
			return event
	return {}


func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.PLAYER)


func _hurt(unit: BattleUnit) -> int:
	return unit.max_hp - unit.hp


func _test_data() -> void:
	t.check(t.lib.boss_skills.size() == 12, "twelve boss skills")
	for id in BOSSES:
		for act in [1, 2, 3]:
			var list := BossSkills.of(id, act)
			var count := BossRuleData.form_of(act) + 1
			t.check(list.size() == count, "%s has %d extra skills in world %d" % [id, count, act])
			for skill in list:
				var text := BossSkills.text(skill)
				t.check(text != "" and not text.contains("{") and not text.to_lower().contains("charge"), "%s: %s" % [skill.id, text])
	t.check(_sim(&"goblins", 1).boss_skills == null, "no extra skills in a normal fight")


## The skills cast in the first `turns` turns, as [turn, id].
func _log(sim: BattleSim, turns: int) -> Array:
	var found: Array = []
	for unit in _heroes(sim) + sim.living(BattleSim.Team.ENEMY) + ([sim.commander] as Array[BattleUnit]):
		unit.max_hp = 100000000
		unit.hp = unit.max_hp
	for i in turns:
		var turn := sim.turn
		sim.boss_skills.boss.hp = sim.boss_skills.boss.max_hp # The boss stays until the last turn.
		var coming := sim.boss_skills.next()
		var events := sim.run_turn()
		for event in events:
			if event["type"] == "boss_skill":
				found.append([turn, event["id"]])
				t.check(coming != null and coming.id == event["id"], "turn %d announced %s" % [turn, event["id"]])
	return found


func _test_rotation() -> void:
	# Per form; world 2 has the middle one, world 3 the last.
	var expected := {
		1: [[3, &"shatter_chain"], [5, &"shatter_chain"], [7, &"shatter_chain"]],
		2: [[1, &"shatter_chain"], [3, &"duel"], [5, &"shatter_chain"], [7, &"duel"]],
		3: [[1, &"shatter_chain"], [3, &"duel"], [5, &"burning_wings"], [7, &"shatter_chain"]],
	}
	for act in [1, 2, 3, 4]:
		var found := _log(_sim(&"first_champion", act), 7)
		t.check(found == expected[BossRuleData.form_of(act) + 1], "rotation of world %d: %s" % [act, found])
	var moth := _log(_sim(&"moth_empress", 3), 9).map(func(row: Array) -> StringName: return row[1])
	t.check(moth == [&"kaleidoscope", &"toxic_bloom", &"metamorphosis", &"kaleidoscope", &"toxic_bloom"],
		"metamorphosis works once: %s" % [moth])


## An ordinary Spirit, an Elder Spirit and a returned enemy, all in the row `y`.
func _haunt(sim: BattleSim, y: int) -> Array[BattleUnit]:
	var made: Array[BattleUnit] = []
	for i in 3:
		var effect := SpiritEffect.new()
		effect.elder = i == 1
		var spirit := effect.summon(sim, 0, FightSources.source(&"spell", &"test", "Test", sim.commander), EARTH)
		sim.place_unit(spirit, Vector2i(4 + i, y))
		spirit.max_hp = 1000000
		spirit.hp = spirit.max_hp
		made.append(spirit)
	made[0].hp = 500000
	made[2].flags[SpiritRules.RETURNED] = true
	return made


func _untouched(spirits: Array[BattleUnit]) -> bool:
	return spirits[0].hp == 500000 and spirits[1].hp == spirits[1].max_hp and spirits[2].hp == spirits[2].max_hp


func _test_spirits() -> void:
	var sim := _sim(&"worldeater", 3)
	var spirits := _haunt(sim, _heroes(sim)[0].cell.y)
	var skill: BossSkillData = t.lib.boss_skills[&"molten_shell"]
	var boss := sim.boss_skills.boss
	sim.boss_skills.casting = true
	var expected := EnemyPlans.hit(sim, boss, spirits[1], boss.attack * skill.value("power") / 100.0, false)
	sim.boss_skills.casting = false
	t.check(sim.boss_skills.planned_hits(sim, skill).all(func(h: Array) -> bool: return not h[0].summoned), "the plan lists heroes only")
	var events := _cast(sim, &"molten_shell")
	t.check(not spirits[0].is_alive() and events.any(func(e: Dictionary) -> bool:
		return e["type"] == "lose_hp" and e["target"] == spirits[0].id and e["cause"] == skill.display_name), "an area skill kills a Spirit and says why")
	t.check(_hurt(spirits[1]) == expected and _hurt(spirits[2]) == expected and expected > 0,
		"Elder and returned take it like a hero: %d %d %d" % [_hurt(spirits[1]), _hurt(spirits[2]), expected])
	for row_hit: bool in [true, false]:
		sim = _sim(&"worldeater", 3)
		spirits = _haunt(sim, _heroes(sim)[0].cell.y if row_hit else _heroes(sim)[1].cell.y)
		_cast(sim, &"magma_breath")
		t.check(_untouched(spirits) != row_hit, "Magma Breath reaches the Spirits of its row only (%s)" % row_hit)
	sim = _sim(&"first_champion", 3)
	spirits = _haunt(sim, _heroes(sim)[0].cell.y)
	_cast(sim, &"duel")
	t.check(_untouched(spirits), "a skill on one hero leaves Spirits alone")


func _test_spirits_cast() -> void:
	var sim := _sim(&"hollow_queen", 3)
	var spirits := _haunt(sim, 6)
	sim.cast_all(sim.boss_skills.boss)
	t.check(not spirits[0].is_alive() and _hurt(spirits[1]) > 0 and _hurt(spirits[2]) > 0, "her own cast on all heroes reaches Spirits")
	sim = _sim(&"first_champion", 3)
	spirits = _haunt(sim, 6)
	sim.cast_all(sim.boss_skills.boss)
	t.check(not _untouched(spirits), "random hits of a boss can land on Spirits")
	sim = _sim(&"goblins", 1)
	var spirit := SpiritEffect.new().summon(sim, 0, FightSources.source(&"spell", &"test", "Test", sim.commander), EARTH)
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	var previous := sim.begin_skill()
	sim.deal_damage(foe, spirit, 1.0)
	sim.end_skill(previous)
	t.check(spirit.is_alive(), "an enemy that is no boss changes nothing")


func _test_champion() -> void:
	var sim := _sim(&"first_champion", 3)
	var boss := sim.boss_skills.boss
	sim.mult.add(2.0, &"spark")
	var events := _cast(sim, &"shatter_chain")
	t.check(sim.mult.value() == 1.0 and _first(events, "boss_skill")["result"] == &"", "Shatter Chain breaks the combo")
	t.check(events.front()["type"] == "boss_skill" and events.back()["type"] == "boss_skill_end", "the events are wrapped")
	_cast(sim, &"shatter_chain")
	t.check(boss.mod_of("taken") == t.lib.boss_skills[&"shatter_chain"].value("taken"), "with nothing to break he stumbles")
	sim = _sim(&"first_champion", 3)
	boss = sim.boss_skills.boss
	var strong: BattleUnit = _heroes(sim)[1]
	_cast(sim, &"duel")
	t.check(_hurt(strong) > 0 and _hurt(_heroes(sim)[0]) == 0, "Challenge hits the strongest hero")
	t.check(strong.get_status(BattleUnit.Status.WEAK) == 1, "and leaves it Weak for a turn")
	var hp := boss.hp
	var strength := boss.strength_total()
	_cast(sim, &"burning_wings")
	t.check(boss.hp == hp - roundi(boss.max_hp * 0.06) and boss.strength_total() > strength, "Burning Wings: HP for attack")
	boss.hp = 2
	_cast(sim, &"burning_wings")
	t.check(boss.hp == 1, "he never dies of it")


func _test_worldeater() -> void:
	var sim := _sim(&"worldeater", 3)
	var list: Array[RecipeData] = []
	list.assign(t.lib.recipes.values())
	sim.use_recipes(list)
	_cast(sim, &"eat_recipe")
	t.check(sim.recipes.eaten.is_empty() and _hurt(_heroes(sim)[0]) > 0, "without known recipes he hits instead")
	sim.recipes.known.assign([list[0].id])
	var events := _cast(sim, &"eat_recipe")
	t.check(sim.recipes.eaten == [list[0].id] and _first(events, "boss_skill")["recipe"] == list[0].id, "he eats a recipe")
	for element: int in list[0].order:
		sim.recipes.slot.append({"name": "", "element": element, "worth": 100, "art": null, "card": null})
	var plan := sim.recipes._make_plan()
	t.check(plan["recipe"] == null, "which counts as none")
	sim.recipes.slot.clear()
	sim._take_events()
	sim.boss_rules._choke(sim)
	t.check(sim.recipes.eaten.is_empty() and _first(sim._take_events(), "recipes_back")["names"] == [list[0].display_name],
		"choking he spits it back")
	sim = _sim(&"worldeater", 3)
	_cast(sim, &"magma_breath")
	var front: BattleUnit = _heroes(sim)[0]
	t.check(front.get_status(BattleUnit.Status.BURN) == int(t.lib.boss_skills[&"magma_breath"].value("burn")) and _hurt(_heroes(sim)[1]) == 0, "Magma Breath burns the nearest row")
	sim = _sim(&"worldeater", 3)
	_cast(sim, &"molten_shell")
	t.check(_heroes(sim).all(func(u: BattleUnit) -> bool: return _hurt(u) > 0), "Molten Shell hits everyone")
	t.check(sim.boss_skills.boss.mod_of("taken") == t.lib.boss_skills[&"molten_shell"].value("taken"), "and opens him up")


func _test_queen() -> void:
	var sim := _sim(&"hollow_queen", 3)
	t.check(_first(_cast(sim, &"seal_element"), "boss_skill")["result"] == &"none", "nothing played, nothing sealed")
	sim._count_card(FIRE, 1, CHAIN)
	sim._count_card(FIRE, 1, CHAIN)
	_cast(sim, &"seal_element")
	var value := sim.mult.value()
	t.check(sim.mult.sealed_element == FIRE and sim.mult.preview(FIRE, 1) == value, "Silent Bell: no Mult, also in the preview")
	sim._count_card(FIRE, 1, CHAIN)
	t.check(sim.mult.value() == value, "the sealed card adds nothing")
	sim.mult.last_element = WATER
	t.check(not sim.mult.breaks(FIRE), "and never breaks")
	var sealed: CardInstance = t._spell_of([], 0, 1, 0.0)
	sealed.data.element = FIRE
	t.check(sim.card_refusal(sealed) == "Fire is sealed", "a card of the sealed element can't be played")
	sealed.data.element = WATER
	t.check(sim.card_refusal(sealed) == "", "other elements can")
	var halves: Array[CardData] = []
	for element: int in [FIRE, WATER]:
		var half := CardData.new()
		half.element = element as CardData.Element
		halves.append(half)
	sealed.data.element = FIRE
	sealed.data.halves = halves
	t.check(sim.card_refusal(sealed) == "", "a merged spell with one sealed half can")
	halves[1].element = FIRE as CardData.Element
	t.check(sim.card_refusal(sealed) == "Fire is sealed" and sim.slot_refusal(sealed) == "",
		"with both sealed it can't, but the recipe slot takes it")
	sim.run_turn()
	t.check(sim.mult.sealed_element == FIRE, "it holds for the next planning")
	sim.run_turn()
	t.check(sim.mult.sealed_element == CardData.Element.NEUTRAL, "then it is gone")
	sim = _sim(&"hollow_queen", 3)
	var strong: BattleUnit = _heroes(sim)[1]
	_cast(sim, &"cold_grip")
	t.check(strong.stun_ticks == 50 and _hurt(strong) > 0, "Cold Grip stuns the strongest: %d" % strong.stun_ticks)
	sim = _sim(&"hollow_queen", 3)
	_cast(sim, &"last_toll")
	var three := _hurt(_heroes(sim)[0])
	t.check(three > 0, "Last Toll with closed hands")
	sim = _sim(&"hollow_queen", 3)
	sim.boss_rules._closed = 0
	t.check(_first(_cast(sim, &"last_toll"), "boss_skill")["result"] == &"none" and _hurt(_heroes(sim)[0]) == 0,
		"nothing with all hands open")


func _test_empress() -> void:
	var sim := _sim(&"moth_empress", 3)
	sim._count_card(FIRE, 1, CHAIN)
	var value := sim.mult.value()
	t.check(_first(_cast(sim, &"kaleidoscope"), "boss_skill")["element"] == WATER, "Fire turns into Water")
	t.check(sim.mult.last_element == WATER and sim.mult.value() == value, "the Mult stays")
	var hero: BattleUnit = _heroes(sim)[0]
	hero.change_status(BattleUnit.Status.POISON, 9)
	_cast(sim, &"toxic_bloom")
	t.check(hero.get_status(BattleUnit.Status.POISON) == 0 and _hurt(hero) > 0 and _hurt(_heroes(sim)[1]) == 0,
		"Toxic Bloom bursts the Poison")
	var boss := sim.boss_skills.boss
	var hits := boss.hits_per_turn()
	_cast(sim, &"metamorphosis")
	t.check(boss.hits_per_turn() > hits and boss.mod_of("taken") == t.lib.boss_skills[&"metamorphosis"].value("taken"), "Metamorphosis")


func _test_no_heroes_and_stun() -> void:
	for id in BOSSES:
		for skill in BossSkills.of(id, 3):
			var sim := _sim(id, 3, 0)
			_cast(sim, skill.id)
			t.check(sim.commander.stun_ticks == 0, "%s without heroes" % skill.id)
	var sim := _sim(&"first_champion", 3, 0)
	_cast(sim, &"duel")
	t.check(sim.commander.hp < sim.commander.max_hp, "the damage goes to You")
	sim = _sim(&"first_champion", 2)
	sim.boss_skills.boss.max_hp = 100000000
	sim.boss_skills.boss.hp = 100000000
	sim.boss_skills.boss.stun_ticks = 60
	var events := sim.run_turn()
	t.check(_first(events, "boss_skill").is_empty(), "a stunned boss loses the skill of the turn")
	sim.run_turn()
	t.check(sim.boss_skills.next().id == &"duel", "and the rotation goes on")


func _test_same_seed() -> void:
	for id in BOSSES:
		var runs: Array = []
		for i in 2:
			var sim := _sim(id, 3)
			var events: Array[Dictionary] = []
			for turn in 6:
				events.append_array(sim.run_turn())
			runs.append(str(events))
		t.check(runs[0] == runs[1], "%s: same seed, same fight" % id)


## The "died" event of a hero names who did it and with what.
func _test_who_felled() -> void:
	var sim := _sim(&"worldeater", 3)
	var front: BattleUnit = _heroes(sim)[0]
	front.hp = 1
	var died := _first(_cast(sim, &"magma_breath"), "died")
	t.check(died["unit"] == front.id and died["by"] == sim.boss_skills.boss.display_name and died["cause"] == "Magma Breath",
		"a boss skill: %s" % died)
	sim = _sim(&"worldeater", 3)
	var boss: BattleUnit = sim.boss_skills.boss
	front = _heroes(sim)[0]
	front.hp = 1
	sim.take_events()
	sim.deal_damage(boss, front, 100000.0, true)
	died = _first(sim.take_events(), "died")
	t.check(died["by"] == boss.display_name and died["cause"] == "Attack", "a basic attack: %s" % died)
	front = _heroes(sim)[0]
	front.hp = 1
	sim.lose_hp(front, 5, "Burn")
	died = _first(sim.take_events(), "died")
	t.check(died["by"] == "" and died["cause"] == "Burn", "damage over time from nobody: %s" % died)
