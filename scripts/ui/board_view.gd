class_name BoardView
extends Control
## The 7x10 board on a floating island, seen isometrically. Cells with y below 5 are the
## enemy side (top right), the rest is yours (bottom left). Fills the whole screen; all
## geometry is in screen coordinates and lives in the static functions below.
## Accepts dropped hero cards, item cards (on a hero) and moved heroes.

signal dropped(cell: Vector2i, data: Dictionary)
## A cell without a unit on it was clicked.
signal empty_clicked

## Zoom of the board and everything standing on it: 1.0 = cells of 120x60 and art at 2x. At 0.75
## the art is 1.5x, exactly 3 screen pixels on a 2560 wide screen. Bars and texts keep their size.
const CAMERA := 0.75
## Screen size of a cell diamond.
const CELL_SIZE := Vector2(120, 60) * CAMERA
## Height of the middle of the floor: below the header, with room for bars over the back row.
const FLOOR_MIDDLE := 391.25
## Screen position of the floor's top corner: the 7x10 floor stays in the middle of the screen.
const ORIGIN := Vector2(640.0 + 90.0 * CAMERA, FLOOR_MIDDLE - 255.0 * CAMERA)
const SCREEN := Vector2(1280, 720)
const ART_SCALE := 2.0 * CAMERA
## How far the bars of a unit may move up to stay clear of its neighbours'.
const MAX_HUD_LIFT := 52.0
## The lines on some floors (`glow`) slowly dim and brighten: seconds per wave, lowest and highest alpha.
const GLOW_SECONDS := 5.0
const GLOW_MIN := 0.3
const GLOW_MAX := 1.0
## Every island: texture and the pixel of the floor's top corner in it. `glow` is an optional
## picture of the same size with only the floor lines.
const ISLANDS: Dictionary = {
	&"verdant": {"texture": "res://art/battlefields/verdant.png", "corner": Vector2(338, 52)},
	&"ember": {"texture": "res://art/battlefields/ember.png", "corner": Vector2(344, 25)},
	&"spire": {"texture": "res://art/battlefields/spire.png", "corner": Vector2(345, 54)},
	&"verdant_steps": {"texture": "res://art/battlefields/verdant_steps.png", "corner": Vector2(278, 52)},
	&"ember_corner": {"texture": "res://art/battlefields/ember_corner.png", "corner": Vector2(344, 10)},
	&"spire_cross": {"texture": "res://art/battlefields/spire_cross.png", "corner": Vector2(315, 34)},
	&"frost": {"texture": "res://art/battlefields/frost.png", "corner": Vector2(341, 48)},
	&"storm": {"texture": "res://art/battlefields/storm.png", "corner": Vector2(335, 64)},
	&"light": {"texture": "res://art/battlefields/light.png", "corner": Vector2(349, 40), "glow": "res://art/battlefields/light_glow.png"},
	&"water": {"texture": "res://art/battlefields/water.png", "corner": Vector2(345, 42), "glow": "res://art/battlefields/water_glow.png"},
	&"moth_empress": {"texture": "res://art/battlefields/moth_empress.png", "corner": Vector2(360, 64), "glow": "res://art/battlefields/moth_empress_glow.png"},
	&"worldeater": {"texture": "res://art/battlefields/worldeater.png", "corner": Vector2(347, 57), "glow": "res://art/battlefields/worldeater_glow.png"},
	&"hollow_queen": {"texture": "res://art/battlefields/hollow_queen.png", "corner": Vector2(343, 80), "glow": "res://art/battlefields/hollow_queen_glow.png"},
	&"first_champion": {"texture": "res://art/battlefields/first_champion.png", "corner": Vector2(351, 97), "glow": "res://art/battlefields/first_champion_glow.png"},
}
## Shape and spots of this fight. Set before adding to the tree.
var layout: BoardLayout = BoardLayout.plain()
## Marks the free cells a hero can stand on. The floor itself has no drawn tiles.
var show_spots: bool = false:
	set(value):
		if show_spots != value:
			show_spots = value
			_redraw_cells()
## Front / Middle / Back names and stripes on the middle row; on only while a hero is being
## moved in the preparation.
var show_zones: bool = false:
	set(value):
		if show_zones != value:
			show_zones = value
			for tag in _zone_tags:
				tag.visible = value
			_redraw_cells()
var _zone_tags: Array[Label] = []
## Cell where the carried hero lands when let go, or (-1, -1).
var landing: Vector2i = Vector2i(-1, -1):
	set(value):
		if landing != value:
			landing = value
			_redraw_cells()
## Set by the battle screen: returns true if `data` may be dropped on `cell`.
var can_drop_check: Callable
var _cells: Dictionary = {} ## Vector2i -> BoardCell
var _island: Texture2D
var _island_at: Vector2
var _glow: TextureRect ## The floor lines, or null.
var _glow_time: float = 0.0


## Picture and sky of a layout. Art that is missing falls back to the first island.
static func island_of(p_layout: BoardLayout) -> Dictionary:
	var island: Dictionary = ISLANDS.get(p_layout.island, ISLANDS[&"verdant"])
	return island if ResourceLoader.exists(island["texture"]) else ISLANDS[&"verdant"]


