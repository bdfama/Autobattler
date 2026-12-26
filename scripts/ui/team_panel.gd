class_name TeamPanel
extends Control
## The bench with heroes, the bag with items and skills, and the HeroPanel of the selected
## hero (or you). Gear moves for free until a fight locks it: click it and click where it
## should go, or drag it. A skill on a skill fuses them, a hero on a hero merges them
## (MergePopup).
## The battle screen uses it `docked`: the EquipScreen (first step, `show_equip`), the HeroRow
## below the field (second step), a HeroSummary top left (the HeroPanel is its popup) and a drop
## zone over the row while something from the field is carried.
## On the map the Heroes tab of TeamScreen is a `HeroesTab`, which only draws it differently.

## The team changed (gear moved). The owner redraws what depends on it.
signal changed
## A piece was picked up by clicking (null = put down).
signal held_changed(piece: CardInstance)
## A hero on the board should go back to the bench.
signal bench_requested(hero: CardInstance)
## Why something did not work, for the screen's hint line.
signal notice(text: String)
## The HeroPanel on the battle screen, under the summary and above the front cells near you.
const DETAILS_AT := Vector2(12, 232)
const BENCH_AREA := Vector2(640, 220)
const BAG_AREA := Vector2(548, 220)
const SCREEN := Vector2(1280, 720)
const STASH := Rect2(340, 578, 780, 140) ## Drop zone for what comes off the field.
## Heroes per row off the battle screen.
const LIST_COLUMNS := 5

## Battle preparation: heroes can be picked up and benched; the bench is listed first, then who is
## on the field already.
## Off (map): every hero is listed and only gear moves.
var placing: bool = true
## Battle layout, see above. Set before adding to the tree.
var docked: bool = false
var summary: HeroSummary
var held: CardInstance
var selected: CardInstance
## Energy it costs to place a hero (shown on the bench): func(hero) -> int.
var hero_cost: Callable
## Docked: false marks a bench hero that costs too much: func(hero) -> bool.
var affordable: Callable
## Docked: whether a bench hero may take the place of one on the field: func(field, bench) -> bool.
var can_swap: Callable
## Docked: they change places: func(field, bench). Not set = heroes don't swap here.
var swap_places: Callable
var equip_screen: EquipScreen
var row: HeroRow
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
	_bench = PieceArea.new().setup(LIST_COLUMNS, BENCH_AREA, UiKit.TRIM)
	_bag = PieceArea.new().setup(LIST_COLUMNS, BAG_AREA, UiKit.TRIM)
	add_child(_bench)
	add_child(_bag)


## Shows the selected hero off the battle screen (null = nothing selected).
func _show_hero(_hero: CardInstance, _unit: BattleUnit) -> void:
	pass


func _open_skills(hero: CardInstance) -> void:
	var popup := SkillPicker.open(popup_host if popup_host != null else self, hero, _read_only)
	popup.changed.connect(func() -> void:
		select(hero)
		changed.emit())


func _build_docked() -> void:
	hero_panel = HeroPanel.new()
	add_child(hero_panel)
	hero_panel.skills_requested.connect(_open_skills)
	stash = PieceArea.new().setup(1, STASH.size, UiKit.GOLD)
	stash.name = "Stash"
	stash.position = STASH.position
	stash.visible = false
	_stash_label = UiKit.heading("", 18)
	_stash_label.custom_minimum_size = Vector2(STASH.size.x - 24, STASH.size.y - 16)
	_stash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stash_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP # The cards lie over the rest.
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
	row = HeroRow.new().setup(self)
	row.visible = false
	add_child(row)
	equip_screen = EquipScreen.new().setup(self)
	equip_screen.visible = false
	equip_screen.z_index = 3 # Above the field and what lies beside it.
	add_child(equip_screen)
	summary = HeroSummary.new()
	summary.position = Vector2(12, 56)
	summary.details_requested.connect(func() -> void: show_details(not hero_panel.visible))
	add_child(summary)
	hero_panel.position = DETAILS_AT
	hero_panel.z_index = 4 # Above the bars of the units and the equip screen.
	summary.z_index = 3
	stash.z_index = 2
	row.z_index = 2
	move_child(hero_panel, -1)
	_close_details = UiKit.button("Close", close_details, 80)
	_close_details.custom_minimum_size.y = 30
	_close_details.z_index = 4
	add_child(_close_details)
	show_details(false)


## True while the equip screen is up.
func equipping() -> bool:
	return equip_screen != null and equip_screen.visible


## Opens or leaves the equip screen.
func show_equip(on: bool) -> void:
	put_down()
	equip_screen.visible = on
	equip_screen.say("")
	refresh()


