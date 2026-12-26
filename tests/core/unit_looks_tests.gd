extends RefCounted
## Board geometry, unit art, health bars and UI style. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_board_geometry() -> void:
	var view: GDScript = load("res://scripts/ui/board_view.gd")
	var none := Vector2i(-1, -1)
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var center: Vector2 = view.cell_center(Vector2i(x, y))
			var half: Vector2 = view.CELL_SIZE / 2.0
			for offset: Vector2 in [Vector2.ZERO, Vector2(half.x - 5, 0), Vector2(5 - half.x, 0), Vector2(0, half.y - 3), Vector2(0, 3 - half.y)]:
				t.check(view.point_to_cell(center + offset) == Vector2i(x, y), "point %s of cell %d,%d maps back" % [offset, x, y])
	# The floor is in the middle of the screen, below the header; a 7x10 diamond.
	var top: Vector2 = view.cell_top(Vector2i.ZERO)
	var right: Vector2 = view.cell_top(Vector2i(7, 0))
	var bottom: Vector2 = view.cell_top(Vector2i(7, 10))
	var left: Vector2 = view.cell_top(Vector2i(0, 10))
	t.check(is_equal_approx(left.x + right.x, view.SCREEN.x) and top.y > 150 and bottom.y < view.SCREEN.y - 100
		and right - top == Vector2(3.5, 3.5) * view.CELL_SIZE, "floor corners")
	for point: Vector2 in [top + Vector2(0, -4), right + Vector2(6, 0), bottom + Vector2(0, 6), left + Vector2(-6, 0),
			Vector2(200, 200), Vector2(1100, 600), Vector2.ZERO]:
		t.check(view.point_to_cell(point) == none, "%s is outside the floor" % point)
	for id: StringName in BoardLayout.LAYOUTS:
		var island: StringName = BoardLayout.of(id).island
		t.check(view.ISLANDS.has(island) and ResourceLoader.exists(view.ISLANDS[island]["texture"]), "island %s has art" % island)
	t.check(BoardLayout.for_fight(3, 1).id == &"spire" and BoardLayout.for_fight(3, 2).id == &"frost"
		and BoardLayout.for_fight(7, 3).id == &"spire_cross", "fights take turns between the islands of a world")


