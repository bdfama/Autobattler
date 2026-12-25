extends RefCounted
## Heroes with their own CARDs, ULTIMATE, SKILLs and PASSIVEs (HeroMoveData). Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.
var _was: bool


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_was = HeroMoveData.enabled
	HeroMoveData.enabled = true
	_test_content()
	_test_stats()
	_test_every_move()
	_test_sunbeam_line()
	_test_every_skill()
	_test_passives_run()
	_test_numbers()
	_test_level_choice()
	HeroMoveData.enabled = _was


## 1 of 4 at level 1 and 2, only the ULTIMATE at level 3; CARDs are chosen, old heroes keep theirs.
func _test_level_choice() -> void:
	var rng := RandomNumberGenerator.new()
	for card: CardData in _heroes():
		var hero := CardInstance.new(card, 1)
		var moves := HeroMoveData.cards_of(card.unit, 3)
		for level in [1, 2]:
			hero.level = level
			var options: Array[PerkData] = LevelChoice.entry(hero, t.lib, rng)["options"]
			t.check(options.size() == 4 and options[0].passive and options[1].passive and options[2].skill != &""
					and options[3].card == moves[level - 1].id, "%s level %d: 2 PASSIVEs, SKILL, CARD" % [card.id, level])
			for p in options.slice(0, 2):
				t.check(p.pool_classes.has(card.unit.unit_class) or p.pool_element == card.unit.element, "%s draws %s" % [card.id, p.id])
		t.check(hero.hero_moves().is_empty(), "%s: a CARD not chosen is not there" % card.id)
		hero.level = 3
		var last := LevelChoice.entry(hero, t.lib, rng)
		t.check(last.has("ultimate") and last["options"].size() == 1 and last["options"][0].card == moves[2].id,
				"%s level 3: only the ULTIMATE" % card.id)
		t.check(hero.hero_moves() == [moves[2]], "%s: the ULTIMATE comes with level 3" % card.id)
		LevelChoice.grant_old_cards([hero], t.lib)
		t.check(hero.hero_moves() == moves, "%s: an old save keeps its CARDs" % card.id)


func _perk(id: String) -> PerkData:
	return t.lib.perks[StringName(id)]


func _heroes() -> Array:
	return t.lib.cards.values().filter(func(c: CardData) -> bool: return c.unit != null and HeroMoveData.has_kit(c.unit) and not c.shelved)


## heroes: [[card, level, [perk ids]]...]. Enemies are tough unless `soft`.
func _fight(heroes: Array, encounter: String = "imp_legion", soft: bool = false, relics: Array[RelicData] = []) -> BattleSim:
	var list: Array = []
	var cells := [Vector2i(3, 5), Vector2i(2, 5), Vector2i(4, 6), Vector2i(3, 9)]
	for i in heroes.size():
		var hero := CardInstance.new(heroes[i][0], heroes[i][1])
		LevelChoice.grant_old_cards([hero], t.lib)
		for perk: String in heroes[i][2]:
			hero.perks.append(_perk(perk))
		list.append({"card": hero, "cell": cells[i]})
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, list, t.lib.encounters[StringName(encounter)], 3, relics, 5)
	if not soft:
		for foe in sim.living(BattleSim.Team.ENEMY):
			t._clear_defenses(foe)
			foe.max_hp = HIGH_HP
			foe.hp = HIGH_HP
	sim.start()
	return sim


func _card_of(hero: BattleUnit, move: HeroMoveData) -> CardInstance:
	var made := CardInstance.new(move.make_card(hero.data, HeroMoveData.stats_of(hero)), 1)
	made.hero = hero.card
	return made


func _test_content() -> void:
	t.check(_heroes().size() == 19, "19 heroes with a kit: %d" % _heroes().size())
	for card: CardData in _heroes():
		t.check(HeroMoveData.cards_of(card.unit, 3).size() == 3, "%s has 2 CARDs and an ULTIMATE" % card.id)
	for unit_class: UnitData.UnitClass in UnitData.UnitClass.values():
		if not HeroMoveData.skills_of(unit_class).is_empty():
			t.check(HeroMoveData.skills_of(unit_class).size() == 4, "4 SKILLs for class %d" % unit_class)
	for move: HeroMoveData in HeroMoveData.all():
		var text := move.describe_with({&"attack": 20, &"magic": 20, &"defense": 20})
		t.check(text != "" and not text.contains("{"), "%s has a full text: %s" % [move.id, text])
	var passives: Array = t.lib.perks.values().filter(func(p: PerkData) -> bool: return p.passive)
	t.check(passives.size() == 31, "31 PASSIVEs: %d" % passives.size())
	t.check(t.lib.perks.values().filter(func(p: PerkData) -> bool: return p.skill != &"").size() == 24, "24 SKILL choices")
	for rule in HeroRules.RULES:
		t.check(passives.any(func(p: PerkData) -> bool: return p.rule == rule), "A PASSIVE for %s" % rule)