## Closes Details. On the equip screen there is no summary, so nothing stays selected.
func close_details() -> void:
	if equipping():
		select(null)
	else:
		show_details(false)


## The heroes of the row: the bench first, then the ones on the field.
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
	if on:
		hero_panel.position = _details_position()
		_close_details.position = hero_panel.position + Vector2(hero_panel.custom_minimum_size.x + 4, 0)
	hero_panel.visible = on
	_close_details.visible = on
	if equip_screen != null:
		equip_screen.set_shade(on)


## Top left, or in the middle of the equip screen.
func _details_position() -> Vector2:
	if not equipping():
		return DETAILS_AT
	var width := hero_panel.custom_minimum_size.x
	return Vector2(maxf(roundf((SCREEN.x - width - 84.0) / 2.0), 8.0), 190.0)


## True if a screen position is on one of the docked panels, not on the board behind it.
func covers(global_point: Vector2) -> bool:
	if not docked:
		return false
	var panels: Array[Control] = [summary, hero_panel, _close_details, equip_screen, stash]
	return row.covers(global_point) or panels.any(func(c: Control) -> bool:
		return c.is_visible_in_tree() and c.get_global_rect().has_point(global_point))


## During a fight only the hero panel stays, and gear can't be moved.
func set_fight_mode() -> void:
	put_down()
	_read_only = true
	if docked:
		equip_screen.visible = false
		row.visible = false
		stash.visible = false
	else:
		_bench.visible = false
		_bag.visible = false


## `unit` is the live unit during a fight.
func select(hero: CardInstance, unit: BattleUnit = null) -> void:
	selected = hero
	if hero == null:
		if docked:
			hero_panel.show_empty()
			summary.visible = false
			show_details(false)
		else:
			_show_hero(null, null)
		return
	var shown := unit if unit != null else RunState.preview_unit(hero)
	if not docked:
		_show_hero(hero, shown)
		return
	# Before show_hero, which fits the panel to it.
	hero_panel.custom_minimum_size = HeroPanel.size_for(hero)
	hero_panel.size = hero_panel.custom_minimum_size
	if hero_panel.visible:
		show_details(true)
	hero_panel.show_hero(hero, shown)
	_wire_slots(hero_panel.slots)
	summary.visible = not equipping()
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


func refresh() -> void:
	if _read_only:
		return
	if selected != null and not selected.is_you and not RunState.deck.has(selected):
		selected = null # Merged away.
	if docked:
		row.rebuild()
		if equipping():
			equip_screen.rebuild()
	else:
		_refresh_list()
	select(selected)


## The list and bag off the battle screen.
func _refresh_list() -> void:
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
		var icon := _add_icon(_bench, hero, 0)
		icon.draggable = true
		icon.clicked.connect(_on_hero_clicked)
		icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			var card: CardInstance = data.get("card")
			return (_is_gear(card) and not _no_gear(i.piece)) or (_is_hero(card) and card != i.piece and not i.piece.is_you)
		icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void: drop_on_hero(data["card"], i.piece))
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


## A dragged piece let go on a hero (or you): a hero merges, gear goes into `slot` (-1 = any).
func drop_on_hero(piece: CardInstance, hero: CardInstance, slot: int = -1) -> void:
	if _is_hero(piece):
		drop_hero(piece, hero)
	else:
		equip(piece, hero, slot)


## One hero put on another: merge them if they can, else the one on the field and the one on
## the bench change places, else say why not.
func drop_hero(moved: CardInstance, target: CardInstance) -> void:
	put_down()
	if moved == target or target.is_you:
		return
	var pair: Array[CardInstance] = [] # [on the field, on the bench]
	if swap_places.is_valid() and RunState.is_on_board(moved) != RunState.is_on_board(target):
		pair.append_array([moved, target] if RunState.is_on_board(moved) else [target, moved])
	var swaps: bool = not pair.is_empty() and can_swap.call(pair[0], pair[1])
	if RunState.can_merge_heroes(target, moved):
		request_merge(target, moved, swap_places.bind(pair[0], pair[1]) if swaps else Callable())
	elif pair.is_empty():
		request_merge(target, moved) # Says why not.
	elif swaps:
		var spent := RunState.are_mergeable_heroes(target, moved)
		swap_places.call(pair[0], pair[1])
		Sfx.play("card")
		if spent:
			notice.emit.call_deferred(RunState.NO_MERGE_LEFT) # The end of a drag clears the hint.
	else:
		notice.emit.call_deferred("No room or energy to swap them.")