func test_unit_sprite() -> void:
	var from := Vector2i(3, 5)
	var expected := {Vector2i(1, 1): "south", Vector2i(1, 0): "south-east", Vector2i(1, -1): "east",
		Vector2i(0, -1): "north-east", Vector2i(-1, -1): "north", Vector2i(-1, 0): "north-west",
		Vector2i(-1, 1): "west", Vector2i(0, 1): "south-west", Vector2i(3, -4): "east", Vector2i(1, -5): "north-east"}
	for delta: Vector2i in expected:
		var got := UnitSprite.direction_for(from, from + delta)
		t.check(got == expected[delta], "direction of %s is %s, got %s" % [delta, expected[delta], got])

	var dir := "res://tests/fixtures/unit_art/"
	var art: Texture2D = load(dir + "south.png")
	var merged: Texture2D = load(dir + "hybrid/south.png")
	t.check(UnitSprite.look_art(art, 1, "hybrid/other") == merged, "hybrid picture of a unit that has one")
	var plain: Texture2D = load("res://art/fx/slime_idle_sheet.png")
	t.check(UnitSprite.look_art(plain, 4, "hybrid/other") == plain and UnitSprite.look_art(null, 4, "hybrid/other") == null, "hybrid picture falls back")

	# Loaded at run time: UnitToken uses UiKit, which needs the autoloads.
	var token: Control = load("res://scripts/ui/unit_token.gd").new()
	token.setup("Fixture", CardData.Element.EARTH, art, 1, false)
	token.cell = from
	var sprite: UnitSprite = token.get_child(0)
	var foot := sprite.position
	t.check(token.facing == "north-east" and sprite.picture() == load(dir + "north-east.png"), "heroes face north-east")
	token.look_at_cell(from + Vector2i(1, 1))
	t.check(token.facing == "south" and sprite.shown_texture() == art and sprite.position == foot, "the token turns in place")
	token.look_at_cell(from)
	token.look_at_cell(Vector2i(-1, -1))
	t.check(token.facing == "south", "no target keeps the facing")
	token.play_attack(from + Vector2i(1, -1), 1.0)
	t.check(sprite.animation == &"attack" and sprite.shown_texture() is AtlasTexture, "attack sheet plays")
	sprite.advance(1.0)
	t.check(sprite.animation == &"" and sprite.shown_texture() == load(dir + "east.png"), "back to the picture")
	token.play_cast(Vector2i(-1, -1), 2.0)
	token.play_attack(from + Vector2i(1, 1), 1.0)
	t.check(sprite.animation == &"cast" and token.facing == "east", "an attack does not cut off a cast")
	sprite.advance(1.0)
	token.play_walk(from + Vector2i(1, 1), 1.0)
	sprite.advance(UnitSprite.WALK_FRAME_TIME * 10.5)
	t.check(sprite.animation == &"walk" and _walk_cell(sprite) == Vector2(2, 0), "the walk loops past 8 frames")
	token.play_walk(from + Vector2i(1, -1), 1.0)
	t.check(_walk_cell(sprite) == Vector2(2, 2), "turning and walking on keep the frame")
	token.play_attack(Vector2i(-1, -1), 1.0)
	t.check(sprite.animation == &"attack", "an attack interrupts the walk")
	sprite.advance(1.0)
	t.check(sprite.animation == &"", "the walk has ended after the attack")
	token.play_walk(Vector2i(-1, -1), 1.0)
	token.stop_walk()
	t.check(sprite.animation == &"" and sprite.shown_texture() == load(dir + "east.png"), "stopping returns to the picture")
	token.set_origin(CardInstance.Origin.HYBRID)
	token.play_walk(Vector2i(-1, -1), 1.0)
	t.check(sprite.animation == &"", "without a walk sheet nothing changes")
	t.check(sprite.default_picture() == load(dir + "hybrid/north-east.png"), "a hybrid hero shows the hybrid art")
	t.check(not sprite.has_sheet(&"cast"), "no sheet of the normal look on a hybrid")
	token.free()


## Only level2/ exists next to hybrid/ in the fixtures.
func test_unit_looks() -> void:
	var dir := "res://tests/fixtures/unit_art/"
	var art: Texture2D = load(dir + "south.png")
	var second: Texture2D = load(dir + "level2/south.png")
	for level in range(1, 5):
		t.check(UnitSprite.look_art(art, level, "") == (art if level == 1 else second), "look at level %d" % level)
		t.check(UnitSprite.look_art(art, level, "hybrid/other") == load(dir + "hybrid/south.png"), "hybrid wins at level %d" % level)
	var token: Control = load("res://scripts/ui/unit_token.gd").new()
	token.setup("Fixture", CardData.Element.EARTH, art, 3, false)
	var sprite: UnitSprite = token.get_child(0)
	t.check(sprite.default_picture() == load(dir + "level2/north-east.png"), "the token shows the level look")
	t.check(not sprite.has_sheet(&"attack") and not sprite.has_sheet(&"walk"), "no sheets of another look")
	token.set_origin(CardInstance.Origin.HYBRID)
	t.check(sprite.default_picture() == load(dir + "hybrid/north-east.png"), "a merged level 3 hero looks hybrid")
	token.free()
	var bare: Texture2D = load("res://art/fx/slime_idle_sheet.png")
	t.check(UnitSprite.look_art(bare, 4, "") == bare, "no folders, no other look")
	t.check(UnitSprite.portrait_of(art) == load(dir + "portrait.png"), "portrait next to the art")
	t.check(UnitSprite.portrait_of(art, "hybrid") == load(dir + "portrait.png"), "a hybrid without its own portrait keeps the normal one")
	var bloom := "res://art/units/bloom_engine/"
	t.check(UnitSprite.portrait_of(load(bloom + "south.png"), "hybrid") == load(bloom + "hybrid/portrait.png"), "merged Bloom Engine has her mech portrait")
	_check_merged_colors(bloom)
	t.check(UnitSprite.portrait_of(bare) == null and UnitSprite.portrait_of(null) == null, "no portrait")


