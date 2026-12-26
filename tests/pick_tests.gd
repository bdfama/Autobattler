extends RefCounted
## Clicking the unit a card or skill goes to: every card and skill that hits one enemy hits the
## clicked one, also when a hero stands in front of it. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and the battle screen helpers.
var _screen: Control


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	_test_every_card()
	_test_fusion_and_gear()
	_test_support()
	_test_break()
	await _test_screen()


func _calm(sim: BattleSim) -> Array[BattleUnit]:
	for unit in sim.units:
		t._clear_defenses(unit)
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.stun_ticks = HIGH_HP
	var foes := sim.living(BattleSim.Team.ENEMY)
	for i in foes.size():
		foes[i].cell = Vector2i(i * 2 % 7, i % 4)
		# Something to take away for cards that drain charge.
		foes[i].max_mana = 1000
		foes[i].mana = 500
	return foes


func _state(unit: BattleUnit) -> String:
	return str([unit.hp, unit.statuses, unit.mods, unit.mana, unit.attack, unit.block, unit.cell, unit.stun_ticks, unit.team])


func _test_every_card() -> void:
	var cards: Array[CardData] = []
	for data: CardData in t.lib.cards.values() + t.lib.classes[&"warrior"].skill_pool + t.lib.classes[&"mage"].skill_pool:
		if data.is_castable() and not data.shelved and Effect.any_picks_enemy(data.effects):
			cards.append(data)
	t.check(cards.size() > 25, "cards that hit one enemy: %d" % cards.size())
	for data in cards:
		for i in 3:
			var sim: BattleSim = t._sim([t._hero("aegis_01", Vector2i(3, 6))], "imp_legion")
			sim.start()
			var foes := _calm(sim)
			var card := CardInstance.new(data)
			t.check(data.is_aimed() or sim.card_picks(card).has(foes[i]), "%s waits for a click on an enemy" % data.id)
			t.check(not data.is_aimed() or sim.aim_targets(card, Vector2(foes[i].cell), foes[i]).has(foes[i]), "%s shows who it hits" % data.id)
			var preview := DamagePreview.card(sim, card, Vector2(foes[i].cell) if data.is_aimed() else BattleSim.NO_AIM, foes[i])
			foes[i].stun_ticks = 0 # A stunned enemy can't be stunned again.
			var before := _state(foes[i])
			sim.play_spell(card, foes[i])
			t.check(_state(foes[i]) != before, "%s hits the clicked enemy %d" % [data.id, i])
			t.check(preview.is_empty() or preview.has(foes[i].id), "%s previews the clicked enemy %d" % [data.id, i])
			t.check(sim._chosen == null, "the click is forgotten afterwards")


func _test_fusion_and_gear() -> void:
	for id in FusionRules.PICKS.filter(func(i: StringName) -> bool: return t.lib.units.has(i)):
		for i in 3:
			var hero := CardInstance.new(t.card(String(id)), 2)
			hero.part = t.card("cryo_frame")
			hero.origin = CardInstance.Origin.HYBRID
			var sim: BattleSim = t._sim([{"card": hero, "cell": Vector2i(3, 6)}], "imp_legion")
			var foes := _calm(sim)
			var unit := sim.units[0]
			unit.stun_ticks = 0
			foes[i].stun_ticks = 0
			t.check(sim.skill_picks(unit).has(foes[i]), "%s waits for a click on an enemy" % id)
			sim._chosen = foes[i]
			sim.cast_hero_skill(unit, unit.hero_skills[0])
			sim._chosen = null
			var frozen: bool = foes[i].stun_ticks > 0 and id == &"frostfern"
			for tick in 15: # Titan Relay lands later.
				t.step(sim)
			t.check(foes[i].hp < HIGH_HP or frozen, "%s hits the clicked enemy %d" % [id, i])
	# A gear skill goes along with a skill that has no area.
	for i in 3:
		var hero := CardInstance.new(t.card("aegis_01"), 2)
		hero.items.append(CardInstance.new(t.card("frost_shard")))
		var sim: BattleSim = t._sim([{"card": hero, "cell": Vector2i(3, 6)}], "imp_legion")
		sim.hold_skills = true
		sim.start()
		var foes := _calm(sim)
		var unit := sim.units[0]
		unit.stun_ticks = 0
		unit.hero_skills[0]["index"] = 2
		unit.next_skill = 0
		t._fill(sim, unit)
		t.check(sim.skill_aim(unit).is_empty() and sim.skill_picks(unit).has(foes[i]), "a gear skill waits for a click")
		t.check(t.cast_skill(sim, unit, BattleSim.NO_AIM, foes[i]) and foes[i].hp < HIGH_HP, "a gear skill hits the clicked enemy %d" % i)
		t.check(sim.command_log[-1]["focus"] == foes[i].id, "the log knows the click")


