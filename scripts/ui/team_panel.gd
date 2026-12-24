class_name TeamPanel
extends Control
## The bench with heroes, the bag with items and skills, and the HeroPanel of the selected
## hero (or you). Gear moves for free until a fight locks it: click it and click where it
## should go, or drag it. A skill on a skill fuses them, a hero on a hero merges them
## (MergePopup).
## The battle screen uses it `docked`: a HeroSummary top left (the HeroPanel is its popup)
## and a centered PrepChooser with large tiles of the bench or the bag (the screen's step,
## `set_step`), plus a drop zone bottom right while something from the field is carried.
## On the map the Heroes tab of TeamScreen is a `HeroesTab`, which only draws it differently.

## The team changed (gear moved). The owner redraws what depends on it.
signal changed
## A piece was picked up by clicking (null = put down).
signal held_changed(piece: CardInstance)
## A hero on the board should go back to the bench.
signal bench_requested(hero: CardInstance)
## Why something did not work, for the screen's hint line.
signal notice(text: String)
enum Tab { HEROES, GEAR }

const BENCH_AREA := Vector2(640, 220)
const BAG_AREA := Vector2(548, 220)
const SCREEN := Vector2(1280, 720)
const STASH := Rect2(700, 604, 240, 100) ## Drop zone for what comes off the field.
const CHOOSER_COLUMNS := 5

## Battle preparation: heroes can be picked up and benched; the bench is listed first, then who is
## on the field already.
## Off (map): every hero is listed and only gear moves.
var placing: bool = true
## Battle layout, see above. Set before adding to the tree.
var docked: bool = false
## The preparation step: HEROES while deploying, GEAR while handing out skills.
var step: Tab = Tab.HEROES
var summary: HeroSummary
var held: CardInstance
var selected: CardInstance
## Energy it costs to place a hero (shown on the bench): func(hero) -> int.
var hero_cost: Callable
## Docked: false dims a bench hero that costs too much: func(hero) -> bool.
var affordable: Callable
var chooser: PrepChooser
var stash: PieceArea
var _stash_label: Label
var hero_panel: HeroPanel
## Full screen Control the merge popup is added to.
var popup_host: Control
var _bench: PieceArea
var _bag: PieceArea
var _ghost: Control
var _read_only: bool = false
var _close_details: Button


func _ready() -> void:
	custom_minimum_size = SCREEN
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if docked:
		_build_docked()
	else:
		_build_view()
	refresh()


## The layout off the battle screen; it sets `_bench` and `_bag` (HeroesTab).
func _build_view() -> void:
	_bench = PieceArea.new().setup(CHOOSER_COLUMNS, BENCH_AREA, UiKit.TRIM)
	_bag = PieceArea.new().setup(CHOOSER_COLUMNS, BAG_AREA, UiKit.TRIM)
	add_child(_bench)
	add_child(_bag)


## Shows the selected hero off the battle screen (null = nothing selected).
func _show_hero(_hero: CardInstance, _unit: BattleUnit, _bonus: Dictionary) -> void:
	pass


func _open_skills(hero: CardInstance) -> void:
	var popup := SkillPicker.open(popup_host if popup_host != null else self, hero, _read_only)
	popup.changed.connect(func() -> void:
		select(hero)
		changed.emit())


func _build_docked() -> void:
	_bench = PieceArea.new().setup(CHOOSER_COLUMNS, BENCH_AREA, UiKit.TRIM)
	_bench.clicked.connect(_on_bench_clicked)
	_bench.can_drop_check = func(data: Dictionary) -> bool: return placing and data.has("hero_cell")
	_bench.dropped.connect(func(data: Dictionary) -> void: bench_requested.emit(RunState.board[data["hero_cell"]]))
	_bag = PieceArea.new().setup(CHOOSER_COLUMNS, BAG_AREA, UiKit.TRIM)
	_bag.clicked.connect(_on_bag_clicked)
	_bag.can_drop_check = func(data: Dictionary) -> bool:
		return data.has("card") and RunState.holder_of(data["card"]) != null
	_bag.dropped.connect(func(data: Dictionary) -> void: _unequip(data["card"]))
	hero_panel = HeroPanel.new()
	add_child(hero_panel)
	hero_panel.skills_requested.connect(_open_skills)
	chooser = PrepChooser.new()
	chooser.name = "Chooser"
	for area: PieceArea in [_bench, _bag]:
		var style := UiKit.panel_style(UiKit.INSET, UiKit.TRIM_DARK, 1)
		style.set_content_margin_all(8)
		area.add_theme_stylebox_override("panel", style)
		chooser.body.add_child(area)
	add_child(chooser)
	stash = PieceArea.new().setup(1, STASH.size, UiKit.GOLD)
	stash.name = "Stash"
	stash.position = STASH.position
	stash.visible = false
	_stash_label = UiKit.heading("", 18)
	_stash_label.custom_minimum_size = Vector2(STASH.size.x - 24, STASH.size.y - 16)
	_stash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stash_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stash.grid.add_child(_stash_label)
	stash.clicked.connect(_on_bag_clicked)
	stash.can_drop_check = func(data: Dictionary) -> bool:
		return data.has("hero_cell") or (data.has("card") and RunState.holder_of(data["card"]) != null)
	stash.dropped.connect(func(data: Dictionary) -> void:
		if data.has("hero_cell"):
			bench_requested.emit(RunState.board[data["hero_cell"]])
		else:
			_unequip(data["card"]))
	add_child(stash)
	summary = HeroSummary.new()
	summary.position = Vector2(12, 56)
	summary.details_requested.connect(func() -> void: show_details(not hero_panel.visible))
	add_child(summary)
	hero_panel.position = Vector2(12, 232) # Under the summary, above the front cells near you.
	hero_panel.z_index = 3 # Above the bars of the units.
	summary.z_index = 3
	chooser.z_index = 3
	stash.z_index = 3
	move_child(hero_panel, -1)
	_close_details = UiKit.button("Close", show_details.bind(false), 80)
	_close_details.position = hero_panel.position + Vector2(HeroPanel.SIZE.x + 4, 0)
	_close_details.custom_minimum_size.y = 30
	_close_details.z_index = 3
	add_child(_close_details)
	show_details(false)
	set_step(Tab.HEROES)


