extends RefCounted
## The shows of the HaloWisp Legendary cards (scripts/ui/fx/wisp_card_fx.gd): they end by themselves,
## take no clicks, never say a line twice in a row, and the drunk one stays until he is told to leave.
## UI scripts need the autoloads, so they are loaded, not named by class.

var t ## The test run.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var script: GDScript = load("res://scripts/ui/fx/wisp_card_fx.gd")
	for kind: StringName in script.KINDS:
		var fx: Control = script.new(kind)
		t.root.add_child(fx)
		fx.set_process(false)
		t.check(fx.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the mouse goes through")
		for child: Control in fx.get_children():
			t.check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE, "also through its parts")
		await _play(fx, fx.seconds() + 0.5)
		t.check(fx.is_queued_for_deletion(), "%s ends by itself" % kind)
		await t.process_frame
		_test_lines(script, kind)
	await _test_disguise(script)
	var drunk: Control = script.new(&"drunk")
	t.root.add_child(drunk)
	drunk.set_process(false)
	drunk.stay()
	await _play(drunk, 6.0)
	t.check(not drunk.is_queued_for_deletion() and drunk.is_small(), "the drunk one stays, small")
	drunk.cast_at(Vector2(900, 250))
	await _play(drunk, 0.6)
	drunk.leave()
	await _play(drunk, 1.5)
	t.check(drunk.is_queued_for_deletion(), "and goes when told")
	await t.process_frame
	await t._with_templates(func() -> void:
		await _test_drunk_on_screen()
		await _test_adhd_on_screen()
		await _test_saint_on_screen()
		await _test_sexy_on_screen()
		await _test_queue())


## The sexy one is himself, then the woman in the smoke, then himself again.
func _test_disguise(script: GDScript) -> void:
	var fx: Control = script.new(&"sexy")
	t.root.add_child(fx)
	fx.set_process(false)
	var figure: Control = fx.get_child(0)
	await _play(fx, 0.4)
	t.check(figure.visible and not fx.is_disguised(), "he flies in as himself")
	await _play(fx, 1.6)
	t.check(fx.is_disguised() and not figure.visible, "then only she is there")
	await _play(fx, 1.7)
	t.check(figure.visible and not fx.is_disguised(), "and he is back before he goes")
	fx.free()
	await t.process_frame


func _play(fx: Control, seconds: float) -> void:
	for i in int(seconds / 0.05):
		if fx.is_queued_for_deletion():
			return
		fx.advance(0.05)
		if i % 6 == 0 and not fx.is_queued_for_deletion():
			await t.process_frame


func _test_lines(script: GDScript, kind: StringName) -> void:
	var last := ""
	for i in 30:
		var fx: Control = script.new(kind)
		t.check(fx.line != last and fx.line in script.LINES[kind], "another line of the card")
		last = fx.line
		fx.free()


# ---------------------------------------------------------------- on the battle screen

## Built in code, so this holds whatever the content files say.
func _card(kind: int) -> CardInstance:
	var data := CardData.new()
	data.id = [&"drunk_halowisp", &"adhd_halowisp", &"saint_halowisp", &"charming_halowisp"][kind]
	data.display_name = ["Drunk HaloWisp", "ADHD HaloWisp", "Saint HaloWisp", "Sexy HaloWisp"][kind]
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.LIGHT
	data.combo_type = CardData.ComboType.BRIDGE
	data.cost = 1
	data.once_per_battle = kind == HaloWispEffect.Kind.SEXY
	var effect := HaloWispEffect.new()
	effect.kind = kind
	data.effects.append(effect)
	return CardInstance.new(data)


func _open(card: CardInstance) -> Control:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen._start_fight()
	screen.set_process(false)
	for unit: BattleUnit in screen.sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
	screen.sim.wisp_cards.pool.assign([t.card("fireball"), t.card("strike")])
	screen.sim.wisp_cards.has_doubles = false
	screen.deck.hand.clear()
	screen.deck.hand.append(card)
	screen.energy = 10
	screen._refresh_hand()
	return screen


func _close(screen: Control) -> void:
	screen.free()
	t.root.get_node("RunState").deck.clear()


