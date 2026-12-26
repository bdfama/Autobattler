extends RefCounted
## Six cards for David (Spirits, Strength, Crits, SKILLs, empty places) and two relics. Part of
## tests/run_tests.gd.

const HIGH := 100000
const SPIRIT_HP := 60
const SPIRIT_ATTACK := 15

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_counted_damage()
	_test_crits()
	_test_lone_guard()
	_test_ghost_light()
	_test_encore()
	_test_keen_eye()


func _fight(heroes: int = 1, ids: Array = [], world: int = 1) -> BattleSim:
	var relics: Array[RelicData] = []
	for id: String in ids:
		relics.append(t.lib.relics[StringName(id)])
	var team: Array = []
	var cells := [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7)]
	for i in heroes:
		team.append({"card": CardInstance.new(t.card("cryo_frame"), 2), "cell": cells[i]})
	var sim := BattleSim.new(t.lib.rules, HIGH, HIGH, team, t.lib.encounters[&"imp_legion"], 3, relics, 5, world)
	for unit in sim.units:
		unit.stun_ticks = HIGH
		unit.max_mana = 0
		unit.max_hp = HIGH
		unit.hp = HIGH
		unit.hp_regen = 0.0
		if unit.team == BattleSim.Team.ENEMY:
			t._clear_defenses(unit)
	sim.start()
	for unit in sim.units:
		unit.block = 0
	sim.take_events()
	return sim


func _heroes(sim: BattleSim) -> Array:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER and not u.summoned)


func _spirits(sim: BattleSim) -> Array:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.summoned and u.is_alive())


func _number(sim: BattleSim, id: String, level: int = 0) -> int:
	return (t.card(id).effects[0] as CountDamageEffect).live_amount(sim, level)


func _test_data() -> void:
	for id in ["ghost_parade", "raised_fist", "bullseye", "chorus", "lone_guard", "ghost_light"]:
		var data: CardData = t.card(id)
		t.check(data != null and data.rarity == CardData.Rarity.RARE and data.for_class == &"warrior"
			and not data.build_description(1).contains("{"), "%s: data" % id)
		t.check(not data.needs_target(), "%s asks no hero" % id)
	for id in ["keen_eye", "encore"]:
		var relic: RelicData = t.lib.relics.get(StringName(id))
		t.check(relic != null and relic.art != null and not relic.build_description().contains("{"), "%s: data" % id)
	t.check(t.card("lone_guard").build_description(1).contains("10 Shield for each empty hero place"),
		"Lone Guard says 10 Shield: %s" % t.card("lone_guard").build_description(1))


func _test_counted_damage() -> void:
	var sim := _fight()
	t.check(_number(sim, "ghost_parade") == 20 and _number(sim, "ghost_parade", 1) == 29, "Ghost Parade without Spirits")
	sim.play_spell(CardInstance.new(t.card("ghost_light")))
	sim.play_spell(CardInstance.new(t.card("ghost_light")))
	t.check(_number(sim, "ghost_parade") == 60 and _number(sim, "ghost_parade", 1) == 87, "Ghost Parade, 2 Spirits: %d" % _number(sim, "ghost_parade"))

	sim = _fight(2)
	var heroes := _heroes(sim)
	var base: int = heroes[0].strength_total()
	heroes[1].strength -= heroes[1].strength_total()
	t.check(_number(sim, "raised_fist") == 30 + 3 * base, "Raised Fist: the hero's own Strength")
	heroes[1].strength += base + 10
	t.check(_number(sim, "raised_fist") == 30 + 3 * (base + 10), "Raised Fist counts the strongest hero")
	t.check(_number(sim, "raised_fist", 1) == roundi(44 + 4.5 * (base + 10)), "Raised Fist level 2")
	heroes[1].hp = 0
	t.check(_number(sim, "raised_fist") == 30 + 3 * base, "Raised Fist: a fallen hero does not count")

	sim = _fight()
	t.check(_number(sim, "chorus") == 25 and _number(sim, "chorus", 1) == 36, "Chorus without SKILLs")
	var hero: BattleUnit = _heroes(sim)[0]
	hero.hero_skills = [{"fusion": load("res://data/hero_moves/ashblossom.tres"), "unit": hero.data, "index": -1, "part": false}]
	SkillCards.played(sim, hero)
	SkillCards.played(sim, hero)
	t.check(_number(sim, "chorus") == 55 and _number(sim, "chorus", 1) == 80, "Chorus, 2 SKILLs: %d" % _number(sim, "chorus"))
	sim.run_turn()
	t.check(_number(sim, "chorus") == 25, "Chorus: only this turn")

	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	var before := foe.hp
	sim.play_spell(CardInstance.new(t.card("bullseye")), foe)
	t.check(foe.hp < before, "a single target card hits the clicked enemy")


