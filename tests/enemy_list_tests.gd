extends RefCounted
## The enemy list left of the field and the DetailsPanel right of it. Part of
## tests/run_tests.gd; UI scripts are loaded, not named by class.

var t
var _screen: Control


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	await _test_list()
	await _test_targets()
	_test_heights()
	await _test_crowd()


func _open(fight: bool) -> void:
	_screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	_screen._prep.open_place()
	if fight:
		_screen._start_fight()
	_screen.set_process(false)
	_screen._process(0.05)


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _test_list() -> void:
	await _open(false)
	var list: Control = _screen._foe_list
	t.check(list.visible and not list.tiles().is_empty(), "the enemies are listed while placing")
	list.tiles()[0].clicked.emit()
	var details: Control = _screen._team.details
	t.check(details.shown() == &"enemy", "a click opens its details")
	var box := details.get_global_rect()
	t.check(box == Rect2(934, 54, 340, 356), "right of the field: %s" % box)
	_screen._look.close_enemy()
	_screen._start_fight()
	_screen._process(0.05)
	var sim: BattleSim = _screen.sim
	var foes := sim.living(BattleSim.Team.ENEMY)
	t.check(list.tiles().size() == foes.size() and list.tiles()[0].unit == foes[0], "one tile each, in order")
	var area: Rect2 = list.get_global_rect()
	for tile: Control in list.tiles():
		t.check(area.grow(1).encloses(tile.get_global_rect()) and tile.get_global_rect().end.y <= 528.0, "clear of the plate")
		t.check(not tile.get_global_rect().intersects(_screen._panels.allies.get_global_rect()), "under your heroes")
	var tile: Control = list.tiles()[0]
	t.check(tile.hp == foes[0].hp and tile.max_hp == foes[0].max_hp, "with its HP")
	tile.clicked.emit()
	_screen._process(0.05)
	t.check(details.enemy_id() == foes[0].id and tile.selected, "its details are open")
	details.find_child("Close", false, false).pressed.emit()
	_screen._process(0.05)
	t.check(details.shown() == &"", "and close")
	var token: Control = _screen._tokens[foes[0].id]
	token.set_hp(0, foes[0].max_hp)
	foes[0].hp = 0
	_screen._process(0.05)
	t.check(list.tile_of(foes[0].id) == null, "a dead one leaves the list")
	_close()


## A real drag of a card onto a tile.
func _test_targets() -> void:
	await _open(true)
	var sim: BattleSim = _screen.sim
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	for id: String in ["strike", "fireball"]:
		var card: CardData = t.lib.cards.get(StringName(id))
		if card == null:
			continue
		_screen.energy = 10
		_screen.hand.clear()
		var held := CardInstance.new(card)
		_screen.hand.append(held)
		_screen._refresh_hand()
		var tile: Control = _screen._foe_list.tile_of(foe.id)
		var at := tile.get_global_rect().get_center()
		_screen._aim.start(held, true)
		_screen._aim.handle(t._motion(at))
		_screen._process(0.05)
		t.check(tile.valid and tile.over and _screen._aim.focus() == foe, "%s: the tile is the target" % id)
		t.check(not tile.preview.is_empty(), "%s: with the damage on its bar" % id)
		var before := foe.hp
		_screen._aim.handle(t._button(at, false))
		t.check(not _screen._aim.active() and not _screen.hand.has(held), "%s: dropping there plays it" % id)
		for i in 200:
			if foe.hp < before:
				break
			_screen._process(0.05)
			await t.process_frame
		t.check(foe.hp < before, "%s: and it hits" % id)
	_close()


func _test_heights() -> void:
	var list: GDScript = load("res://scripts/ui/tile_list.gd")
	t.check(list.share(0, 3)["tall"] == 66.0, "full tiles for a few")
	for count: Array in [[1, 4], [3, 3], [1, 8], [7, 8], [5, 12]]:
		var layout: Dictionary = list.share(count[0], count[1])
		var high: float = list.height_of(count[0], layout) + list.height_of(count[1], layout) + 8.0
		t.check(154.0 + high <= 508.0 and layout["tall"] >= 16.0, "%s fit: %s" % [count, layout["tall"]])


## A full field (the Grave Caller calls three more): plans over the board for one enemy only, and
## the Mult, the list and the plate stay apart.
func _test_crowd() -> void:
	await _open(true)
	var sim: BattleSim = _screen.sim
	var call := CallEffect.new()
	call.unit = sim.living(BattleSim.Team.ENEMY)[0].data
	call.count = 5
	call.most = 5
	CallRules.call_up(sim, sim.living(BattleSim.Team.ENEMY)[0], call)
	_screen._play._apply_events(sim.take_events())
	_screen._process(0.05)
	var foes := sim.living(BattleSim.Team.ENEMY)
	t.check(foes.size() > 5 and _screen._foe_list.tiles().size() == foes.size(), "a crowd: %d" % foes.size())
	var list := Rect2()
	for tile: Control in _screen._foe_list.tiles():
		list = tile.get_global_rect() if list.size == Vector2.ZERO else list.merge(tile.get_global_rect())
	t.check(not list.intersects(_screen._mult_view.get_global_rect()) and not list.intersects(_screen._plate.get_global_rect()),
		"Mult, list and plate stay apart: %s" % list)
	var tags := func() -> int:
		return foes.filter(func(u: BattleUnit) -> bool:
			var tag: Control = _screen._tokens[u.id].find_child("Intent", true, false)
			return tag != null and tag.visible).size()
	_screen._focus_foe = ""
	_screen._look._show_intents()
	t.check(tags.call() == 0, "no plans over a crowd")
	_screen._focus_foe = foes[0].id
	_screen._look._show_intents()
	t.check(tags.call() <= 1 and _screen._danger.only == foes[0].id, "only the pointed enemy shows its plan")
	_close()