## Mages and Rangers help the weakest hero, or the one that is clicked.
func _test_support() -> void:
	var found: CardData = null
	for entry: CardData in t._class_heroes():
		if found == null and entry.unit.unit_class == UnitData.UnitClass.MAGE:
			found = entry
	var sim: BattleSim = t._sim([{"card": CardInstance.new(found, 2), "cell": Vector2i(3, 7)}, t._hero("aegis_01", Vector2i(2, 7)),
		t._hero("briarwyn", Vector2i(4, 7))], "imp_legion")
	sim.hold_skills = true
	sim.start()
	_calm(sim)
	var mage := sim.units[0]
	mage.stun_ticks = 0
	mage.hero_skills[0]["index"] = 4
	mage.next_skill = 0
	sim.units[1].hp = 100
	t._fill(sim, mage)
	sim.units[1].block = 0
	sim.units[2].block = 0
	var picks := sim.skill_picks(mage)
	t.check(picks.has(sim.units[1]) and picks.has(sim.units[2]) and not picks.any(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY),
		"a shield waits for a click on a hero")
	t.check(t.cast_skill(sim, mage, BattleSim.NO_AIM, sim.units[2]) and sim.units[2].block > 0 and sim.units[1].block == 0,
		"the clicked hero gets it, not the weakest")


## The skill of a broken combo goes to the clicked enemy too.
func _test_break() -> void:
	var pair: SkillComboData = null
	for entry: SkillComboData in BattleSim.combos:
		if pair == null and Effect.any_picks_enemy(entry.effects):
			pair = entry
	var sim: BattleSim = t._sim([], "imp_legion")
	sim.start()
	var foes := _calm(sim)
	sim._chosen = foes[2]
	sim._cast_pair(pair, &"break")
	t.check(foes[2].hp < HIGH_HP and foes[0].hp == HIGH_HP and foes[1].hp == HIGH_HP and sim._chosen == foes[2],
		"%s hits the clicked enemy" % pair.id)


## Puts a unit and its picture on a cell.
func _put(unit: BattleUnit, cell: Vector2i) -> Vector2:
	unit.cell = cell
	var token = _screen._tokens[unit.id]
	token.cell = cell
	token.position = _screen._board.token_position(token, cell)
	return token.position + token.size * Vector2(0.5, 0.45)


func _click(at: Vector2) -> void:
	_screen._input(t._motion(at))
	_screen._input(t._button(at, true))
	_screen._input(t._button(at, false))


func _test_screen() -> void:
	_screen = await t._battle_screen(0, {Vector2i(3, 5): CardInstance.new(t.card("aegis_01"))})
	_screen._start_fight()
	_screen.set_process(false)
	var sim: BattleSim = _screen.sim
	for unit in sim.units:
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
	var foes := sim.living(BattleSim.Team.ENEMY)
	var hero := sim.units[0]
	t.check(foes.size() >= 2, "two enemies")
	var near := _put(foes[0], Vector2i(4, 4))
	var far := _put(foes[1], Vector2i(2, 3))
	for i in range(2, foes.size()): # Out of the way.
		_put(foes[i], Vector2i(i - 2, 0))
	var body := _put(hero, Vector2i(3, 4)) # Right in front of foes[1].
	_screen._board.move_child(_screen._tokens[hero.id], -1)
	var aim = _screen._aim
	_screen.energy = 20
	var hidden: Vector2 = (body + far) / 2.0
	t.check(_screen._tokens[hero.id].covers(hidden) and _screen._tokens[foes[1].id].covers(hidden), "the hero stands over the enemy")
	for id: String in ["fire_strike", "water_strike", "cinder_slash", "shadow_fang", "fireball"]:
		for pair: Array in [[hidden, foes[1]], [near, foes[0]]]:
			var card := CardInstance.new(t.card(id))
			_screen.hand.assign([card])
			_screen._refresh_hand()
			_screen._on_card_clicked(card)
			t.check(aim.card == card, "%s waits for a click" % id)
			_screen._input(t._motion(pair[0]))
			t.check(aim.focus() == pair[1] and _screen._aim.hint() != "", "%s points at the clicked enemy" % id)
			var hp: int = pair[1].hp
			_click(pair[0])
			t.check(aim.card == null and pair[1].hp < hp, "%s hits the clicked enemy" % id)
			_screen._play._apply_events(sim.take_events())
			_screen._fx_hold = false # The show of a broken combo is not waited for.
	# Next to everyone: the nearest enemy, a click never fizzles.
	var strike := CardInstance.new(t.card("fire_strike"))
	_screen.hand.assign([strike])
	_screen._refresh_hand()
	_screen._on_card_clicked(strike)
	_screen._input(t._motion(t._center(_screen, Vector2i(6, 4))))
	t.check(aim.focus() == foes[0], "beside the enemies the nearest one is meant")
	t._right_click(_screen)
	t.check(aim.card == null and _screen.hand.size() == 1, "right click keeps the card")
	# The skill card of a hero.
	hero.hero_skills[0]["index"] = 0
	hero.next_skill = 0
	t._fill(sim, hero)
	_screen._play._apply_events(sim.take_events())
	_screen.play_skill(hero)
	var before := foes[1].hp
	_click(hidden)
	sim._queue_ready = 0
	sim._release_queued() # It hits when the turn runs.
	t.check(foes[1].hp < before and not sim.is_holding(hero), "a hero skill hits the clicked enemy")
	_screen.free()
	t.root.get_node("RunState").deck.clear()