func _test_crits() -> void:
	var sim := _fight()
	var hero: BattleUnit = _heroes(sim)[0]
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	t.check(_number(sim, "bullseye") == 30 and _number(sim, "bullseye", 1) == 44, "Bullseye without Crits")
	for i in 2:
		sim.counts.on_hit(hero, foe, 1, false, true)
	sim.counts.on_hit(foe, hero, 1, false, true)
	t.check(_number(sim, "bullseye") == 30, "Bullseye: not the Crits of this turn")
	sim.run_turn()
	t.check(_number(sim, "bullseye") == 50 and _number(sim, "bullseye", 1) == 73, "Bullseye: your Crits of last turn: %d" % _number(sim, "bullseye"))
	sim.run_turn()
	t.check(_number(sim, "bullseye") == 30, "Bullseye: Crits of two turns ago are gone")


## A fight of world 3, where there are more hero places than one.
func _guard_sim(heroes: int) -> BattleSim:
	return _fight(heroes, [], 3)


func _guard_shield(sim: BattleSim, level: int = 1) -> int:
	sim.commander.shield = 0
	sim.play_spell(CardInstance.new(t.card("lone_guard"), level))
	return PlayerHp.to_hp(sim.commander.shield)


func _test_lone_guard() -> void:
	var places: int = t.lib.rules.slots_after(2)
	t.check(places > 2, "world 3 has places to leave empty: %d" % places)
	t.check(_guard_shield(_guard_sim(1)) == 10 * (places - 1), "Lone Guard: 10 per empty place")
	t.check(_guard_shield(_guard_sim(2)) == 10 * (places - 2), "Lone Guard: a hero fills a place")
	t.check(_guard_shield(_guard_sim(0)) == 10 * places, "Lone Guard: no hero at all")
	t.check(_guard_shield(_guard_sim(1), 2) > _guard_shield(_guard_sim(1)), "Lone Guard level 2")
	var sim := _guard_sim(2)
	_heroes(sim)[1].hp = 0
	t.check(_guard_shield(sim) == 10 * (places - 2), "Lone Guard: a fallen hero does not count")


func _test_ghost_light() -> void:
	var sim := _fight(0)
	var card := CardInstance.new(t.card("ghost_light"))
	DamagePreview.card(sim, card)
	sim.outlook(card)
	t.check(_spirits(sim).is_empty(), "a preview makes no Spirit")
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.attack = 0
	sim.play_spell(card)
	var spirits := _spirits(sim)
	t.check(spirits.size() == 1 and spirits[0].max_hp == roundi(SPIRIT_HP * sim.card_power)
		and spirits[0].attack == roundi(SPIRIT_ATTACK * sim.card_power), "Ghost Light: a Spirit without any hero")
	var total := func() -> int: return sim.living(BattleSim.Team.ENEMY).reduce(func(sum: int, u: BattleUnit) -> int: return sum + u.hp, 0)
	var before: int = total.call()
	sim.run_turn()
	t.check(_spirits(sim).size() == 1, "the Spirit stays the next turn")
	sim.run_turn()
	t.check(total.call() < before, "the Spirit fights")
	t.check(_spirits(sim).is_empty(), "the Spirit fades after 2 turns")
	sim = _fight(0)
	sim.play_spell(CardInstance.new(t.card("ghost_light"), 2))
	t.check(_spirits(sim)[0].max_hp == roundi(87 * sim.card_power), "Ghost Light level 2")
	sim = _fight(1, ["spirit_bell"])
	var bell := _spirits(sim).size()
	sim.play_spell(CardInstance.new(t.card("ghost_light")))
	sim.run_turn()
	sim.run_turn()
	t.check(_spirits(sim).size() == bell + 1, "Spirit Bell keeps the Spirit of Ghost Light longer too")


## Damage of one hit of You on the first enemy.
func _hit(sim: BattleSim) -> int:
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	foe.hp = foe.max_hp
	sim.isolated_hit(sim.commander, foe, 100.0, CardData.Element.NEUTRAL, false,
		FightSources.source(&"spell", &"test", "Test", sim.commander), true, false)
	return foe.max_hp - foe.hp


func _test_encore() -> void:
	for world in [1, 2]:
		var sim := _fight(1, ["encore"], world)
		var hero: BattleUnit = _heroes(sim)[0]
		var plain := _hit(sim)
		sim.relic_rules.on_cast(sim, hero, {"unit": hero.data}, [] as Array[BattleUnit], 1.0)
		t.check(_hit(sim) == plain + world, "Encore: +1 per world, world %d: %d" % [world, _hit(sim) - plain])
		sim.relic_rules.on_cast(sim, hero, {"unit": hero.data}, [] as Array[BattleUnit], 1.0)
		t.check(_hit(sim) == plain + 2 * world, "Encore stacks")
		for i in 20:
			sim.relic_rules.on_cast(sim, hero, {"unit": hero.data}, [] as Array[BattleUnit], 1.0)
		t.check(_hit(sim) == plain + 10 * world, "Encore: at most 10 per world: %d" % (_hit(sim) - plain))


func _test_keen_eye() -> void:
	var plain := _fight()
	var sim := _fight(1, ["keen_eye"])
	var hero: BattleUnit = _heroes(sim)[0]
	t.check(is_equal_approx(hero.bonus_of("crit") - _heroes(plain)[0].bonus_of("crit"), 10.0), "Keen Eye: heroes +10 Crit")
	t.check(sim.commander.bonus_of("crit") == plain.commander.bonus_of("crit"), "Keen Eye: not You")
