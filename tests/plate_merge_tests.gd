extends RefCounted
## Dragging and merge badges of the preparation, your plate (portrait, medallions, energy) and
## Block as shields. Part of tests/run_tests.gd; UI scripts are loaded, not named by class.

var t
var _run: Node


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	_run = t.root.get_node("RunState")
	await _test_drag_and_drop()
	await _test_badges()
	await _test_plate()
	_test_shields()
	_run.deck.clear()


func _hero(id: String, origin: CardInstance.Origin) -> CardInstance:
	var hero := CardInstance.new(t.card(id))
	hero.origin = origin
	_run.deck.append(hero)
	return hero


## A screen with a Nature hero on the field, a Mech one and a hybrid on the bench and two
## loose skills.
func _prep() -> Dictionary:
	var screen: Control = await t._battle_screen(0, {})
	for card: CardInstance in _run.deck.duplicate():
		if card.data.kind == CardData.Kind.HERO or card.data.is_gear():
			_run.deck.erase(card)
	_run.board.clear()
	var nature := _hero("aegis_01", CardInstance.Origin.NATURE)
	var mech := _hero("nullwing", CardInstance.Origin.MECH)
	var other := _hero("aegis_01", CardInstance.Origin.HYBRID)
	_run.board[Vector2i(3, 6)] = nature
	var skills: Array = t.lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.SKILL)
	var loose: Array = []
	for i in 2:
		var skill := CardInstance.new(skills[i])
		_run.deck.append(skill)
		loose.append(skill)
	_run.merges_left = 1
	screen._refresh_team()
	await t.process_frame
	return {"screen": screen, "nature": nature, "mech": mech, "other": other, "loose": loose}


func _popup(screen: Node) -> Node:
	for child in screen.get_children():
		if child is MergePopup and not child.is_queued_for_deletion():
			return child
	return null


func _close(screen: Node) -> void:
	var popup := _popup(screen)
	if popup != null:
		popup.free()


func _card_of(screen: Node, hero: CardInstance) -> Control:
	for card in screen._team.equip_screen.cards:
		if card.piece == hero:
			return card
	return null


func _test_drag_and_drop() -> void:
	var p := await _prep()
	var screen: Node = p.screen
	var equip: Control = screen._team.equip_screen
	var card := _card_of(screen, p.mech)
	for i in [0, 3]: # Empty and locked.
		t.check(card.slots[i].mouse_filter == Control.MOUSE_FILTER_PASS, "slot %d passes drags on to the panel" % i)
	t.check(equip.find_child("Pulse", true, false).mouse_filter == Control.MOUSE_FILTER_IGNORE, "the pulse lets the tray through")
	var data: Variant = card._get_drag_data(Vector2.ZERO)
	t.check(data == {"card": p.mech}, "a panel drags its hero")
	equip.show_carry(p.mech)
	t.check(card.modulate.a < 0.5, "the dragged panel dims")
	equip.show_carry(null)

	var on_field := _card_of(screen, p.other)
	on_field.dropped.emit(on_field, {"card": p.nature})
	t.check(not _run.is_on_board(p.nature) and _run.board.get(Vector2i(3, 6)) == p.other, "no match: field and bench swap")
	await t.process_frame
	_card_of(screen, p.mech).dropped.emit(_card_of(screen, p.mech), {"card": p.nature})
	await t.process_frame
	t.check(_popup(screen) != null, "a match: the popup")
	_close(screen)
	_run.merges_left = 0
	_card_of(screen, p.nature).dropped.emit(_card_of(screen, p.nature), {"card": p.mech})
	await t.process_frame
	t.check(equip.find_child("Notice", true, false).text == _run.NO_MERGE_LEFT, "two on the bench, no merge: a reason")
	_run.merges_left = 1
	screen.free()


func _test_badges() -> void:
	var p := await _prep()
	var screen: Node = p.screen
	var team: Node = screen._team
	var equip: Control = team.equip_screen
	var nature := _card_of(screen, p.nature)
	t.check(nature.badge != null and not nature.badge.spent and _card_of(screen, p.mech).badge != null
		and _card_of(screen, p.other).badge == null, "who can merge has a badge")
	nature.badge.mouse_entered.emit()
	equip.show_carry(null) # The screen redraws the marks every frame.
	var mech := _card_of(screen, p.mech)
	t.check(mech.find_child("PartnerGlow", true, false).visible and mech.find_child("Partner", true, false).text.begins_with("Merge with")
		and _card_of(screen, p.other).modulate.a < 0.5, "pointing at it lights the partner")
	nature.badge.mouse_exited.emit()
	t.check(not mech.find_child("PartnerGlow", true, false).visible and _card_of(screen, p.other).modulate.a == 1.0, "and out again")
	nature.badge.pressed.emit()
	t.check(_popup(screen) != null, "one partner: the popup at once")
	_close(screen)

	var second := _hero("nullwing", CardInstance.Origin.MECH)
	team.refresh()
	_card_of(screen, p.nature).badge.pressed.emit()
	t.check(team.held == p.nature and _popup(screen) == null and _card_of(screen, second).find_child("PartnerGlow", true, false).visible,
		"several: they glow and the next click chooses")
	team.click_equip_hero(_card_of(screen, second))
	t.check(_popup(screen) != null and team.held == null, "chosen")
	_close(screen)
	team.click_equip_hero(_card_of(screen, p.nature))
	t.check(team.held == p.nature, "a click on a panel carries the hero")
	team.click_equip_hero(_card_of(screen, p.nature))
	t.check(team.held == null, "and puts it back")
	team.click_equip_portrait(_card_of(screen, p.nature))
	t.check(team.hero_panel.visible, "the portrait shows details")
	team.close_details()

	t.check(equip.tiles.size() == 2 and equip.tiles[0].badge != null, "two loose skills can fuse")
	equip.tiles[0].badge.pressed.emit()
	t.check(_popup(screen) != null, "the Fuse badge opens the popup")
	_close(screen)

	# A field hero carried by its badge moves, it is not placed twice.
	screen.open_place()
	screen.show_heroes()
	_card_of_row(team, p.mech).badge.mouse_entered.emit()
	screen._sync_prep_ui()
	t.check(_card_of_row(team, p.nature).find_child("PartnerGlow", true, false).visible
		and _card_of_row(team, p.other).modulate.a < 0.5, "also on the row, and it stays")
	_card_of_row(team, p.mech).badge.mouse_exited.emit()
	var placed: Control = null
	for card in team.row.cards:
		if card.piece == p.nature:
			placed = card
	placed.badge.pressed.emit()
	t.check(screen._carried() == {"hero_cell": Vector2i(3, 6)}, "carried from the field")
	screen._on_drop(Vector2i(2, 7), screen._carried())
	t.check(_run.board.size() == 1 and _run.board.get(Vector2i(2, 7)) == p.nature and team.held == null, "moved")
	_run.merges_left = 0
	team.refresh()
	var spent: Control = _card_of_row(team, p.mech)
	t.check(spent.badge != null and spent.badge.spent and spent.badge.tooltip_text == _run.NO_MERGE_LEFT, "no merge left: grey")
	_run.merges_left = 1
	screen.free()


