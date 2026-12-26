extends RefCounted
## Davy's notes on the battle field: charge blocks, statuses as icons on the You bar, zone
## names only while a hero moves, and the hover outline. Part of tests/run_tests.gd. UI scripts need the autoloads, so they are loaded here.

var t ## The test run: check(), card() and the battle screen helpers.
var _screen: Control


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var recipes: bool = t.lib.rules.recipes_enabled
	t.lib.rules.recipes_enabled = true
	_test_charge_blocks()
	await _test_token_bars()
	await _test_you_statuses()
	await _test_zone_names()
	await _test_hover()
	t.lib.rules.recipes_enabled = recipes


func _heroes(count: int) -> Dictionary:
	var board := {}
	for i in count:
		board[Vector2i(i, 6)] = CardInstance.new(t.card("aegis_01"), 1 + i % 3)
	return board


func _prepare(count: int) -> void:
	_screen = await t._battle_screen(0, _heroes(count), 6)
	_screen.set_process(false)


func _fight(count: int) -> void:
	await _prepare(count)
	_screen._start_fight()
	for unit: BattleUnit in _screen.sim.units:
		unit.max_hp = 100000
		unit.hp = 100000


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _test_charge_blocks() -> void:
	var bar = load("res://scripts/ui/charge_blocks.gd").new()
	bar.set_charge(4, 0.25)
	t.check(bar.block_fill(0) == 1.0 and bar.block_fill(1) == 0.0 and not bar.moving(), "a new bar shows at once and stands still")
	bar.set_charge(4, 0.5)
	bar.advance(0.1)
	t.check(bar.moving() and bar.block_fill(1) > 0.0 and bar.block_fill(1) < 1.0, "a block fills smoothly")
	bar.advance(1.0)
	t.check(bar.block_fill(1) == 1.0 and bar.flashing(1) and not bar.flashing(0), "a block that gets full pops")
	bar.advance(1.0)
	t.check(not bar.moving() and not bar.is_processing(), "and then nothing runs")
	bar.set_charge(4, 1.0)
	bar.advance(2.0)
	bar.advance(2.0)
	t.check(bar.is_full() and bar.moving(), "the shine keeps running over a full bar")
	bar.set_charge(4, 0.0)
	t.check(bar.shown == 0.0 and not bar.moving(), "a cast empties it at once")
	bar.free()


func _test_token_bars() -> void:
	await _fight(2)
	var token = _screen._tokens[_screen.sim.units[0].id]
	token.set_mana(10, 40)
	var charge: Control = token.find_child("Charge", true, false)
	t.check(charge.visible and charge.size.y >= 9.0 and charge.size.y <= 10.0, "the charge blocks are chunky")
	var hud: Rect2 = token.hud_rect()
	t.check(hud.encloses(Rect2(charge.get_global_rect())), "the bars' area holds the blocks")
	var view = _screen._board.get_script()
	var near := Rect2(hud.position + Vector2(10, 0), hud.size)
	var lifts: PackedFloat32Array = view.stack_huds([hud, near] as Array[Rect2])
	t.check(not Rect2(near.position - Vector2(0, lifts[1]), near.size).intersects(hud), "neighbours are lifted clear")
	_close()


func _test_you_statuses() -> void:
	await _fight(1)
	var bar = _screen._you_bar
	var you: BattleUnit = _screen.sim.commander
	you.max_hp = 140
	you.hp = 140
	you.block = 3
	you.statuses = {BattleUnit.Status.THORNS: 15}
	_screen._refresh_from_commander()
	var chips: Control = bar.find_child("Statuses", true, false)
	var words := func() -> String:
		return " ".join(bar.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	t.check(not words.call().contains("Block") and not words.call().contains("Thorns"), "no status words: %s" % words.call())
	t.check(chips.get_child_count() >= 1 and chips.get_child(0).tooltip_text == "Thorns 15", "an icon and a number each, the name in the tooltip")
	var all := {}
	for status: int in BattleUnit.STATUS_NAMES:
		all[status] = 120
	bar.show_hp(100, 100, 3, all)
	var inside := chips.get_children().all(func(c: Control) -> bool:
		return c.get_global_rect().end.x <= 345.0) # On the plate.
	var more: Control = chips.get_node_or_null("More")
	t.check(inside and more != null and more.tooltip_text.split("\n").size() == all.size() - (chips.get_child_count() - 1),
			"many statuses end in +n, nothing is cut off")
	_close()


func _test_zone_names() -> void:
	await _prepare(1)
	var board = _screen._board
	var tags: Array = board.find_children("Zone*", "Label", false, false)
	var shown := func() -> bool: return board.show_zones and tags.all(func(l: Label) -> bool: return l.visible)
	var hidden := func() -> bool: return not board.show_zones and tags.all(func(l: Label) -> bool: return not l.visible)
	t.check(tags.size() == 3 and hidden.call(), "no zone names with nothing carried")
	var hero: CardInstance = t.root.get_node("RunState").board.values()[0]
	_screen._prep._update_spots({"card": hero}, Vector2.ZERO)
	t.check(shown.call(), "they show while a hero from the bench is carried")
	_screen._prep._update_spots({"hero_cell": Vector2i(0, 6)}, Vector2.ZERO)
	t.check(shown.call(), "and while one is moved on the field")
	_screen._prep._update_spots({"card": CardInstance.new(t._plain_gear(1, 1))}, Vector2.ZERO)
	t.check(hidden.call(), "not for gear")
	_screen._prep._update_spots({"card": hero}, Vector2.ZERO)
	_screen._start_fight()
	t.check(hidden.call(), "never in the fight")
	_close()


func _test_hover() -> void:
	await _fight(2)
	var sim: BattleSim = _screen.sim
	var hero: BattleUnit = sim.units[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var token: Control = _screen._tokens[hero.id]
	var cell: Control = _screen._board._cells[hero.cell]
	var target: Dictionary = _screen._look.hover_target(cell)
	t.check(target.get("token") == token and _screen._look.hover_target(token).get("token") == token, "the cell and the body name the unit a click opens")
	_screen._look.light(target)
	t.check(token.is_hovered() and _screen._panels.allies.tile_of(hero.id).is_hovered(), "token and hero tile light up together")
	_screen._look.light(_screen._look.hover_target(_screen._tokens[foe.id]))
	t.check(_screen._tokens[foe.id].is_hovered() and not token.is_hovered() and not _screen._panels.allies.tile_of(hero.id).is_hovered(),
			"one unit at a time")
	_screen._look.light(_screen._look.hover_target(_screen._portrait))
	t.check(_screen._you_bar.is_hovered() and _screen._portrait.is_hovered() and not _screen._tokens[foe.id].is_hovered(),
			"You's figure and bar")
	t.check(_screen._look.hover_target(_screen._turn).is_empty() and _screen._look.hover_target(null).is_empty(), "nothing under a panel")
	_screen._look.light({})
	t.check(not _screen._you_bar.is_hovered(), "and it goes out")
	_screen._fx_hold = true
	t.check(_screen._look.hover_target(_screen._tokens[foe.id]).is_empty(), "no light when a click does nothing")
	_screen._fx_hold = false
	t.check(_screen._look.hover_target(_screen._panels.allies.tile_of(hero.id)).get("unit") == hero, "a hero tile opens its hero")
	_close()
	await _prepare(2)
	var placed: Control = _screen._board.token_on(Vector2i(0, 6))
	t.check(_screen._look.hover_target(placed).get("token") == placed, "also in the preparation")
	_close()
