extends RefCounted
## The line of a damaging SKILL (SkillLines), SKILLs that count as cards (SkillCards) and the live
## damage of cards that grow. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var was := HeroMoveData.enabled
	HeroMoveData.enabled = true
	test_texts()
	test_line_damage()
	test_counts_as_card()
	test_relics()
	test_live_damage()
	HeroMoveData.enabled = was


func fight(item: String, relics: Array = [], perks: Array = [], who := "pyroclast") -> BattleSim:
	var hero := CardInstance.new(t.card(who), 2)
	if item != "":
		hero.items.append(CardInstance.new(t.card(item)))
	for perk: String in perks:
		hero.perks.append(t.lib.perks[StringName(perk)])
	var list: Array[RelicData] = []
	for id: String in relics:
		list.append(t.lib.relics[StringName(id)])
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, [{"card": hero, "cell": Vector2i(3, 5)}],
		t.lib.encounters[&"imp_legion"], 3, list, 5)
	for unit in sim.living(BattleSim.Team.ENEMY):
		t._clear_defenses(unit)
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.attack = 0
	sim.hold_skills = true
	sim.start()
	for turn in 5:
		if sim.is_holding(sim.units[0]):
			break
		sim.run_turn()
	return sim


## Plays the SKILL and runs the turn; the damage on enemies in it.
func use(sim: BattleSim) -> int:
	var hero := sim.units[0]
	t.check(sim.play_skill(hero), "the SKILL is played")
	var total := 0
	for event in sim.run_turn():
		if event["type"] == "damage" and event["source"] == hero.id:
			total += event["amount"] + event["blocked"]
	return total


func test_texts() -> void:
	var nova := HeroMoveData.by_id(&"fire_nova")
	t.check(SkillLines.text(nova, CardData.Element.WATER, 2) == "+6 damage per Burn on the target.",
		"Fire line: %s" % SkillLines.text(nova, CardData.Element.WATER, 2))
	t.check(SkillLines.text(HeroMoveData.by_id(&"whirlwind"), CardData.Element.EARTH, 1) == "+2 damage per 5 Thorns on your side.",
		"Earth line")
	t.check(SkillLines.text(HeroMoveData.by_id(&"provoke"), CardData.Element.FIRE, 3) == "", "No line without damage")
	t.check(SkillLines.text(HeroMoveData.by_id(&"thorn_burst"), CardData.Element.FIRE, 3) == "", "No line on a CARD")


func test_line_damage() -> void:
	var plain := use(fight("fire_nova"))
	var sim := fight("fire_nova")
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.statuses[BattleUnit.Status.BURN] = 10
	var burning := use(sim)
	t.check(plain > 0 and burning > plain, "Burn on the target adds damage: %d, %d" % [plain, burning])


func test_counts_as_card() -> void:
	var sim := fight("fire_nova", [], ["battle_flame"])
	var hero := sim.units[0]
	var strength := hero.get_status(BattleUnit.Status.STRENGTH)
	var cards := sim.counts.cards_this_turn
	t.check(sim.play_skill(hero), "the SKILL is played")
	t.check(sim.counts.cards_this_turn == cards + 1 and sim.counts.other_cards(sim, hero) == cards,
		"a played SKILL is a card of this turn, but not another one for itself")
	sim.run_turn()
	t.check(hero.get_status(BattleUnit.Status.STRENGTH) > strength, "Battle Flame counts a Fire SKILL")


func test_relics() -> void:
	var sim := fight("fire_nova", ["phoenix_feather"])
	sim.take_events()
	sim.play_skill(sim.units[0])
	var events := sim.run_turn()
	t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "relic" and e["id"] == "phoenix_feather"),
		"Phoenix Feather counts a Fire SKILL")
	var dark := fight("shadow_bolt", ["eclipse_battery"])
	var before := dark.relic_rules.elements.dark_cards
	use(dark)
	t.check(dark.relic_rules.elements.dark_cards == before + 1, "Eclipse Battery counts a Dark SKILL")


func test_live_damage() -> void:
	var sim := fight("")
	sim.card_power = 2.0
	var card: CardData = t.card("burn_it_down")
	var effect := card.effects[0] as CountDamageEffect
	var base := card.base_damage(sim, 1)
	t.check(base == roundi(effect.amount * 2.0) and card.live_damage(sim, 1) == base, "no Burn: the base, scaled")
	sim.living(BattleSim.Team.ENEMY)[0].statuses[BattleUnit.Status.BURN] = 4
	var live := roundi((effect.amount + effect.get_per_count(0) * 4) * 2.0)
	t.check(effect.live_amount(sim, 0) == live and card.live_damage(sim, 1) == live, "Burn of the enemy with the most")
	t.check(t.card("strike").live_damage(sim, 1) == -1, "a plain card does not grow")
