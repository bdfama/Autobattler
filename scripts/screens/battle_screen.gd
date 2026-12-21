extends Control
## Preparation and fight on the board.
## Prep: click a hero or item card to pick it up and click a cell to put it down (or drag it),
## then press Start.
## Fight: the BattleSim advances 10 ticks per second; click spell cards to cast them.

enum Phase { PREP, FIGHT, DONE }

var phase: Phase = Phase.PREP
var energy: int = 0
var hand: Array[CardInstance] = []
var pile: Array[CardInstance] = []
## Spells cast this fight that still have uses; shuffled back in when the pile runs out.
var discard: Array[CardInstance] = []
var sim: BattleSim
var speed: float = 1.0

var _board: BoardView
var _tokens: Dictionary = {} ## unit id -> UnitToken
var _hand_row: HBoxContainer
var _energy_label: Label
var _player_hp: ProgressBar
var _player_label: Label
var _hint: Label
var _log: RichTextLabel
var _start_button: Button
var _speed_row: HBoxContainer
var _accumulator: float = 0.0
var _hand_views: Array[CardView] = []
## Card picked up by clicking it (TFT style); it follows the pointer until placed.
var _held: CardInstance
var _ghost: Control
## Seconds until the next +1 energy during the fight.
var _regen_left: float = 0.0
var _fx: BattleFx
## While true the sim waits (a spell is flying, or hit-stop).
var _fx_hold: bool = false
## Slow motion after big hits (1.0 = normal).
var _time_scale: float = 1.0


func _ready() -> void:
	var drawn := RunState.draw_hand()
	hand = drawn
	pile.assign(RunState.draw_pile().filter(func(c: CardInstance) -> bool: return not drawn.has(c)))
	_shuffle(pile)
	energy = RunState.energy_per_fight()
	_build_ui()
	_fx = BattleFx.new()
	_fx.shake_target = self
	add_child(_fx)
	_show_prep_board()
	_refresh_hand()
	_refresh_player(RunState.hp, RunState.max_hp, 0, "")
	_write("[color=#d9a531]%s[/color] — %s" % [RunState.current_encounter().display_name, RunState.current_encounter().describe()])
	_write("Click a hero to pick it up, then click a cell on your side. Items go onto a hero. Spells are cast during the fight.")