## Merged Bloom Engine takes the colours of every Mech in play; Titan Relay and unknown ones keep hybrid/.
func _check_merged_colors(bloom: String) -> void:
	var art: Texture2D = load(bloom + "south.png")
	var hero := CardInstance.new(t.lib.cards[&"bloom_engine"])
	t.check(UnitSprite.merged_look(hero) == "" and UnitSprite.merged_look(null) == "", "no merged look before the merge")
	hero.origin = CardInstance.Origin.HYBRID
	t.check(UnitSprite.merged_look(hero) == "hybrid", "a merged hero without its other half shows hybrid/")
	for card: CardData in t.lib.cards.values():
		if card.kind != CardData.Kind.HERO or card.shelved or card.unit == null or card.unit.hero_type != UnitData.HeroType.MECH:
			continue
		hero.part = card
		var merged := UnitSprite.merged_look(hero)
		var folder := bloom + ("hybrid/" if card.id == &"titan_relay" else "hybrid/%s/" % card.unit.id)
		t.check(UnitSprite.look_art(art, 2, merged) == load(folder + "south.png"), "mech colours of %s" % card.id)
		t.check(UnitSprite.portrait_of(art, merged) == load(folder + "portrait.png"), "mech portrait of %s" % card.id)
		for sheet: String in ["walk", "attack", "cast"]:
			t.check(ResourceLoader.exists(folder + sheet + ".png"), "%s sheet of %s" % [sheet, card.id])
	t.check(UnitSprite.look_art(art, 2, "hybrid/unknown") == load(bloom + "hybrid/south.png"), "an unknown other half keeps hybrid/")


## Column and row of the sheet cell on screen.
func _walk_cell(sprite: UnitSprite) -> Vector2:
	var atlas: AtlasTexture = sprite.shown_texture()
	return atlas.region.position / atlas.region.size


## Every enemy has art with all directions, sheets of the right shape and face the heroes.
func test_enemy_art() -> void:
	for file in ResourceLoader.list_directory("res://data/units/enemies"):
		var id := file.get_basename()
		var unit: UnitData = load("res://data/units/enemies/" + file)
		t.check(UnitSprite.has_directions(unit.art), "%s has direction pictures" % id)
		if unit.art == null or unit.attack <= 0: # A bomb only lies there.
			continue
		var dir := unit.art.resource_path.get_base_dir()
		var single := UnitSprite.is_single_facing(dir) # Final bosses: one picture, one-row sheets.
		for direction: String in ([UnitSprite.SINGLE_FACING] if single else UnitSprite.DIRECTIONS):
			t.check(ResourceLoader.exists(dir.path_join(direction + ".png")), "%s has a %s picture" % [id, direction])
		var sheets: Array[String] = ["attack"]
		if unit.ability_mana > 0 and not unit.ability_effects.is_empty():
			sheets.append("cast")
		for sheet in sheets:
			var path := dir.path_join(sheet + ".png")
			t.check(ResourceLoader.exists(path), "%s has a %s sheet" % [id, sheet])
			if ResourceLoader.exists(path):
				var texture: Texture2D = load(path)
				t.check(texture.get_width() % UnitSprite.FRAMES == 0
					and texture.get_width() == texture.get_height() * (UnitSprite.FRAMES if single else 1),
					"%s %s sheet has 8 square cells per row" % [id, sheet])
		var token: Control = load("res://scripts/ui/unit_token.gd").new()
		token.setup(unit.display_name, unit.element, unit.art, 1, true)
		t.check(token.facing == "south-west" and token.has_attack_sheet(), "%s faces the heroes and can attack" % id)
		token.free()


