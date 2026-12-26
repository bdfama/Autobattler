class_name BattlePreparation
extends RefCounted
## The preparation before a fight: equip and place steps, carrying, dropping and merging heroes.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## The first step: hand out skills.
func open_equip() -> void:
	_open_step(BattleScreen.Phase.EQUIP)


## The second step: put the heroes on the field.
func open_place() -> void:
	_open_step(BattleScreen.Phase.PLACE)
	_pick_up_only_hero()


func _open_step(step: BattleScreen.Phase) -> void:
	if not screen.preparing():
		return
	screen._put_everything_down()
	_deselect()
	screen.phase = step
	screen._board.show_spots = step == BattleScreen.Phase.PLACE
	screen._board.show_zones = false
	screen._board.highlight_cells([] as Array[Vector2i])
	screen._team.show_equip(step == BattleScreen.Phase.EQUIP)
	_show_prep_board()
	_update_step()
	screen._cards._update_hint()
	_sync_prep_ui()


## Empty board and just one hero that can be placed (the first fight): it is in the hand already.
func _pick_up_only_hero() -> void:
	if screen.phase != BattleScreen.Phase.PLACE or not RunState.board.is_empty() or not RunState.places_heroes():
		return
	var ready := RunState.bench().filter(func(c: CardInstance) -> bool:
		return c.data.kind == CardData.Kind.HERO and not c.data.is_totem() and _hero_cost(c) <= screen.energy)
	if ready.size() == 1:
		screen._team.pick_up(ready[0])


## Merging spells just before the fight, like heroes on the board.
func _open_spell_merge() -> void:
	screen._put_everything_down()
	_deselect()
	SpellMergePicker.open(screen, func(kept: CardInstance, gone: CardInstance) -> void:
		screen.deck.merge(kept, gone)
		screen._refresh_hand()
		_sync_prep_ui())


## The title of the row and its button, with the count of places.
func _update_step() -> void:
	var places := "Totems"
	if RunState.places_heroes():
		places = "Heroes %d/%d" % [_heroes_placed(), RunState.board_limit()]
	screen._heroes_button.text = places
	screen._team.row.set_title(places)


## True if a bench hero (or totem) can be put on the field or merged.
func _has_placeable() -> bool:
	return RunState.bench().any(func(hero: CardInstance) -> bool:
		return screen._team.has_partner(hero) or _valid_cells({"card": hero}).size() > 0)


## True while placing is the obvious next step: someone can be placed, or nobody stands there.
func _wants_placing() -> bool:
	return _has_placeable() or (RunState.places_heroes() and _heroes_placed() == 0 and not RunState.heroes().is_empty())


## Heroes (else the hand) below the field.
func _shows_heroes() -> bool:
	if RunState.board_pieces().is_empty():
		return false
	return screen._lies == BattleScreen.Lies.HEROES or (screen._lies == BattleScreen.Lies.AUTO and _has_placeable())


func show_heroes() -> void:
	_show_below(BattleScreen.Lies.HEROES)


func show_hand() -> void:
	_show_below(BattleScreen.Lies.HAND)


func _show_below(what: BattleScreen.Lies) -> void:
	screen._put_everything_down()
	screen._lies = what
	screen._team.show_details(false)
	_sync_prep_ui()


## A click beside everything closes the summary.
func _on_field_clicked() -> void:
	_deselect()
	_sync_prep_ui()


## The tutorial's merge is not done yet: says so, and the fight does not start.
func _start_refused() -> bool:
	if not RunState.tutorial.must_merge(RunState):
		return false
	screen._team.put_down()
	screen._team.notice.emit("Merge your two heroes first.")
	return true