func _test_stats() -> void:
	for card: CardData in _heroes():
		for level in [1, 2, 3]:
			var sim := _fight([[card, level, []]])
			var unit := sim.units[0]
			var shown := HeroStats.of(unit.card, t.lib.rules)
			var zone: float = 1.0 + t.lib.rules.zone_bonus if sim._zone_of(unit.cell) == card.unit.preferred_zone else 1.0
			t.check(shown[&"hp"] == unit.max_hp and roundi(shown[&"attack"] * zone) == unit.attack and shown[&"magic"] == unit.skill_magic
					and shown[&"defense"] == unit.skill_armor and shown[&"crit"] == unit.crit_chance,
					"%s level %d: shown %s, fight %d/%d/%d/%d" % [card.id, level, shown, unit.max_hp, unit.attack, unit.skill_magic, unit.skill_armor])


## Every CARD and ULTIMATE is played in a real fight, against normal enemies and a boss.
func _test_every_move() -> void:
	var friend: CardData = t.card("cryo_frame")
	for card: CardData in _heroes():
		for encounter: String in ["imp_legion", _boss()]:
			var sim := _fight([[card, 3, ["skill_comet" if card.unit.unit_class == UnitData.UnitClass.MAGE else "echo"]], [friend, 1, []]], encounter)
			var hero := sim.units[0]
			for turn in 3:
				for move in HeroMoveData.cards_of(card.unit, 3):
					var made := _card_of(hero, move)
					if move.id in [&"blood_fuel", &"offering", &"shield_slam", &"open_grave", &"ebb_and_flow", &"spirit_kin"] or sim.card_refusal(made) != "":
						hero.block = 1
					if sim.card_refusal(made) == "":
						var picks := sim.card_picks(made)
						t.check(sim.play_spell(made, picks[0] if not picks.is_empty() else null), "%s can be played" % move.id)
					hero.hp = hero.max_hp
				sim.run_turn()
				if sim.finished or not hero.is_alive():
					break
			t.check(sim.turn > 1, "%s: the fight goes on" % card.id)


## Sunbeam hits the enemies between Sunlion and the healed hero, not those in its column.
func _test_sunbeam_line() -> void:
	var sim := _fight([[t.card("solpetal"), 1, []], [t.card("cryo_frame"), 1, []]])
	var sunlion := sim.units[0]
	var friend := sim.units[1]
	sunlion.cell = Vector2i(1, 6)
	friend.cell = Vector2i(5, 6)
	var foes := sim.living(BattleSim.Team.ENEMY)
	foes[0].cell = Vector2i(3, 6)
	foes[1].cell = Vector2i(5, 3)
	var move := HeroMoveData.by_id(&"sunbeam")
	t.check(sim.play_spell(_card_of(sunlion, move), friend), "sunbeam can be played")
	t.check(foes[0].hp < HIGH_HP, "an enemy on the line is hit")
	t.check(foes[1].hp == HIGH_HP, "an enemy in the column of the healed hero is not")


func _boss() -> String:
	for id: StringName in t.lib.encounters:
		if t.lib.encounters[id].kind == EncounterData.Kind.BOSS:
			return String(id)
	return ""