## Every enemy that leads a boss fight is larger on the board, feet still on its cell.
func test_boss_size() -> void:
	for file in ResourceLoader.list_directory("res://data/encounters"):
		var encounter: EncounterData = load("res://data/encounters/" + file)
		if encounter.kind != EncounterData.Kind.BOSS:
			continue
		var boss: UnitData = encounter.enemies[0].unit
		t.check(boss.board_scale > 1.0, "%s is larger than other units" % boss.id)
		var tokens: Array[Control] = []
		for size: float in [1.0, boss.board_scale]:
			var token: Control = load("res://scripts/ui/unit_token.gd").new()
			token.body_scale = size
			token.setup(boss.display_name, boss.element, boss.art, 1, true)
			tokens.append(token)
		t.check(tokens[1].size.is_equal_approx(tokens[0].size * boss.board_scale), "%s body grows with its scale" % boss.id)
		t.check(tokens[1].foot() == Vector2(tokens[1].size.x / 2.0, tokens[1].size.y), "%s stands on its feet" % boss.id)
		for token in tokens:
			token.free()


## The name, intent, HP and status chips of a tall boss in the back row stay below the header.
func test_bars_below_header() -> void:
	var board: Control = load("res://scripts/ui/board_view.gd").new()
	t.root.add_child(board)
	var token_script: GDScript = load("res://scripts/ui/unit_token.gd")
	for file in ResourceLoader.list_directory("res://data/encounters"):
		var encounter: EncounterData = load("res://data/encounters/" + file)
		if encounter.kind != EncounterData.Kind.BOSS:
			continue
		var boss: UnitData = encounter.enemies[0].unit
		var token: Control = token_script.new()
		token.body_scale = boss.board_scale
		token.setup(boss.display_name, boss.element, boss.art, 5, true)
		board.add_token(token, Vector2i(0, 0))
		token.set_statuses({BattleUnit.Status.BURN: 9, BattleUnit.Status.POISON: 9, BattleUnit.Status.WEAK: 1,
			BattleUnit.Status.STUN: 1})
		var parts: Array[Dictionary] = [{"icon": "attack", "text": "99", "color": Color.WHITE}]
		token.set_intent(parts)
		token.set_matchup(1)
		token.set_mana(10, 100)
		var top: float = token.bars_top()
		t.check(top >= token_script.TOP_BAR - 0.5, "%s bars stay below the header: %s" % [boss.id, top])
		board.remove_child(token)
		token.free()
	board.free()


## The low health sound goes once per fall to a quarter, again only after healing above it.
func test_low_health_sound() -> void:
	var playback: GDScript = load("res://scripts/screens/battle_playback.gd")
	var heard := 0
	var hps := [100, 40, 25, 10, 20, 60, 24, 0]
	for i in range(1, hps.size()):
		heard += 1 if playback.low_health_crossed(hps[i - 1], hps[i], 100) else 0
	t.check(heard == 2, "two falls to a quarter, two sounds: %d" % heard)
	t.check(not playback.low_health_crossed(20, 10, 100), "a fight resumed low stays quiet")
	t.check(not playback.low_health_crossed(80, 0, 100), "dying is not low health")