func _build_ui() -> void:
	UiKit.run_header(self)
	_board = BoardView.new()
	_board.position = Vector2(70, 50)
	_board.can_drop_check = _can_drop
	_board.dropped.connect(_on_drop)
	add_child(_board)

	var player_box := VBoxContainer.new()
	player_box.position = Vector2(70, 618)
	player_box.custom_minimum_size = Vector2(BoardView.CELL * BattleSim.BOARD_WIDTH, 0)
	add_child(player_box)
	_player_label = UiKit.label("", 16, UiKit.INK)
	player_box.add_child(_player_label)
	_player_hp = ProgressBar.new()
	_player_hp.show_percentage = false
	_player_hp.custom_minimum_size = Vector2(BoardView.CELL * BattleSim.BOARD_WIDTH - 2, 16)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d23b3b")
	_player_hp.add_theme_stylebox_override("fill", fill)
	player_box.add_child(_player_hp)

	var right := 500.0
	_energy_label = UiKit.label("", 26, UiKit.GOLD)
	_energy_label.position = Vector2(right, 50)
	add_child(_energy_label)
	_hint = UiKit.label("", 15, UiKit.MUTED)
	_hint.position = Vector2(right + 290, 58)
	add_child(_hint)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.position = Vector2(right, 100)
	_log.size = Vector2(760, 204)
	_log.add_theme_font_size_override("normal_font_size", 14)
	add_child(_log)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.position = Vector2(right, 318)
	hand_scroll.size = Vector2(760, 200)
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(hand_scroll)
	_hand_row = HBoxContainer.new()
	_hand_row.add_theme_constant_override("separation", 8)
	hand_scroll.add_child(_hand_row)

	var controls := HBoxContainer.new()
	controls.position = Vector2(right, 540)
	controls.add_theme_constant_override("separation", 10)
	add_child(controls)
	_start_button = UiKit.button("Start battle", _start_fight, 200)
	controls.add_child(_start_button)
	controls.add_child(UiKit.button("Deck", func() -> void:
		add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck")), 100))
	_speed_row = HBoxContainer.new()
	_speed_row.add_theme_constant_override("separation", 6)
	for s in [1.0, 2.0, 4.0]:
		_speed_row.add_child(UiKit.button("%dx" % int(s), func() -> void: speed = s, 60))
	_speed_row.add_child(UiKit.button("Retreat", func() -> void:
		if phase == Phase.FIGHT:
			sim.retreat()
			_apply_events(sim.take_events()), 100))
	_speed_row.visible = false
	controls.add_child(_speed_row)


# ---------------------------------------------------------------- preparation

func _show_prep_board() -> void:
	_board.clear_tokens()
	_tokens.clear()
	for cell: Vector2i in RunState.board:
		var card: CardInstance = RunState.board[cell]
		var token := UnitToken.new().setup(card.data.unit.display_name, card.data.unit.element, card.data.unit.art,
			card.level, false, card.items.size())
		token.draggable = true
		token.tooltip_text = _hero_tooltip(card)
		token.set_hp(int(round((1.0 - card.wound) * 100)), 100)
		_board.add_token(token, cell)
	for slot in RunState.current_encounter().enemies:
		if slot == null or slot.unit == null:
			continue
		var token := UnitToken.new().setup(slot.unit.display_name, slot.unit.element, slot.unit.art, slot.level, true)
		token.set_animation(slot.unit.sprite_frames)
		token.tooltip_text = "%s Lv%d\n%s" % [slot.unit.display_name, slot.level, slot.unit.describe()]
		token.mouse_filter = Control.MOUSE_FILTER_PASS
		_board.add_token(token, slot.cell)


func _hero_tooltip(card: CardInstance) -> String:
	var text := "%s\n%s" % [card.get_display_name(), card.data.unit.describe()]
	if card.wound > 0.0:
		text += "\nWounded: %d%% HP (heal at a campfire or well)" % int(round((1.0 - card.wound) * 100))
	text += "\nItems %d/%d" % [card.items.size(), card.item_slots()]
	for item in card.items:
		text += "\n- %s: %s" % [item.get_display_name(), item.get_description()]
	text += "\nSkills %d/%d" % [card.skills.size(), card.socket_count()]
	for skill in card.skills:
		text += "\n- %s: %s" % [skill.get_display_name(), skill.get_description()]
	return text


func _can_drop(cell: Vector2i, data: Dictionary) -> bool:
	if phase != Phase.PREP:
		return false
	if data.has("hero_cell"):
		return BattleSim.is_player_cell(cell)
	var card: CardInstance = data.get("card")
	if card == null or card.get_cost() > energy:
		return false
	match card.data.kind:
		CardData.Kind.HERO:
			return BattleSim.is_player_cell(cell) and not RunState.board.has(cell)
		CardData.Kind.ITEM:
			var hero: CardInstance = RunState.board.get(cell)
			return hero != null and hero.has_free_item_slot()
		CardData.Kind.SKILL:
			var skill_hero: CardInstance = RunState.board.get(cell)
			return skill_hero != null and skill_hero.has_free_socket()
	return false


func _on_drop(cell: Vector2i, data: Dictionary) -> void:
	if data.has("hero_cell"):
		RunState.move_hero(data["hero_cell"], cell)
	else:
		var card: CardInstance = data["card"]
		var ok := false
		if card.data.kind == CardData.Kind.HERO:
			ok = RunState.place_hero(card, cell)
		elif card.data.kind == CardData.Kind.ITEM:
			ok = RunState.attach_item(card, RunState.board[cell])
		elif card.data.kind == CardData.Kind.SKILL:
			ok = RunState.attach_skill(card, RunState.board[cell])
		if ok:
			energy -= card.get_cost()
			hand.erase(card)
			_write("You play [b]%s[/b]" % card.get_display_name())
			if card == _held:
				_drop_held()
	_show_prep_board()
	_refresh_hand()


## Used by tests and by clicking: places a hero card on the first free cell of its preferred zone.
func auto_place(card: CardInstance) -> bool:
	var rows := {UnitData.Zone.FRONT: [5, 6], UnitData.Zone.MIDDLE: [7], UnitData.Zone.BACK: [8, 9]}
	for row in rows[card.data.unit.preferred_zone] + [5, 6, 7, 8, 9]:
		for x in [3, 2, 4, 1, 5, 0, 6]:
			var cell := Vector2i(x, row)
			if _can_drop(cell, {"card": card}):
				_on_drop(cell, {"card": card})
				return true
	return false


# ---------------------------------------------------------------- hand

func _refresh_hand() -> void:
	var same := _hand_views.size() == hand.size()
	if same:
		for i in hand.size():
			if not is_instance_valid(_hand_views[i]) or _hand_views[i].instance != hand[i]:
				same = false
				break
	if not same:
		# Rebuild only when the cards changed, so hovering and clicking are not interrupted.
		for child in _hand_row.get_children():
			child.queue_free()
		_hand_views.clear()
		for card in hand:
			var view := CardView.new().setup_instance(card, true, true)
			view.pressed.connect(_on_card_clicked.bind(card))
			_hand_row.add_child(view)
			_hand_views.append(view)
	for view in _hand_views:
		var card := view.instance
		view.draggable = phase == Phase.PREP and _is_placeable(card)
		view.dimmed = not (card.get_cost() <= energy and _is_playable_now(card))
		if card == _held:
			view.modulate = Color(1.3, 1.2, 0.85)
	_update_energy_label()
	if _held != null:
		_hint.text = "Click a highlighted cell (right click: cancel)"
	else:
		_hint.text = "Click or drag heroes and items onto the board" if phase == Phase.PREP else "Click a spell to cast it"


func _update_energy_label() -> void:
	var text := "Energy %d" % energy
	if phase == Phase.FIGHT and energy < RunState.rules.max_energy:
		text += "  (+1 in %ds)" % ceili(maxf(_regen_left, 0.0))
	if _energy_label.text != text:
		_energy_label.text = text


# ---------------------------------------------------------------- pick up and place

func _pick_up(card: CardInstance) -> void:
	_drop_held()
	_held = card
	var art: Texture2D = card.data.art
	var element := card.data.element
	if card.data.kind == CardData.Kind.HERO and card.data.unit != null:
		art = card.data.unit.art
		element = card.data.unit.element
	var token := UnitToken.new().setup(card.data.display_name, element, art, card.level, false)
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in token.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.top_level = true
	token.z_index = 100
	token.modulate = Color(1, 1, 1, 0.85)
	add_child(token)
	_ghost = token
	_move_ghost(get_global_mouse_position())
	var valid: Array[Vector2i] = []
	for y in range(BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT):
		for x in BattleSim.BOARD_WIDTH:
			if _can_drop(Vector2i(x, y), {"card": card}):
				valid.append(Vector2i(x, y))
	_board.highlight_cells(valid)
	if valid.is_empty():
		_write("[color=#aab6d6]No room for %s: %s[/color]" % [card.data.display_name,
			"your side is full." if card.data.kind == CardData.Kind.HERO else "place a hero first, or free a slot (items: 1 per level, skills: 1, 2 from Lv3)."])
	_refresh_hand()


func _drop_held() -> void:
	_held = null
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_board.highlight_cells([] as Array[Vector2i])
	if is_inside_tree() and _hand_row != null:
		_refresh_hand()


func _move_ghost(point: Vector2) -> void:
	if is_instance_valid(_ghost):
		_ghost.global_position = point - Vector2(UnitToken.SIZE, UnitToken.SIZE) / 2.0


func _input(event: InputEvent) -> void:
	if _held == null:
		return
	if event is InputEventMouseMotion:
		_move_ghost(event.global_position)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_drop_held()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_drop_held()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_move_ghost(event.global_position)
			var cell := _board.cell_at(event.global_position)
			if cell == Vector2i(-1, -1):
				return # Clicks outside the board work as usual (e.g. pick another card).
			if _can_drop(cell, {"card": _held}):
				_on_drop(cell, {"card": _held})
			get_viewport().set_input_as_handled()


func _is_placeable(card: CardInstance) -> bool:
	return card.data.kind in [CardData.Kind.HERO, CardData.Kind.ITEM, CardData.Kind.SKILL]


func _is_playable_now(card: CardInstance) -> bool:
	if card.data.kind == CardData.Kind.CURSE:
		return false
	if phase == Phase.PREP:
		return not card.data.is_castable()
	return phase == Phase.FIGHT and card.data.is_castable()


func _on_card_clicked(card: CardInstance) -> void:
	if card.data.kind == CardData.Kind.CURSE:
		_write("[color=#e08ab4]%s is a curse: it can't be played. Remove it at a shop or campfire.[/color]" % card.data.display_name)
		return
	if card.get_cost() > energy and phase != Phase.DONE:
		_write("[color=#ff8a8a]Not enough energy for %s (costs %d, you have %d).[/color]" % [card.data.display_name, card.get_cost(), energy])
		return
	if phase == Phase.PREP and card.data.is_castable():
		_write("[color=#aab6d6]Spells are cast during the fight. Press Start battle first.[/color]")
		return
	if phase == Phase.FIGHT and not card.data.is_castable():
		_write("[color=#aab6d6]Heroes and items can only be played before the fight.[/color]")
		return
	if phase == Phase.PREP and _is_placeable(card):
		if _held == card:
			_drop_held()
		else:
			_pick_up(card)
	elif phase == Phase.FIGHT and card.data.is_castable():
		cast(card)


func cast(card: CardInstance) -> bool:
	if phase != Phase.FIGHT or card.get_cost() > energy or not card.data.is_castable() or _fx_hold:
		return false
	energy -= card.get_cost()
	hand.erase(card)
	sim.play_spell(card)
	_apply_events(sim.take_events())
	if RunState.use_spell(card):
		_write("[color=#aab6d6]%s used its last charge and left your deck.[/color]" % card.data.display_name)
	else:
		discard.append(card)
	_refresh_hand()
	return true


# ---------------------------------------------------------------- fight

func _start_fight() -> void:
	if phase != Phase.PREP:
		return
	_drop_held()
	phase = Phase.FIGHT
	_regen_left = RunState.rules.energy_regen_seconds
	_start_button.visible = false
	_speed_row.visible = true
	var heroes := []
	for cell: Vector2i in RunState.board:
		heroes.append({"card": RunState.board[cell], "cell": cell})
	sim = BattleSim.new(RunState.rules, RunState.hp, RunState.max_hp, heroes, RunState.current_encounter(),
		RunState.floor_number(), RunState.bonuses(), RunState.next_battle_seed(), RunState.act)
	_board.clear_tokens()
	_tokens.clear()
	for unit in sim.units:
		var token := UnitToken.new().setup(unit.display_name, unit.element, unit.data.art, unit.level,
			unit.team == BattleSim.Team.ENEMY, unit.card.items.size() if unit.card else 0)
		token.mouse_filter = Control.MOUSE_FILTER_PASS
		token.tooltip_text = unit.display_name
		_board.add_token(token, unit.cell)
		token.set_animation(unit.data.sprite_frames)
		token.set_hp(unit.hp, unit.max_hp)
		token.set_mana(unit.mana, unit.max_mana, unit.casts_curse)
		if unit.casts_curse:
			token.mark_curser()
		if unit.max_mana > 0:
			token.tooltip_text += "\n" + ("Curses you when its mana is full. Kill it first!" if unit.casts_curse else unit.data.ability_text(unit.level))
		_tokens[unit.id] = token
	_write("[color=#d9a531]— Fight! —[/color]")
	_apply_events(sim.start())
	for card in hand.duplicate():
		_trigger_if_curse(card)
	_refresh_hand()


func _trigger_if_curse(card: CardInstance) -> void:
	if card.data.kind != CardData.Kind.CURSE or sim == null or sim.finished:
		return
	sim.trigger_curse(card)
	_apply_events(sim.take_events())


func _process(delta: float) -> void:
	if phase != Phase.FIGHT:
		return
	if _fx_hold:
		return
	_accumulator += delta * speed * _time_scale
	_regen_left -= delta * speed * _time_scale
	_update_energy_label()
	var step_time := 1.0 / BattleSim.TICKS_PER_SECOND
	while _accumulator >= step_time and phase == Phase.FIGHT:
		_accumulator -= step_time
		_apply_events(sim.step())


func _apply_events(events: Array[Dictionary]) -> void:
	for index in events.size():
		var event := events[index]
		if event["type"] == "spell" and _spell_fx(event, events.slice(index + 1)):
			return # The rest is applied when the spell lands.
		match event["type"]:
			"move":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					var tween := token.create_tween()
					tween.tween_property(token, "position", _board.cell_position(event["cell"]), 0.15 / speed)
			"attack":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.flash()
			"damage":
				_on_hp_change(event["target"], event["hp"], -event["amount"],
					Color("ffd23f") if event.get("crit", false) else Color("ff6b6b"))
				var hit_token: UnitToken = _tokens.get(event["target"])
				if hit_token != null:
					hit_token.play_hit()
			"lose_hp":
				_on_hp_change(event["target"], event["hp"], -event["amount"], Color("c77dff"))
			"heal":
				_on_hp_change(event["target"], event["hp"], event["amount"], Color("7fd69c"))
			"block":
				_on_block(event["target"])
			"status":
				var token: UnitToken = _tokens.get(event["target"])
				if token != null:
					token.set_status_text(event["text"])
				elif event["target"] == "player":
					_refresh_from_commander()
				_write("  %s: %+d %s" % [_name_of(event["target"]), event["stacks"], event["status"]])
			"died":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					var tween := token.create_tween()
					tween.tween_property(token, "modulate:a", 0.0, 0.3)
				_write("[color=#ff6b6b]%s is defeated[/color]" % _name_of(event["unit"]))
			"spell":
				_write("You cast [b]%s[/b]" % event["name"])
			"mana":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					var caster := _unit_by_id(event["unit"])
					token.set_mana(event["mana"], event["max_mana"], caster != null and caster.casts_curse)
			"skill":
				_on_skill(event)
			"ability":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.set_mana(0, 1)
					token.pop_number(event["name"], Color("5ab4ff"))
				_write("[color=#5ab4ff]%s uses [b]%s[/b]![/color]" % [_name_of(event["unit"]), event["name"]])
			"elite_curse":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.set_mana(0, 0)
					token.pop_number("Curse!", Color("e08ab4"))
				_on_elite_curse(event["name"])
			"curse":
				_write("[color=#e08ab4]Curse! [b]%s[/b] strikes your side.[/color]" % event["name"])
			"overtime":
				_write("[color=#ff6b6b]Overtime! Enemies now hurt you directly.[/color]")
			"draw_request":
				for _draw in event["count"]:
					if pile.is_empty() and not discard.is_empty():
						pile.append_array(discard)
						discard.clear()
						_shuffle(pile)
						_write("[color=#aab6d6]Your spent spells are shuffled back into your deck.[/color]")
					if not pile.is_empty():
						var drawn_card: CardInstance = pile.pop_back()
						hand.append(drawn_card)
						_trigger_if_curse.call_deferred(drawn_card)
				_refresh_hand()
			"energy_request", "energy_regen":
				if event["type"] == "energy_regen":
					_regen_left = RunState.rules.energy_regen_seconds
				energy = mini(energy + event["amount"], RunState.rules.max_energy)
				_refresh_hand()
			"add_curse":
				var curse_data := CardDB.get_card(StringName(event["card_id"]))
				if curse_data != null:
					var curse_card := RunState.add_curse_card(curse_data)
					pile.insert(RunState.rng.randi_range(0, pile.size()), curse_card)
				_write("[color=#e08ab4]%s is shuffled into your deck. It stays until you remove it.[/color]" % event["name"])
			"battle_end":
				_end_battle(event)


# ---------------------------------------------------------------- spell effects

## Fire spells throw fireballs at every enemy they damage; the sim waits until they land,
## then the hits play with an explosion, hit-stop, slow motion and screen shake.
## Water spells splash on their targets. Returns true if it took over the remaining events.
func _spell_fx(event: Dictionary, rest: Array[Dictionary]) -> bool:
	var card := CardDB.get_card(StringName(event.get("card_id", "")))
	if card == null:
		return false
	var targets: Array[String] = []
	for later in rest:
		if later["type"] == "spell":
			break
		if later["type"] == "damage" and _tokens.has(later["target"]) and not targets.has(later["target"]):
			var unit := _unit_by_id(later["target"])
			if unit != null and unit.team == BattleSim.Team.ENEMY:
				targets.append(later["target"])
	if targets.is_empty():
		return false
	if card.element == CardData.Element.WATER:
		for target in targets:
			_fx.splash(_token_center(target))
		return false
	if card.element != CardData.Element.FIRE:
		return false
	_write("You cast [b]%s[/b]" % event["name"])
	_fx_hold = true
	var origin := _fx.to_local(_board.global_position + Vector2(BoardView.CELL * BattleSim.BOARD_WIDTH / 2.0, BoardView.CELL * BattleSim.BOARD_HEIGHT + 10))
	var landed := [0]
	for n in targets.size():
		var target := targets[n]
		var unit := _unit_by_id(target)
		var on_water := unit != null and unit.element == CardData.Element.WATER
		var impact := func() -> void:
			var at := _token_center(target)
			_fx.explosion(at, 1.0)
			if on_water:
				_fx.steam_burst(at)
			landed[0] += 1
			if landed[0] == targets.size():
				_apply_events(rest)
				_hit_stop()
		get_tree().create_timer(0.09 * n).timeout.connect(func() -> void:
			_fx.fireball(origin, _token_center(target), impact))
	return true


## A hero casts a socketed skill or a fused combo: play its effect on the targets.
func _on_skill(event: Dictionary) -> void:
	var caster: UnitToken = _tokens.get(event["unit"])
	if caster != null:
		caster.set_mana(0, 1)
		caster.pop_number(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
	var color := "#c9b8ff" if event["combo"] else "#5ab4ff"
	_write("[color=%s]%s casts [b]%s[/b]%s[/color]" % [color, _name_of(event["unit"]), event["name"], "  (combo!)" if event["combo"] else ""])
	var points: Array[Vector2] = []
	var caster_unit := _unit_by_id(event["unit"])
	for unit in sim.units:
		if not unit.is_alive() or not _tokens.has(unit.id):
			continue
		var is_ally := caster_unit != null and unit.team == caster_unit.team
		if event["allies"] and is_ally:
			points.append(_token_center(unit.id))
		elif not is_ally and (event["aoe"] or unit.id == event["target"]):
			points.append(_token_center(unit.id))
	var from := _token_center(event["unit"]) if caster != null else Vector2.ZERO
	_fx.skill(String(event["fx"]), from, points, event["combo"])
	if event["combo"] and not _fx_hold:
		_hit_stop()


func _token_center(unit_id: String) -> Vector2:
	var token: UnitToken = _tokens.get(unit_id)
	if token == null:
		return Vector2.ZERO
	return _fx.to_local(token.global_position + token.size / 2.0)


## A short freeze on impact, then slow motion that eases back to normal speed.
func _hit_stop() -> void:
	_fx_hold = true
	await get_tree().create_timer(0.12).timeout
	_fx_hold = false
	_time_scale = 0.3
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_property(self, "_time_scale", 1.0, 0.6).set_ease(Tween.EASE_IN)


func _on_elite_curse(caster_name: String) -> void:
	var affliction_count := RunState.afflictions.size()
	var text := RunState.apply_elite_curse()
	if text == "":
		return
	RunState.last_curse_text = text
	_write("[color=#e08ab4][b]%s[/b] curses you! %s[/color]" % [caster_name, text.trim_prefix("The elite cursed you: ").trim_prefix("The elite cursed your deck: ")])
	if RunState.afflictions.size() > affliction_count:
		sim.apply_affliction(RunState.afflictions.back())
		_apply_events.call_deferred(sim.take_events())


func _unit_by_id(unit_id: String) -> BattleUnit:
	for unit in sim.units:
		if unit.id == unit_id:
			return unit
	return null


func _shuffle(cards: Array[CardInstance]) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := RunState.rng.randi_range(0, i)
		var tmp := cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


## Surviving heroes keep their damage: CardInstance -> fraction of HP missing.
func _hero_wounds() -> Dictionary:
	var wounds := {}
	if sim == null:
		return wounds
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and unit.card != null and unit.is_alive():
			wounds[unit.card] = 1.0 - float(unit.hp) / maxf(unit.max_hp, 1)
	return wounds


func _fallen_heroes() -> Array[CardInstance]:
	var fallen: Array[CardInstance] = []
	if sim == null:
		return fallen
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and unit.card != null and not unit.is_alive():
			fallen.append(unit.card)
	return fallen


func _on_hp_change(unit_id: String, hp: int, delta: int, color: Color) -> void:
	if unit_id == "player":
		_refresh_from_commander()
		return
	var token: UnitToken = _tokens.get(unit_id)
	var unit := sim.find_unit(unit_id)
	if token != null and unit != null:
		token.set_hp(hp, unit.max_hp)
		if delta != 0:
			token.pop_number("%+d" % delta, color)


func _on_block(unit_id: String) -> void:
	if unit_id == "player":
		_refresh_from_commander()


func _refresh_from_commander() -> void:
	var c := sim.commander
	_refresh_player(c.hp, c.max_hp, c.block, c.status_text())


func _refresh_player(hp: int, max_hp: int, block: int, statuses: String) -> void:
	_player_hp.max_value = max_hp
	_player_hp.value = hp
	_player_label.text = "You  %d/%d%s  %s" % [hp, max_hp, "  Block %d" % block if block > 0 else "", statuses]


func _name_of(unit_id: String) -> String:
	var unit := sim.find_unit(unit_id) if sim != null else null
	return unit.display_name if unit != null else unit_id


func _write(line: String) -> void:
	_log.append_text(line + "\n")


func _end_battle(event: Dictionary) -> void:
	phase = Phase.DONE
	_refresh_hand()
	var winner: String = event["winner"]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style())
	panel.position = Vector2(110, 240)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var titles := {"player": "Victory!", "enemies": "Defeat", "retreat": "Retreated"}
	column.add_child(UiKit.title(titles.get(winner, winner)))
	if winner == "retreat":
		column.add_child(UiKit.label("No reward, but you keep your HP.", 16, UiKit.MUTED))
	column.add_child(UiKit.label("Fight took %.1f seconds" % event["seconds"], 16, UiKit.MUTED))
	column.add_child(UiKit.button("Continue", func() -> void:
		EventBus.go_to(RunState.finish_battle(winner, event["player_hp"], _fallen_heroes(), _hero_wounds())), 260))
	var fallen := _fallen_heroes()
	if not fallen.is_empty() and winner != "enemies":
		var names: PackedStringArray = []
		for hero in fallen:
			names.append(hero.get_display_name())
		var note := UiKit.label("Fallen heroes return to your deck: %s" % ", ".join(names), 14, UiKit.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(260, 0)
		column.add_child(note)
