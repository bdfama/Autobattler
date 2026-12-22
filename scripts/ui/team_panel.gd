class_name TeamPanel
extends Control
## The bench with heroes, the bag with items and skills, and the HeroPanel of the selected
## hero (or you). Gear moves for free until a fight locks it: click it and click where it
## should go, or drag it. A skill on a skill fuses them, a hero on a hero merges them
## (MergePopup).
## The battle screen places it next to the board; TeamScreen shows it on the map.

## The team changed (gear moved). The owner redraws what depends on it.
signal changed
## A piece was picked up by clicking (null = put down).
signal held_changed(piece: CardInstance)
## A hero on the board should go back to the bench.
signal bench_requested(hero: CardInstance)
## Why something did not work, for the screen's hint line.
signal notice(text: String)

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
## Full screen Control the merge popup is added to.
var popup_host: Control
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
	_bag = PieceArea.new().setup("Skills (locked once a fight starts)", 5, AREA, UiKit.STONE)
	_bag.position = Vector2(SIZE.x - AREA.x, 0)
	_bag.clicked.connect(_on_bag_clicked)
	_bag.can_drop_check = func(data: Dictionary) -> bool:
		return data.has("card") and RunState.holder_of(data["card"]) != null
	_bag.dropped.connect(func(data: Dictionary) -> void: _unequip(data["card"]))
	add_child(_bag)
	hero_panel = HeroPanel.new()
	hero_panel.position = Vector2(0, SIZE.y - HeroPanel.SIZE.y)
	add_child(hero_panel)
	hero_panel.skills_requested.connect(func(hero: CardInstance) -> void:
		var popup := SkillPicker.open(popup_host if popup_host != null else self, hero, _read_only)
		popup.changed.connect(func() -> void:
			select(hero)
			changed.emit()))
	refresh()


## During a fight only the hero panel stays, and gear can't be moved.
func set_fight_mode() -> void:
	put_down()
	_read_only = true
	_bench.visible = false
	_bag.visible = false


## `unit` is the live unit during a fight; `bonus` is then BattleSim.you_bonus().
func select(hero: CardInstance, unit: BattleUnit = null, bonus: Dictionary = {}) -> void:
	selected = hero
	if hero == null:
		hero_panel.show_empty()
		return
	if hero.is_you and unit == null:
		var preview := _preview_you()
		unit = preview.commander
		bonus = preview.you_bonus()
	hero_panel.show_hero(hero, unit if unit != null else RunState.preview_unit(hero), bonus)
	for icon in hero_panel.slots:
		if icon.piece != null and icon.piece.locked:
			icon.clicked.connect(_on_slot_clicked)
			continue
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


## Like RunState.preview_unit(you), but keeps the sim for its Lone Wolf numbers.
func _preview_you() -> BattleSim:
	var entries: Array = []
	for cell: Vector2i in RunState.board:
		entries.append({"card": RunState.board[cell], "cell": cell})
	return BattleSim.new(RunState.rules, RunState.hp, RunState.max_hp, entries, EncounterData.new(),
		RunState.total_floor(), RunState.bonuses(), 1, RunState.act, RunState.you, RunState.relic_stacks)


func refresh() -> void:
	if _read_only:
		return
	if selected != null and not selected.is_you and not RunState.deck.has(selected):
		selected = null # Merged away.
	for area: PieceArea in [_bench, _bag]:
		for child in area.grid.get_children():
			child.queue_free()
	var listed: Array[CardInstance] = []
	if placing:
		listed.assign(RunState.bench())
	else:
		# On the map you are listed too: there is no bar under a board to click.
		listed.append(RunState.you)
		listed.append_array(RunState.heroes())
	for hero in listed:
		var cost: int = hero_cost.call(hero) if placing and hero_cost.is_valid() else 0
		var icon := _add_icon(_bench, hero, cost)
		icon.draggable = true
		icon.clicked.connect(_on_hero_clicked)
		icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			if data.has("hero_cell"):
				return placing
			var card: CardInstance = data.get("card")
			return _is_gear(card) or (_is_hero(card) and card != i.piece and not i.piece.is_you)
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void:
			if data.has("hero_cell"):
				var placed: CardInstance = RunState.board[data["hero_cell"]]
				if RunState.can_merge_heroes(i.piece, placed):
					request_merge(i.piece, placed)
				else:
					bench_requested.emit(placed)
			elif _is_hero(data["card"]):
				request_merge(i.piece, data["card"])
			else:
				equip(data["card"], i.piece))
	for gear in RunState.bag():
		var icon := _add_icon(_bag, gear, 0)
		icon.draggable = true
		icon.clicked.connect(_on_gear_clicked)
		icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			var card: CardInstance = data.get("card")
			return _is_gear(card) and card != i.piece and (RunState.holder_of(card) != null or _is_fusion(card, i.piece))
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void:
			if RunState.holder_of(data["card"]) != null:
				_swap_with_bag(data["card"], i.piece)
			else:
				request_merge(i.piece, data["card"]))
	select(selected)