func test_aim_geometry() -> void:
	var view: GDScript = load("res://scripts/ui/board_view.gd")
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var center: Vector2 = view.cell_center(Vector2i(x, y))
			t.check(view.aim_to_point(Vector2(x, y)) == center and view.point_to_aim(center).is_equal_approx(Vector2(x, y)),
				"aim %d,%d is the cell center" % [x, y])
	var aim := Vector2(2.3, 6.75)
	t.check(view.point_to_aim(view.aim_to_point(aim)).is_equal_approx(aim), "aim and point are inverses")
	var circle: GDScript = load("res://scripts/ui/aim_circle.gd")
	var axes: Vector2 = circle.half_axes(2.0)
	t.check(axes.distance_to(Vector2(2, 1) * view.CELL_SIZE.x / 2.0 * sqrt(2.0)) < 0.1, "circle half axes: %s" % axes)
	# The ellipse's rim is exactly `radius` cells from the aim.
	for i in 8:
		var angle := TAU * i / 8
		var rim: Vector2 = view.aim_to_point(aim) + Vector2(cos(angle), sin(angle)) * axes
		t.check(absf(view.point_to_aim(rim).distance_to(aim) - 2.0) < 0.001, "rim point %d is 2 cells out" % i)
	# The drawn cone holds exactly the cells the sim hits.
	var sim := t._sim([], "imps")
	var apex := Vector2(3, 6)
	var unit := BattleUnit.new()
	for at: Vector2 in [Vector2(3, 2), Vector2(6, 3), Vector2(1, 8), apex]:
		var cells: PackedVector2Array = circle.cone_area(apex, at, 4.3)
		for y in BattleSim.BOARD_HEIGHT:
			for x in BattleSim.BOARD_WIDTH:
				unit.cell = Vector2i(x, y)
				var spot := Vector2(x, y)
				var direction := at - apex if at != apex else Vector2.UP
				# Cells on an edge are left out: rounding decides them.
				if spot == apex or absf(spot.distance_to(apex) - 4.3) < 0.05 \
						or absf(rad_to_deg(absf(direction.angle_to(spot - apex))) - BattleSim.CONE_HALF_ANGLE) < 1.0:
					continue
				var hit := not sim._in_area([unit] as Array[BattleUnit], at, 4.3, CardData.AimShape.CONE, apex).is_empty()
				t.check(Geometry2D.is_point_in_polygon(spot, cells) == hit, "cone to %s: cell %s" % [at, spot])
	var rects: Array[Rect2] = [Rect2(0, 100, 50, 12), Rect2(30, 90, 50, 30), Rect2(200, 100, 50, 12)]
	var lifts: PackedFloat32Array = view.stack_huds(rects)
	t.check(lifts[0] == 0.0 and lifts[2] == 0.0 and lifts[1] > 0.0 and lifts[1] <= view.MAX_HUD_LIFT
		and not rects[0].intersects(Rect2(rects[1].position - Vector2(0, lifts[1]), rects[1].size)),
		"overlapping bars move up, others stay: %s" % [lifts])


func test_damage_bar() -> void:
	var panel: GDScript = load("res://scripts/ui/fight_stats_panel.gd")
	var parts: Array = panel.segments({&"dark": 3, &"fire": 5, &"physical": 7, &"water": 0})
	t.check(parts == [{"type": &"physical", "value": 7}, {"type": &"fire", "value": 5}, {"type": &"dark", "value": 3}],
		"stacked bar segments follow the damage type order: %s" % [parts])
	var colors := {}
	for type: StringName in BattleSim.DAMAGE_TYPES:
		colors[panel.type_color(type)] = true
	t.check(colors.size() == BattleSim.DAMAGE_TYPES.size(), "every damage type has its own color")