func _wisps(screen: Control) -> Array:
	return screen.find_children("Wisp*", "Control", false, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


func _test_drunk_on_screen() -> void:
	var card := _card(HaloWispEffect.Kind.DRUNK)
	var screen: Control = await _open(card)
	t.check(screen.cast(card), "the drunk card is played")
	var wisp = BattleWisp.of(screen).drunk
	t.check(wisp != null and wisp.is_in_group("wisp_show") and BattleWisp.of(screen).busy(), "he arrives big")
	t.check(screen._finish.wisp_speaks(), "the Victory screen waits for him")
	wisp.set_process(false)
	for i in 100:
		wisp.advance(0.05)
	t.check(wisp.is_small() and not wisp.is_in_group("wisp_show"), "then he stands small and holds no stage")
	screen._play._apply_events([{"type": "halowisp", "kind": &"drunk", "stage": &"leave", "target": "", "turns": 0}] as Array[Dictionary], false)
	for i in 40:
		wisp.advance(0.05)
	t.check(wisp.is_queued_for_deletion(), "he topples off, also when the fight is skipped")
	_close(screen)


func _test_adhd_on_screen() -> void:
	var card := _card(HaloWispEffect.Kind.ADHD)
	var screen: Control = await _open(card)
	screen.deck.hand.append(CardInstance.new(t.card("fireball")))
	screen._refresh_hand()
	t.check(screen.cast(card), "the hyper card is played")
	t.check(not screen.sim.wisp_cards.costs.is_empty(), "the costs are rolled")
	for held: CardInstance in screen.hand:
		var view = screen._hand_view.card_of(held)
		var cost: int = screen.deck.cost_of(held)
		t.check(view.info()["cost"] == str(cost) and view.taxed == (cost > held.get_cost()), "the hand shows %d, red only when dearer" % cost)
	t.check(_wisps(screen).size() == 1, "one show")
	_close(screen)


func _test_saint_on_screen() -> void:
	var card := _card(HaloWispEffect.Kind.SAINT)
	var screen: Control = await _open(card)
	screen._play._apply_events([{"type": "halowisp", "kind": &"saint", "stage": &"arrive", "target": "", "turns": 0}] as Array[Dictionary], false)
	t.check(_wisps(screen).is_empty(), "no show in a skipped fight")
	t.check(screen.cast(card), "the saint card is played")
	t.check(not screen.deck.loose.is_empty(), "Bridges fill the hand: %d of %d, pool %d" % [screen.deck.held(), screen.deck.hand_limit, screen.sim.wisp_cards.pool.size()])
	for held: CardInstance in screen.deck.loose:
		var view = screen._hand_view.card_of(held)
		t.check(view != null and view.info()["cost"] == "0" and view.type == CardData.ComboType.BRIDGE and not view.taxed, "a free Bridge")
	screen.end_turn()
	t.check(screen.deck.loose.all(func(c: CardInstance) -> bool: return screen._hand_view.card_of(c) == null), "they go with the turn")
	_close(screen)


func _test_sexy_on_screen() -> void:
	var card := _card(HaloWispEffect.Kind.SEXY)
	var run: Node = t.root.get_node("RunState")
	var screen: Control = await _open(card)
	run.deck.append(card)
	var mobs: Array = screen.sim.card_picks(card)
	t.check(not mobs.is_empty(), "mobs light up")
	screen._on_card_clicked(card)
	t.check(screen._aim.card == card and screen._aim.play() and screen._aim.card == card, "a click picks it up and it waits for a mob")
	t.check(screen._aim.hint().contains("mob"), "the hint says so")
	screen._aim.cancel()
	var mob: BattleUnit = mobs[0]
	t.check(screen.cast(card, mob), "charmed")
	var token = screen._tokens[mob.id]
	t.check(token.is_charmed() and token._hp_bar.color == Color("7fd69c") and token.tooltip_text.contains("fights for you"), "heart, your bar, your side")
	t.check(run.deck.has(card) and not screen.deck.all_cards().has(card), "gone for this fight, still in the run's deck")
	var next := FightDeck.new(t.lib.rules, run.deck, 5, 3, RandomNumberGenerator.new())
	t.check(next.all_cards().has(card), "back in the next fight")
	screen._look.show_enemy(mob.id)
	t.check(screen._team.details.enemy_info() != null and screen._team.details.enemy_info().find_child("Yours", true, false) != null, "its panel says it is yours")
	screen._look.close_enemy()
	_close(screen)


func _test_queue() -> void:
	var card := _card(HaloWispEffect.Kind.ADHD)
	var screen: Control = await _open(card)
	var shows := BattleWisp.of(screen)
	shows.set_process(false)
	var event := {"type": "halowisp", "kind": &"adhd", "stage": &"arrive", "target": "", "turns": 0}
	shows.on_event(event, true)
	shows.on_event(event, true)
	t.check(_wisps(screen).size() == 1 and shows.queue.size() == 1, "one after another")
	shows.advance(7.0)
	t.check(shows.queue.is_empty(), "a show that waited too long is not given")
	shows.clear()
	t.check(_wisps(screen).is_empty() and not shows.busy(), "all gone for the Victory screen")
	_close(screen)