func _test_every_skill() -> void:
	for perk: PerkData in t.lib.perks.values():
		if perk.skill == &"":
			continue
		var move := HeroMoveData.by_id(perk.skill)
		var card: CardData = _heroes().filter(func(c: CardData) -> bool: return c.unit.unit_class == move.unit_class)[0]
		var sim := _fight([[card, 2, [String(perk.id)]], [t.card("aegis_01"), 1, []]])
		var hero := sim.units[0]
		t.check(hero.hero_skills.size() == 1 and sim.charge_turns(hero) == move.charge, "%s charges %d turns" % [move.id, move.charge])
		sim.hold_skills = true
		for unit in sim.living(BattleSim.Team.PLAYER):
			unit.max_hp = HIGH_HP
			unit.hp = HIGH_HP
		for turn in move.charge + 1:
			if sim.is_holding(hero):
				break
			sim.run_turn()
		t.check(sim.is_holding(hero), "%s is ready after its turns" % move.id)
		var picks := sim.skill_picks(hero)
		t.check(picks.is_empty() == (move.pick == HeroMoveData.Pick.NONE), "%s: who to click" % move.id)
		t.check(sim.play_skill(hero, BattleSim.NO_AIM, picks[0] if not picks.is_empty() else null), "%s is used" % move.id)
		var events := sim.run_turn()
		t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "fusion" and e["id"] == String(move.id)), "%s goes off" % move.id)
	var both := _fight([[t.card("pyroclast"), 2, _skills_for("pyroclast", 2)]])
	t.check(both.units[0].hero_skills.size() == 2 and is_equal_approx(both.units[0].charge_rate, 2.0), "Two SKILLs charge twice as fast")
	t.check(_fight([[t.card("pyroclast"), 1, []]]).units[0].max_mana == 0, "No SKILL, no bar")


func _skills_for(id: String, count: int) -> Array:
	return HeroMoveData.skills_of(t.card(id).unit.unit_class).slice(0, count).map(func(m: HeroMoveData) -> String: return "skill_%s" % m.id)


## Every PASSIVE in a whole fight, with a SKILL so that all of them get their chance.
func _test_passives_run() -> void:
	for perk: PerkData in t.lib.perks.values():
		if not perk.passive:
			continue
		var sim := _fight([[t.card("pyroclast"), 3, [String(perk.id)] + _skills_for("pyroclast", 1)], [t.card("cryo_frame"), 2, []]], "imp_legion", true)
		for i in 6:
			if sim.finished:
				break
			var hero := sim.units[0]
			var card := _card_of(hero, HeroMoveData.cards_of(hero.data, 1)[0])
			if sim.card_refusal(card) == "":
				sim.play_spell(card)
			sim.run_turn()
		t.check(sim.turn > 1, "%s: a whole fight" % perk.id)


func _test_numbers() -> void:
	# DEFENSE takes its percentage off attacks only.
	var sim := _fight([[t.card("aegis_01"), 3, []]])
	var hero := sim.units[0]
	hero.max_hp = HIGH_HP
	hero.hp = HIGH_HP
	hero.block = 0
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	hero.skill_armor = 0
	sim.deal_damage(foe, hero, 100, true)
	var plain := HIGH_HP - hero.hp
	hero.hp = HIGH_HP
	hero.skill_armor = 40
	sim.deal_damage(foe, hero, 100, true)
	t.check(absi(HIGH_HP - hero.hp - roundi(plain * 0.6)) <= 1, "40 DEFENSE takes 40%% off: %d of %d" % [HIGH_HP - hero.hp, plain])
	hero.hp = HIGH_HP
	hero.skill_armor = 200
	sim.deal_damage(foe, hero, 100, true)
	t.check(absi(HIGH_HP - hero.hp - roundi(plain * 0.4)) <= 1, "At most 60%")
	# A plain damage card gets the highest ATTACK or MAGIC on top.
	var alone := _strike_damage([])
	var helped := _strike_damage([[t.card("aegis_01"), 1, []]])
	t.check(helped > alone, "A hero makes plain cards stronger: %d > %d" % [helped, alone])
	# Lone Hunter, Thick Bark, First Shadow.
	sim = _fight([[t.card("pyroclast"), 1, ["thick_bark", "first_shadow"]]])
	t.check(sim.units[0].get_status(BattleUnit.Status.THORNS) == HeroRules.BARK_START, "Thick Bark starts with Thorns")
	foe = sim.living(BattleSim.Team.ENEMY)[0]
	var before := sim.units[0].hp
	sim.deal_damage(foe, sim.units[0], 50, true)
	t.check(sim.units[0].hp == before, "First Shadow: not hit in turn 1")
	# Twin of an ULTIMATE: a card of a dead hero can't be played.
	var made := _card_of(sim.units[0], HeroMoveData.cards_of(sim.units[0].data, 1)[0])
	t.check(sim.card_refusal(made) == "", "The CARD of a living hero can be played")
	sim.units[0].hp = 0
	t.check(sim.card_refusal(made) != "", "The CARD of a fallen hero can't")


func _strike_damage(heroes: Array) -> int:
	var sim := _fight(heroes)
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.play_spell(CardInstance.new(t.card("strike"), 1), foe)
	return HIGH_HP - foe.hp