func test_ui_style() -> void:
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var sizes := [11, 14, 15, 17, 22, 40].map(func(s: int) -> int: return ui.font_size(s))
	t.check(sizes == [15, 15, 15, 17, 22, 40], "font sizes keep a readable minimum: %s" % [sizes])
	for symbol in "·−—∞→":
		t.check(ui.text_font().has_char(symbol.unicode_at(0)) or ThemeDB.fallback_font.has_char(symbol.unicode_at(0)) or symbol == "→",
			"symbol can be drawn: " + symbol)
	t.check(ui.label("x", 17).get_theme_font_size("font_size") == 17, "labels keep the asked size")
	t.check(ui.title("x").get_theme_font("font") == ui.title_font(), "screen titles use the pixel font")
	t.check(ui.label("x", 24).get_theme_font("font") == ui.heading_font(), "headings are SemiBold")
	var thin: StyleBox = ui.panel_style(ui.PANEL, ui.TRIM, 1)
	var heavy: StyleBox = ui.panel_style(ui.PANEL, ui.TRIM, 4)
	t.check(thin.thickness() < heavy.thickness(), "a selected frame is heavier")
	t.check(heavy.get_margin(SIDE_LEFT) >= heavy.thickness(), "content stays inside the frame")
	var rarity := Color("5aaef2")
	var framed: StyleBox = ui.panel_style(ui.PANEL, rarity)
	t.check(framed.mid == rarity and framed.light != framed.dark, "a colored border keeps its color")
	var theme: Theme = load("res://scripts/ui/teal_theme.gd").install()
	t.check(theme.default_font_size == 17 and theme.get_type_variation_base("PrimaryButton") == &"Button", "shared theme")
	t.check(ThemeDB.get_default_theme().default_font == ui.text_font(), "the theme reaches every control")


func test_rules_text() -> void:
	var rules: GDScript = load("res://scripts/ui/rich_text.gd")
	var water := CardData.Element.WATER
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var chips: Dictionary = load("res://scripts/ui/unit_token.gd").STATUS_COLORS
	var code: String = rules.bbcode("Deal 14 Water damage to the front enemy.", water)
	t.check(code.contains("14[/color][/b][img=") and code.contains("icon_water.png[/img] damage") and not code.contains("Water"),
		"element damage is a colored number with its icon: " + code)
	t.check(code.contains(rules.ELEMENT_TEXT[water].to_html(false)), "damage number in the element color")
	code = rules.bbcode("Deal 14 damage.", CardData.Element.FIRE)
	t.check(code.contains("icon_fire.png"), "damage without element uses the card's element: " + code)
	code = rules.bbcode("Deal 14 damage.")
	t.check(not code.contains("[img") and code.contains("14"), "neutral damage has no icon: " + code)
	code = rules.bbcode("Heal 12 on the weakest hero.")
	t.check(code.contains("[color=#%s]12" % rules.HEAL.to_html(false)), "heal number is green: " + code)
	code = rules.bbcode("Give 9 block to all heroes. +12 mana for the others.")
	t.check(code.contains(rules.BLOCK.to_html(false)) and code.contains(rules.MANA.to_html(false)), "block and mana colors: " + code)
	code = rules.bbcode("Apply 3 Burn. Weak for 2s.")
	t.check(code.contains(rules.readable(chips[BattleUnit.Status.BURN]).to_html(false)) and code.contains(rules.VALUE.to_html(false)),
		"statuses take their chip color, seconds are highlighted: " + code)
	t.check(rules.bbcode("Gain +20% attack speed.") == "Gain [color=#%s]+20%%[/color] attack speed." % rules.VALUE.to_html(false), "percentages are highlighted")
	t.check(rules.bbcode("No numbers here.") == "No numbers here.", "plain text stays plain")
	t.check(rules.bbcode("[b]x[/b]") == "[lb]b]x[lb]/b]", "brackets are escaped")
	var keep: String = rules.bbcode("Water Lance: 16 damage", water, 16, true)
	t.check(keep.begins_with("[b]Water Lance[/b]: "), "skill names keep their words: " + keep)
	for element: int in rules.ELEMENT_TEXT:
		t.check(rules.contrast(rules.ELEMENT_TEXT[element], ui.DEEP_TEAL) >= 4.5, "element text contrast %d" % element)
	for status: int in chips:
		t.check(rules.contrast(rules.readable(chips[status]), ui.DEEP_TEAL) >= 4.5, "status contrast %d" % status)
	var label: RichTextLabel = rules.create("Deal 3 damage.", water, 200)
	t.check(label.mouse_filter == Control.MOUSE_FILTER_IGNORE and label.fit_content, "rules text lets the mouse through")
	label.free()
