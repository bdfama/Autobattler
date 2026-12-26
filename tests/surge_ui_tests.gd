extends RefCounted
## What you see of the element surges: the glow (ElementGlow) and the show (fx/surge_fx.gd).
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_counts()
	await _test_glow()
	_test_cards_played()
	await _test_show()


func _test_counts() -> void:
	for pair: Array in [["burn_it_down", CardData.Element.FIRE], ["flashover", -1], ["strike", -1]]:
		var found := ElementGlow.element_of(t.card(pair[0]))
		t.check(found == pair[1], "%s counts for element %d: %d" % [pair[0], pair[1], found])
	t.check(ElementGlow.strength(0.4) < 0.1 and ElementGlow.strength(0.95) > 0.8, "calm below half, strong near the end")


func _test_glow() -> void:
	var sim := BattleSim.new(t.lib.rules, 1000, 1000, [{"card": CardInstance.new(t.card("pyroclast"), 2),
		"cell": Vector2i(3, 5)}], t.lib.encounters[&"imp_legion"], 3, [] as Array[RelicData], 5)
	sim.start()
	sim.surges.active = true
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	foe.statuses[BattleUnit.Status.BURN] = 14
	var card: CardData = t.card("burn_it_down")
	t.check(ElementGlow.of_card(sim, card) > 0.7, "a Fire card glows with 14 Burn")
	var token := UnitToken.new().setup("Imp", CardData.Element.FIRE, null, 1, true)
	t.root.add_child(token)
	token.show_unit(foe)
	ElementGlow.pulse(sim, {foe.id: token}, 0.25)
	var lit := token.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.modulate.r > 1.2)
	t.check(lit.size() == 1, "the Burn chip lights up: %d" % lit.size())
	foe.statuses[BattleUnit.Status.BURN] = 0
	ElementGlow.pulse(sim, {foe.id: token}, 0.25)
	t.check(lit.is_empty() or lit[0].modulate == Color.WHITE, "and calms down again")
	token.queue_free()
	await t.process_frame


func _test_cards_played() -> void:
	var sim := BattleSim.new(t.lib.rules, 1000, 1000, [], t.lib.encounters[&"imp_legion"], 3, [] as Array[RelicData], 5)
	sim.start()
	sim.counts.cards_this_turn = 4
	var deck_of := func(id: String) -> FightDeck:
		return FightDeck.new(t.lib.rules, [CardInstance.new(t.card(id))] as Array[CardInstance], 5, 3, RandomNumberGenerator.new())
	t.check(ElementGlow.cards_played(sim, deck_of.call("spark_arc")) == -1, "no count where nothing surges")
	sim.surges.active = true
	t.check(ElementGlow.cards_played(sim, deck_of.call("spark_arc")) == 4
		and ElementGlow.cards_played(sim, deck_of.call("fire_strike")) == -1, "only a Lightning deck counts its cards")
	var turn := TurnControl.new()
	turn.show_cards(4, 0.5)
	var label := turn.find_child("CardsPlayed", true, false) as Label
	t.check(label.visible and label.text == "Cards this turn: 4" and label.modulate.r > 1.2, "the count shows and lights up")
	turn.show_cards(-1, 0.0)
	t.check(not label.visible, "and hides")
	turn.free()


func _test_show() -> void:
	var spots: Array[Vector2] = [Vector2(300, 300), Vector2(500, 300)]
	var fx: Control = load("res://scripts/ui/fx/surge_fx.gd").new(
		{"element": CardData.Element.FIRE, "name": "Firestorm"}, spots)
	t.root.add_child(fx)
	var banner := fx.get_node("Banner") as Label
	t.check(banner.text == "Firestorm" and fx.spots.size() == 2, "the banner names the surge")
	t.check(fx.SECONDS / fx.speed <= 1.5, "it is short")
	fx.advance(fx.SECONDS + 0.1)
	t.check(fx.is_queued_for_deletion(), "and goes by itself")
	await t.process_frame