func _card_of_row(team: Node, hero: CardInstance) -> Control:
	for card in team.row.cards:
		if card.piece == hero:
			return card
	return null


func _test_plate() -> void:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen.open_place()
	var tiles: Control = screen._player_tiles
	t.check(tiles.visible and tiles.count() == 2 and tiles.uncharged(0) > 0.0, "your skills are on the plate while placing")
	screen._start_fight()
	screen.set_process(false)
	var meter: Control = screen._meter
	var max_energy: int = screen.deck.energy_per_hand
	t.check(meter.energy == screen.energy and meter.full == max_energy and meter.slots() == max_energy, "a crystal per energy")
	screen.energy = max_energy + 2
	screen._update_energy_label()
	t.check(meter.slots() == max_energy + 2, "extra energy, extra crystals")
	meter.advance(3.0)
	screen.energy = 1
	screen._update_energy_label()
	t.check(meter.changing(0) == false and meter.changing(1) and meter.changing(2), "spent ones drain")
	meter.advance(3.0)
	meter.preview(1)
	t.check(meter.blinking() == [0] and not meter.denying(), "a cost blinks what it uses")
	meter.preview(2)
	t.check(meter.blinking().is_empty() and meter.denying(), "too expensive shakes")
	meter.preview(0)

	var sim: BattleSim = screen.sim
	sim.player_skills[0].data = sim.player_skills[0].data.duplicate()
	sim.player_skills[0].data.cost = 2
	sim._player_charge.assign([sim.player_skills[0].data.player_charge_turns(), 0])
	screen._after_events()
	screen._refresh_hand()
	var tile: Control = tiles.find_child("PlayerSkill_0", false, false)
	t.check(tile.get_node("Cost").visible and tile.get_node("Cost/Number").text == "2" and tile.get_meta(&"short")
		and tiles.is_ready(0) and not screen.can_use_player_skill(0), "ready but not paid for: grey, red crystal")
	meter.advance(3.0)
	screen.play_player_skill(0)
	t.check(meter.denying(), "and pressing it shakes the meter")

	var bar: Control = screen._you_bar
	bar.show_hp(100, 100, 0)
	bar.advance(2.0)
	bar.show_hp(80, 100, 0)
	t.check(bar.hurting(), "damage shakes the drop")
	for rect: Rect2 in [bar.get_global_rect(), tiles.get_global_rect(), meter.get_global_rect()]:
		t.check(rect.end.x <= 345.0 and rect.position.y >= 470.0 and rect.end.y <= 720.0, "the plate keeps its corner: %s" % rect)
	screen.free()


func _test_shields() -> void:
	var script: GDScript = load("res://scripts/ui/block_shields.gd")
	var token_script: GDScript = load("res://scripts/ui/unit_token.gd")
	for hits: bool in [true, false]:
		script.block_is_hits = hits
		var token: Control = token_script.new().setup("Dummy", CardData.Element.FIRE, null, 1, true)
		t.root.add_child(token)
		token.set_block(3, 100)
		var shields: Control = token.find_child("Shields", true, false)
		t.check(shields.visible == hits and shields.count == (3 if hits else 0), "shields only for attacks (%s)" % hits)
		t.check(token.tooltip_text.contains("3 attacks" if hits else "Block 3"), "the tooltip: %s" % token.tooltip_text)
		t.check(absf(token._block_bar.size.x - (0.0 if hits else token._bar_width * 0.03)) < 0.1, "the strip only for an amount")
		if hits:
			token.set_block(1, 100)
			t.check(shields.count == 1 and shields.breaking() == 2, "used shields break")
			shields.advance(1.0)
			t.check(shields.breaking() == 0, "and are gone")
			token.set_block(7, 100)
			t.check(script.shields_for(7) == 1 and script.shields_for(5) == 5 and shields.visible, "above five one shield x7")
		token.free()
	script.block_is_hits = script.BLOCK_IS_HITS
