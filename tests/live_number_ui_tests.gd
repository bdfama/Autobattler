extends RefCounted
## The live damage number on growing cards in the fight hand, and the SKILL line under SKILL texts.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var was := HeroMoveData.enabled
	HeroMoveData.enabled = true
	await _test_live_number()
	_test_skill_text()
	HeroMoveData.enabled = was


func _test_live_number() -> void:
	var hero := CardInstance.new(t.card("pyroclast"), 2)
	var sim := BattleSim.new(t.lib.rules, 1000, 1000, [{"card": hero, "cell": Vector2i(3, 5)}],
		t.lib.encounters[&"imp_legion"], 3, [] as Array[RelicData], 5)
	sim.start()
	var burn := CardInstance.new(t.card("burn_it_down"))
	var plain := CardInstance.new(t.card("strike"))
	var hand := FightHand.new()
	t.root.add_child(hand)
	var items: Array[Dictionary] = []
	for card: CardInstance in [burn, plain]:
		items.append({"key": "c:%s" % card.data.id, "card": card, "element": int(card.data.element), "type": -1,
			"info": FightCards.card_face(card)})
	hand.set_items(items)
	var view := hand.card_of(burn)
	t.check(view.live_number() == null, "no number outside a fight")
	hand.sim = sim
	hand.refresh_live()
	var base := burn.data.base_damage(sim, burn.effect_level())
	var number := view.live_number()
	t.check(number != null and number.value == base and not number.above_base() and not number.popping(),
			"the card shows its damage now")
	t.check(hand.card_of(plain).live_number() == null, "a plain card has no number")
	for i in 2: # The long frame of the test before this one would end the pop at once.
		await t.process_frame
	sim.living(BattleSim.Team.ENEMY)[0].statuses[BattleUnit.Status.BURN] = 6
	await t.process_frame
	number = view.live_number()
	t.check(number.value > base and number.above_base() and number.popping()
			and (number.find_child("Value", true, false) as Label).text == str(number.value), "Burn raises it, with a pop")
	view.set_live_glow(1.0)
	view.set_dimmed(true)
	view.set_face(FightCards.card_face(plain))
	t.check(view.live_number() == number and number.glow == 1.0 and number.get_parent() == view.face,
			"the number stays on a redrawn card")
	var big := CardFace.make(view.zoom_info(), CardZoom.CARD_WIDTH)
	var shown := big.find_child("LiveNumber", true, false) as LiveNumber
	t.check(shown != null and shown.value == number.value, "the large card shows it too")
	big.free()
	hand.sim = null
	hand.refresh_live()
	t.check(view.live_number() == null, "gone after the fight")
	hand.queue_free()


func _test_skill_text() -> void:
	var hero := CardInstance.new(t.card("pyroclast"), 2)
	var perk: PerkData = t.lib.perks.values().filter(func(p: PerkData) -> bool:
		return p.skill != &"" and SkillLines.applies(p.move_of()))[0]
	hero.perks.append(perk)
	var move := perk.move_of()
	var line := SkillLines.text(move, hero.data.unit.element, hero.level)
	var rows := SkillText.rows(hero).filter(func(r: Dictionary) -> bool: return r["title"] == move.display_name)
	t.check(line != "" and rows.size() == 1 and String(rows[0]["text"]).ends_with("\n" + line), "the line under the SKILL text")
	t.check(SkillInfo.of_card(hero).any(func(i: Dictionary) -> bool: return String(i["text"]).contains(line)), "in the popups")
	t.check("\n".join(HeroPanel.hero_lines(hero)).contains(line), "in the hero panel")
	var higher := SkillLines.text(move, hero.data.unit.element, 3)
	t.check(SkillText.of_perk(perk, HeroStats.for_texts(hero), hero, 3).ends_with(higher), "a level-up choice uses the level it gets")