## The Merge or Fuse badge of `piece`: with one partner the popup opens, with several the piece
## is picked up, the partners glow and the next click chooses.
func use_badge(piece: CardInstance) -> void:
	if held == piece:
		put_down()
		return
	var partners := MergeBadge.partners(piece)
	if partners.size() > 1:
		pick_up(piece)
	elif partners.size() == 1:
		if _is_hero(piece):
			drop_hero(partners[0], piece)
		else:
			request_merge(piece, partners[0])


## True if `gear` can go into `slot` of this hero (-1 = into any of them), as RunState.equip.
static func accepts(gear: CardInstance, hero: CardInstance, slot: int = -1) -> bool:
	if not _is_gear(gear) or hero.item_slots() <= 0 or hero.items.has(gear) \
			or (gear.locked and RunState.holder_of(gear) != null):
		return false
	if slot >= hero.item_slots():
		return false
	if slot >= 0 and slot < hero.items.size():
		return not hero.items[slot].locked
	return hero.has_free_item_slot() or (slot < 0 and hero.items.any(func(i: CardInstance) -> bool: return not i.locked))


## A panel of the equip screen: what is held goes onto the hero, else the hero is picked up.
## You can't be moved, so your panel shows your details.
func click_equip_hero(icon: PieceIcon) -> void:
	var hero := icon.piece
	if _is_gear(held):
		equip(held, hero)
	elif _is_hero(held) and held != hero and not hero.is_you:
		drop_hero(held, hero)
	elif held == hero:
		put_down()
	elif hero.is_you or _read_only:
		_show_on_equip(hero)
	else:
		pick_up(hero)


## The portrait on a panel shows the details; something held goes onto the hero first.
func click_equip_portrait(card: EquipCard) -> void:
	if _is_gear(held) or (_is_hero(held) and held != card.piece):
		click_equip_hero(card)
	else:
		_show_on_equip(card.piece)


func _show_on_equip(hero: CardInstance) -> void:
	put_down()
	select(hero)
	show_details(true)


## A slot of the equip screen.
func click_equip_slot(icon: PieceIcon) -> void:
	var slot := icon as EquipSlot
	if _is_hero(held):
		for card in equip_screen.cards:
			if card.piece == slot.holder:
				click_equip_hero(card)
				return
	if held != null and held == icon.piece:
		put_down()
	elif icon.locked:
		notice.emit("This slot opens at %s." % HeroPanel.slot_caption(slot.holder, slot.slot).to_lower())
	elif _is_gear(held):
		equip(held, slot.holder, slot.slot)
	elif icon.piece == null:
		_show_on_equip(slot.holder)
	elif icon.piece.locked:
		notice.emit(UiKit.LOCK_REASON)
	else:
		pick_up(icon.piece)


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
			notice.emit("Skills don't fuse." if not BattleSim.hero_pairs else "These can't be fused: a fused skill holds two skills already.")
		return
	# The tutorial's merge keeps the hero its shop sells, whichever was dragged.
	var planned: Array[CardInstance] = []
	if heroes and RunState.tutorial.must_merge(RunState):
		planned = RunState.tutorial.merge_pair(RunState)
	var keeps_moved := not planned.is_empty() and planned[0] == moved
	var popup := MergePopup.new().setup(moved if keeps_moved else target, target if keeps_moved else moved)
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
			var why := RunState.gear_refusal(gear, hero)
			notice.emit(why if why != "" else UiKit.LOCK_REASON if stuck else "There is no free skill slot.")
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
	_ghost.add_child(PieceIcon.make_carried(piece))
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
	var icon := PieceIcon.new().setup(piece, "", cost)
	area.grid.add_child(icon)
	return icon


static func _is_gear(piece: CardInstance) -> bool:
	return piece != null and not piece.is_you and piece.data.is_gear()


## The Warrior holds no items: no drop or click target.
static func _no_gear(piece: CardInstance) -> bool:
	return piece.is_you and piece.item_slots() <= 0


static func _is_hero(piece: CardInstance) -> bool:
	return piece != null and not piece.is_you and piece.data.kind == CardData.Kind.HERO


## Two skills that are both in the bag.
static func _is_fusion(a: CardInstance, b: CardInstance) -> bool:
	return a != b and _is_gear(a) and _is_gear(b) and a.data.kind == CardData.Kind.SKILL \
		and b.data.kind == CardData.Kind.SKILL and RunState.holder_of(a) == null and RunState.holder_of(b) == null


func _on_hero_clicked(icon: PieceIcon) -> void:
	if _is_gear(held) and not _no_gear(icon.piece):
		equip(held, icon.piece)
		return
	if _is_hero(held) and held != icon.piece and not icon.piece.is_you:
		drop_hero(held, icon.piece)
		return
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