## Opens the confirm popup for merging two heroes or fusing two skills, or says why not.
## With `on_swap` the popup also offers to only swap places.
func request_merge(target: CardInstance, moved: CardInstance, on_swap: Callable = Callable()) -> void:
	put_down()
	var heroes := _is_hero(target)
	var possible := RunState.can_merge_heroes(target, moved) if heroes else RunState.can_fuse_skills(target, moved)
	if not possible:
		if heroes:
			notice.emit("Merging needs one Nature and one Mech hero.")
		else:
			notice.emit("These can't be fused: a fused skill holds two skills already.")
		return
	var popup := MergePopup.new().setup(target, moved)
	popup.on_swap = on_swap
	popup.confirmed.connect(_merge)
	(popup_host if popup_host != null else self).add_child(popup)


func _merge(keep: CardInstance, other: CardInstance) -> void:
	var heroes := _is_hero(keep)
	var message := RunState.merge_heroes(keep, other) if heroes else RunState.fuse_skills(keep, other)
	if heroes:
		selected = keep
	refresh()
	changed.emit()
	notice.emit(message)
	LevelUpPicker.open_if_pending(popup_host if popup_host != null else self, func() -> void:
		refresh()
		changed.emit())


## Equips gear on a hero or you and shows that one.
func equip(gear: CardInstance, hero: CardInstance, slot: int = -1) -> bool:
	if not RunState.equip(gear, hero, slot):
		var stuck := gear.locked or hero.items.any(func(i: CardInstance) -> bool: return i.locked)
		if not hero.items.has(gear):
			notice.emit(UiKit.LOCK_REASON if stuck else "There is no free skill slot.")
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
	return piece != null and not piece.is_you and piece.data.is_gear()


static func _is_hero(piece: CardInstance) -> bool:
	return piece != null and not piece.is_you and piece.data.kind == CardData.Kind.HERO


## Two skills that are both in the bag.
static func _is_fusion(a: CardInstance, b: CardInstance) -> bool:
	return a != b and _is_gear(a) and _is_gear(b) and a.data.kind == CardData.Kind.SKILL \
		and b.data.kind == CardData.Kind.SKILL and RunState.holder_of(a) == null and RunState.holder_of(b) == null


func _on_hero_clicked(icon: PieceIcon) -> void:
	if _is_gear(held):
		equip(held, icon.piece)
		return
	if _is_hero(held) and held != icon.piece and not icon.piece.is_you:
		var moved := held
		if RunState.can_merge_heroes(icon.piece, moved):
			request_merge(icon.piece, moved)
			return
		notice.emit("Merging needs one Nature and one Mech hero.")
	var was_held := held == icon.piece
	select(icon.piece)
	if was_held or icon.piece.is_you:
		put_down()
	elif not _read_only:
		pick_up(icon.piece)


func _on_gear_clicked(icon: PieceIcon) -> void:
	if held == icon.piece:
		put_down()
	elif _is_gear(held) and RunState.holder_of(held) != null:
		_swap_with_bag(held, icon.piece)
	elif held != null and _is_fusion(held, icon.piece):
		request_merge(icon.piece, held)
	else:
		pick_up(icon.piece)


func _on_slot_clicked(icon: PieceIcon) -> void:
	if held != null and held == icon.piece:
		put_down()
	elif _is_gear(held) and not _read_only:
		equip(held, selected, icon.slot)
	elif icon.piece != null and icon.piece.locked:
		notice.emit(UiKit.LOCK_REASON)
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
