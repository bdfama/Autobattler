extends RefCounted
## The column left of the field: your heroes over the enemies (AllyList, AllyTile). Part of
## tests/run_tests.gd; UI scripts need the autoloads, so they are loaded, not named by class.

var t
var _screen: Control


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	await _test_column()
	await _test_skill_and_loss()
	await _test_targets()
	await _test_crowd()


func _open(count: int) -> void:
	var board := {}
	for i in count:
		board[Vector2i(i, 6)] = CardInstance.new(t.card("aegis_01"), 2)
	_screen = await t._battle_screen(0, board, 6)
	_screen.set_process(false)
	_screen._start_fight()
	_screen._process(0.05)


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _sync() -> void:
	_screen._after_events()
	_screen._process(0.05)


func _test_column() -> void:
	await _open(3)
	var allies: Control = _screen._panels.allies
	var foes: Control = _screen._foe_list
	var sim: BattleSim = _screen.sim
	var heroes := sim.living(BattleSim.Team.PLAYER)
	t.check(allies.visible and allies.tiles().size() == heroes.size() and allies.tiles()[0].unit == heroes[0], "one tile per hero")
	t.check(allies.get_global_rect().end.y < foes.get_global_rect().position.y, "over the enemies, with a gap")
	t.check(foes.get_global_rect().end.y <= 508.0 and allies.get_global_rect().position.y >= 154.0, "between the Mult and the plate")
	var tile: Control = allies.tiles()[0]
	t.check(tile.hp == heroes[0].hp and tile.max_hp == heroes[0].max_hp and tile.time_text() != "", "with HP and its SKILL")
	tile.clicked.emit()
	_screen._process(0.05)
	var details: Control = _screen._team.details
	t.check(details.shown() == &"hero" and tile.selected and allies.visible, "a click opens the details, the column stays")
	details.close()
	_close()


func _test_skill_and_loss() -> void:
	await _open(1)
	var sim: BattleSim = _screen.sim
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var allies: Control = _screen._panels.allies
	sim.gain_mana(hero, 1000)
	_screen._play._apply_events(sim.take_events())
	_screen._refresh_hand()
	_sync()
	var tile: Control = allies.tile_of(hero.id)
	t.check(tile.in_hand and tile.time_text() == "In hand", "a full SKILL is in the hand")
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.data.hunt == 0)[0]
	sim.marks.marked.clear()
	hero.cell = Vector2i(1, 4)
	hero.block = 0
	hero.shield = 0
	foe.cell = Vector2i(1, 3)
	for other: BattleUnit in sim.living(BattleSim.Team.ENEMY):
		other.stun_ticks = 0 if other == foe else sim.turn_ticks()
	_screen._look._show_intents()
	_screen._process(0.05)
	t.check(tile.loss > 0 and not tile.falls, "it shows what this turn takes")
	hero.hp = 1
	_screen._tokens[hero.id].set_hp(1, hero.max_hp)
	_screen._look._show_intents()
	_screen._process(0.05)
	t.check(tile.falls and tile.hp == 1, "or that the hero falls")
	_close()


## A card held over a hero tile, then let go there.
func _test_targets() -> void:
	await _open(2)
	var sim: BattleSim = _screen.sim
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[1]
	hero.hp = 10
	_screen._tokens[hero.id].set_hp(10, hero.max_hp)
	_screen.hand.clear()
	_screen.energy = 10
	_screen.hand.append(CardInstance.new(t.card("genesis_flood")))
	_screen.hand.append(CardInstance.new(t.card("fireball")))
	_screen._refresh_hand()
	var aim = _screen._aim
	var allies: Control = _screen._panels.allies
	var tile: Control = allies.tile_of(hero.id)
	var at := tile.get_global_rect().get_center()
	aim.start(_screen.hand[1], false)
	_screen._process(0.05)
	t.check(tile.aim_state == -1, "an attack dims the hero tiles")
	aim.handle(t._button(at, true))
	aim.handle(t._button(at, false))
	t.check(aim.active() and _screen.hand.size() == 2, "and a click there casts nothing")
	aim.cancel()
	aim.start(_screen.hand[0], false)
	aim.handle(t._motion(at))
	_screen._process(0.05)
	t.check(tile.valid and aim.tile_valid(hero) and (aim.focus() == hero or aim.aim_spot() == Vector2(hero.cell)),
		"a heal held over the tile aims at the hero")
	aim.handle(t._button(at, true))
	aim.handle(t._button(at, false))
	t.check(not aim.active() and _screen.hand.size() == 1 and hero.hp > 10, "and a click there casts on the hero")
	_screen._process(0.05)
	t.check(tile.aim_state == 0, "nothing marked afterwards")
	_close()


## Many of both: every tile is there and inside the column.
func _test_crowd() -> void:
	await _open(6)
	var sim: BattleSim = _screen.sim
	var call := CallEffect.new()
	call.unit = sim.living(BattleSim.Team.ENEMY)[0].data
	call.count = 5
	call.most = 5
	CallRules.call_up(sim, sim.living(BattleSim.Team.ENEMY)[0], call)
	_screen._play._apply_events(sim.take_events())
	_sync()
	var allies: Control = _screen._panels.allies
	t.check(allies.tiles().size() == sim.living(BattleSim.Team.PLAYER).size(), "every hero")
	t.check(_screen._foe_list.tiles().size() == sim.living(BattleSim.Team.ENEMY).size(), "every enemy")
	var low: float = _screen._foe_list.tiles().back().get_global_rect().end.y
	t.check(low <= 508.0 and allies.tiles()[0].size.y >= 16.0, "all inside the column: %s" % low)
	_close()
