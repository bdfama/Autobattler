class_name TeamPanel
extends Control
## The bench with heroes, the bag with items and skills, and the HeroPanel of the selected
## hero. Gear moves for free: click it and click where it should go, or drag it.
## The battle screen places it next to the board; TeamScreen shows it on the map.

## The team changed (gear moved). The owner redraws what depends on it.
signal changed
## A piece was picked up by clicking (null = put down).
signal held_changed(piece: CardInstance)
## A hero on the board should go back to the bench.
signal bench_requested(hero: CardInstance)

const SIZE := Vector2(760, 376)
const AREA := Vector2(375, 176)

## Battle preparation: heroes can be picked up and benched, and only the bench is listed.
## Off (map): every hero is listed and only gear moves.
var placing: bool = true
var held: CardInstance
var selected: CardInstance
## Energy it costs to place a hero (shown on the bench): func(hero) -> int.
var hero_cost: Callable
var hero_panel: HeroPanel
var _bench: PieceArea
var _bag: PieceArea
var _ghost: Control
var _read_only: bool = false


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench = PieceArea.new().setup("Bench: place heroes (number = energy)" if placing else "Heroes", 5, AREA, UiKit.TEAL)
	_bench.clicked.connect(_on_bench_clicked)
	_bench.can_drop_check = func(data: Dictionary) -> bool: return placing and data.has("hero_cell")
	_bench.dropped.connect(func(data: Dictionary) -> void: bench_requested.emit(RunState.board[data["hero_cell"]]))
	add_child(_bench)
	_bag = PieceArea.new().setup("Bag: items and skills (free to move)", 5, AREA, UiKit.STONE)
	_bag.position = Vector2(SIZE.x - AREA.x, 0)
	_bag.clicked.connect(_on_bag_clicked)
	_bag.can_drop_check = func(data: Dictionary) -> bool:
		return data.has("card") and RunState.holder_of(data["card"]) != null
	_bag.dropped.connect(func(data: Dictionary) -> void: _unequip(data["card"]))
	add_child(_bag)
	hero_panel = HeroPanel.new()
	hero_panel.position = Vector2(0, SIZE.y - HeroPanel.SIZE.y)
	add_child(hero_panel)
	refresh()


## During a fight only the hero panel stays, and gear can't be moved.
func set_fight_mode() -> void:
	put_down()
	_read_only = true
	_bench.visible = false
	_bag.visible = false


func select(hero: CardInstance, unit: BattleUnit = null) -> void:
	selected = hero
	if hero == null:
		hero_panel.show_empty()
		return
	hero_panel.show_hero(hero, unit if unit != null else RunState.preview_unit(hero))
	for icon in hero_panel.slots:
		if _read_only or icon.locked:
			continue
		icon.draggable = true
		icon.clicked.connect(_on_slot_clicked)
		icon.right_clicked.connect(func(i: PieceIcon) -> void:
			if i.piece != null:
				_unequip(i.piece))
		icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			return _is_gear(data.get("card")) and data["card"] != i.piece
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void: equip(data["card"], selected, i.slot))


func refresh() -> void:
	if _read_only:
		return
	for area: PieceArea in [_bench, _bag]:
		for child in area.grid.get_children():
			child.queue_free()
	for hero in (RunState.bench() if placing else RunState.heroes()):
		var icon := _add_icon(_bench, hero, hero_cost.call(hero) if hero_cost.is_valid() else 0)
		icon.draggable = placing
		icon.clicked.connect(_on_hero_clicked)
		icon.can_drop_check = func(_i: PieceIcon, data: Dictionary) -> bool:
			return (placing and data.has("hero_cell")) or _is_gear(data.get("card"))
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void:
			if data.has("hero_cell"):
				bench_requested.emit(RunState.board[data["hero_cell"]])
			else:
				equip(data["card"], i.piece))
	for gear in RunState.bag():
		var icon := _add_icon(_bag, gear, 0)
		icon.draggable = true
		icon.clicked.connect(_on_gear_clicked)
		icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			return _is_gear(data.get("card")) and RunState.holder_of(data["card"]) != null and data["card"] != i.piece
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void: _swap_with_bag(data["card"], i.piece))
	select(selected)


## Equips gear on a hero and shows that hero.
func equip(gear: CardInstance, hero: CardInstance, slot: int = -1) -> bool:
	if not RunState.equip(gear, hero, slot):
		return false
	selected = hero
	put_down()
	refresh()
	changed.emit()
	return true


func pick_up(piece: CardInstance) -> void:
	put_down()
	held = piece
	_ghost = Control.new()
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.top_level = true
	_ghost.z_index = 100
	var picture := PieceIcon.make_picture(piece.data, PieceIcon.PICTURE)
	picture.position = -picture.size / 2.0
	picture.modulate = Color(1, 1, 1, 0.85)
	_ghost.add_child(picture)
	add_child(_ghost)
	_ghost.global_position = get_global_mouse_position()
	held_changed.emit(held)


func put_down() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	if held != null:
		held = null
		held_changed.emit(null)


func _input(event: InputEvent) -> void:
	if held == null:
		return
	if event is InputEventMouseMotion:
		_ghost.global_position = event.global_position
	elif (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		put_down()
		get_viewport().set_input_as_handled()


func _add_icon(area: PieceArea, piece: CardInstance, cost: int) -> PieceIcon:
	var icon := PieceIcon.new().setup(piece, "", cost)
	area.grid.add_child(icon)
	return icon


static func _is_gear(piece: CardInstance) -> bool:
	return piece != null and piece.data.is_gear()


func _on_hero_clicked(icon: PieceIcon) -> void:
	if _is_gear(held):
		equip(held, icon.piece)
		return
	var was_held := held == icon.piece
	select(icon.piece)
	if was_held:
		put_down()
	elif placing:
		pick_up(icon.piece)


func _on_gear_clicked(icon: PieceIcon) -> void:
	if held == icon.piece:
		put_down()
	elif _is_gear(held) and RunState.holder_of(held) != null:
		_swap_with_bag(held, icon.piece)
	else:
		pick_up(icon.piece)


func _on_slot_clicked(icon: PieceIcon) -> void:
	if held != null and held == icon.piece:
		put_down()
	elif _is_gear(held):
		equip(held, selected, icon.slot)
	elif icon.piece != null:
		pick_up(icon.piece)


func _on_bag_clicked() -> void:
	if _is_gear(held) and RunState.holder_of(held) != null:
		_unequip(held)


func _on_bench_clicked() -> void:
	if held != null and held.data.kind == CardData.Kind.HERO:
		put_down()


## `worn` goes into the bag and `loose` (from the bag) takes its slot.
func _swap_with_bag(worn: CardInstance, loose: CardInstance) -> void:
	var hero := RunState.holder_of(worn)
	if hero != null:
		equip(loose, hero, hero.items.find(worn))


func _unequip(gear: CardInstance) -> void:
	if RunState.unequip(gear):
		put_down()
		refresh()
		changed.emit()
