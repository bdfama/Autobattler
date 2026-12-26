extends RefCounted
## Board layouts, floor spots, the map screen and the choice of Player. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


## The world screen: the four fights side by side, the played heroes, give up and fight.
func test_map_screen() -> void:
	await t.process_frame
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	t.starters(run)
	var screen: Control = load("res://scenes/screens/map.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	var board_before: Dictionary = run.board.duplicate()
	run.board.clear()
	screen._update_team()
	t.check(screen._team.get_child_count() == 0, "without a played hero the map shows no portraits")
	if not run.heroes().is_empty():
		run.board[Vector2i(3, 6)] = run.heroes()[0]
		screen._update_team()
		t.check(screen._team.get_child_count() == 1, "only the played hero is on the map")
		var played: CardInstance = run.heroes()[0]
		var fallen := CardInstance.new(played.data)
		played.wound = 0.25
		fallen.wound = 0.5
		run.deck.append(fallen)
		screen._update_team()
		var frames: Array = screen._team.get_children()
		t.check(frames.size() == 2 and frames[0].size == frames[1].size, "a wounded hero on the bench shows too, in the same size")
		var hp: Vector2i = load("res://scripts/ui/place_choice.gd").health(played)
		var bar: ProgressBar = frames[0].find_child("HpBar", true, false)
		t.check(hp.x < hp.y and bar.value == hp.x and bar.max_value == hp.y, "the map shows the HP of a hero")
		run.deck.erase(fallen)
		played.wound = 0.0
	run.board = board_before
	screen._update_team()
	for file in DirAccess.get_files_at("res://data/cards/skills"):
		t.check(load("res://data/cards/skills/" + file.trim_suffix(".remap")).art != null, "%s has its own picture" % file)
	t.check(t._press(screen, "GiveUp"), "the flag can be pressed")
	var popup := screen.find_child("ConfirmGiveUp", true, false)
	t.check(popup != null and run.active, "giving up asks first")
	t.check(t._press(popup, "Cancel") and popup.is_queued_for_deletion() and run.active, "keep playing closes the question")
	var first: int = run.available_nodes()[0]
	t.check(t._press(screen, "Fight") and run.current_node == first, "Fight enters the next fight")
	screen.free()


## The Team screen on the map: four tabs that show everything you own and keep gear movable.
## Rewards are the shop's tiles: a click shows one up close, Take gives it.
func test_loose_icons() -> void:
	for folder: String in ["res://art/cards/spells/", "res://art/skills/", "res://art/relics/set/"]:
		var solid: PackedStringArray = []
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".png"):
				var picture := (load(folder + file) as Texture2D).get_image()
				if picture.get_width() != picture.get_height() or not _has_clear_corner(picture):
					solid.append(file)
		t.check(solid.is_empty(), "square icons without a background in %s: %s" % [folder, ", ".join(solid)])
	var view: GDScript = load("res://scripts/ui/portrait_view.gd")
	for card: CardData in t.lib.cards.values():
		if card.kind != CardData.Kind.HERO or UnitSprite.portrait_of(card.unit.art) == null:
			continue
		for area: Vector2 in [Vector2(50, 50), Vector2(340, 532)]:
			var rect: Rect2 = view.hero_rect(UnitSprite.portrait_of(card.unit.art), area)
			var shown: Control = view.create(card.unit, area)
			t.check(rect.position.x < area.x / 2.0 and shown.get_node("Hero").position.y + shown.get_node("Hero").size.y >= area.y - 1.0,
				"%s stands on the bottom edge" % card.id)
			shown.free()
	t.check(view.back_of(t.lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)[0].unit,
		CardInstance.Origin.MECH, false).resource_path.ends_with("mech.png"), "a Mech hero stands in the machine hall")


func _has_clear_corner(picture: Image) -> bool:
	var last := picture.get_size() - Vector2i.ONE
	return [Vector2i.ZERO, Vector2i(last.x, 0), Vector2i(0, last.y), last].any(func(at: Vector2i) -> bool:
		return picture.get_pixelv(at).a < 0.1)