## Where a screen point picked at CAMERA 1.0 (floor top at 730,124) lies on the island now.
static func zoomed(point: Vector2) -> Vector2:
	return ORIGIN + (point - Vector2(730, 124)) * CAMERA


## Top corner of a cell. Grid corners (x = 0..7, y = 0..10) are valid too.
static func cell_top(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2((cell.x - cell.y) * CELL_SIZE.x, (cell.x + cell.y) * CELL_SIZE.y) / 2.0


static func cell_center(cell: Vector2i) -> Vector2:
	return cell_top(cell) + Vector2(0, CELL_SIZE.y / 2.0)


## A spot on the floor in cell units (the center of cell (2,3) is (2,3)) for a board-local
## point; also outside the floor. The exact inverse of aim_to_point().
static func point_to_aim(point: Vector2) -> Vector2:
	var u := (point.x - ORIGIN.x) / (CELL_SIZE.x / 2.0)
	var v := (point.y - ORIGIN.y) / (CELL_SIZE.y / 2.0) - 1.0
	return Vector2((v + u) / 2.0, (v - u) / 2.0)


static func aim_to_point(aim: Vector2) -> Vector2:
	return ORIGIN + Vector2((aim.x - aim.y) * CELL_SIZE.x, (aim.x + aim.y + 1.0) * CELL_SIZE.y) / 2.0


## How far each HUD rectangle has to move up so they don't cover each other. Front units
## come first in `rects` and keep their place.
static func stack_huds(rects: Array[Rect2]) -> PackedFloat32Array:
	var lifts := PackedFloat32Array()
	var placed: Array[Rect2] = []
	for rect in rects:
		var lift := 0.0
		var moved := rect
		var blocked := true
		while blocked and lift < MAX_HUD_LIFT:
			blocked = false
			for other in placed:
				if other.intersects(moved):
					lift = minf(rect.end.y - other.position.y + 1.0, MAX_HUD_LIFT)
					moved = Rect2(rect.position - Vector2(0, lift), rect.size)
					blocked = true
		lifts.append(lift)
		placed.append(moved)
	return lifts


## Something lying on the floor: above the island and cells, under every unit.
func add_floor(node: Node) -> void:
	add_child(node)
	var first := _tokens()
	if not first.is_empty():
		move_child(node, (first[0] as Node).get_index())


## Board cell under a board-local point, or (-1, -1).
static func point_to_cell(point: Vector2) -> Vector2i:
	var u := (point.x - ORIGIN.x) / (CELL_SIZE.x / 2.0)
	var v := (point.y - ORIGIN.y) / (CELL_SIZE.y / 2.0)
	var cell := Vector2i(floori((v + u) / 2.0), floori((v - u) / 2.0))
	if cell.x < 0 or cell.y < 0 or cell.x >= BattleSim.BOARD_WIDTH or cell.y >= BattleSim.BOARD_HEIGHT:
		return Vector2i(-1, -1)
	return cell


func _ready() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var world := island_of(layout)
	_island = load(world["texture"])
	_island_at = ORIGIN - (world["corner"] as Vector2) * ART_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if world.has("glow"):
		_glow = TextureRect.new()
		_glow.texture = load(world["glow"])
		_glow.position = _island_at
		_glow.scale = Vector2.ONE * ART_SCALE
		_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow.modulate.a = glow_alpha(0.0)
		add_child(_glow)
	var life := ArenaLife.create(layout.island, true)
	if life != null:
		add_child(life)
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			if not layout.has_cell(Vector2i(x, y)):
				continue
			var cell := BoardCell.new()
			cell.board = self
			cell.cell = Vector2i(x, y)
			cell.position = cell_top(cell.cell) - Vector2(CELL_SIZE.x / 2.0, 0)
			cell.size = CELL_SIZE
			if layout.spots.has(cell.cell):
				var spot: BoardLayout.Spot = layout.spots[cell.cell]
				cell.spot = spot
				cell.tooltip_text = "%s\n%s" % [BoardLayout.spot_name(spot), BoardLayout.spot_text(spot, CardDB.rules)]
			add_child(cell)
			_cells[cell.cell] = cell
	var middle := Line2D.new()
	middle.points = PackedVector2Array([cell_top(Vector2i(0, BattleSim.PLAYER_FIRST_ROW)),
		cell_top(Vector2i(BattleSim.BOARD_WIDTH, BattleSim.PLAYER_FIRST_ROW))])
	middle.width = 2.0
	middle.default_color = Color(1.0, 0.86, 0.55, 0.4)
	add_child(middle)
	_add_zone_labels()


## Front / Middle / Back along the left floor edge of your side.
func _add_zone_labels() -> void:
	var rows := {}
	for row in range(BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT):
		var zone := BattleSim.zone_of_row(row)
		if not rows.has(zone):
			rows[zone] = []
		rows[zone].append(row)
	for zone: UnitData.Zone in rows:
		var list: Array = rows[zone]
		var row: float = (list.front() + list.back() + 1) / 2.0
		var column := 0
		while column < BattleSim.BOARD_WIDTH - 1 and not layout.has_cell(Vector2i(column, floori(row))):
			column += 1
		var edge := ORIGIN + Vector2((column - row) * CELL_SIZE.x, (column + row) * CELL_SIZE.y) / 2.0
		var tag := UiKit.label(UnitData.zone_name(zone), 13, UiKit.INK)
		tag.add_theme_color_override("font_outline_color", Color("0f1c1e"))
		tag.add_theme_constant_override("outline_size", 4)
		tag.size = Vector2(60, 18)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tag.position = edge + Vector2(-70, -28)
		tag.name = "Zone%d" % zone
		tag.visible = show_zones
		_zone_tags.append(tag)
		add_child(tag)


func _draw() -> void:
	if _island != null:
		draw_texture_rect(_island, Rect2(_island_at, _island.get_size() * ART_SCALE), false)


## Strength of the floor lines after `time` seconds.
static func glow_alpha(time: float) -> float:
	return lerpf(GLOW_MIN, GLOW_MAX, 0.5 - 0.5 * cos(time * TAU / GLOW_SECONDS))


func _process(delta: float) -> void:
	if _glow != null:
		_glow_time += delta
		_glow.modulate.a = glow_alpha(_glow_time)
	_sort_tokens()
	_spread_huds(delta)


## Moves the bars of units that stand close together apart.
func _spread_huds(delta: float) -> void:
	var tokens := _tokens().filter(func(t: UnitToken) -> bool: return t.modulate.a > 0.5)
	tokens.reverse() # Drawn last is in front.
	var rects: Array[Rect2] = []
	for token: UnitToken in tokens:
		rects.append(token.hud_rect())
	var lifts := stack_huds(rects)
	for i in tokens.size():
		var token: UnitToken = tokens[i]
		token.hud_lift = lerpf(token.hud_lift, lifts[i], minf(delta * 12.0, 1.0))


## Units further down the screen are drawn (and clicked) in front, also while moving.
func _sort_tokens() -> void:
	var tokens := _tokens()
	var sorted := tokens.duplicate()
	sorted.sort_custom(func(a: UnitToken, b: UnitToken) -> bool:
		var fa := a.position + a.foot()
		var fb := b.position + b.foot()
		return fa.x < fb.x if is_equal_approx(fa.y, fb.y) else fa.y < fb.y)
	if sorted == tokens:
		return
	for token: UnitToken in sorted:
		move_child(token, -1)


func _tokens() -> Array:
	return get_children().filter(func(c: Node) -> bool: return c is UnitToken and not c.is_queued_for_deletion())


## Where `token` has to be so its feet are on the center of `cell`.
func token_position(token: UnitToken, cell: Vector2i) -> Vector2:
	var feet := cell_center(cell)
	return feet - token.foot() + Vector2(0, token.stand_drop(feet.y))


func add_token(token: UnitToken, cell: Vector2i) -> void:
	token.board = self
	token.cell = cell
	token.position = token_position(token, cell)
	add_child(token)
	_sort_tokens()
	_redraw_cells()


func clear_tokens() -> void:
	for child in get_children():
		if child is UnitToken:
			child.queue_free()
	_redraw_cells()


func token_on(cell: Vector2i) -> UnitToken:
	for token: UnitToken in _tokens():
		if token.cell == cell:
			return token
	return null


## Front-most unit whose body is under a global position, or null.
## The front-most unit at a point; with `only` (unit ids) the others are looked through.
func token_at(global_point: Vector2, only: Array = []) -> UnitToken:
	var tokens := _tokens()
	tokens.reverse()
	for token: UnitToken in tokens:
		if token.modulate.a > 0.5 and (only.is_empty() or only.has(token.unit_id)) and token.covers(get_global_transform_with_canvas().affine_inverse() * global_point):
			return token
	return null


## Where a drop on the body of the unit on `token_cell` goes. Bodies stand in front of the
## cells behind them, so a hero still lands on a free valid cell under the pointer.
func drop_target(token_cell: Vector2i, global_point: Vector2, data: Variant) -> Vector2i:
	var card: CardInstance = (data as Dictionary).get("card") if data is Dictionary else null
	var under := cell_at(global_point)
	if (card == null or not card.data.is_gear()) and under != token_cell and under != Vector2i(-1, -1) \
			and token_on(under) == null and can_drop(under, data):
		return under
	return token_cell


func can_drop(cell: Vector2i, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(cell, data)


func drop(cell: Vector2i, data: Variant) -> void:
	dropped.emit(cell, data)


## Board cell under a global (screen) position, or (-1, -1).
func cell_at(global_point: Vector2) -> Vector2i:
	return point_to_cell(get_global_transform_with_canvas().affine_inverse() * global_point)


## Highlights the given cells (where a held card can go); an empty list clears it.
func highlight_cells(cells: Array[Vector2i]) -> void:
	for cell: Vector2i in _cells:
		(_cells[cell] as BoardCell).highlighted = cells.has(cell)


func _redraw_cells() -> void:
	for cell: BoardCell in _cells.values():
		cell.queue_redraw()