## Shows the bench or the loose skills in the chooser.
func set_step(which: Tab) -> void:
	step = which
	if not docked or _read_only:
		return
	_bench.visible = which == Tab.HEROES
	_bag.visible = which == Tab.GEAR
	chooser.set_step(which)
	_fit_chooser()


## The area of the step follows its number of tiles (at most two rows, then it scrolls).
func _fit_chooser() -> void:
	for area: PieceArea in [_bench, _bag]:
		var count := listed_heroes().size() if area == _bench else RunState.bag().size()
		var tile := PrepTile.HERO_SIZE if area == _bench else PrepTile.GEAR_SIZE
		var rows := clampi(ceili(count / float(CHOOSER_COLUMNS)), 1, 2)
		area.custom_minimum_size = Vector2(tile.x * clampi(count, 1, CHOOSER_COLUMNS) + 24, tile.y * rows + 18)
		area.grid.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		area.size_flags_horizontal = Control.SIZE_FILL
	chooser.reset_size.call_deferred()


## The heroes of the preparation: the bench first, then the ones on the field.
func listed_heroes() -> Array[CardInstance]:
	var listed := RunState.bench()
	listed.append_array(RunState.board_pieces().filter(RunState.is_on_board))
	return listed


## "" hides the drop zone.
func show_stash(text: String) -> void:
	stash.visible = text != ""
	_stash_label.text = text


## True if `piece` could be merged or fused with another one in the chooser.
func has_partner(piece: CardInstance) -> bool:
	if _is_hero(piece):
		return not RunState.is_on_board(piece) and RunState.heroes().any(
			func(other: CardInstance) -> bool: return other != piece and RunState.can_merge_heroes(other, piece))
	return RunState.bag().has(piece) and RunState.bag().any(
		func(other: CardInstance) -> bool: return other != piece and RunState.can_fuse_skills(other, piece))


## Never open while a piece is held or dragged: it lies over the board.
func show_details(on: bool) -> void:
	on = on and held == null and selected != null
	hero_panel.visible = on
	_close_details.visible = on


## True if a screen position is on one of the docked panels, not on the board behind it.
func covers(global_point: Vector2) -> bool:
	if not docked:
		return false
	var panels: Array[Control] = [summary, hero_panel, _close_details, chooser, stash]
	return panels.any(func(c: Control) -> bool:
		return c.is_visible_in_tree() and c.get_global_rect().has_point(global_point))


## During a fight only the hero panel stays, and gear can't be moved.
func set_fight_mode() -> void:
	put_down()
	_read_only = true
	_bench.visible = false
	_bag.visible = false
	if docked:
		chooser.visible = false
		stash.visible = false


## `unit` is the live unit during a fight; `bonus` is then BattleSim.you_bonus().
func select(hero: CardInstance, unit: BattleUnit = null, bonus: Dictionary = {}) -> void:
	selected = hero
	if hero == null:
		if docked:
			hero_panel.show_empty()
			summary.visible = false
			show_details(false)
		else:
			_show_hero(null, null, {})
		return
	if hero.is_you and unit == null:
		var preview := _preview_you()
		unit = preview.commander
		bonus = preview.you_bonus()
	var shown := unit if unit != null else RunState.preview_unit(hero)
	if not docked:
		_show_hero(hero, shown, bonus)
		return
	# Before show_hero, which fits the panel to it.
	hero_panel.custom_minimum_size = HeroPanel.size_for(hero)
	hero_panel.size = hero_panel.custom_minimum_size
	_close_details.position.x = hero_panel.position.x + hero_panel.custom_minimum_size.x + 4
	hero_panel.show_hero(hero, shown, bonus)
	_wire_slots(hero_panel.slots)
	summary.visible = true
	summary.show_hero(hero, shown)
	_wire_slots(summary.slots)