func test_player_selection() -> void:
	var saves := t.root.get_node("/root/SaveManager")
	var last: String = saves.last_class
	var classes: Array = t.root.get_node("/root/CardDB").all_classes()
	saves.last_class = String(classes[1].id)
	var screen: Control = load("res://scenes/screens/class_select.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	t.check(screen.selected == 1, "the last played player stands in the light")
	for i in [0, 1]:
		t._press(screen, "Player_%s" % classes[i].id)
		await t.process_frame
		await t.process_frame
		await t.create_timer(0.8).timeout # The halves slide.
		t.check(screen.selected == i and (screen.find_child("Name", true, false) as Label).text == classes[i].player_name,
			"clicking %s chooses it" % classes[i].id)
		t.check(screen._halves[i].lit and not screen._halves[1 - i].lit, "only the chosen player is lit")
		var info: Control = screen.find_child("Info", true, false)
		t.check((info.find_child("Kind", true, false) as Label).text == classes[i].display_name, "%s shows its class" % classes[i].id)
		var shown := 0
		for stat: Node in info.find_child("Deck", true, false).get_children():
			shown += (stat.find_child("Value", true, false) as Label).text.to_int()
		t.check(shown == saves.get_deck(classes[i]).size(), "every card of the deck is counted: %d" % shown)
		# Both names, the numbers and HaloWisp's box are on screen and clear of each other.
		var parts: Array[Control] = []
		for part: String in ["Name", "Numbers", "Deck", "Skills", "Description", "Play", "Back", "Speech", "Wisp"]:
			parts.append(screen.find_child(part, true, false))
		parts.append(screen.find_child("Other", true, false).get_child(0))
		for a in parts.size():
			var rect := parts[a].get_global_rect()
			t.check(Rect2(0, 0, 1280, 720).encloses(rect), "%s of %s is on screen: %s" % [parts[a].name, classes[i].id, rect])
			for b in range(a + 1, parts.size()):
				t.check(not rect.intersects(parts[b].get_global_rect()), "%s: %s and %s do not overlap" % [classes[i].id, parts[a].name, parts[b].name])
		var words: Label = screen.find_child("Words", true, false)
		for line: String in PlayerSelectLines.OF[classes[i].id] + PlayerSelectLines.LOCKED:
			words.text = line
			t.check(words.get_line_count() * words.get_line_height() <= words.size.y, "the line fits the box: %s" % line)
		var last_line := PlayerSelectLines.LOCKED[0]
		t.check(PlayerSelectLines.pick(classes[i].id, true, last_line) != last_line, "never the same line twice in a row")
		t._check_on_screen(screen, "player selection")
	t.press_key(KEY_LEFT)
	t.check(screen.selected == 0, "left chooses the left player")
	t.press_key(KEY_RIGHT)
	t.check(screen.selected == 1, "right chooses the right player")
	screen.free()
	saves.last_class = last


## Every world has Lightning fights, on its own island and with its own music.
func test_lightning_encounters() -> void:
	var kinds := {}
	for e: EncounterData in t.lib.encounters.values():
		if e.main_element() != CardData.Element.LIGHTNING:
			continue
		kinds[[e.kind, e.min_act]] = true
		for slot in e.enemies:
			var dir := "res://art/units/%s/" % slot.unit.id
			for file: String in ["south", "south-west", "walk", "attack", "cast"]:
				t.check(ResourceLoader.exists(dir + file + ".png"), "%s has %s art" % [slot.unit.id, file])
		var sim := t._layout_sim(BoardLayout.for_fight(e.min_act, 1, e.main_element()), [t._hero("ember_knight", Vector2i(3, 5))],
			String(e.id), 1, e.min_act)
		sim.run_to_end()
		t.check(sim.finished, "%s ends" % e.id)
	for wanted: Array in [[EncounterData.Kind.NORMAL, 1], [EncounterData.Kind.NORMAL, 2], [EncounterData.Kind.NORMAL, 3],
			[EncounterData.Kind.ELITE, 1], [EncounterData.Kind.ELITE, 2]]:
		t.check(kinds.has(wanted), "a Lightning fight of kind %d from world %d" % wanted)


## Every final boss has its own arena in every world, with its own sky, map picture and life in it.
func test_boss_arenas() -> void:
	var life: GDScript = load("res://scripts/ui/arena_life.gd")
	var backdrop: GDScript = load("res://scripts/ui/battle_backdrop.gd")
	var found := 0
	for e: EncounterData in t.lib.encounters.values():
		if not e.final_boss:
			t.check(e.arena() == &"", "%s has no own arena" % e.id)
			continue
		found += 1
		for act in [1, 2, 3, 6]:
			var layout := BoardLayout.for_fight(act, 1, e.main_element(), e.arena())
			t.check(layout.id == e.id and layout.island == e.id and layout.spots.is_empty(), "%s: own arena without spots in world %d" % [e.id, act])
		t.check(life.ARENAS.has(e.id) and backdrop.OWN_SKIES.has(e.id), "%s: own sky with life in it" % e.id)
		for picture: String in ["sky_%s", "card_%s"]:
			t.check(ResourceLoader.exists("res://art/map/%s.png" % (picture % e.id)), "%s: %s" % [e.id, picture])
		for near: bool in [false, true]:
			var layer: Control = life.create(e.id, near)
			t.check(layer != null and layer.near == near, "%s: layer" % e.id)
			layer.free()
	t.check(found == life.ARENAS.size(), "an arena for every final boss")
	t.check(life.create(&"verdant", false) == null, "other islands have no such life")
	for i in life.BUTTERFLIES_NEAR:
		var sat := false
		var flew := false
		for step in 170:
			var rest: float = life.resting(i, step * 0.1)
			sat = sat or is_equal_approx(rest, 1.0)
			flew = flew or is_zero_approx(rest)
			if is_equal_approx(rest, 1.0):
				t.check(life.butterfly_at(i, step * 0.1, true).distance_to(life.FLOWERS[i]) < 1.0, "a butterfly sits on its flower")
			t.check(life.butterfly_at(i, step * 0.1, true).distance_to(life.butterfly_at(i, step * 0.1 + 0.02, true)) < 12.0, "a butterfly never jumps")
		t.check(sat and flew, "butterfly %d flies and rests" % i)
	t.check(is_zero_approx(life.hand_alpha(0.0)) and life.hand_alpha(2.0) > 0.99 and is_zero_approx(life.hand_alpha(life.HAND_SECONDS)),
		"the ghost hands fade in and out")
	for i in life.HANDS:
		t.check(load("res://scripts/ui/board_view.gd").point_to_cell(life.hand_at(i)) != Vector2i(-1, -1), "ghost hand %d comes out of the floor" % i)


## Every fight is on the battlefield of its element, under a sky that fits, in every world.
func test_element_battlefields() -> void:
	var islands := {CardData.Element.EARTH: ["verdant"], CardData.Element.FIRE: ["ember"], CardData.Element.DARK: ["spire"],
		CardData.Element.LIGHTNING: ["storm"], CardData.Element.LIGHT: ["light"], CardData.Element.WATER: ["water", "frost"]}
	var backdrop: GDScript = load("res://scripts/ui/battle_backdrop.gd")
	for e: EncounterData in t.lib.encounters.values():
		var element := e.main_element()
		t.check(islands.has(element), "%s has an element with a battlefield" % e.id)
		if e.final_boss or not islands.has(element):
			continue
		for act in [1, 2, 3, 4, 5, 6]:
			for floor_number in range(1, 5):
				var layout := BoardLayout.for_fight(act, floor_number, element, e.arena())
				var family := String(layout.island).get_slice("_", 0)
				t.check(islands[element].has(family), "%s is on %s in world %d" % [e.id, layout.id, act])
				t.check(layout.spots.size() == mini((act - 1) % 4, 2), "%s: number of debuff spots in world %d" % [layout.id, act])
				if family != "frost":
					t.check(backdrop.sky_name(layout.island, act) == family, "%s: sky of its island" % layout.id)
	var graveyard: EncounterData = t.lib.encounters[&"graveyard"]
	t.check(BoardLayout.for_fight(1, 4, graveyard.main_element()).id == &"spire_cross_1", "the Graveyard is on the Dark battlefield in world 1")
	t.check(backdrop.sky_name(&"frost", 3) == "spire", "the ice island has the sky of the world")


## HaloWisp floats around the Light sky: always in sight, never jumping, clear of the corners.
func test_light_wisp(backdrop: GDScript) -> void:
	var inside := true
	var smooth := true
	var facings := {}
	var sky := Rect2(220, 80, 840, 130)
	for i in 6000:
		var at: Vector2 = backdrop.wisp_at(i * 0.1)
		inside = inside and sky.has_point(at)
		smooth = smooth and at.distance_to(backdrop.wisp_at((i + 1) * 0.1)) < 12.0
		facings[backdrop.wisp_facing(i * 0.1)] = true
	t.check(inside, "HaloWisp stays in the sky")
	t.check(smooth, "HaloWisp floats without jumps")
	t.check(facings.has("east") and facings.has("west"), "HaloWisp faces the way it goes")


func test_board_layouts() -> void:
	for names: Array in BoardLayout.WORLDS:
		for layout_id: StringName in names:
			t.check(BoardLayout.LAYOUTS.has(layout_id), "world layout %s exists" % layout_id)
	t.check(BoardLayout.for_fight(4, 1).id == &"light" and BoardLayout.for_fight(5, 2).id == &"verdant_steps", "the Eternal cycles through the layouts")
	var lightning := CardData.Element.LIGHTNING
	t.check(BoardLayout.for_fight(1, 2, lightning).id == &"storm" and BoardLayout.for_fight(3, 1, lightning).id == &"storm_3"
		and BoardLayout.for_fight(4, 1, lightning).id == &"storm_3" and BoardLayout.for_fight(6, 1, lightning).id == &"storm_2", "Lightning fights are on the storm island in every world")
	t.check(BoardLayout.for_fight(2, 1, CardData.Element.LIGHT).id == &"light_2" and BoardLayout.for_fight(1, 1, CardData.Element.WATER).id == &"water",
		"Light and Water fights have their own island")
	test_element_battlefields()
	test_boss_arenas()
	# Loaded here: these scripts need the autoloads, which don't exist yet when this file compiles.
	var board_view: GDScript = load("res://scripts/ui/board_view.gd")
	var backdrop: GDScript = load("res://scripts/ui/battle_backdrop.gd")
	t.check(is_equal_approx(board_view.glow_alpha(0.0), board_view.GLOW_MIN)
		and is_equal_approx(board_view.glow_alpha(board_view.GLOW_SECONDS / 2.0), board_view.GLOW_MAX), "the floor lines dim and brighten")
	test_light_wisp(backdrop)
	test_lightning_encounters()
	var full := BattleSim.BOARD_WIDTH * BattleSim.BOARD_HEIGHT
	for layout_id: StringName in BoardLayout.LAYOUTS:
		var layout := BoardLayout.of(layout_id)
		t.check(layout.spots.size() <= 2,
			"%s: number of debuff spots" % layout_id)
		for cell: Vector2i in layout.spots:
			t.check(cell.y < BattleSim.PLAYER_FIRST_ROW, "%s: only debuffs, on the enemy half" % layout_id)
			t.check(layout.has_cell(cell), "%s: spot %s is on the floor" % [layout_id, cell])
		for e: EncounterData in t.lib.encounters.values():
			for s in e.enemies:
				t.check(layout.has_cell(s.cell), "%s: %s enemy at %s is on the floor" % [layout_id, e.id, s.cell])
		var reached: Array[Vector2i] = [Vector2i(3, 5)]
		var index := 0
		while index < reached.size():
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var cell := reached[index] + Vector2i(dx, dy)
					if layout.has_cell(cell) and not reached.has(cell):
						reached.append(cell)
			index += 1
		t.check(reached.size() == full - layout.gone.size(), "%s: the floor is one piece" % layout_id)

		var off := 0
		# Sorted as text: StringNames sort by when they were first used, so other tests would change the fights.
		var encounters: Array = t.lib.encounters.keys().map(func(id: StringName) -> String: return String(id))
		encounters.sort()
		for seed_value in 12:
			# The corner heroes stand on a missing cell in the cut-off layouts.
			var sim := t._layout_sim(layout, [t._hero("ember_knight", Vector2i(0, 9)), t._hero("grove_warden", Vector2i(6, 9)),
				t._hero("ember_knight", Vector2i(3, 5)), t._hero("grove_warden", Vector2i(2, 7))],
				String(encounters[seed_value % encounters.size()]), seed_value, 3)
			sim.start()
			var cells: Dictionary = {}
			for unit in sim.units:
				cells[unit.cell] = true
			t.check(cells.size() == sim.units.size(), "%s: everyone starts on an own cell" % layout_id)
			while not sim.finished:
				t.step(sim)
				for unit in sim.units:
					off += int(unit.is_alive() and not layout.has_cell(unit.cell))
		t.check(off == 0, "%s: no unit ever stands on a missing cell (%d)" % [layout_id, off])

	# A wall with one hole at the side: walking straight at the foe ends against it.
	var wall := BoardLayout.plain()
	for x in range(0, 6):
		wall.gone[Vector2i(x, 5)] = true
		wall.gone[Vector2i(x, 6)] = true
	var sim := t._layout_sim(wall, [t._hero("ember_knight", Vector2i(0, 7))], "slimes")
	sim.start()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	for enemy in sim.living(BattleSim.Team.ENEMY):
		enemy.stun_ticks = 100000
		if enemy != foe:
			enemy.hp = 0
	foe.cell = Vector2i(0, 4)
	for i in 300:
		if sim.cells_apart(hero.cell, foe.cell) <= hero.attack_range:
			break
		t.step(sim)
	t.check(sim.cells_apart(hero.cell, foe.cell) <= hero.attack_range, "a melee hero walks around a gap to its foe")


func test_floor_spots() -> void:
	var heroes := func() -> Array: return [t._hero("ember_knight", Vector2i(3, 5)), t._hero("grove_warden", Vector2i(2, 8))]
	var a := t._layout_sim(null, heroes.call(), "slimes", 5, 2)
	var b := t._layout_sim(BoardLayout.of(&"verdant"), heroes.call(), "slimes", 5, 2)
	var log_a := a.start()
	var log_b := b.start()
	while not a.finished:
		log_a.append_array(t.step(a))
	while not b.finished:
		log_b.append_array(t.step(b))
	t.check(str(log_a) == str(log_b) and a.rng.state == b.rng.state, "a plain layout changes nothing")

	var layout := BoardLayout.plain()
	layout.spots = {Vector2i(3, 9): BoardLayout.Spot.MIRE, Vector2i(4, 9): BoardLayout.Spot.EMBER}
	var sim := t._layout_sim(layout, [t._hero("ember_knight", Vector2i(6, 9))], "slimes")
	sim.start()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	hero.max_hp = 1000
	hero.hp = 520
	sim.take_events()
	sim.place_unit(hero, Vector2i(4, 9))
	sim._tick_spot(hero)
	t.check(hero.hp == 520 - int(round(1000 * t.lib.rules.spot_ember_percent / 100.0)), "Ember burns once per turn")
	hero.hp = 1
	sim._tick_spot(hero)
	t.check(not hero.is_alive(), "Ember can kill")
	hero.hp = 500
	sim.take_events()
	sim.place_unit(hero, Vector2i(6, 9))
	t.check(sim.take_events().any(func(e: Dictionary) -> bool: return e["type"] == "spot" and not e["on"]), "stepping off is reported")
	var interval := sim._attack_interval(hero)
	sim.place_unit(hero, Vector2i(3, 9))
	t.check(is_equal_approx(sim.turn_ticks() / sim._attack_interval(hero), sim.turn_ticks() / interval - 0.5), "Mire: slower attacks")
	t.check(sim.spot_of(sim.commander) == -1, "You stand on no spot")
	var enemy: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	enemy.cell = Vector2i(4, 9)
	t.check(sim.spot_of(enemy) == BoardLayout.Spot.EMBER, "a debuff spot works on enemies too")