## Decides what of the preparation UI is on screen.
func _sync_prep_ui() -> void:
	if not screen.preparing():
		return
	_sync_granted()
	screen._bench_places.visible = screen.phase == BattleScreen.Phase.PLACE and RunState.places_heroes()
	if screen._bench_places.visible:
		screen._bench_places.rebuild()
	var carried := _carried()
	var merge := RunState.merges_left > 0 and SpellMergePicker.possible()
	var placing := screen.phase == BattleScreen.Phase.PLACE
	screen._heroes_button.visible = placing and not RunState.board_pieces().is_empty()
	screen._hand_button.visible = placing
	screen._merge_button.visible = placing and merge
	screen._equip_button.visible = placing
	screen._start_button.visible = placing
	_mark_equip()
	if not placing:
		screen._hand_view.visible = false
		screen._team.row.visible = false
		screen._team.show_stash("")
		screen._team.equip_screen.merge_button.visible = merge
		screen._team.equip_screen.set_actions(_wants_placing(), "Place heroes" if RunState.places_heroes() else "To the field")
		screen._team.equip_screen.show_carry(_carried_piece(carried))
		return
	var zone := ""
	var card: CardInstance = carried.get("card")
	if carried.has("hero_cell"):
		var paid: int = screen._paid.get(RunState.board.get(carried["hero_cell"]), 0)
		zone = "Back to bench" + (" (+%d energy)" % paid if paid > 0 else "")
	elif card != null and RunState.holder_of(card) != null:
		zone = "Unequip"
	screen._team.show_stash(zone)
	var heroes := _shows_heroes()
	screen._heroes_button.set_pressed_no_signal(heroes)
	screen._hand_button.set_pressed_no_signal(not heroes)
	screen._team.row.visible = heroes or carried.has("hero_cell")
	screen._team.row.set_carry(carried)
	# The hand steps aside for Details and a carried piece, and comes back by itself.
	screen._hand_view.visible = not (heroes or screen._team.hero_panel.visible or not carried.is_empty())


## What waits on the equip screen: loose skills that fit a free slot, and merges.
func _equip_waiting() -> int:
	var count := 0
	if EquipScreen.skills_waiting():
		var free := 0
		for hero in EquipScreen.shown_heroes():
			free += maxi(hero.item_slots() - hero.items.size(), 0)
		count = mini(RunState.bag().size(), free)
	var merge := (RunState.heroes() + RunState.bag()).any(
		func(piece: CardInstance) -> bool: return not MergeBadge.partners(piece).is_empty())
	return count + (1 if merge else 0)


## A gold rim and a number on the Equip button, so nobody walks past it.
func _mark_equip() -> void:
	var waiting := _equip_waiting()
	var old := screen._equip_button.get_node_or_null("EquipMark")
	if old != null:
		screen._equip_button.remove_child(old)
		old.queue_free()
	for state: String in ["normal", "hover", "pressed"]:
		screen._equip_button.remove_theme_stylebox_override(state)
	screen._equip_button.tooltip_text = "Give skills and merge heroes"
	if waiting == 0:
		return
	screen._equip_button.tooltip_text = "Items to give or heroes to merge: %d" % waiting
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("5a4518")
	rim.border_color = UiKit.GOLD
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(6)
	for state: String in ["normal", "hover", "pressed"]:
		screen._equip_button.add_theme_stylebox_override(state, rim)
	var mark := PanelContainer.new()
	mark.name = "EquipMark"
	var round_style := StyleBoxFlat.new()
	round_style.bg_color = UiKit.GOLD
	round_style.border_color = UiKit.OUTLINE
	round_style.set_border_width_all(2)
	round_style.set_corner_radius_all(12)
	mark.add_theme_stylebox_override("panel", round_style)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := UiKit.small_label(str(waiting), 15, UiKit.OUTLINE)
	number.name = "Count"
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.add_child(number)
	screen._equip_button.add_child(mark)
	mark.position = Vector2(-10, -10)
	mark.size = Vector2(24, 24)


## Skills put on, taken off or placed with their hero change the extra cards, and so do the heroes.
func _sync_granted() -> void:
	var cards := RunState.granted_cards()
	var texts := cards.map(func(c: CardInstance) -> String: return c.data.description)
	if cards != screen.deck.granted or texts != screen._granted_texts:
		screen._granted_texts = texts
		screen.deck.set_granted(cards)
		screen._refresh_hand()