func _wire_slots(slots: Array[PieceIcon]) -> void:
	for icon in slots:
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
	return BattleSim.new(RunState.rules, PlayerHp.to_points(RunState.hp), PlayerHp.to_points(RunState.max_hp), entries, EncounterData.new(),
		RunState.total_floor(), RunState.bonuses(), 1, RunState.act, RunState.you, RunState.relic_stacks)


func refresh() -> void:
	if _read_only:
		return
	if selected != null and not selected.is_you and not RunState.deck.has(selected):
		selected = null # Merged away.
	for area: PieceArea in [_bench, _bag]:
		for child in area.grid.get_children():
			child.name = "Gone%d" % child.get_instance_id() # Frees the name for the new tile.
			child.queue_free()
	var listed: Array[CardInstance] = []
	if placing:
		listed = listed_heroes()
	else:
		# On the map you are listed too: there is no bar under a board to click.
		listed.append(RunState.you)
		listed.append_array(RunState.heroes())
	for hero in listed:
		var placed := placing and RunState.is_on_board(hero)
		var cost: int = hero_cost.call(hero) if placing and not placed and hero_cost.is_valid() else 0
		var icon := _add_icon(_bench, hero, cost)
		if docked:
			icon.name = "Hero_%d" % hero.uid
			if placed:
				(icon as PrepTile).mark_placed()
		icon.draggable = true
		icon.clicked.connect(_on_hero_clicked)
		icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			if data.has("hero_cell"):
				return placing and not RunState.is_on_board(i.piece)
			var card: CardInstance = data.get("card")
			return _is_gear(card) or (_is_hero(card) and card != i.piece and not i.piece.is_you)
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void:
			if data.has("hero_cell"):
				var carried: CardInstance = RunState.board[data["hero_cell"]]
				if RunState.are_mergeable_heroes(i.piece, carried):
					request_merge(i.piece, carried)
				else:
					bench_requested.emit(carried)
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
	if docked:
		if listed.is_empty():
			var empty := UiKit.label("Bench empty", 15, UiKit.MUTED)
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_bench.grid.add_child(empty)
		_fit_chooser()
	select(selected)


## Opens the confirm popup for merging two heroes or fusing two skills, or says why not.
## With `on_swap` the popup also offers to only swap places.
func request_merge(target: CardInstance, moved: CardInstance, on_swap: Callable = Callable()) -> void:
	put_down()
	var heroes := _is_hero(target)
	var possible := RunState.can_merge_heroes(target, moved) if heroes else RunState.can_fuse_skills(target, moved)
	if not possible:
		if heroes and RunState.are_mergeable_heroes(target, moved):
			notice.emit(RunState.NO_MERGE_LEFT)
		elif heroes:
			notice.emit("Merging needs one Nature and one Mech hero.")
		else:
			notice.emit("These can't be fused: a fused skill holds two skills already.")
		return
	var popup := MergePopup.new().setup(target, moved)
	popup.on_swap = on_swap
	popup.confirmed.connect(_merge)
	(popup_host if popup_host != null else self).add_child(popup)


func _merge(keep: CardInstance, other: CardInstance, choice: Dictionary = {}) -> void:
	var heroes := _is_hero(keep)
	var message := RunState.merge_heroes(keep, other, choice.get("dropped", [] as Array[int]), choice.get("pick", -1)) if heroes else RunState.fuse_skills(keep, other)
	if heroes:
		selected = keep
	refresh()
	changed.emit()
	notice.emit(message)
	Sfx.play("merge")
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
	if docked:
		show_details(false)
	_ghost = Control.new()
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.top_level = true
	_ghost.z_index = 100
	var picture := PieceIcon.make_picture(piece.data, PieceIcon.PICTURE, UnitSprite.merged_look(piece), piece.level)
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and docked and hero_panel != null:
		var data: Variant = get_viewport().gui_get_drag_data()
		if data is Dictionary and (data.has("card") or data.has("hero_cell")):
			# Deferred: the drag may start on a slot of the panel itself.
			show_details.call_deferred(false)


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
	var icon: PieceIcon
	if docked:
		var can: bool = cost == 0 or not affordable.is_valid() or affordable.call(piece)
		icon = PrepTile.new().setup_large(piece, cost, can)
	else:
		icon = PieceIcon.new().setup(piece, "", cost)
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
		notice.emit(RunState.NO_MERGE_LEFT if RunState.are_mergeable_heroes(icon.piece, moved)
			else "Merging needs one Nature and one Mech hero.")
	var was_held := held == icon.piece
	select(icon.piece)
	# Like a click on the field: a placed hero only shows its details, dragging moves it.
	if was_held or icon.piece.is_you or (docked and RunState.is_on_board(icon.piece)):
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