## Drop data of what is being held or dragged, or {}.
func _carried() -> Dictionary:
	if screen._team.held != null:
		# A hero picked up by its badge while it stands on the field moves like a dragged one.
		if screen._team.held.data.kind == CardData.Kind.HERO and RunState.is_on_board(screen._team.held):
			return {"hero_cell": RunState.hero_cell(screen._team.held)}
		return {"card": screen._team.held}
	var data: Variant = screen.get_viewport().gui_get_drag_data() if screen.get_viewport().gui_is_dragging() else null
	return data if data is Dictionary and (data.has("card") or data.has("hero_cell")) else {}


## The piece behind the drop data, also for one carried from the field.
func _carried_piece(carried: Dictionary) -> CardInstance:
	return RunState.board.get(carried["hero_cell"]) if carried.has("hero_cell") else carried.get("card")


## Own cells where what is carried can go. Heroes only light up where a merge works.
func _valid_cells(carried: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if carried.is_empty():
		return cells
	var card: CardInstance = carried.get("card")
	for y in range(BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT):
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if not _can_drop(cell, carried):
				continue
			if card != null and _is_merge_drop(cell, card) and not RunState.can_merge_heroes(RunState.board[cell], card) \
					and not _can_swap(cell, card):
				continue
			cells.append(cell)
	return cells


## Closes the hero summary and Details.
func _deselect() -> void:
	screen._look.close_enemy()
	screen._shown_unit = null
	screen._team.select(null)


func _show_prep_board() -> void:
	screen._board.clear_tokens()
	screen._tokens.clear()
	for cell: Vector2i in RunState.board:
		var card: CardInstance = RunState.board[cell]
		var token := UnitToken.new().setup(card.data.unit.display_name, card.data.unit.element, card.data.unit.art,
			card.level, false, card.items.size())
		token.set_origin(card.origin, true, UnitSprite.merged_look(card))
		token.draggable = true
		token.clicked.connect(screen._team.select.bind(card))
		token.set_meta(&"hero", card)
		token.set_hp(int(round((1.0 - card.wound) * 100)), 100)
		var shown := RunState.preview_unit(card)
		token.set_statuses(UnitToken.badges_of(shown))
		token.set_block(UnitToken.start_block(shown), shown.max_hp)
		token.tooltip_text = _unit_tip(card.data.unit.display_name, card.level)
		screen._board.add_token(token, cell)
	var look := screen._look._enemy_look()
	for slot in RunState.first_encounter().enemies:
		if slot == null or slot.unit == null:
			continue
		var token := UnitToken.new()
		token.body_scale = slot.unit.board_scale
		token.setup(slot.unit.display_name, slot.unit.element, slot.unit.art, slot.level, true)
		token.set_animation(slot.unit.sprite_frames)
		token.tooltip_text = _unit_tip(slot.unit.display_name, slot.level)
		token.mouse_filter = Control.MOUSE_FILTER_PASS
		screen._board.add_token(token, slot.cell)
		for unit in look.units:
			if unit.team == BattleSim.Team.ENEMY and unit.cell == slot.cell:
				token.set_block(UnitToken.start_block(unit), unit.max_hp)
				token.set_weak_to(Matchup.weak_to(look, unit))
				if look.trick_rules != null and look.trick_rules.leader == unit:
					token.set_title(look.trick_rules.data.display_name)
				elif unit.is_elite:
					token.set_title("Elite")
		token.clicked.connect(screen._look._show_waiting_enemy.bind(token))
	screen._matchup.reset()


## The short hover text of a unit: name and level; the token adds its statuses. Everything else is in the panel a click opens.
func _unit_tip(unit_name: String, level: int) -> String:
	return "%s Lv%d" % [unit_name, level]


## Energy to put a piece on the board: heroes are free, totems are not. What was already there stays free.
func _hero_cost(hero: CardInstance) -> int:
	return 0 if screen._free_heroes.has(hero) else RunState.place_cost(hero)


## True if every hero place of this world is taken (totems need none).
func _places_full(card: CardInstance) -> bool:
	return card.data.kind == CardData.Kind.HERO and not card.data.is_totem() and not RunState.is_on_board(card) \
		and _heroes_placed() >= RunState.board_limit()


func _heroes_placed() -> int:
	return RunState.board.values().filter(func(c: CardInstance) -> bool: return not c.data.is_totem()).size()


func _places_hint() -> String:
	return "All %d hero slots are taken. Bench one first." % RunState.board_limit() if RunState.board_limit() > 1 \
		else "You have 1 hero slot. Bench your hero first."


## A bench hero may take the place of the hero it is dropped on, unless that would need a place too many.
func _can_swap(cell: Vector2i, card: CardInstance) -> bool:
	var other: CardInstance = RunState.board[cell]
	var freed := 0 if other.data.is_totem() else 1
	var needed := 0 if card.data.is_totem() else 1
	return _heroes_placed() - freed + needed <= RunState.board_limit() \
		and _hero_cost(card) <= screen.energy + int(screen._paid.get(other, 0))


## The hero on `cell` goes to the bench and `card` takes its place.
func _swap_with_bench(cell: Vector2i, card: CardInstance) -> void:
	if not _can_swap(cell, card):
		return
	_bench_hero(RunState.board[cell])
	_on_drop(cell, {"card": card})


func _can_drop(cell: Vector2i, data: Dictionary) -> bool:
	if not screen.preparing() or not screen._board.layout.has_cell(cell):
		return false
	if data.has("hero_cell"):
		return BattleSim.is_player_cell(cell)
	var card: CardInstance = data.get("card")
	if card == null:
		return false
	if _is_merge_drop(cell, card):
		return true
	if card.data.kind == CardData.Kind.HERO:
		return _hero_cost(card) <= screen.energy and BattleSim.is_player_cell(cell) and not RunState.board.has(cell) \
			and not _places_full(card)
	return card.data.is_gear() and RunState.board.has(cell) and not RunState.board[cell].items.has(card)


## A bench hero put on a hero on the board: merge them (or say why not).
func _is_merge_drop(cell: Vector2i, card: CardInstance) -> bool:
	return screen.preparing() and card.data.kind == CardData.Kind.HERO and RunState.board.has(cell) \
		and RunState.board[cell] != card and not RunState.is_on_board(card)


## A board hero dragged onto another one it can merge with.
func _is_board_merge(from: Vector2i, to: Vector2i) -> bool:
	return RunState.board.has(from) and RunState.board.has(to) \
		and RunState.can_merge_heroes(RunState.board[to], RunState.board[from])


## Heroes may have been merged: refund the energy of those that are gone, unless the
## merged hero came from the bench and took over the paid place.
func _on_team_changed() -> void:
	var arrived: CardInstance = null
	for hero: CardInstance in RunState.board.values():
		if not screen._free_heroes.has(hero):
			arrived = hero
			screen._free_heroes.append(hero)
	for hero: CardInstance in screen._paid.keys():
		if not RunState.deck.has(hero):
			if arrived != null:
				screen._paid[arrived] = screen._paid[hero]
			else:
				screen.energy += screen._paid[hero]
			screen._paid.erase(hero)
	screen._free_heroes = screen._free_heroes.filter(func(h: CardInstance) -> bool: return RunState.deck.has(h))
	_show_prep_board()
	screen._refresh_hand()
	_update_step()
	_sync_prep_ui()


func _on_drop(cell: Vector2i, data: Dictionary) -> void:
	if data.has("hero_cell"):
		var from: Vector2i = data["hero_cell"]
		if _is_board_merge(from, cell):
			screen._team.request_merge(RunState.board[cell], RunState.board[from], _swap_heroes.bind(from, cell))
			return
		if RunState.board.has(from) and RunState.board.has(cell):
			screen._note_no_merge(RunState.board[from], RunState.board[cell])
		screen._team.put_down()
		_swap_heroes(from, cell)
		Sfx.play("card")
		return
	else:
		var card: CardInstance = data["card"]
		if _is_merge_drop(cell, card):
			if RunState.can_merge_heroes(RunState.board[cell], card):
				screen._team.request_merge(RunState.board[cell], card,
					_swap_with_bench.bind(cell, card) if _can_swap(cell, card) else Callable())
			else:
				screen._team.put_down()
				screen._note_no_merge(RunState.board[cell], card)
				_swap_with_bench(cell, card)
				Sfx.play("card")
			return
		if card.data.is_gear():
			screen._team.equip(card, RunState.board[cell]) # Redraws through `changed`.
			Sfx.play("card")
			return
		var cost := _hero_cost(card)
		if RunState.place_hero(card, cell):
			Sfx.play("card")
			screen.energy -= cost
			if not screen._free_heroes.has(card):
				screen._free_heroes.append(card)
				screen._paid[card] = cost
			screen._team.selected = card
			screen._team.put_down()
	_refresh_team()


## Moves a board hero to another cell; a hero that stands there takes its place.
func _swap_heroes(from: Vector2i, to: Vector2i) -> void:
	screen._team.selected = RunState.board.get(from)
	RunState.move_hero(from, to)
	_refresh_team()


## Back to the bench. Energy paid for the hero in this preparation is refunded.
func _bench_hero(hero: CardInstance) -> void:
	if not screen.preparing() or not RunState.bench_hero(hero):
		return
	if screen._paid.has(hero):
		screen.energy += screen._paid[hero]
		screen._paid.erase(hero)
		screen._free_heroes.erase(hero)
	_refresh_team()


func _refresh_team() -> void:
	_show_prep_board()
	screen._team.refresh()
	screen._refresh_hand()
	screen._show_start_mult()
	_update_step()
	_sync_prep_ui()


## Used by tests and by clicking: places a hero card on the first free cell of its preferred zone.
func auto_place(card: CardInstance) -> bool:
	var rows := {UnitData.Zone.FRONT: [5, 6], UnitData.Zone.MIDDLE: [7], UnitData.Zone.BACK: [8, 9]}
	for row in rows[card.data.unit.preferred_zone] + [5, 6, 7, 8, 9]:
		for x in [3, 2, 4, 1, 5, 0, 6]:
			var cell := Vector2i(x, row)
			if not RunState.board.has(cell) and _can_drop(cell, {"card": card}):
				_on_drop(cell, {"card": card})
				return true
	return false


func _on_held_changed(piece: CardInstance) -> void:
	screen._you_bar.set_highlight(piece != null and piece.data.is_gear() and RunState.you.item_slots() > 0)
	_update_spots(_carried(), screen.get_global_mouse_position())
	screen._cards._update_hint()
	_sync_prep_ui()


## Dots on the free cells during the heroes step; while something is carried every cell it can
## go to glows, and the one it would land on when let go at `point` glows strongest.
func _update_spots(carried: Dictionary, point: Vector2) -> void:
	var card: CardInstance = carried.get("card")
	var hero := carried.has("hero_cell") or (card != null and card.data.kind == CardData.Kind.HERO)
	screen._board.show_spots = screen.phase == BattleScreen.Phase.PLACE or hero
	screen._board.show_zones = hero and screen.preparing()
	screen._board.highlight_cells(_valid_cells(carried))
	var landing := _landing_cell(carried, point)
	if landing != screen._board.landing:
		screen._board.landing = landing
		screen._cards._update_hint()


func _landing_cell(carried: Dictionary, point: Vector2) -> Vector2i:
	var none := Vector2i(-1, -1)
	if carried.is_empty() or screen._ui_covers(point):
		return none
	var token := screen._board.token_at(point)
	var cell := screen._board.cell_at(point) if token == null else screen._board.drop_target(token.cell, point, carried)
	if cell == none or not _can_drop(cell, carried):
		return none
	var card: CardInstance = carried.get("card")
	if card != null and _is_merge_drop(cell, card) and not RunState.can_merge_heroes(RunState.board[cell], card) \
			and not _can_swap(cell, card):
		return none
	return cell
