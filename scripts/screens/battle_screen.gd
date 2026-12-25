extends Control
## Preparation and fight on the board, in three steps.
## Equip: the EquipScreen over the whole field, one panel per hero and the loose skills; only
## through the "Equip" button, the preparation starts at placing.
## Place: the heroes as cards below the field (HeroRow), dragged or clicked onto it.
## Fight: in turns. The fight stands still while you play cards (drag them onto the field, SpellAim);
## End turn lets everyone fight for one turn, 10 BattleSim ticks per second.
## Clicking a hero on the board shows its stats and gear at any time.

## The damage monitor and the log, left of the charge rail.
const MONITOR_AT := Vector2(838, 56)
const MONITOR_WIDTH := 300.0
enum Phase { EQUIP, PLACE, FIGHT, DONE }
## What lies below the field while placing: the heroes while one can still be placed and else
## the hand (AUTO), or what the player asked for.
enum Lies { AUTO, HEROES, HAND }

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]
## Mult and charms, left of the field.
const MULT_AT := Vector2(16, 108)
const BIG_HIT_FONT := 36
const CHARMS_AT := Vector2(16, 56)
const SLOT_AT := Vector2(934, 414)
const TURN_AT := Vector2(1128, 600)
const TAUNT_AT := Vector2(16, 250)
## How long the fight effects keep moving after something happened while the sim stands still.
const FX_WINDOW := 2.0
## What a projectile brings along: these events of its target and shooter wait until it lands.
const WorldEndFx := preload("res://scripts/ui/fx/world_end_fx.gd")
const SurgeFx := preload("res://scripts/ui/fx/surge_fx.gd")
const GOLD_TIP := "Earned in this fight. You get it when you win."
const SHOT_EVENTS: Array[String] = ["damage", "miss", "lose_hp", "heal", "status", "mark", "reaction", "buff", "shield"]
## The leap of an Assassin.
const JUMP_SECONDS := 0.4
const JUMP_HEIGHT := 120.0
## The player skill keys, left to right.
const PLAYER_KEYS: Array[int] = [KEY_Q, KEY_W]
## The end of a fight: how long it stays quiet before the Victory screen, the shortest and the
## longest wait in all.
const OUTRO_HOLD := 0.45
const OUTRO_MIN := 0.8
const OUTRO_MAX := 6.0
## The running part of a turn plays this much faster than the speed button says (the buttons
## keep their names). The shows of an ultimate and a boss skill keep the button's speed.
const TURN_PACE := 1.4
const ENEMY_INFO_AT := Vector2(12, 56)
## Real seconds of one turn that count for the boss chest at most (a break doesn't ruin it).
const MAX_TIMED_TURN_SECONDS := 90.0

var phase: Phase = Phase.EQUIP
## Hand, pile and energy of this fight. The four below are its fields.
var deck: FightDeck
var energy: int:
	get: return deck.energy if deck != null else 0
	set(value): deck.energy = value
var hand: Array[CardInstance]:
	get: return deck.hand
var pile: Array[CardInstance]:
	get: return deck.pile
var discard: Array[CardInstance]:
	get: return deck.discard
var sim: BattleSim
var speed: float = 1.0
## Real play time of this fight for RunState.note_pace(), and of the turn being timed.
var _play_seconds: float = 0.0
var _turn_seconds: float = 0.0
var _timed_turn: int = 0

var _header: HBoxContainer
var _earned_stat: HBoxContainer
## Gold shown as earned so far; kills by a projectile count when it lands.
var _earned: int = 0
var _gold_pops: Array[Control] = []
var _board: BoardView
var _tokens: Dictionary = {} ## unit id -> UnitToken
var _glides: Dictionary = {} ## unit id -> the Tween moving its token
## The hand: deck cards and ready hero skills.
var _hand_view: FightHand
var _sort: SortPanel
var _rail: ChargeRail
## The rows of the rail as last shown, and whether it also has the tiles for aiming.
var _rail_rows: Array[Dictionary] = []
var _rail_aiming: bool = false
## What is outlined under the pointer (hover_target) and the control with the pointing hand.
var _lit: Array[Node] = []
var _hand_cursor: Control
var _player_tiles: PlayerSkillTiles
var _range: RangeArea
var _marks: FightMarks
## Over the field while a hero with a cast range aims: whether it has to walk.
var _note: PanelContainer
var _note_label: Label
var _tag: Label
## The hero whose rail tile the pointer is on.
var _hover_unit: BattleUnit
var _plate: PlateArt
var _meter: EnergyMeter
const YOU_INTENT_UP := 96.0 ## Over the chest of the Player figure.
var _you_bar: YouBar
var _you_intent: IntentTag ## The skills that come for You.
var _intent_lines: IntentLines
var _danger: DangerView
var _plans: Dictionary = {} ## EnemyPlans.all() of this planning turn.
var _you_figure: PlayerFigure
## Aiming a card from the hand. The fight stands still meanwhile.
var _aim: SpellAim
var _hint: Label
var _log: RichTextLabel
## Damage, tanking and healing per unit, live during the fight.
var _stats: FightStatsPanel
var _monitor_buttons: Array[Button] = []
## Challenger's Mark: whom the enemies attack.
var _taunt_button: Button
## The bench and its passives, beside the field while placing.
var _bench_places: BenchPlaces
## Holds for this preparation.
var _lies: Lies = Lies.AUTO
## "Heroes 2/3" and "Hand" switch what lies below the field.
var _heroes_button: Button
var _hand_button: Button
## Back to the equip screen.
var _equip_button: Button
## Small "Hand 6/8" beside your name.
var _hand_count: Label
## Played hero skills that have not cast yet: BattleUnit -> {"area": AimCircle or null}.
var _queued: Dictionary = {}
var _merge_button: Button
## Enemy names, shown in preparation.
var _foes: Label
var _start_button: Button
var _boss_rule: BossRulePanel ## Null without a boss rule.
## The bans of a boss or the trick of an Epic, under the boss rule.
var _threats: FightThreats
var _speed_row: HBoxContainer
var _accumulator: float = 0.0
## Bench, bag and hero details.
var _team: TeamPanel
## Heroes that are free to place: they started on the board or were paid for this turn.
var _free_heroes: Array[CardInstance] = []
## Energy paid for heroes placed this preparation, refunded when they go back to the bench.
var _paid: Dictionary = {} ## CardInstance -> int
## Hero whose live stats are shown during the fight.
var _shown_unit: BattleUnit
var _shown_left: float = 0.0
var _stats_left: float = 0.0
## End turn, whose turn it is and how far the running one is.
var _turn: TurnControl
var _fx_left: float = 0.0
var _shots: Array[Dictionary] = [] ## Projectiles in the air: {"unit", "target", "events"}.
var _fx: BattleFx
var _boss_fx: BossFx ## The attacks of the final bosses.
var _fusion: FusionFx ## Fusion skills, their zones and rule perks.
var _bond := BondFight.new() ## The card you share with your love.
var _bond_fx: BondFx
var _mult_view: MultView
var _charm_bar: CharmBar
## The recipe slot (null while preparing or without recipes) and the deck cards in it.
var _slot: RecipeSlot
var _slotted: Array[CardInstance] = []
## A leftover card that is being dragged to the slot, and its picture under the pointer.
var _slot_drag: CardInstance
## The same for a hero skill card.
var _skill_drag: BattleUnit
var _slot_ghost: TextureRect
## The dragged card is over the slot.
var _over_slot: bool = false
## The fight waits while four cards become a recipe.
var _brewing: bool = false
## The events of a brewed recipe are being applied: its end of the combo is no Detonate.
var _brew_events: bool = false
## Where the aimed card was aimed when its strip was last worked out.
var _chip_aim: Vector2 = BattleSim.NO_AIM
## Sound id -> msec it was last asked for, to thin out fast fights.
var _sounded: Dictionary = {}
## While true the sim waits (a spell is flying, or hit-stop).
var _fx_hold: bool = false
## Slow motion after big hits (1.0 = normal).
var _time_scale: float = 1.0
## Builds the Victory screen once the last effects have played; invalid outside that wait.
var _outro: Callable
var _outro_time: float = 0.0
var _outro_quiet: float = 0.0
## Takes every click while waiting; one skips the wait.
var _outro_block: Control
## Seconds the newest damage number still shows.
var _number_left: float = 0.0
## The events being applied hold a Detonate, so a mega hit among them sounds softer.
var _detonating: bool = false
var _recipe_fx: RecipeFx
## The show of an ultimate; the fight waits for it and its hits bring their events.
var _ultimate: UltimateShow
## What your own skills leave on the field: banner, mirror, form.
var _own_marks: OwnSkillMarks
## Your HP as the events told it while the show runs (the sim is already further); -1 outside it.
var _you_hp: int = -1
var _last_you_hp: int = 0 ## As last shown outside it.
var _form_choice: FormChoice
## The open enemy panel, or null. The fight waits meanwhile.
var _info: EnemyInfo
var _matchup := MatchupMarks.new()
## What the damage preview was last worked out for.
var _preview_key: Array = []


func _ready() -> void:
	RunState.settle_board()
	deck = RunState.fight_deck()
	speed = SaveManager.battle_speed
	_free_heroes.assign(RunState.board.values())
	_build_ui()
	_fx = BattleFx.new()
	_fx.shake_target = self
	add_child(_fx)
	_boss_fx = BossFx.new().setup(_board, _tokens, _you_figure, _mult_view, _fx)
	add_child(_boss_fx)
	_ultimate = UltimateShow.new()
	_ultimate.setup(_board, _tokens, _you_figure, _mult_view, _fx)
	add_child(_ultimate)
	_own_marks = OwnSkillMarks.new().setup(_board, _you_figure, _tokens)
	add_child(_own_marks)
	_show_prep_board()
	_refresh_hand()
	_show_start_mult()
	_you_bar.show_hp(RunState.hp, RunState.max_hp, 0)
	_write("[color=#d9a531]%s[/color] — %s" % [RunState.current_encounter().display_name, RunState.current_encounter().describe()])
	_team.equip_screen.show_foes(RunState.current_encounter(), RunState.act)
	open_place()


func _build_ui() -> void:
	_board = BoardView.new()
	_board.layout = RunState.board_layout()
	_board.show_spots = true
	var sky := BattleBackdrop.new()
	sky.island = _board.layout.island
	add_child(sky)
	_board.can_drop_check = _can_drop
	_board.dropped.connect(_on_drop)
	_board.empty_clicked.connect(_on_field_clicked)
	add_child(_board)
	_fusion = FusionFx.new().setup(_board, _tokens)
	add_child(_fusion)
	_bond_fx = BondFx.new().setup(_board, _tokens)
	add_child(_bond_fx)

	_mult_view = MultView.new()
	_mult_view.position = MULT_AT
	_mult_view.z_index = 2
	add_child(_mult_view)
	_charm_bar = CharmBar.new().roomy().setup(true)
	_charm_bar.position = CHARMS_AT
	_charm_bar.z_index = 2
	add_child(_charm_bar)
	_you_figure = PlayerFigure.new() # Set up with the bar; here it stays behind the panels.
	add_child(_you_figure)

	_header = UiKit.run_header(self, 200, false)
	_header.z_index = 2 # The island runs under the header.
	_add_earned_stat()

	_plate = PlateArt.new()
	add_child(_plate)
	_you_bar = YouBar.new().setup()
	_you_bar.clicked.connect(_on_you_clicked)
	_you_bar.can_drop_check = func(data: Dictionary) -> bool:
		var card: CardInstance = data.get("card")
		return preparing() and card != null and card.data.is_gear() and RunState.you.item_slots() > 0 \
			and not RunState.you.items.has(card)
	_you_bar.on_drop = func(data: Dictionary) -> void: _team.equip(data["card"], RunState.you)
	add_child(_you_bar)
	_you_figure.setup(RunState.player_class.figure, _you_bar)
	_meter = EnergyMeter.new()
	add_child(_meter)
	_hand_count = _outlined_label(15, UiKit.INK)
	_hand_count.name = "HandCount"
	_hand_count.position = Vector2(262, 666)
	add_child(_hand_count)
	_hint = _outlined_label(12, UiKit.INK)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.position = Vector2(134, 500)
	_hint.size = Vector2(206, 56) # Over the plate, beside your figure.
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(_hint)

	var encounter := RunState.current_encounter()
	_foes = _outlined_label(14, UiKit.INK)
	_foes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # Before the text, or it widens the label.
	_foes.text = "%s: %s" % [encounter.display_name, encounter.describe()]
	_foes.position = Vector2(962, 56)
	_foes.size = Vector2(306, 60)
	_foes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_foes)
	_boss_rule = BossRulePanel.create(encounter, RunState.act, 380.0)
	if _boss_rule != null:
		_foes.visible = false
		_boss_rule.position = Vector2(888, 56)
		_boss_rule.z_index = 2
		add_child(_boss_rule)
	_threats = FightThreats.new()
	add_child(_threats)
	_threats.show_plan(_enemy_look())
	_place_threats()

	_stats = FightStatsPanel.new().setup(MONITOR_WIDTH)
	_stats.position = MONITOR_AT
	_stats.z_index = 3
	_stats.visible = false
	add_child(_stats)
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.position = Vector2(MONITOR_AT.x, 320)
	_log.z_index = 3
	_log.size = Vector2(MONITOR_WIDTH, 215)
	_log.add_theme_stylebox_override("normal", UiKit.panel_style(Color(UiKit.INSET, 0.94), UiKit.TRIM, 2))
	_log.visible = false
	add_child(_log)

	_team = TeamPanel.new()
	_team.docked = true
	_team.hero_cost = _hero_cost
	_team.affordable = func(hero: CardInstance) -> bool: return _hero_cost(hero) <= energy
	_team.popup_host = self
	_team.changed.connect(_on_team_changed)
	_team.notice.connect(func(text: String) -> void: _hint.text = text)
	_team.held_changed.connect(_on_held_changed)
	_team.bench_requested.connect(_bench_hero)
	_team.can_swap = func(field: CardInstance, bench: CardInstance) -> bool:
		return _can_swap(RunState.hero_cell(field), bench)
	_team.swap_places = func(field: CardInstance, bench: CardInstance) -> void:
		_swap_with_bench(RunState.hero_cell(field), bench)

	var top := HBoxContainer.new()
	top.name = "TopButtons"
	top.position = Vector2(668, 8)
	top.size = Vector2(600, 30)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 6)
	add_child(top)
	top.z_index = 2
	_monitor_buttons = [_small_button("Damage", func() -> void: _stats.visible = not _stats.visible),
		_small_button("Log", func() -> void: _log.visible = not _log.visible)]
	_monitor_buttons[0].name = "Damage"
	_monitor_buttons[1].custom_minimum_size.x = 50
	for button in _monitor_buttons:
		button.visible = false
		top.add_child(button)
	_taunt_button = UiKit.button("", _next_taunt, 230)
	_taunt_button.name = "Taunt"
	_taunt_button.position = TAUNT_AT
	_taunt_button.focus_mode = Control.FOCUS_NONE
	_taunt_button.tooltip_text = "Challenger's Mark: all enemies must attack this hero. Click for the next hero."
	_taunt_button.visible = false
	add_child(_taunt_button)
	_speed_row = HBoxContainer.new()
	_speed_row.add_theme_constant_override("separation", 4)
	for s in SPEEDS:
		var button := _small_button("%dx" % int(s), _set_speed.bind(s))
		button.custom_minimum_size.x = 46
		button.name = "Speed%d" % int(s)
		button.toggle_mode = true
		_speed_row.add_child(button)
	_speed_row.visible = false
	_show_speed()
	top.add_child(_speed_row)
	top.add_child(_small_button("Elements", func() -> void:
		_put_everything_down()
		ElementsHelp.open(self)))
	top.add_child(_small_button("Deck", func() -> void:
		_put_everything_down()
		add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck"))))

	var switches := _control_row(462)
	_heroes_button = UiKit.button("Heroes", show_heroes, 100)
	_heroes_button.name = "HeroesView"
	_hand_button = UiKit.button("Hand", show_hand, 70)
	_hand_button.name = "Hand"
	for button: Button in [_heroes_button, _hand_button]:
		button.toggle_mode = true
		switches.add_child(button)
	_merge_button = UiKit.button("Merge", _open_spell_merge, 86)
	_merge_button.name = "MergeSpells"
	_merge_button.tooltip_text = "Two spells become one much stronger spell. You get one merge after each fight."
	switches.add_child(_merge_button)
	_turn = TurnControl.new()
	_turn.position = TURN_AT
	_turn.visible = false
	_turn.pressed.connect(end_turn)
	add_child(_turn)
	var actions := _control_row(510)
	_equip_button = UiKit.button("Equip", open_equip, 90)
	_equip_button.name = "Equip"
	actions.add_child(_equip_button)
	_start_button = UiKit.primary_button("Start battle", _start_fight, 200)
	_start_button.name = "Main"
	actions.add_child(_start_button)
	for button: Button in [_heroes_button, _hand_button, _merge_button, _equip_button, _start_button]:
		button.focus_mode = Control.FOCUS_NONE # Space and Enter press the main button.

	_bench_places = BenchPlaces.new().setup(250)
	_bench_places.position = Vector2(1018, 260)
	add_child(_bench_places)

	add_child(_team)
	_build_hand()
	_team.equip_screen.place_pressed.connect(open_place)
	_team.equip_screen.start_pressed.connect(_start_fight)
	_team.equip_screen.merge_pressed.connect(_open_spell_merge)

	_danger = DangerView.new().setup(_you_bar, _tokens, _hint, _token_point)
	add_child(_danger)
	move_child(_danger, _team.get_index()) # Over the board, under panels, hand and popups.
	_intent_lines = IntentLines.new()
	_intent_lines.z_index = 3
	add_child(_intent_lines)
	_you_intent = IntentTag.new()
	_you_intent.name = "YouIntent"
	_you_intent.z_index = 3
	add_child(_you_intent)
	_range = RangeArea.new()
	_board.add_floor(_range)
	_aim = SpellAim.new().setup(_board, _you_bar, _hand_view, _tokens)
	_aim.can_play = func(card: CardInstance) -> bool:
		if sim != null and sim.is_own_skill(card):
			return phase == Phase.FIGHT and not _busy() and can_use_player_skill(sim.player_skills.find(card))
		return hand.has(card) and _is_playable_now(card) and deck.cost_of(card) <= energy and not _busy()
	_aim.covered = _ui_covers
	_aim.cast_requested.connect(cast)
	_aim.can_play_skill = func(unit: BattleUnit) -> bool:
		return phase == Phase.FIGHT and not _busy() and sim.skill_cards().any(func(e: Dictionary) -> bool:
			return e["unit"] == unit and e["ready"] and e["playable"])
	_aim.skill_requested.connect(cast_skill)
	_aim.rail = _rail
	_aim.changed.connect(func() -> void:
		if _aim.active():
			close_enemy()
			_team.show_details(false) # It would lie over the field.
		_sync_aim_tiles()
		_update_hint()
		_sync_range()
		var aim := _aimed_at()
		if aim != _chip_aim:
			_chip_aim = aim
			_show_cards())
	_aim.refused.connect(func(text: String) -> void: _hint.text = text)
	add_child(_aim)


## Buttons right of the field, right aligned.
func _control_row(y: float) -> HBoxContainer:
	var controls := HBoxContainer.new()
	controls.position = Vector2(868, y)
	controls.size = Vector2(400, 44)
	controls.add_theme_constant_override("separation", 8)
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls)
	return controls


func _build_hand() -> void:
	_marks = FightMarks.new()
	_marks.board = _board
	_marks.z_index = 2
	_marks.tokens = _tokens
	add_child(_marks)
	_player_tiles = PlayerSkillTiles.new()
	_player_tiles.pressed.connect(func(index: int, _at: Vector2) -> void: play_player_skill(index))
	_player_tiles.hover_changed.connect(_update_hint)
	add_child(_player_tiles)
	_rail = ChargeRail.new()
	_rail.visible = false
	_rail.pressed.connect(play_skill)
	_rail.hover_changed.connect(func(unit: BattleUnit) -> void:
		_hover_unit = unit
		_sync_range())
	add_child(_rail)
	_sort = SortPanel.new()
	var choice := SaveManager.hand_sort.split("|")
	if choice.size() == 3 and not RunState.rules.recipes_enabled: # Without the panel nothing may stay filtered.
		_sort.set_choice(choice[0], int(choice[1]), int(choice[2]), SaveManager.sort_minimized)
	_sort.visible = false
	_sort.changed.connect(_on_sort_changed)
	add_child(_sort)
	_hand_view = FightHand.new()
	_hand_view.visible = false
	_hand_view.set_sorting(_sort.sort_by, _sort.filter_element, _sort.filter_type)
	_hand_view.fly_from = func(unit: BattleUnit) -> Vector2:
		var tile := _rail.tile_of(unit)
		return _rail.position + tile.position if tile != null else Vector2.INF
	_hand_view.card_clicked.connect(_on_card_clicked)
	_hand_view.skill_pressed.connect(_on_skill_card_pressed)
	_hand_view.card_input.connect(func(event: InputEvent, view: HandCard) -> void:
		var press := event as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT and _can_slot_card(view.instance):
			_slot_drag = view.instance
		if press != null and not press.pressed and press.button_index == MOUSE_BUTTON_LEFT \
				and not view.covers_point(press.global_position):
			_refuse_drag(view.instance, press.global_position)
		# A card you can't pay, let go on the field.
		if press != null and not press.pressed and press.button_index == MOUSE_BUTTON_LEFT \
				and _energy_short(view.instance) != "" and not view.covers_point(press.global_position) \
				and _board.cell_at(press.global_position) != Vector2i(-1, -1) and not _ui_covers(press.global_position):
			_deny(view.instance)
		_aim.card_input(event, view))
	_hand_view.hover_changed.connect(func(_view: HandCard) -> void:
		_sync_range()
		_update_hint())
	add_child(_hand_view)

	_note = PanelContainer.new()
	_note.name = "RangeNote"
	_note.add_theme_stylebox_override("panel", UiKit.panel_style(Color("10242b"), UiKit.TRIM, 2))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_note.z_index = 3
	_note_label = UiKit.heading("", 16, UiKit.INK)
	_note.add_child(_note_label)
	add_child(_note)
	_tag = HandCard._pixel_label(27)
	_tag.name = "AimTag"
	_tag.z_index = 3
	_tag.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_tag.add_theme_constant_override("outline_size", 6)
	_tag.visible = false
	add_child(_tag)


func _on_sort_changed() -> void:
	SaveManager.set_hand_sorting("%s|%d|%d" % [_sort.sort_by, _sort.filter_element, _sort.filter_type], _sort.minimized)
	_hand_view.set_sorting(_sort.sort_by, _sort.filter_element, _sort.filter_type)
	_show_cards()


## The range of the hero who aims, or whose card or rail tile the pointer is on.
func _sync_range() -> void:
	if _range == null or _aim == null:
		return
	var unit: BattleUnit = _aim.skill
	if unit == null and not _aim.active():
		var hovered := _hand_view.hovered_card()
		unit = hovered.unit if hovered != null and hovered.unit != null else _hover_unit
	var note: Dictionary = {}
	var area: Dictionary = {}
	if sim != null and phase == Phase.FIGHT and unit != null and unit.is_alive():
		area = sim.skill_aim(unit)
	if area.is_empty() or area.get("range", INF) == INF:
		_range.hide_range()
	else:
		var destination := BattleSim.NO_AIM
		if _aim.skill == unit:
			note = _aim.range_note()
			var state := _aim.cast_state()
			if state["possible"] and not state["in_range"]:
				destination = Vector2(state["cell"])
		_range.show_range(unit.cell, area["range"], UiKit.element_color(area["element"]), destination, _tokens.get(unit.id))
	_note.visible = not note.is_empty()
	_tag.visible = not note.is_empty() and note["tag"] != ""
	if note.is_empty():
		return
	_note_label.text = note["text"]
	_note_label.add_theme_color_override("font_color", note["color"])
	_note.reset_size()
	_note.position = Vector2(roundf(640.0 - _note.get_combined_minimum_size().x / 2.0), 56)
	_tag.text = note["tag"]
	_tag.add_theme_color_override("font_color", note["color"])
	_tag.reset_size()
	_tag.position = (_aim.point() - Vector2(_tag.get_combined_minimum_size().x / 2.0, 76)).round()


## Mult and charms make way for the hero summary and Details.
func _sync_left() -> void:
	if _slot != null:
		_slot.visible = phase == Phase.FIGHT
	var free := phase != Phase.DONE and _info == null and not _team.summary.visible and not _team.hero_panel.visible
	_mult_view.visible = free
	_charm_bar.visible = free and RunState.rules.charms_enabled


func _outlined_label(font_size: int, color: Color) -> Label:
	var label := UiKit.label("", font_size, color)
	label.add_theme_color_override("font_outline_color", UiKit.BACKGROUND)
	label.add_theme_constant_override("outline_size", 4)
	return label


func _small_button(text: String, on_pressed: Callable) -> Button:
	var button := UiKit.button(text, on_pressed, 80)
	button.custom_minimum_size.y = 30
	button.focus_mode = Control.FOCUS_NONE # Space and Enter end the turn.
	return button


# ---------------------------------------------------------------- preparation

## True on the equip screen and while placing.
func preparing() -> bool:
	return phase == Phase.EQUIP or phase == Phase.PLACE


## The first step: hand out skills.
func open_equip() -> void:
	_open_step(Phase.EQUIP)


## The second step: put the heroes on the field.
func open_place() -> void:
	_open_step(Phase.PLACE)
	_pick_up_only_hero()


func _open_step(step: Phase) -> void:
	if not preparing():
		return
	_put_everything_down()
	_deselect()
	phase = step
	_board.show_spots = step == Phase.PLACE
	_board.show_zones = false
	_board.highlight_cells([] as Array[Vector2i])
	_team.show_equip(step == Phase.EQUIP)
	_show_prep_board()
	_update_step()
	_update_hint()
	_sync_prep_ui()


## Empty board and just one hero that can be placed (the first fight): it is in the hand already.
func _pick_up_only_hero() -> void:
	if phase != Phase.PLACE or not RunState.board.is_empty() or not RunState.places_heroes():
		return
	var ready := RunState.bench().filter(func(c: CardInstance) -> bool:
		return c.data.kind == CardData.Kind.HERO and not c.data.is_totem() and _hero_cost(c) <= energy)
	if ready.size() == 1:
		_team.pick_up(ready[0])


## Merging spells just before the fight, like heroes on the board.
func _open_spell_merge() -> void:
	_put_everything_down()
	_deselect()
	SpellMergePicker.open(self, func(kept: CardInstance, gone: CardInstance) -> void:
		deck.merge(kept, gone)
		_refresh_hand()
		_sync_prep_ui())


## The title of the row and its button, with the count of places.
func _update_step() -> void:
	var places := "Totems"
	if RunState.places_heroes():
		places = "Heroes %d/%d" % [_heroes_placed(), RunState.board_limit()]
	_heroes_button.text = places
	_team.row.set_title(places)


# ---------------------------------------------------------------- what is on screen

## True if a bench hero (or totem) can be put on the field or merged.
func _has_placeable() -> bool:
	return RunState.bench().any(func(hero: CardInstance) -> bool:
		return _team.has_partner(hero) or _valid_cells({"card": hero}).size() > 0)


## True while placing is the obvious next step: someone can be placed, or nobody stands there.
func _wants_placing() -> bool:
	return _has_placeable() or (RunState.places_heroes() and _heroes_placed() == 0 and not RunState.heroes().is_empty())


## Heroes (else the hand) below the field.
func _shows_heroes() -> bool:
	if RunState.board_pieces().is_empty():
		return false
	return _lies == Lies.HEROES or (_lies == Lies.AUTO and _has_placeable())


func show_heroes() -> void:
	_show_below(Lies.HEROES)


func show_hand() -> void:
	_show_below(Lies.HAND)


func _show_below(what: Lies) -> void:
	_put_everything_down()
	_lies = what
	_team.show_details(false)
	_sync_prep_ui()


## A click beside everything closes the summary.
func _on_field_clicked() -> void:
	_deselect()
	_sync_prep_ui()


func _gui_input(event: InputEvent) -> void: # The sky around the island.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_field_clicked()


## Decides what of the preparation UI is on screen.
func _sync_prep_ui() -> void:
	if not preparing():
		return
	_sync_granted()
	_bench_places.visible = phase == Phase.PLACE and RunState.places_heroes()
	if _bench_places.visible:
		_bench_places.rebuild()
	var carried := _carried()
	var merge := RunState.merges_left > 0 and SpellMergePicker.possible()
	var placing := phase == Phase.PLACE
	_heroes_button.visible = placing and not RunState.board_pieces().is_empty()
	_hand_button.visible = placing
	_merge_button.visible = placing and merge
	_equip_button.visible = placing
	_start_button.visible = placing
	_mark_equip()
	if not placing:
		_hand_view.visible = false
		_team.row.visible = false
		_team.show_stash("")
		_team.equip_screen.merge_button.visible = merge
		_team.equip_screen.set_actions(_wants_placing(), "Place heroes" if RunState.places_heroes() else "To the field")
		_team.equip_screen.show_carry(_carried_piece(carried))
		return
	var zone := ""
	var card: CardInstance = carried.get("card")
	if carried.has("hero_cell"):
		var paid: int = _paid.get(RunState.board.get(carried["hero_cell"]), 0)
		zone = "Back to bench" + (" (+%d energy)" % paid if paid > 0 else "")
	elif card != null and RunState.holder_of(card) != null:
		zone = "Unequip"
	_team.show_stash(zone)
	var heroes := _shows_heroes()
	_heroes_button.set_pressed_no_signal(heroes)
	_hand_button.set_pressed_no_signal(not heroes)
	_team.row.visible = heroes or carried.has("hero_cell")
	_team.row.set_carry(carried)
	# The hand steps aside for Details and a carried piece, and comes back by itself.
	_hand_view.visible = not (heroes or _team.hero_panel.visible or not carried.is_empty())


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
	var old := _equip_button.get_node_or_null("EquipMark")
	if old != null:
		_equip_button.remove_child(old)
		old.queue_free()
	for state: String in ["normal", "hover", "pressed"]:
		_equip_button.remove_theme_stylebox_override(state)
	_equip_button.tooltip_text = "Give skills and merge heroes"
	if waiting == 0:
		return
	_equip_button.tooltip_text = "Items to give or heroes to merge: %d" % waiting
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color("5a4518")
	rim.border_color = UiKit.GOLD
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(6)
	for state: String in ["normal", "hover", "pressed"]:
		_equip_button.add_theme_stylebox_override(state, rim)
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
	_equip_button.add_child(mark)
	mark.position = Vector2(-10, -10)
	mark.size = Vector2(24, 24)


## Texts of the granted cards: those of a hero follow its stats.
var _granted_texts: Array = []


## Skills put on, taken off or placed with their hero change the extra cards, and so do the heroes.
func _sync_granted() -> void:
	var cards := RunState.granted_cards()
	var texts := cards.map(func(c: CardInstance) -> String: return c.data.description)
	if cards != deck.granted or texts != _granted_texts:
		_granted_texts = texts
		deck.set_granted(cards)
		_refresh_hand()


## Drop data of what is being held or dragged, or {}.
func _carried() -> Dictionary:
	if _team.held != null:
		# A hero picked up by its badge while it stands on the field moves like a dragged one.
		if _team.held.data.kind == CardData.Kind.HERO and RunState.is_on_board(_team.held):
			return {"hero_cell": RunState.hero_cell(_team.held)}
		return {"card": _team.held}
	var data: Variant = get_viewport().gui_get_drag_data() if get_viewport().gui_is_dragging() else null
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
	close_enemy()
	_shown_unit = null
	_team.select(null)

func _show_prep_board() -> void:
	_board.clear_tokens()
	_tokens.clear()
	for cell: Vector2i in RunState.board:
		var card: CardInstance = RunState.board[cell]
		var token := UnitToken.new().setup(card.data.unit.display_name, card.data.unit.element, card.data.unit.art,
			card.level, false, card.items.size())
		token.set_origin(card.origin, true, UnitSprite.merged_look(card))
		token.draggable = true
		token.clicked.connect(_team.select.bind(card))
		token.set_meta(&"hero", card)
		token.set_hp(int(round((1.0 - card.wound) * 100)), 100)
		var shown := RunState.preview_unit(card)
		token.set_statuses(UnitToken.badges_of(shown))
		token.set_block(UnitToken.start_block(shown), shown.max_hp)
		token.tooltip_text = _unit_tip(card.data.unit.display_name, card.level)
		_board.add_token(token, cell)
	var look := _enemy_look()
	for slot in RunState.current_encounter().enemies:
		if slot == null or slot.unit == null:
			continue
		var token := UnitToken.new()
		token.body_scale = slot.unit.board_scale
		token.setup(slot.unit.display_name, slot.unit.element, slot.unit.art, slot.level, true)
		token.set_animation(slot.unit.sprite_frames)
		token.tooltip_text = _unit_tip(slot.unit.display_name, slot.level)
		token.mouse_filter = Control.MOUSE_FILTER_PASS
		_board.add_token(token, slot.cell)
		for unit in look.units:
			if unit.team == BattleSim.Team.ENEMY and unit.cell == slot.cell:
				token.set_block(UnitToken.start_block(unit), unit.max_hp)
				token.set_weak_to(Matchup.weak_to(look, unit))
				if look.trick_rules != null and look.trick_rules.leader == unit:
					token.set_title(look.trick_rules.data.display_name)
		token.clicked.connect(_show_waiting_enemy.bind(token))
	_matchup.reset()


## The short hover text of a unit: name and level; the token adds its statuses. Everything else is in the panel a click opens.
func _unit_tip(unit_name: String, level: int) -> String:
	return "%s Lv%d" % [unit_name, level]


## Energy to put a piece on the board: heroes are free, totems are not. What was already there stays free.
func _hero_cost(hero: CardInstance) -> int:
	return 0 if _free_heroes.has(hero) else RunState.place_cost(hero)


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
		and _hero_cost(card) <= energy + int(_paid.get(other, 0))


## The hero on `cell` goes to the bench and `card` takes its place.
func _swap_with_bench(cell: Vector2i, card: CardInstance) -> void:
	if not _can_swap(cell, card):
		return
	_bench_hero(RunState.board[cell])
	_on_drop(cell, {"card": card})


func _can_drop(cell: Vector2i, data: Dictionary) -> bool:
	if not preparing() or not _board.layout.has_cell(cell):
		return false
	if data.has("hero_cell"):
		return BattleSim.is_player_cell(cell)
	var card: CardInstance = data.get("card")
	if card == null:
		return false
	if _is_merge_drop(cell, card):
		return true
	if card.data.kind == CardData.Kind.HERO:
		return _hero_cost(card) <= energy and BattleSim.is_player_cell(cell) and not RunState.board.has(cell) \
			and not _places_full(card)
	return card.data.is_gear() and RunState.board.has(cell) and not RunState.board[cell].items.has(card)


## A bench hero put on a hero on the board: merge them (or say why not).
func _is_merge_drop(cell: Vector2i, card: CardInstance) -> bool:
	return preparing() and card.data.kind == CardData.Kind.HERO and RunState.board.has(cell) \
		and RunState.board[cell] != card and not RunState.is_on_board(card)


## A board hero dragged onto another one it can merge with.
func _is_board_merge(from: Vector2i, to: Vector2i) -> bool:
	return RunState.board.has(from) and RunState.board.has(to) \
		and RunState.can_merge_heroes(RunState.board[to], RunState.board[from])


## A drag starts or ends: the row and the hand make room or come back.
func _notification(what: int) -> void:
	if _board == null or not preparing():
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		_sync_prep_ui.call_deferred() # The drag may have started on something that hides.
		_update_hint.call_deferred()
	elif what == NOTIFICATION_DRAG_END:
		_after_drag.call_deferred()


func _after_drag() -> void:
	if preparing():
		_update_spots(_carried(), get_global_mouse_position())
		_sync_prep_ui()


## Heroes may have been merged: refund the energy of those that are gone, unless the
## merged hero came from the bench and took over the paid place.
func _on_team_changed() -> void:
	var arrived: CardInstance = null
	for hero: CardInstance in RunState.board.values():
		if not _free_heroes.has(hero):
			arrived = hero
			_free_heroes.append(hero)
	for hero: CardInstance in _paid.keys():
		if not RunState.deck.has(hero):
			if arrived != null:
				_paid[arrived] = _paid[hero]
			else:
				energy += _paid[hero]
			_paid.erase(hero)
	_free_heroes = _free_heroes.filter(func(h: CardInstance) -> bool: return RunState.deck.has(h))
	_show_prep_board()
	_refresh_hand()
	_update_step()
	_sync_prep_ui()


## Two heroes that would merge if this fight's merge weren't used only swap places.
func _note_no_merge(a: CardInstance, b: CardInstance) -> void:
	if RunState.merges_left > 0 or not RunState.are_mergeable_heroes(a, b):
		return
	await get_tree().process_frame # The end of the drag clears the hint.
	if is_inside_tree() and preparing():
		_team.notice.emit(RunState.NO_MERGE_LEFT)


func _on_drop(cell: Vector2i, data: Dictionary) -> void:
	if data.has("hero_cell"):
		var from: Vector2i = data["hero_cell"]
		if _is_board_merge(from, cell):
			_team.request_merge(RunState.board[cell], RunState.board[from], _swap_heroes.bind(from, cell))
			return
		if RunState.board.has(from) and RunState.board.has(cell):
			_note_no_merge(RunState.board[from], RunState.board[cell])
		_team.put_down()
		_swap_heroes(from, cell)
		Sfx.play("card")
		return
	else:
		var card: CardInstance = data["card"]
		if _is_merge_drop(cell, card):
			if RunState.can_merge_heroes(RunState.board[cell], card):
				_team.request_merge(RunState.board[cell], card,
					_swap_with_bench.bind(cell, card) if _can_swap(cell, card) else Callable())
			else:
				_team.put_down()
				_note_no_merge(RunState.board[cell], card)
				_swap_with_bench(cell, card)
				Sfx.play("card")
			return
		if card.data.is_gear():
			_team.equip(card, RunState.board[cell]) # Redraws through `changed`.
			Sfx.play("card")
			return
		var cost := _hero_cost(card)
		if RunState.place_hero(card, cell):
			Sfx.play("card")
			energy -= cost
			if not _free_heroes.has(card):
				_free_heroes.append(card)
				_paid[card] = cost
			_team.selected = card
			_team.put_down()
	_refresh_team()


## Moves a board hero to another cell; a hero that stands there takes its place.
func _swap_heroes(from: Vector2i, to: Vector2i) -> void:
	_team.selected = RunState.board.get(from)
	RunState.move_hero(from, to)
	_refresh_team()


## Back to the bench. Energy paid for the hero in this preparation is refunded.
func _bench_hero(hero: CardInstance) -> void:
	if not preparing() or not RunState.bench_hero(hero):
		return
	if _paid.has(hero):
		energy += _paid[hero]
		_paid.erase(hero)
		_free_heroes.erase(hero)
	_refresh_team()


func _refresh_team() -> void:
	_show_prep_board()
	_team.refresh()
	_refresh_hand()
	_show_start_mult()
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


# ---------------------------------------------------------------- hand

## The hand and what hangs on it: cards, energy, hint.
func _refresh_hand() -> void:
	_show_cards()
	_update_energy_label()
	if _aim.card != null and not hand.has(_aim.card) and not (sim != null and sim.is_own_skill(_aim.card)):
		_aim.cancel()
	_update_hint()


## Deck cards and ready hero skills as items of the hand; the rail, the sort panel and the
## player skills with them.
func _show_cards() -> void:
	var fighting := sim != null and phase == Phase.FIGHT
	var items: Array[Dictionary] = []
	for card in hand:
		var data := card.data
		var refusal := _refusal(card)
		var frozen := refusal != "" and sim.trick_rules != null and sim.trick_rules.frozen.has(card)
		var cost := deck.cost_of(card) if fighting else card.get_cost()
		var item := {"key": "c:%s:%d%s" % [data.id, card.level, ":frozen" if frozen else ""], "card": card, "element": int(data.element),
			"type": int(data.combo_type) if data.has_combo_type() else -1, "info": FightCards.card_face(card),
			"dimmed": not (cost <= energy and _is_playable_now(card)),
			"short": _energy_short(card), "refusal": refusal, "frozen": frozen, "taxed": cost > card.get_cost(),
			"toll": _toll_of(card)}
		if item["taxed"]:
			item["info"]["cost"] = str(cost)
		if fighting and _burnable(card):
			item["dimmed"] = false
			item["outcome"] = "burn"
		if fighting and data.is_castable() and refusal == "":
			_add_outlook(item, sim.outlook(card, _aimed_at() if _aim.card == card else BattleSim.NO_AIM))
		items.append(item)
	var charging: Array[Dictionary] = []
	var own: Array[Dictionary] = []
	if fighting:
		for row in sim.skill_cards():
			charging.append(row)
			if not row["ready"]:
				continue
			var unit: BattleUnit = row["unit"]
			var item := {"key": "s:%s" % row["id"], "unit": unit, "element": row["element"], "type": int(row["combo_type"]),
				"info": FightCards.skill_face(unit, row), "dimmed": not (row["playable"] and sim.planning),
				"urgency": 0.0 if row["playable"] else 1.0, "refusal": sim.skill_refusal(unit)}
			_add_outlook(item, sim.outlook_skill(unit, _aimed_at() if _aim.skill == unit else BattleSim.NO_AIM))
			items.append(item)
		for row in sim.player_skill_cards():
			var skill: CardInstance = row["card"]
			row["type"] = int(row["combo_type"])
			row["aiming"] = _aim.card == skill
			row["short"] = row["ready"] and skill.get_cost() > energy
			row["refusal"] = sim.own_skill_refusal(row["index"])
			if row["ready"] and row["refusal"] == "":
				_add_outlook(row, sim.outlook(skill, _aimed_at() if _aim.card == skill else BattleSim.NO_AIM))
			own.append(row)
	_sort.refresh(items)
	if _slot != null:
		_slot.closed = sim.slot_refusal(null)
		_slot.refresh(_slot_changeable())
	if fighting:
		_rail_rows = charging
		_refresh_rail()
		_player_tiles.refresh(own)
	elif preparing():
		_player_tiles.refresh(_waiting_skill_rows())
	_hand_view.sim = sim if fighting else null
	_hand_view.set_items(items)
	_bond.dress(_hand_view.cards())
	_show_turn()
	_heat_hand()


## Your own skills as they stand before the fight.
func _waiting_skill_rows() -> Array[Dictionary]:
	var look := _enemy_look()
	look.use_player_skills(RunState.player_skills, RunState.ultimate_charge)
	var rows := look.player_skill_cards()
	for row in rows:
		row["type"] = int(row["combo_type"])
	return rows


## The rail: the charging skills and, while something is aimed, every other living hero.
func _refresh_rail() -> void:
	_rail_aiming = _aim.active()
	var others: Array[BattleUnit] = []
	if _rail_aiming:
		for unit in sim.living(BattleSim.Team.PLAYER):
			if not _rail_rows.any(func(row: Dictionary) -> bool: return row["unit"] == unit):
				others.append(unit)
	_rail.quiet = _rail_aiming
	_rail.refresh(sim, _rail_rows, _sort.minimized and _slot == null, others)
	_mark_tiles()


## While aiming, tiles that are a target glow and the others dim.
func _sync_aim_tiles() -> void:
	if sim == null or phase != Phase.FIGHT:
		return
	if _aim.active() != _rail_aiming:
		_refresh_rail()
	else:
		_mark_tiles()


func _mark_tiles() -> void:
	for unit in _rail.units:
		_rail.tile_of(unit).set_aim((1 if _aim.tile_valid(unit) else -1) if _aim.active() else 0)


## The bans and tricks stand under the boss rule, or under the names of the enemies.
func _place_threats() -> void:
	var top := MONITOR_AT.y
	if _boss_rule != null:
		top = _boss_rule.bottom() + 4.0
	elif _foes.visible:
		top = _foes.position.y + _foes.get_minimum_size().y + 4.0
	if not is_equal_approx(_threats.top, top):
		_threats.top = top


## The rail and the damage monitor keep clear of the boss rule panel and of each other.
func _place_side_panels() -> void:
	_place_threats()
	var top := _boss_rule.bottom() + 6.0 if _boss_rule != null else MONITOR_AT.y
	_rail.set_top(maxf(top, ChargeRail.TOP))
	if not _threats.is_empty():
		top = _threats.bottom() + 4.0
	_stats.position = Vector2(minf(MONITOR_AT.x, _rail.position.x - 6.0 - MONITOR_WIDTH), top)


# ---------------------------------------------------------------- hover

## The one unit a click would go to with the pointer on `control`: {"token": UnitToken},
## {"you": true} or {"unit": BattleUnit}; {} when a click there does nothing for a unit.
## While aiming it is the target under the pointer instead.
func hover_target(control: Control) -> Dictionary:
	if phase == Phase.DONE or _slot_drag != null or _skill_drag != null:
		return {}
	if _aim.active():
		var focus := _aim.focus()
		if focus == null:
			return {}
		return {"you": true} if focus.is_commander else {"unit": focus}
	if preparing() and not _carried().is_empty():
		return {}
	var node: Node = control
	while node != null and node != self:
		if node is BoardCell:
			var standing := (node as BoardCell).board.token_on((node as BoardCell).cell)
			return _clickable_token(standing) if standing != null else {}
		if node is UnitToken:
			return _clickable_token(node)
		if node == _you_bar or node == _you_figure:
			return {"you": true}
		if node is RailTile:
			var tile := node as RailTile
			var ready: bool = tile.in_hand and sim.planning and _aim.can_play_skill.call(tile.unit)
			return {"unit": tile.unit} if ready else {}
		node = node.get_parent()
	return {}


func _clickable_token(token: UnitToken) -> Dictionary:
	if token.modulate.a <= 0.5 or token.clicked.get_connections().is_empty():
		return {}
	if phase == Phase.FIGHT and token.is_enemy():
		var unit := _unit_by_id(token.unit_id)
		if _busy() or unit == null or not unit.is_alive():
			return {}
	return {"token": token}


## Lights up what hover_target() names: the token and its rail tile together, or You.
func light(target: Dictionary) -> void:
	var nodes: Array[Node] = []
	if target.get("you", false):
		nodes.append(_you_bar)
	var unit: BattleUnit = target.get("unit")
	var token: UnitToken = target.get("token")
	if token != null and sim != null and phase == Phase.FIGHT:
		unit = _unit_by_id(token.unit_id)
	if unit != null:
		token = _tokens.get(unit.id)
		if _rail.visible and _rail.tile_of(unit) != null:
			nodes.append(_rail.tile_of(unit))
	if token != null:
		nodes.append(token)
	for old in _lit:
		if is_instance_valid(old) and not nodes.has(old):
			old.call(&"set_hover", false)
	for node in nodes:
		node.call(&"set_hover", true)
	_lit = nodes


func _sync_hover() -> void:
	var control := get_viewport().gui_get_hovered_control()
	var target := hover_target(control)
	light(target)
	_show_arrows(target)
	var pointing := control if not target.is_empty() else null
	if pointing == _hand_cursor:
		return
	if is_instance_valid(_hand_cursor) and not _hand_cursor is RailTile:
		_hand_cursor.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_hand_cursor = pointing
	if pointing != null:
		pointing.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	get_viewport().update_mouse_cursor_state()


## The hero the preparation marks the enemies for: the one dragged or under the pointer, else the
## selected one.
func _pointed_hero() -> CardInstance:
	var carried: CardInstance = _carried().get("card")
	if carried == null and _carried().has("hero_cell"):
		carried = RunState.board.get(_carried()["hero_cell"])
	if carried != null and carried.data.kind == CardData.Kind.HERO:
		return carried
	var node: Node = get_viewport().gui_get_hovered_control()
	while node != null and node != self:
		if node is BoardCell:
			node = (node as BoardCell).board.token_on((node as BoardCell).cell)
			if node == null:
				break
		if node is UnitToken:
			return node.get_meta(&"hero", null)
		if node is HeroRowCard:
			return (node as HeroRowCard).piece
		node = node.get_parent()
	return _team.selected


## From HandCard.HOT_MULT on, the Detonates that can be played now light up.
func _heat_hand() -> void:
	var hot := sim != null and phase == Phase.FIGHT and sim.planning and sim.mult.value() >= HandCard.HOT_MULT - 0.001
	for view in _hand_view.cards():
		view.set_hot(hot)
	_player_tiles.set_hot(hot)


## Your turn or the fight: the button, and what can't be played is dimmed.
func _show_turn() -> void:
	if sim == null or phase != Phase.FIGHT:
		return
	_sync_queued()
	_sync_threats()
	_fusion.hide_spell_zones(sim.planning)
	var running := not sim.planning
	var shade := Color(0.55, 0.55, 0.6) if running else Color.WHITE
	_hand_view.modulate = shade
	_player_tiles.modulate = shade
	_turn.show_limit(sim.turn, sim.world_end_start(), sim.world_end_percent(sim.turn),
		sim.world_end_spares(sim.turn), sim.turn == sim.world_end_start() and sim.relic_rules != null
			and sim.relic_rules.has(&"wisps_blessing"))
	_turn.show_turn(sim.turn, running, 1.0 - float(sim.turn_ticks_left()) / sim.turn_ticks() if running else 0.0,
		not running and not _busy() and not _has_play())
	_turn.show_hero_mult(0.0 if running or sim.living(BattleSim.Team.PLAYER).is_empty() else sim.mult.value())


## True while a card or skill can still be played this turn.
func _has_play() -> bool:
	return sim.recipes.is_full() \
		or hand.any(func(c: CardInstance) -> bool: return _is_playable_now(c) and deck.cost_of(c) <= energy) \
		or sim.skill_cards().any(func(row: Dictionary) -> bool: return row["ready"] and row["playable"]) \
		or sim.player_skill_cards().any(func(row: Dictionary) -> bool: return can_use_player_skill(row["index"]))


## Everyone fights for one turn. The hand stays; only its curses are thrown away. A full recipe
## slot is brewed first.
func end_turn() -> bool:
	if phase != Phase.FIGHT or _busy() or not sim.planning or sim.finished:
		return false
	if _slot != null and sim.recipes.is_full():
		return brew_slot(true)
	_aim.cancel()
	close_enemy()
	_drop_slot_drag()
	_hand_view.toss(deck.hand.filter(func(c: CardInstance) -> bool: return not deck.kept.has(c) and not c.data.is_castable()))
	deck.end_turn()
	sim.end_turn()
	_accumulator = 0.0
	Sfx.play("card", 0.8)
	_refresh_hand()
	return true


## What playing an item does to the Mult: its outcome (the glow), the strip on its art and
## how well it fits.
func _add_outlook(item: Dictionary, outlook: Dictionary) -> void:
	var type: int = item["type"]
	var gain: float = outlook["gain"]
	var outcome := ""
	var fit := 4.0
	if type == CardData.ComboType.DETONATE:
		outcome = "detonate"
		fit = 3.0
	elif type == CardData.ComboType.BRIDGE:
		outcome = "keep"
		fit = 2.0
	elif outlook["breaks"]:
		outcome = "break"
		fit = 5.0
	elif gain > 0.0001:
		outcome = "gain"
		fit = 1.0 - gain
	item["outcome"] = outcome
	if outlook["breaks"]:
		item["strip"] = ["Breaks chain", outlook["skill_name"], HandCard.STRIP_BREAK]
	elif outlook["kind"] == &"bridge":
		var link := sim.mult.link_of(item["element"], type)
		item["strip"] = ["%s + %s" % [CardData.element_name(link["from"]), CardData.element_name(link["to"])],
			outlook["skill_name"], HandCard.STRIP_BRIDGE]
		fit = 0.0
	item["fit"] = fit


# ---------------------------------------------------------------- Mult and skill cards

## Before the fight: the Mult it would start at with this board.
func _show_start_mult() -> void:
	if not preparing():
		return
	_charm_bar.refresh()
	_mult_view.set_value(RunState.start_mult()["value"])


## After something happened in the fight: the order, the skill cards, the charms and the hand.
func _next_taunt() -> void:
	if sim != null and sim.relic_rules != null and sim.relic_rules.elements.choose_next(sim, sim.relic_rules):
		_after_events()


func _show_taunt() -> void:
	var marked: BattleUnit = sim.relic_rules.elements.marked if sim.relic_rules != null else null
	_taunt_button.visible = marked != null and not sim.finished
	if marked != null:
		_taunt_button.text = "TAUNT: %s" % marked.display_name
		_taunt_button.disabled = not sim.planning


func _after_events() -> void:
	if sim == null or phase != Phase.FIGHT or _ultimate.active():
		return
	_mult_view.refresh(sim.mult)
	_charm_bar.update_fight()
	_show_taunt()
	_show_cards()
	_show_intents()
	_preview_key.clear()
	if _info != null:
		var shown := _unit_by_id(_info.unit_id)
		if shown == null or not shown.is_alive():
			close_enemy()


## Where the card or skill being aimed points; NO_AIM when it has no shape on the field.
func _aimed_at() -> Vector2:
	if not _aim.active() or (_aim.card != null and not _aim.card.data.is_aimed()):
		return BattleSim.NO_AIM
	return _aim.aim_spot()


## A press on the skill card of `unit` (at `press_at`) or its number key. A skill with a shape
## is aimed first, a second press casts it at the best aim; others are played at once.
func play_skill(unit: BattleUnit, press_at: Vector2 = Vector2.INF) -> bool:
	if phase != Phase.FIGHT or _busy():
		return false
	if sim.skill_refusal(unit) != "":
		_refuse(_hand_view.card_for_unit(unit), sim.next_cast(unit).get("name", ""), sim.skill_refusal(unit))
		return false
	if _aim.skill == unit or not _needs_pointing(unit):
		return cast_skill(unit)
	_aim.start_skill(unit, press_at)
	return _aim.skill == unit


## True if a skill card waits for a click on the field or on a unit.
func _needs_pointing(unit: BattleUnit) -> bool:
	return not sim.skill_aim(unit).is_empty() or not sim.skill_picks(unit).is_empty()


## Your own skill `index` is charged and you have the energy for it.
func can_use_player_skill(index: int) -> bool:
	var rows := sim.player_skill_cards()
	return index >= 0 and index < rows.size() and rows[index]["ready"] and sim.player_skills[index].get_cost() <= energy \
		and sim.own_skill_refusal(index) == ""


## Your own skill: one that is aimed or hits one enemy waits for a click (a second press picks for you),
## the others work at once.
func play_player_skill(index: int) -> bool:
	if phase != Phase.FIGHT or _busy() or index >= sim.player_skills.size():
		return false
	var card := sim.player_skills[index]
	if not can_use_player_skill(index):
		if sim.own_skill_refusal(index) != "":
			_refuse(null, card.data.display_name, sim.own_skill_refusal(index))
		elif sim.player_skill_cards()[index]["ready"]:
			_meter.deny()
			_hint.text = "%s costs %d energy." % [card.data.display_name, card.get_cost()]
		else:
			_hint.text = _waiting_hint(sim.player_skill_cards()[index])
		return false
	if not sim.own_skill_choices(index).is_empty():
		return _open_choice(index)
	if _aim.card == card or (not card.data.is_aimed() and sim.card_picks(card).is_empty()):
		return cast_player_skill(index)
	_aim.start(card, false)
	return _aim.card == card


## Why your own skill is not ready yet.
func _waiting_hint(row: Dictionary) -> String:
	if row["ultimate"]:
		return "%s: %d%% full. %s." % [row["name"], floori(row["charge"] * 100.0), SkillInfo.meter_text(row["card"].data)]
	return "%s: %s." % [row["name"], FightCards.ready_text(row["turns"]).to_lower()]


## Eclipse Form asks which form.
func _open_choice(index: int) -> bool:
	_aim.cancel()
	close_enemy()
	if is_instance_valid(_form_choice):
		_form_choice.close()
	var options: Array[Dictionary] = []
	for card in sim.own_skill_choices(index):
		var refusal := sim.card_refusal(card)
		var outlook := sim.outlook(card, BattleSim.NO_AIM)
		options.append({"card": card, "refusal": refusal,
			"note": "Breaks your combo" if outlook["breaks"] else ("Adds to your combo" if outlook["gain"] > 0.0001 else "")})
	_form_choice = FormChoice.new().setup(sim.player_skills[index].data.display_name, options)
	_form_choice.chosen.connect(func(choice: int) -> void: cast_player_skill(index, BattleSim.NO_AIM, null, choice))
	add_child(_form_choice)
	return true


## `choice` = the card of BattleSim.own_skill_choices() it becomes.
func cast_player_skill(index: int, aim: Vector2 = BattleSim.NO_AIM, focus: BattleUnit = null, choice: int = -1) -> bool:
	_aim.cancel()
	if phase != Phase.FIGHT or _busy() or not can_use_player_skill(index):
		return false
	var data := sim.player_skills[index].data if choice < 0 else sim.own_skill_choices(index)[choice].data
	var breaks := sim.mult.breaks(data.element, data.combo_type)
	if not sim.play_player_skill(index, aim, focus, choice):
		return false
	energy -= sim.player_skills[index].get_cost()
	_update_energy_label()
	_mult_view.push_trail(data.element, data.combo_type, breaks)
	Sfx.play("card")
	_apply_events(sim.take_events())
	return true


func cast_skill(unit: BattleUnit, aim: Vector2 = BattleSim.NO_AIM, focus: BattleUnit = null) -> bool:
	_aim.cancel()
	if phase != Phase.FIGHT or _busy():
		return false
	var next := sim.next_cast(unit)
	var breaks: bool = not next.is_empty() and sim.mult.breaks(next["element"], next["combo_type"])
	if not sim.play_skill(unit, aim, focus):
		return false
	_mult_view.push_trail(next["element"], next["combo_type"], breaks)
	Sfx.play("card")
	_apply_events(sim.take_events())
	return true


## A window over the fight (deck, elements) keeps Space and Enter.
func _popup_open() -> bool:
	return CardZoom.is_open() or get_children().any(func(c: Node) -> bool:
		return c is DeckPicker or c is ElementsHelp or c is MergePopup or c is SkillPicker or c is SpellMergePicker \
			or c is LevelUpPicker or c is FormChoice)


## In the preparation Space and Enter press the main button. In the fight
## 1-9 play the hand left to right, Q and W the player skills, S folds the sort panel, Space and
## Enter end the turn.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if preparing() and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if not _popup_open() and _info == null and not (_team.equipping() and _team.hero_panel.visible):
			press_main()
			get_viewport().set_input_as_handled()
		return
	if phase != Phase.FIGHT or _brewing or not key.pressed or key.echo:
		return
	if key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if _popup_open():
			return
		end_turn()
	elif key.keycode >= KEY_1 and key.keycode <= KEY_9:
		var index := key.keycode - KEY_1
		if index >= _hand_view.cards().size():
			return
		var view := _hand_view.cards()[index]
		if view.unit != null:
			play_skill(view.unit)
		else:
			_on_card_clicked(view.instance)
	elif key.keycode == KEY_S and _sort.visible:
		_sort.toggle()
	elif PLAYER_KEYS.has(key.keycode):
		play_player_skill(PLAYER_KEYS.find(key.keycode))
	else:
		return
	get_viewport().set_input_as_handled()


## The orange button of the preparation step on screen.
func press_main() -> void:
	if phase == Phase.EQUIP:
		_team.equip_screen.main_button().pressed.emit()
	elif phase == Phase.PLACE:
		_start_fight()


## The crystals that the hovered or aimed card or own skill would use blink.
func _preview_energy() -> void:
	var cost := 0
	if phase == Phase.FIGHT and sim != null and sim.planning:
		var card := _aim.card if _aim.active() else null
		if card == null and _player_tiles.hovered_index() >= 0:
			card = sim.player_skills[_player_tiles.hovered_index()]
		var hovered := _hand_view.hovered_card()
		if card == null and hovered != null and hovered.refusal == "":
			card = hovered.instance
		if card != null and card.data.is_castable():
			cost = card.get_cost() if sim.is_own_skill(card) else deck.cost_of(card)
	_meter.preview(cost)


func _update_hint() -> void:
	_preview_energy()
	if _over_slot:
		_hint.text = "Release to put it in the recipe slot."
	elif _aim.active():
		_hint.text = _aim.hint()
	elif phase == Phase.FIGHT:
		var hovered := _hand_view.hovered_card()
		if not sim.planning:
			_hint.text = "Fight!"
		elif hovered != null and hovered.refusal != "":
			_hint.text = _refusal_hint(hovered.info()["title"], hovered.refusal)
		elif hovered != null and hovered.instance != null and _energy_short(hovered.instance) != "":
			_hint.text = _short_hint(hovered.instance)
		elif hovered != null and hovered.unit != null:
			_hint.text = "This skill goes off after End turn."
		elif _slot_open():
			_hint.text = "Click or drag a card to play it. Right click: read it large."
		else:
			_hint.text = "Drag a card onto the field, then End turn."
		if sim.planning and sim.turn == 1 and hovered == null and RunState.places_heroes() and not BenchPlaces.benched().is_empty():
			_hint.text = "%s %s" % [BenchPlaces.HINT, _hint.text]
	elif phase == Phase.DONE:
		_hint.text = ""
	elif _board.layout.spots.has(_board.landing):
		var spot: BoardLayout.Spot = _board.layout.spots[_board.landing]
		_hint.text = "%s spot: %s" % [BoardLayout.spot_name(spot), BoardLayout.spot_text(spot, RunState.rules)]
	elif _carried().has("card") and _places_full(_carried()["card"]) and not RunState.board.has(_board.landing):
		_hint.text = _places_hint()
	elif _team.held == null:
		_hint.text = "Drag a hero card onto the field." if phase == Phase.PLACE and _has_placeable() else ""
	elif _team.held.data.is_gear():
		_hint.text = "Click a hero, You or a skill to fuse." if BattleSim.hero_pairs else "Click a hero or You."
	elif _hero_cost(_team.held) > energy:
		_hint.text = "%d energy needed." % _hero_cost(_team.held)
	else:
		_hint.text = "Click a yellow cell to place %s." % _team.held.data.display_name


## The energy meter and the hand count.
func _update_energy_label() -> void:
	_meter.set_energy(energy, deck.energy_per_hand)
	var full := deck.held() >= RunState.rules.max_hand_size
	_hand_count.text = "Hand %d/%d" % [deck.held(), RunState.rules.max_hand_size]
	_hand_count.add_theme_color_override("font_color", Color("ff8a5c") if full else UiKit.INK)
	_hand_count.visible = phase != Phase.DONE


# ---------------------------------------------------------------- pick up and place

## A relic did something: its icon in the header lights up.
func _flash_relic(event: Dictionary) -> void:
	var icon := _header.find_child("Relic_%s" % event["id"], true, false) as Control
	if icon == null:
		icon = _header.find_child("MoreRelics", true, false) as Control # It did not fit in the bar.
	if icon == null:
		return
	icon.pivot_offset = icon.size / 2.0
	var tween := icon.create_tween()
	tween.tween_property(icon, "scale", Vector2(1.35, 1.35), 0.08)
	tween.parallel().tween_property(icon, "modulate", Color(1.8, 1.8, 1.4), 0.08)
	tween.tween_property(icon, "scale", Vector2.ONE, 0.25)
	tween.parallel().tween_property(icon, "modulate", Color.WHITE, 0.25)


func _on_held_changed(piece: CardInstance) -> void:
	_you_bar.set_highlight(piece != null and piece.data.is_gear() and RunState.you.item_slots() > 0)
	_update_spots(_carried(), get_global_mouse_position())
	_update_hint()
	_sync_prep_ui()


## Dots on the free cells during the heroes step; while something is carried every cell it can
## go to glows, and the one it would land on when let go at `point` glows strongest.
func _update_spots(carried: Dictionary, point: Vector2) -> void:
	var card: CardInstance = carried.get("card")
	var hero := carried.has("hero_cell") or (card != null and card.data.kind == CardData.Kind.HERO)
	_board.show_spots = phase == Phase.PLACE or hero
	_board.show_zones = hero and preparing()
	_board.highlight_cells(_valid_cells(carried))
	var landing := _landing_cell(carried, point)
	if landing != _board.landing:
		_board.landing = landing
		_update_hint()


func _landing_cell(carried: Dictionary, point: Vector2) -> Vector2i:
	var none := Vector2i(-1, -1)
	if carried.is_empty() or _ui_covers(point):
		return none
	var token := _board.token_at(point)
	var cell := _board.cell_at(point) if token == null else _board.drop_target(token.cell, point, carried)
	if cell == none or not _can_drop(cell, carried):
		return none
	var card: CardInstance = carried.get("card")
	if card != null and _is_merge_drop(cell, card) and not RunState.can_merge_heroes(RunState.board[cell], card) \
			and not _can_swap(cell, card):
		return none
	return cell


func _input(event: InputEvent) -> void:
	if phase == Phase.DONE:
		return # The victory screen is on top.
	if _ultimate.active() and _skips_show(event):
		_ultimate.skip()
		get_viewport().set_input_as_handled()
		return
	if _info != null:
		var press := event as InputEventMouseButton
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			close_enemy()
			get_viewport().set_input_as_handled()
			return
		if press != null and press.pressed and not _info.get_global_rect().has_point(press.global_position):
			close_enemy() # The click still does what it does.
	if _slot != null and _slot_input(event as InputEventMouse):
		get_viewport().set_input_as_handled()
		return
	if _aim.active():
		_aim.handle(event)
		return
	if _team.held == null:
		# Right click on the field or Esc closes the hero summary.
		if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
					and not _ui_covers(event.global_position)):
			_deselect()
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _ui_covers(event.global_position):
		return # The bench, bag and gear slots handle their own clicks.
	var carried := _carried()
	var cell := _board.cell_at(event.global_position)
	var token := _board.token_at(event.global_position)
	if token != null:
		cell = _board.drop_target(token.cell, event.global_position, carried)
	if cell == Vector2i(-1, -1):
		return
	if _can_drop(cell, carried):
		_on_drop(cell, carried)
	elif _places_full(_team.held):
		_hint.text = _places_hint()
	get_viewport().set_input_as_handled()


## A click below the header, Space or Enter end the show of an ultimate.
func _skips_show(event: InputEvent) -> bool:
	if _popup_open():
		return false
	var click := event as InputEventMouseButton
	var key := event as InputEventKey
	return (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and click.position.y > UiKit.HEADER_HEIGHT) \
		or (key != null and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER])


## True on a panel or button that lies over the board.
func _ui_covers(point: Vector2) -> bool:
	var panels: Array[Control] = [_info, _boss_rule, _threats, _stats, _log, _start_button, _equip_button, _heroes_button, _hand_button, _merge_button, _plate, _meter, _you_bar, _you_figure, _charm_bar, _mult_view, _slot, _turn, _bench_places]
	return _team.covers(point) or _hand_view.covers(point) or _rail.covers(point) or _sort.covers(point) \
		or _player_tiles.covers(point) or TutorialGuide.covers(point) or panels.any(func(c: Control) -> bool:
		return c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(point))


func _is_playable_now(card: CardInstance) -> bool:
	return phase == Phase.FIGHT and sim.planning and card.data.is_castable() and _bond.allows(card) \
		and _refusal(card) == ""


func _on_card_clicked(card: CardInstance) -> void:
	if card.data.kind == CardData.Kind.CURSE:
		_hint.text = _curse_hint(card)
	elif preparing():
		_hint.text = "Cards are played during the fight."
	elif _aim.card == card:
		_aim.cancel()
	elif phase == Phase.FIGHT and not sim.planning:
		_hint.text = "Wait for your turn."
	elif _refusal(card) != "":
		_refuse(_hand_view.card_of(card), card.data.display_name, _refusal(card))
	elif deck.cost_of(card) > energy:
		_deny(card)
	elif phase == Phase.FIGHT:
		_aim.cancel()
		if card.data.is_aimed() or not sim.card_picks(card).is_empty():
			_aim.start(card, false)
		else:
			cast(card)


func _on_you_clicked() -> void:
	if _team.held != null and _team.held.data.is_gear() and preparing() and RunState.you.item_slots() > 0:
		_team.equip(_team.held, RunState.you)
		return
	_team.put_down()
	if preparing() or sim == null:
		_team.select(RunState.you)
	else:
		_select_unit(sim.commander)


## Pays for a card and plays it. `focus` is the clicked unit: it gets the effects meant for yourself
## (null = You) or is the enemy that is hit (null = the card picks),
## `aim` is where an aimed card lands (NO_AIM = the sim picks the best spot).
func cast(card: CardInstance, focus: BattleUnit = null, aim: Vector2 = BattleSim.NO_AIM) -> bool:
	if sim != null and sim.is_own_skill(card):
		return cast_player_skill(sim.player_skills.find(card), aim, focus)
	if phase != Phase.FIGHT or not _is_playable_now(card) or _busy() or not deck.pay(card):
		return false
	if card.data.has_combo_type():
		_mult_view.push_trail(card.data.element, card.data.combo_type, sim.mult.breaks(card.data.element, card.data.combo_type))
	sim.play_spell(card, focus, aim)
	Sfx.play("card")
	_apply_events(sim.take_events())
	if BondFight.is_bond(card):
		pass # Gone for this fight: never discarded.
	else:
		deck.put_away(card)
	_refresh_hand()
	return true


## "No energy" / "Needs 2 energy" for a hand card you can't pay in your turn, else "".
func _energy_short(card: CardInstance) -> String:
	if phase != Phase.FIGHT or sim == null or not sim.planning or not card.data.is_castable() or deck.cost_of(card) <= energy:
		return ""
	return "No energy" if energy <= 0 else "Needs %d energy" % deck.cost_of(card)


## Why a boss or an Epic does not let you play this card of the hand, else "".
func _refusal(card: CardInstance) -> String:
	return sim.card_refusal(card) if phase == Phase.FIGHT and sim != null else ""


func _refusal_hint(title: String, reason: String) -> String:
	return "You can't use %s: %s." % [title, reason]


## The card (null = none) shakes and the hint says why it stays.
func _refuse(view: HandCard, title: String, reason: String) -> void:
	_hint.text = _refusal_hint(title, reason)
	if view != null:
		view.shake()
	Sfx.play("recipe_wrong")


## A card that is let go away from its place while a ban or trick is against that.
func _refuse_drag(card: CardInstance, at: Vector2) -> void:
	if phase != Phase.FIGHT or not sim.planning or _busy():
		return
	if _slot != null and _slot.get_global_rect().has_point(at):
		if sim.slot_refusal(card) != "":
			_refuse(_hand_view.card_of(card), card.data.display_name, sim.slot_refusal(card))
	elif _refusal(card) != "":
		_refuse(_hand_view.card_of(card), card.data.display_name, _refusal(card))


## Gold a toll takes when this card is played now.
func _toll_of(card: CardInstance) -> int:
	if phase != Phase.FIGHT or sim == null or not card.data.is_castable() or BondFight.is_bond(card):
		return 0
	if sim.ban_rules == null or not sim.ban_rules.status().any(func(b: Dictionary) -> bool: return b["id"] == &"toll" and not b["off"]):
		return 0
	return mini(int(BanRules.data_of(&"toll").value("gold")), sim.purse)


func _short_hint(card: CardInstance) -> String:
	var text := "%s." % _energy_short(card)
	return text + " Drag it into the recipe slot for free." if _can_slot_card(card) else text


## The card shakes, the energy row shakes red.
func _deny(card: CardInstance) -> void:
	_hint.text = _short_hint(card)
	var view := _hand_view.card_of(card)
	if view != null:
		view.shake()
	Sfx.play("recipe_wrong")
	_meter.deny()


# ---------------------------------------------------------------- recipe slot

func _busy() -> bool:
	return _fx_hold or _brewing or (_boss_fx != null and _boss_fx.holding()) or (_ultimate != null and _ultimate.active())


func _add_slot() -> void:
	if not RunState.rules.recipes_enabled:
		return
	sim.use_recipes(RunState.recipes())
	for recipe in RunState.recipes(): # What a boss can tear out of your book.
		if RecipeKit.book().known(recipe.id):
			sim.recipes.known.append(recipe.id)
	if RunState.player_class != null:
		sim.use_gold(RunState.player_class.recipe_gold, RunState.player_class.recipe_gold_per_right)
	_slot = RecipeSlot.new().setup(sim.recipes, RecipeKit.book())
	_slot.name = "RecipeSlot"
	_slot.position = SLOT_AT
	_slot.take_requested.connect(take_back)
	_slot.move_requested.connect(move_slot)
	_slot.brew_requested.connect(brew_slot)
	add_child(_slot)
	move_child(_slot, _hand_view.get_index()) # The hand lies over it.


## The slot takes cards during your whole turn.
func _slot_open() -> bool:
	return _slot != null and phase == Phase.FIGHT and not _busy() and sim.recipes.can_slot()


## In your turn, until the brew: reorder, take out, Brew. Also when it is full.
func _slot_changeable() -> bool:
	return _slot != null and phase == Phase.FIGHT and not _busy() and sim.recipes.can_change()


## A deck card that may go in the slot. It only does so by a drag onto the slot.
func _can_slot_card(card: CardInstance) -> bool:
	return card != null and _slot_open() and hand.has(card) and not deck.kept.has(card) \
			and (card.data.is_castable() or sim.recipes.can_burn(card)) and sim.slot_refusal(card) == ""


## A curse in the hand that the slot takes now: it glows.
func _burnable(card: CardInstance) -> bool:
	return _slot != null and sim.planning and sim.recipes.can_slot() and sim.recipes.can_burn(card) and hand.has(card)


func _curse_hint(card: CardInstance) -> String:
	var rules := RunState.rules
	if not rules.recipes_enabled:
		return "%s is a curse: it can't be played. Remove it at a shop." % card.data.display_name
	if sim != null and sim.slot_refusal(card) != "":
		return "%s: you can't burn it now." % sim.slot_refusal(card)
	if sim != null and sim.recipes.can_burn(card):
		return "Drag it into the recipe slot to burn it for good."
	return "At Mult %s you can burn it in the recipe slot." % RecipeKit.factor_text(rules.recipe_burn_mult)


func slot_card(card: CardInstance) -> bool:
	if not _can_slot_card(card) or not sim.recipes.slot_card(card):
		return false
	deck.take(card)
	_slotted.append(card)
	_after_slot()
	return true


## A ready skill card of a hero goes in the slot instead of being cast.
func slot_skill(unit: BattleUnit) -> bool:
	var faces := {}
	for row: Dictionary in sim.skill_cards():
		if row["unit"] == unit:
			faces[row["name"]] = FightCards.skill_face(unit, row)
	if not _slot_open() or not sim.recipes.slot_skill(unit):
		return false
	_slot.skill_faces.merge(faces, true)
	_after_slot()
	return true


## A click on a filled place gives the card back to the hand.
func take_back(index: int) -> bool:
	if not _slot_changeable():
		return false
	var card := sim.recipes.take_back(index)
	if card == null:
		return false
	_slotted.erase(card)
	deck.give_back(card)
	Sfx.play("card")
	_refresh_hand()
	return true


func move_slot(from: int, to: int) -> bool:
	if not _slot_changeable() or not sim.recipes.move(from, to):
		return false
	Sfx.play("recipe_put")
	_apply_events(sim.take_events())
	_refresh_hand()
	return true


## The Brew button: the full slot is sealed and becomes its super skill. `then_end` ends the turn
## after it, unless the fight is over.
func brew_slot(then_end: bool = false) -> bool:
	if not _slot_changeable() or not sim.recipes.is_full():
		return false
	_aim.cancel()
	close_enemy()
	_drop_slot_drag()
	if not sim.recipes.seal():
		return false
	_brew(then_end)
	return true


func _after_slot() -> void:
	_aim.cancel()
	Sfx.play("recipe_put")
	_slot.flash()
	_apply_events(sim.take_events())
	_refresh_hand()


## A skill with a shape is aimed at once. One without is cast when the button is let go, so
## it can still be dragged to the slot.
func _on_skill_card_pressed(unit: BattleUnit, at: Vector2) -> void:
	if _slot_open() and sim.skill_refusal(unit) == "":
		_skill_drag = unit
		if not _needs_pointing(unit):
			return
	play_skill(unit, at)


func _drop_slot_drag() -> void:
	_slot_drag = null
	_skill_drag = null
	_over_slot = false
	if _slot != null:
		_slot.cancel_drag()
	if _slot_ghost != null:
		_slot_ghost.queue_free()
		_slot_ghost = null
	if _slot != null:
		_slot.set_dragging(false)


## True when the event was for the slot: a card dropped on it.
func _slot_input(event: InputEventMouse) -> bool:
	if event == null or _brewing:
		return false
	if event is InputEventMouseMotion and _slot_ghost == null and (_slot_drag != null or _skill_drag != null):
		var view := _hand_view.card_of(_slot_drag) if _slot_drag != null else _hand_view.card_for_unit(_skill_drag)
		if view != null and not view.covers_point(event.global_position):
			_slot_ghost = TextureRect.new()
			_slot_ghost.name = "SlotGhost"
			_slot_ghost.texture = _slot_drag.data.art if _slot_drag != null else FightCards.portrait_of(_skill_drag)
			_slot_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_slot_ghost.size = Vector2(56, 56)
			_slot_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_slot_ghost.z_index = 4
			add_child(_slot_ghost)
			_slot.set_dragging(true)
	if _slot_ghost != null:
		_slot_ghost.global_position = event.global_position - _slot_ghost.size / 2.0
		if event is InputEventMouseMotion and _over_slot != _slot.takes(event.global_position):
			_over_slot = not _over_slot
			_update_hint()
	var click := event as InputEventMouseButton
	if click == null:
		return false
	var on_slot := _slot.takes(click.global_position)
	if not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var card := _slot_drag
		var unit := _skill_drag
		_drop_slot_drag()
		var place := _slot.cell_at(click.global_position)
		if card != null and on_slot:
			return _insert(slot_card(card), place)
		if unit == null:
			return false
		if on_slot:
			return _insert(slot_skill(unit), place)
		if not _aim.active() and not _needs_pointing(unit):
			var held := _hand_view.card_for_unit(unit)
			if (held != null and held.covers_point(click.global_position)) or not _ui_covers(click.global_position):
				cast_skill(unit)
		return false
	return false


## A card dropped on a filled place goes in there, the others shift.
func _insert(slotted: bool, place: int) -> bool:
	if slotted and place >= 0:
		move_slot(sim.recipes.slot.size() - 1, place)
	return slotted


## Four cards are in: the show, the picture on the field, then the sim does the damage.
func _brew(then_end: bool = false) -> void:
	_brewing = true
	_refresh_hand()
	var recipes := sim.recipes
	var plan := recipes.pending()
	var recipe: RecipeData = plan["recipe"]
	var note := RecipeKit.book().note_brew(plan["elements"])
	var brew := RecipeBrew.new()
	brew.speed = pace()
	brew.z_index = 20
	var cost := recipes.respin_cost()
	if cost > 0 and sim.purse >= cost:
		brew.respin_cost = cost
		brew.respin = _respin
	add_child(brew)
	brew.play(plan, note, recipes.slot.duplicate())
	await brew.finished
	if recipe != null:
		var points: Array[Vector2] = []
		var foes := sim.living(BattleSim.Team.ENEMY)
		if not recipe.hits_all:
			foes.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool: return a.hp > b.hp)
			foes.resize(mini(foes.size(), 1))
		for unit in foes:
			points.append(_token_center(unit.id))
		var fx := RecipeFx.new()
		_recipe_fx = fx
		fx.speed = pace()
		fx.z_index = 5
		add_child(fx)
		fx.play(recipe, plan["elements"], points, true)
		await fx.hit
	var brewed := recipes.brew()
	for card in _slotted:
		if card.data.kind != CardData.Kind.CURSE:
			deck.put_away(card)
		elif brewed and RunState.deck.has(card): # Not a curse of this fight only.
			RunState.remove_card(card) # Burned: it leaves the run.
	_slotted.clear()
	_brewing = false
	_brew_events = true
	_apply_events(sim.take_events())
	_brew_events = false
	_refresh_hand()
	if then_end:
		while _fx_hold:
			await get_tree().process_frame
		end_turn() # Does nothing when the fight is over.


## Pays for one more spin of the recipe wheel; the gold is gone, also when the new part is worse.
func _respin() -> Dictionary:
	var cost := sim.recipes.respin_cost()
	if cost <= 0 or RunState.gold < cost or not sim.spend_purse(cost):
		return {}
	RunState.spend_gold(cost)
	_show_gold()
	sim.recipes.respin()
	return sim.recipes.pending()


## New cards have come into the hand: they slide in, and the curses among them strike.
func _on_new_hand() -> void:
	Sfx.play("card")
	var drawn := deck.last_drawn.duplicate()
	for card: CardInstance in drawn:
		_trigger_if_curse.call_deferred(card)
	_refresh_hand()
	_hand_view.deal(drawn)


## A mark on every hero whose played skill still has to cast, and the area it is aimed at,
## softly on the floor while you plan.
func _sync_queued() -> void:
	for unit: BattleUnit in sim.everyone() + sim.companions:
		if sim.is_queued(unit) and not _queued.has(unit):
			_queued[unit] = {"area": _queued_area(unit)}
	for unit: BattleUnit in _queued.keys():
		var waits := not sim.finished and (sim.is_queued(unit) or sim.is_walking_to_cast(unit))
		var token: UnitToken = _tokens.get(unit.id)
		var area: AimCircle = _queued[unit]["area"]
		if token != null:
			token.set_queued(waits, UiKit.element_color(unit.element))
		if area != null:
			area.visible = waits and sim.planning
		if not waits:
			if area != null:
				area.queue_free()
			_queued.erase(unit)


func _clear_queued() -> void:
	for unit: BattleUnit in _queued:
		var area: AimCircle = _queued[unit]["area"]
		if area != null:
			area.queue_free()
		if _tokens.has(unit.id):
			_tokens[unit.id].set_queued(false)
	_queued.clear()


func _queued_area(unit: BattleUnit) -> AimCircle:
	var aim := sim.queued_aim(unit)
	var shape := sim.skill_aim(unit)
	if aim == BattleSim.NO_AIM or shape.is_empty():
		return null
	var area := AimCircle.new()
	area.name = "QueuedArea"
	area.shape = shape["shape"]
	area.radius = shape["radius"]
	area.origin = Vector2(sim.cast_plan(unit, aim)["cell"])
	area.aim = aim
	area.color = UiKit.element_color(shape["element"])
	area.position = BoardView.aim_to_point(aim)
	area.modulate.a = 0.45
	_board.add_floor(area)
	return area


## The fight speed stays for the next fights, also after a restart.
func _set_speed(value: float) -> void:
	speed = value
	SaveManager.set_battle_speed(value)
	_show_speed()


func _show_speed() -> void:
	for i in _speed_row.get_child_count():
		var button := _speed_row.get_child(i) as Button
		button.set_pressed_no_signal(SPEEDS[i] == speed)
		button.theme_type_variation = &"PrimaryButton" if SPEEDS[i] == speed else &""


func _put_everything_down() -> void:
	_aim.cancel()
	_team.put_down()


# ---------------------------------------------------------------- fight

func _start_fight() -> void:
	if not preparing():
		return
	_put_everything_down()
	_deselect()
	close_enemy()
	phase = Phase.FIGHT
	_board.show_zones = false
	_board.highlight_cells([] as Array[Vector2i])
	_board.show_spots = false
	_board.landing = Vector2i(-1, -1)
	_sync_granted()
	RunState.lock_gear()
	_team.set_fight_mode()
	for button: Button in [_heroes_button, _hand_button, _merge_button, _equip_button]:
		button.visible = false
	for button in _monitor_buttons:
		button.visible = true
	_header.size.x = 660 # The speed buttons stand in the bar now.
	_foes.visible = false
	_bench_places.visible = false
	_hand_view.visible = true
	_rail.visible = true
	_sort.visible = not RunState.rules.recipes_enabled # The slot has its place.
	deck.start()
	_turn.visible = true
	_start_button.visible = false
	_speed_row.visible = true
	var heroes := []
	for cell: Vector2i in RunState.board:
		heroes.append({"card": RunState.board[cell], "cell": cell})
	sim = BattleSim.new(RunState.rules, PlayerHp.to_points(RunState.hp), PlayerHp.to_points(RunState.max_hp), heroes, RunState.current_encounter(),
		RunState.floor_number(), RunState.bonuses(), RunState.next_battle_seed(), RunState.act, RunState.you, RunState.relic_stacks, _board.layout,
		RunState.player_class.enemy_hp_factor(RunState.act) if RunState.player_class != null else 1.0,
		RunState.player_class.enemy_attack_factor(RunState.act) if RunState.player_class != null else 1.0)
	if RunState.player_class != null:
		sim.card_power = RunState.player_class.card_power(RunState.act)
		sim.damage_taken = RunState.player_class.damage_taken
	sim.use_charms(RunState.charms, RunState.charm_context())
	sim.hold_skills = true
	sim.use_player_skills(RunState.player_skills, RunState.ultimate_charge)
	sim.use_companions(RunState.companions())
	RunState.prepare_sim(sim)
	sim.set_bench(RunState.bench())
	deck.bind(sim)
	_add_slot()
	_threats.show_fight(sim)
	_place_side_panels()
	_marks.sim = sim
	_own_marks.sim = sim
	_charm_bar.set_fight(sim.charm_rules)
	_board.clear_tokens()
	_tokens.clear()
	_glides.clear()
	_aim.sim = sim
	for unit in sim.units:
		var token := UnitToken.new()
		token.body_scale = unit.data.board_scale
		token.setup(unit.display_name, unit.element, unit.data.art, unit.level,
			unit.team == BattleSim.Team.ENEMY, unit.card.items.size() if unit.card else 0)
		if unit.card != null:
			token.set_origin(unit.card.origin, false, UnitSprite.merged_look(unit.card)) # The badge only helps with merging.
		token.mouse_filter = Control.MOUSE_FILTER_PASS
		token.tooltip_text = _unit_tip(unit.display_name, unit.level)
		token.unit_id = unit.id
		token.set_animation(unit.data.sprite_frames)
		_board.add_token(token, unit.cell)
		token.set_hp(unit.hp, unit.max_hp)
		token.set_mana(unit.mana, unit.max_mana)
		_tokens[unit.id] = token
		if unit.is_boss:
			token.set_meta(&"boss", true) # FusionFx: control on a boss ends sooner.
		if unit.card != null:
			token.clicked.connect(_select_unit.bind(unit))
		elif unit.team == BattleSim.Team.ENEMY:
			token.clicked.connect(show_enemy.bind(unit.id))
	_refresh_from_commander()
	_you_bar.set_mana(sim.commander.mana, sim.commander.max_mana)
	_write("[color=#d9a531]— Fight! —[/color]")
	_stats.show_rows(sim.team_stats())
	_mult_view.refresh(sim.mult)
	_bond.start(sim, hand)
	if _bond.card != null:
		deck.kept.append(_bond.card)
	_bond_fx.you_bar = _you_bar
	_bond_fx.you_figure = _you_figure
	_apply_events(sim.start())
	_freeze_hand()
	_apply_events(sim.take_events())
	for unit in sim.units: # Block and Strength are there from the first moment.
		_show_statuses(unit.id)
	for card in hand.duplicate():
		_trigger_if_curse(card)
	_refresh_hand()


## Shows a hero with its live stats; refreshed twice per second during the fight.
func _select_unit(unit: BattleUnit) -> void:
	_shown_unit = unit
	_shown_left = 0.5
	if unit.is_commander:
		_team.select(RunState.you, unit)
	else:
		_team.select(unit.card, unit)


func _trigger_if_curse(card: CardInstance) -> void:
	if card.data.kind != CardData.Kind.CURSE or sim == null or sim.finished:
		return
	sim.trigger_curse(card)
	_apply_events(sim.take_events())


func _process(delta: float) -> void:
	if preparing():
		_update_spots(_carried(), get_global_mouse_position())
		_sync_prep_ui()
		_place_threats()
	_sync_left()
	_sync_hover()
	if preparing():
		_matchup.show_for(_pointed_hero(), _board, _enemy_look)
	_number_left = maxf(_number_left - delta, 0.0)
	_boss_fx.visible = _info == null # The enemy panel stops the show.
	if _info == null and not preparing():
		_boss_fx.advance(delta * (speed if _boss_fx.holding() else pace()))
	_ultimate.speed = speed
	_ultimate.advance(delta * speed)
	_own_marks.advance(delta)
	if _outro.is_valid():
		_advance_outro(delta)
	if phase != Phase.FIGHT:
		return
	_time_play(delta)
	if not _busy():
		_own_marks.sync()
	_own_marks.show_pay(_oath_price())
	_sync_range()
	if _boss_rule != null and sim.boss_rules != null:
		_boss_rule.show_status(sim.boss_rules.status(sim))
		_boss_rule.show_next(sim)
	_place_side_panels()
	if not _boss_fx.holding(): # A seal shows at the impact and goes when the sim lifts it.
		_mult_view.show_sealed(sim.mult.sealed_element)
	_shown_left -= delta
	if _shown_unit != null and _shown_left <= 0.0:
		_select_unit(_shown_unit)
	_stats_left -= delta
	if _stats_left <= 0.0:
		_stats_left = 0.25
		_stats.show_rows(sim.team_stats())
		# Statuses also wear off without an event.
		if not _fx_hold and not _boss_fx.holding() and not _ultimate.active():
			for unit in sim.units:
				_show_statuses(unit.id)
			_refresh_from_commander()
		_show_intents()
	_show_turn()
	_sync_preview()
	ElementGlow.pulse(sim, _tokens, Time.get_ticks_msec() / 1000.0)
	if _busy():
		return
	var scaled := delta * pace() * _time_scale
	_fx_left = maxf(_fx_left - delta, 0.0)
	if not sim.planning or _fx_left > 0.0:
		_fusion.advance(scaled)
		_bond_fx.advance(scaled)
	if _aim.active() or _info != null:
		return
	if _nothing_left():
		_accumulator = 0.0
		_apply_events(sim.skip_to_end(), false)
		return
	if sim.planning:
		_accumulator = 0.0
		_apply_events(sim.step()) # Only hands out what is waiting.
		return
	_accumulator += scaled
	var step_time := 1.0 / BattleSim.TICKS_PER_SECOND
	while _accumulator >= step_time and phase == Phase.FIGHT and not sim.planning and not _busy():
		_accumulator -= step_time
		if _nothing_left():
			_accumulator = 0.0
			_apply_events(sim.skip_to_end(), false)
		else:
			_apply_events(sim.step())
	if phase == Phase.FIGHT:
		_charm_bar.advance(0.0 if sim.planning else _accumulator * BattleSim.TICKS_PER_SECOND)


## Real time, not scaled by the speed setting; the pause menu stops it.
func _time_play(delta: float) -> void:
	if get_tree().paused:
		return
	if sim.turn != _timed_turn:
		_timed_turn = sim.turn
		_turn_seconds = 0.0
	var counted := minf(delta, MAX_TIMED_TURN_SECONDS - _turn_seconds)
	_turn_seconds += counted
	_play_seconds += counted


func _nothing_left() -> bool:
	return _slotted.is_empty() and sim.nothing_left_to_do(_bond.castable(deck.all_cards()))


## With `with_shots` ranged attacks fire a projectile and what they do shows when it lands.
func _apply_events(events: Array[Dictionary], with_shots: bool = true) -> void:
	if not events.is_empty():
		_fx_left = FX_WINDOW
		_detonating = events.any(func(e: Dictionary) -> bool: return _is_detonate(e))
	var shot := {} # The projectile of the attack these events belong to.
	for index in events.size():
		var event := events[index]
		if with_shots and _wait_for_shot(event, shot):
			continue
		if event["type"] in ["attack", "spell", "skill", "ability", "boss_skill"]:
			shot = {}
		if event["type"] == "ultimate" and with_shots:
			_show_ultimate(event, events.slice(index + 1))
			return # The rest is applied hit by hit.
		if event["type"] == "spell" and not _ultimate.active():
			_you_figure.cast(pace())
		if event["type"] == "spell" and not _ultimate.active() and _spell_fx(event, events.slice(index + 1)):
			_after_events()
			return # The rest is applied when the spell lands.
		match event["type"]:
			"turn_start":
				if event["turn"] > 1:
					deck.new_hand()
					_freeze_hand()
					_on_new_hand()
			"turn_end":
				_refresh_hand.call_deferred()
			"mult": # After the return above, so it rises when the spell lands.
				_mult_view.on_event(event, sim.mult)
				_charm_bar.on_event(event)
				if _is_detonate(event):
					if with_shots:
						_sound("detonate", 1.0, 200)
						_fx.shake(7.0, 0.25)
				_heat_hand()
			"gold":
				_on_gold(event)
			"charm":
				_charm_bar.on_event(event)
				_mult_view.on_charm(event)
			"move":
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					var step: Vector2i = (event["cell"] - token.cell).abs()
					var jump := maxi(step.x, step.y) > 1
					token.play_walk(event["cell"], pace())
					token.cell = event["cell"]
					token.remove_meta(&"jumping")
					_glide(token, 0.15 / pace() if jump else _step_time(event["unit"]))
			"jump":
				_on_jump(event)
			"cast_walk":
				_float_note(event["unit"], "Walks", SpellAim.WALK_COLOR)
			"fusion", "fusion_end", "fusion_step", "zone", "zone_end", "perk":
				if event["type"] == "fusion_step" and event["step"] == "sprout":
					_add_summons(event)
				var line := _fusion.handle(event)
				if line != "":
					_write(line)
			"bond", "bond_hit", "bond_end", "bond_catch":
				var line := _bond_fx.handle(event)
				if line != "":
					_write(line)
				_refresh_hand()
			"attack":
				if event["unit"] == "player":
					_you_figure.attack(pace())
				_fusion.handle(event)
				_bond_fx.handle(event)
				var sound := _attack_sound(event["unit"])
				if sound != "":
					_sound(sound, -8.0, 90)
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.play_attack(_cell_of(event["target"]), pace())
					_hurry_glide(token)
					if not token.has_attack_sheet():
						token.flash()
				if with_shots:
					shot = _fire_shot(event)
					if shot.is_empty(): # A blow from close by.
						_boss_basic(event["unit"], event["target"])
			"damage":
				_on_damage(event, with_shots)
				_show_blocked(event["target"], event.get("blocked", 0))
				_show_blocked(event["target"], event.get("shielded", 0), "Shield")
				_show_statuses(event["target"])
				var hit_token: UnitToken = _tokens.get(event["target"])
				if hit_token != null:
					hit_token.play_hit()
			"lose_hp":
				_on_hp_change(event["target"], event["hp"], -event["amount"], Color("c77dff"))
			"heal":
				_on_hp_change(event["target"], event["hp"], event["amount"], Color("7fd69c"))
			"block":
				_on_block(event["target"])
				_show_statuses(event["target"])
				if event["amount"] < 0:
					var lost: int = -event["amount"]
					if event["target"] == "player":
						lost = PlayerHp.to_hp(lost)
					_float_block_lost(event["target"], lost)
			"shield":
				if event["target"] == "player":
					_refresh_from_commander()
				elif _tokens.has(event["target"]):
					_tokens[event["target"]].set_shield(event["shield"], sim.find_unit(event["target"]).max_hp)
			"revived":
				_on_revived(event)
				_refresh_hand()
			"miss":
				_float_note(event["target"], "Miss", Color("dfe6e8"))
			"spot":
				if event["on"] and _tokens.has(event["unit"]):
					var spot: BoardLayout.Spot = event["spot"]
					_tokens[event["unit"]].pop_note(BoardLayout.spot_name(spot), BoardCell.PAD_COLORS[spot])
			"boss_rule":
				if _tokens.has(event["unit"]):
					_tokens[event["unit"]].pop_note(BossRulePanel.note_of(event), UiKit.GOLD)
					if with_shots:
						_boss_fx.rule(event)
			"ultimate":
				_write("[color=#ffd36b]You unleash [b]%s[/b]![/color]" % event["name"])
			"undying":
				_float_note(event["unit"], "Can't die", UiKit.GOLD)
				_fx.rise(_token_center(event["unit"]), BattleFx.LIGHT_GLOW)
				_write("[color=#ffd36b]%s can't die.[/color]" % _name_of(event["unit"]))
			"banner":
				_fx.shake(5.0, 0.2)
				_sound("recipe_boom", -8.0)
			"mirror":
				if event["step"] == &"returned":
					_own_marks.returned(event["caster"])
					_float_note(event["caster"], "Mirrored!", OwnSkillMarks.SILVER)
					_sound("recipe_perfect", -3.0)
					_write("[color=#cfe6ff]The Mirror Moon throws it back at %s.[/color]" % _name_of(event["caster"]))
			"taunt_you":
				if event["on"]:
					_banner("COME AT ME!", OwnSkillMarks.RED)
					_fx.shake(6.0, 0.25)
			"form":
				_you_figure.pop_note((CardDB.library.player_skills[event["id"]] as CardData).display_name, UiKit.GOLD)
				_sound("recipe_perfect", -4.0)
			"ban":
				_on_ban(event)
			"trick":
				_on_trick(event)
			"totem":
				if _tokens.has(event["unit"]):
					_tokens[event["unit"]].pop_note(_name_of(event["unit"]), UiKit.GOLD)
			"cleanse":
				_float_note(event["target"], "Cleansed", Color("aee8ff"))
				_show_statuses(event["target"])
			"buff":
				_show_statuses(event["target"])
				var bad := is_bad_note(event["text"])
				_float_note(event["target"], UnitToken.short_note(event["text"]), Color("d9a6ff") if bad else Color("ffe38a"))
			"status":
				if _tokens.has(event["target"]):
					_show_statuses(event["target"])
				elif event["target"] == "player":
					_refresh_from_commander()
				var found: Variant = BattleUnit.STATUS_NAMES.find_key(event["status"])
				if found != null and UnitToken.TIMED.has(found):
					_write("  %s: %s %s%s" % [_name_of(event["target"]), event["status"],
						"ends" if event["stacks"] < 0 else "for ", "" if event["stacks"] < 0 else GameRules.duration_text(event["stacks"])])
				else:
					_write("  %s: %+d %s" % [_name_of(event["target"]), event["stacks"], event["status"]])
			"died":
				_bond_fx.handle(event)
				_sound("kill")
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					_hurry_glide(token)
					token.fade_out()
					var fallen := _unit_by_id(event["unit"])
					if fallen != null and fallen.summoned: # Its cell is free for the next one.
						token.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_refresh_hand()
				_write("[color=#ff6b6b]%s is defeated[/color]" % _name_of(event["unit"]))
			"spell":
				_write("You cast [b]%s[/b]" % event["name"])
			"mark":
				var token: UnitToken = _tokens.get(event["target"])
				if token != null:
					token.set_mark(event["element"])
			"reaction":
				_on_reaction(event)
			"mana":
				if event["unit"] == "player":
					_you_bar.set_mana(event["mana"], event["max_mana"])
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.set_mana(event["mana"], event["max_mana"])
			"skill":
				_on_skill(event)
			"ability":
				var cinematic := with_shots and BossFx.is_boss(_unit_by_id(event["unit"])) and _tokens.has(event["unit"])
				if event["unit"] == "player":
					_you_figure.cast(pace())
					_you_figure.pop(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.play_cast(Vector2i(-1, -1), pace())
					_hurry_glide(token)
					var by := _unit_by_id(event["unit"])
					token.set_mana(0, by.max_mana if by != null else 1)
					if not cinematic: # A boss has its name across the field.
						token.pop_number(event["name"], Color("5ab4ff"))
				_write("[color=#5ab4ff]%s uses [b]%s[/b]![/color]" % [_name_of(event["unit"]), event["name"]])
				if BossFx.is_boss(_unit_by_id(event["unit"])):
					SaveManager.mark_boss_skill_seen(StringName("%s_signature" % _unit_by_id(event["unit"]).data.id))
				if cinematic:
					_boss_cast(event, events.slice(index + 1))
					_after_events()
					return # The rest is applied at the impact.
			"boss_skill":
				SaveManager.mark_boss_skill_seen(event["id"])
				_write(BossFx.log_line(event, _name_of(event["unit"])))
				var token: UnitToken = _tokens.get(event["unit"])
				if token != null:
					token.play_cast(Vector2i(-1, -1), pace())
					_hurry_glide(token)
					if with_shots and BossFx.is_boss(_unit_by_id(event["unit"])):
						_boss_cast(event, events.slice(index + 1))
						_after_events()
						return # The rest is applied at the impact.
			"recipes_back":
				var names := ", ".join(PackedStringArray(event["names"]))
				for unit in sim.units:
					if BossFx.is_boss(unit):
						_float_note(unit.id, "Spits out %s" % names, UiKit.GOLD)
				_write("[color=#d9a531]He spits out %s.[/color]" % names)
			"curse":
				_write("[color=#e08ab4]Curse! [b]%s[/b] strikes your side.[/color]" % event["name"])
			"relic":
				_sound("relic", -8.0, 250)
				_flash_relic(event)
			"world_end":
				_show_world_end(event, events.slice(index + 1))
				return # The rest is applied when the halo lands.
			"surge":
				_show_surge(event)
			"draw_request":
				var drawn := deck.draw(event["count"])
				if deck.reshuffled:
					_write("[color=#aab6d6]Your played cards are shuffled back into your deck.[/color]")
				for drawn_card in drawn:
					_trigger_if_curse.call_deferred(drawn_card)
				_refresh_hand()
				_hand_view.deal(drawn)
			"return_card":
				if deck.return_card(event) != null:
					_refresh_hand()
			"energy_request", "energy_regen":
				deck.add_energy(event["amount"])
				_refresh_hand()
			"add_curse":
				var curse_data := CardDB.get_card(StringName(event["card_id"]))
				if curse_data != null:
					var loose: bool = event.get("fight_only", false)
					deck.shuffle_in(CardInstance.new(curse_data) if loose else RunState.add_curse_card(curse_data))
				_write("[color=#e08ab4]%s is shuffled into %s[/color]" % [event["name"], "your draw pile for this fight."
					if event.get("fight_only", false) else "your deck. It stays until you remove it."])
			"battle_end":
				_end_battle(event)
	_after_events()


## An ultimate: time stops, each of its hits brings the events after it, and what follows it waits for the end.
func _show_ultimate(event: Dictionary, rest: Array[Dictionary]) -> void:
	for shot in _shots.duplicate(): # What still flies lands first.
		_land_shot(shot, false)
	_clear_preview()
	var parts := UltimateShow.split(rest)
	var card: CardData = CardDB.library.player_skills.get(event["id"])
	_you_hp = _last_you_hp
	_ultimate.speed = speed
	_ultimate.color_of = func(unit_id: String) -> Color:
		var unit := _unit_by_id(unit_id)
		return UiKit.element_color(unit.element) if unit != null else Color.WHITE
	_ultimate.play(event, card.element if card != null else CardData.Element.FIRE, parts["steps"],
		func(events: Array[Dictionary]) -> void: _apply_events(events, false),
		func() -> void:
			_you_hp = -1
			_refresh_from_commander()
			_fx_left = FX_WINDOW
			_apply_events(parts["after"])
			if phase == Phase.FIGHT:
				_refresh_hand()
				for unit in sim.units:
					_show_statuses(unit.id))
	_write("[color=#ffd36b]You unleash [b]%s[/b]![/color]" % event["name"])
	_apply_events(parts["before"], false)


## HP an Abyssal Oath takes now, while it is aimed or the pointer is on it; 0 for anything else.
func _oath_price() -> int:
	if sim == null or not sim.planning or _busy():
		return 0
	var card := _aim.card if _aim.active() else null
	if card == null and not _aim.active() and _player_tiles.hovered_index() >= 0:
		card = sim.player_skills[_player_tiles.hovered_index()]
	if card == null or PlayerSkillRules.mode_of(card.data) != PlayerSkillEffect.Mode.OATH:
		return 0
	return PlayerHp.to_hp(sim.ultimates.oath_price(sim, PlayerSkillRules.effect_of(card.data)))


## Sends off the projectile of a ranged basic attack; {} for a blow from close by.
func _fire_shot(event: Dictionary) -> Dictionary:
	var unit := sim.find_unit(event["unit"])
	var target: String = event["target"]
	if unit == null or not (_tokens.has(target) or target == "player") or _fusion.fires_mortar(unit.id):
		return {}
	var picture := ""
	var size := 1.0
	var delay := 0.0
	var from := _token_center(unit.id)
	if unit.id == "player":
		if RunState.player_class != null:
			picture = ShotFx.PLAYER_SHOTS.get(RunState.player_class.id, "")
	elif _tokens.has(unit.id) and unit.data != null and _shoots(unit, target):
		picture = ShotFx.picture_of(unit.data, unit.element)
		size = unit.data.board_scale
		from.y += ShotFx.CHEST * size
	if picture == "":
		return {}
	if unit.id == "player" or _tokens[unit.id].has_attack_sheet():
		delay = UnitSprite.WIND_UP_FRAMES * UnitSprite.WIND_UP_TIME
	var shot := {"unit": unit.id, "target": target, "events": [] as Array[Dictionary]}
	_shots.append(shot)
	var fly := ShotFx.new()
	_fx.add_child(fly)
	fly.setup(picture, UiKit.element_color(unit.element), from,
		_token_center.bind(target), _land_shot.bind(shot), size, delay, pace())
	return shot


## Ranged units always shoot; others only when something lets them hit further than the next cell.
func _shoots(unit: BattleUnit, target: String) -> bool:
	if unit.data.attack_range > 1:
		return true
	if target == "player": # A blocked enemy strikes from where it stands.
		return false
	var apart := (_cell_of(target) - _cell_of(unit.id)).abs()
	return maxi(apart.x, apart.y) > 1


## True when the event has to wait for a projectile: the hits of the attack that fired `shot`, and
## a death that such a hit causes.
func _wait_for_shot(event: Dictionary, shot: Dictionary) -> bool:
	if event["type"] == "died":
		for index in range(_shots.size() - 1, -1, -1):
			var held: Array[Dictionary] = _shots[index]["events"]
			if held.any(func(e: Dictionary) -> bool: return e["target"] == event["unit"]):
				held.append({"type": "died", "unit": event["unit"], "target": event["unit"]})
				return true
		return false
	if event["type"] == "gold":
		# A kill is paid when the projectile that made it arrives.
		var at: String = event["at"]
		for index in range(_shots.size() - 1, -1, -1):
			var held: Array[Dictionary] = _shots[index]["events"]
			if at != "" and held.any(func(e: Dictionary) -> bool: return e["target"] == at):
				var later := event.duplicate()
				later["target"] = at
				held.append(later)
				return true
		return false
	if shot.is_empty() or not event["type"] in SHOT_EVENTS \
			or not event.get("target", "") in [shot["target"], shot["unit"]]:
		return false
	shot["events"].append(event)
	return true


## A projectile arrives: its hits show with the HP of this moment, which others may have changed.
## `current` is off for a shot cut short by a boss skill: the HP already counts that skill.
func _land_shot(shot: Dictionary, current: bool = true) -> void:
	if not _shots.has(shot):
		return # Already shown.
	_shots.erase(shot)
	_boss_basic(shot["unit"], shot["target"])
	var landed: Array[Dictionary] = []
	for event: Dictionary in shot["events"]:
		var unit := sim.find_unit(event["target"])
		if event["type"] == "died" and unit != null and unit.is_alive():
			continue # Stood up again in the meantime.
		if current and event.has("hp") and unit != null:
			event = event.duplicate()
			event["hp"] = unit.hp
		landed.append(event)
	_apply_events(landed, false)


## A skill of a final boss (signature or extra): the events after it wait for the impact. What still flies lands first.
func _boss_cast(event: Dictionary, rest: Array[Dictionary]) -> void:
	for shot in _shots.duplicate():
		_land_shot(shot, false)
	if event["type"] == "ability":
		Sfx.play("flames", 0.6) # A low roar while it builds up.
		_boss_fx.cast(_unit_by_id(event["unit"]), event["name"], func() -> void:
			Sfx.play("recipe_boom", 0.8)
			_apply_events(rest))
		return
	Sfx.play("flames", 0.7, -6.0)
	_boss_fx.page_from = _slot.get_global_rect().get_center() if _slot != null else Vector2(640, 640)
	_boss_fx.closed_hands = sim.boss_rules.closed_hands() if sim.boss_rules != null else 0
	_boss_fx.skill(_unit_by_id(event["unit"]), event, func() -> void:
		Sfx.play("recipe_boom", 0.9, -5.0)
		_apply_events(rest)
		if BossFx.note_of(event) != "":
			_float_note(event["unit"], BossFx.note_of(event), UiKit.GOLD))


func _boss_basic(unit_id: String, target: String) -> void:
	var unit := sim.find_unit(unit_id) if sim != null else null
	if BossFx.is_boss(unit) and phase == Phase.FIGHT:
		_boss_fx.basic(unit, target)


func _is_player_unit(unit_id: String) -> bool:
	if unit_id == "player":
		return true
	var unit := sim.find_unit(unit_id) if sim != null else null
	return unit != null and unit.team == BattleSim.Team.PLAYER


## A fight sound. At higher speeds the same one comes less often and a bit softer.
func _sound(id: String, volume_db: float = 0.0, gap_msec: int = 0) -> void:
	var now := Time.get_ticks_msec()
	var gap := gap_msec + int(30.0 * (speed - 1.0))
	if now - int(_sounded.get(id, -gap)) < gap:
		return
	_sounded[id] = now
	Sfx.play(id, randf_range(0.95, 1.05), volume_db - (speed - 1.0))


## The gold of this fight beside the gold in the header; hidden until something is earned.
func _add_earned_stat() -> void:
	_earned_stat = UiKit.stat("coin", "+0", 20, UiKit.COIN_COLOR, GOLD_TIP)
	_earned_stat.name = "Earned"
	_earned_stat.visible = false
	_header.add_child(_earned_stat)
	_header.move_child(_earned_stat, _header.get_node("Gold").get_index() + 1)


func _show_earned(amount: int) -> void:
	_earned = amount
	(_earned_stat.get_node("Value") as Label).text = "+%s" % UiKit.number(amount)
	_earned_stat.visible = amount > 0


## A coin and "+n" over the enemy it came from, else the hero, else the recipe slot or You.
func _on_gold(event: Dictionary) -> void:
	_show_earned(_earned + int(event["amount"]))
	_pop_gold(event["amount"], _gold_origin(event))


## A coin with "+n" or "-n" that rises from `origin`.
func _pop_gold(amount: int, origin: Vector2) -> void:
	var pop := UiKit.stat("coin", "%s%s" % ["+" if amount > 0 else "-", UiKit.number(absi(amount))], 20,
		UiKit.COIN_COLOR if amount > 0 else UiKit.WORSE)
	pop.name = "GoldPop"
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(pop.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var value := pop.get_node("Value") as Label
	value.add_theme_font_override("font", UiKit.heading_font())
	value.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	value.add_theme_constant_override("outline_size", 6)
	pop.z_index = 30
	add_child(pop)
	pop.size = pop.get_combined_minimum_size()
	pop.position = _free_pop_place(origin - Vector2(pop.size.x / 2.0, pop.size.y), pop.size)
	_gold_pops.append(pop)
	UiKit.float_away(pop)
	_number_left = maxf(_number_left, 1.1)
	_sound("coin", -6.0, 120)


## Above the damage numbers of a unit.
func _gold_origin(event: Dictionary) -> Vector2:
	for id: String in [event["at"], event["unit"]]:
		var token: UnitToken = _tokens.get(id)
		if token != null:
			return token.head() + Vector2(0, -28)
	if event["kind"] == GoldRules.RECIPE and _slot != null and _slot.visible:
		return _slot.global_position + Vector2(_slot.size.x / 2.0, 0)
	return _you_figure.chest() + Vector2(0, -70)


## The nearest place at or above `from` where no other coin is, under the header.
func _free_pop_place(from: Vector2, area: Vector2) -> Vector2:
	_gold_pops = _gold_pops.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.is_queued_for_deletion())
	var top := UiKit.HEADER_HEIGHT + 6.0
	var first := Vector2(clampf(from.x, 4.0, size.x - area.x - 4.0), maxf(from.y, top))
	for column: int in [0, 1, -1, 2, -2, 3, -3]:
		for row in 4:
			var at := first + Vector2(column * (area.x + 8.0), -row * (area.y + 2.0))
			var rect := Rect2(at, area)
			if at.y >= top and at.x >= 0.0 and at.x + area.x <= size.x \
					and not _gold_pops.any(func(p: Control) -> bool: return rect.intersects(Rect2(p.position, p.size))):
				return at
	return first


# ---------------------------------------------------------------- bans and tricks

## The freezer picks its cards of this turn once they are in the hand.
func _freeze_hand() -> void:
	if sim.trick_rules != null:
		sim.trick_rules.freeze(deck.hand)


## The gold you would keep if the fight ended now.
func _show_gold() -> void:
	(_header.get_node("Gold/Value") as Label).text = str(RunState.gold - mini(sim.gold_lost(), RunState.gold))


## Chips, marks on the units and the gold follow the state of the sim.
func _sync_threats() -> void:
	_show_gold()
	_threats.show_fight(sim)
	var trick := sim.trick_rules
	var hostage := sim.ban_rules.hostage if sim.ban_rules != null else null
	for unit in sim.units:
		var token: UnitToken = _tokens.get(unit.id)
		if token == null:
			continue
		token.set_captured(unit == hostage)
		if trick != null:
			token.set_locked(unit == trick.jailed)
			token.set_countdown(trick.turns_to_blast(sim) if unit == trick.bomb else 0)
			if unit == trick.leader:
				token.set_title(trick.data.display_name if trick.works() else "")


func _on_ban(event: Dictionary) -> void:
	var data := BanRules.data_of(event["id"])
	_threats.show_fight(sim)
	_threats.flash(event["id"])
	match event["step"]:
		&"on":
			var title := data.title(event["element"])
			_float_note(sim.ban_rules.boss.id, title, ThreatPanel.BAN_INK)
			_sound("recipe_wrong", -4.0, 300)
			_write("[color=#ff8a7a]%s: %s[/color]" % [title, data.describe(event["element"])])
		&"toll":
			_pop_gold(-event["amount"], _you_figure.chest() + Vector2(0, -70))
			_sound("coin", -6.0, 120)
		&"spent":
			_float_note("player", "No Detonates left", ThreatPanel.BAN_INK)
			_sound("recipe_wrong", -4.0, 300)
		&"hold":
			_float_note(event["unit"], "Hostage!", ThreatPanel.BAN_INK)
			_fx.rise(_token_center(event["unit"]), ThreatPanel.BAN_TRIM)
			_write("[color=#ff8a7a]%s is held hostage.[/color]" % _name_of(event["unit"]))
		&"free":
			_float_note(event["unit"], "Free again!", UiKit.BETTER)
			_fx.rise(_token_center(event["unit"]), BattleFx.LIGHT_GLOW)
			_sound("relic")
			_write("[color=#7fe08a]%s is free again.[/color]" % _name_of(event["unit"]))
		&"end":
			_write("[color=#7fe08a]%s is over.[/color]" % data.display_name.format({"element": "Element"}))


## Dummy effects made of what other effects use.
func _on_trick(event: Dictionary) -> void:
	var rules := sim.trick_rules
	var leader: String = event["unit"]
	var amount: int = event.get("amount", 0)
	_threats.show_fight(sim)
	_threats.flash(event["id"])
	if event["step"] in [&"curse", &"steal", &"freeze", &"lock", &"bomb"] and _tokens.has(leader):
		_tokens[leader].play_cast(Vector2i(-1, -1), pace())
	match event["step"]:
		&"curse":
			_float_note(leader, "+1 %s" % rules.data.curse.display_name, ThreatPanel.TRICK_INK)
			_fx.rise(_token_center(leader), ThreatPanel.TRICK_TRIM)
			_sound("recipe_miss", -6.0)
		&"steal":
			_pop_gold(-amount, _you_figure.chest() + Vector2(0, -70))
			_float_note(leader, "Steals %d gold" % amount, UiKit.COIN_COLOR)
			_sound("coin", -2.0)
			_write("[color=#ffa45c]%s steals %d gold.[/color]" % [_name_of(leader), amount])
		&"return":
			_pop_gold(amount, _token_point(leader) + Vector2(0, -40))
			_sound("coin", 0.0)
			_write("[color=#7fe08a]You get %d gold back.[/color]" % amount)
		&"lost":
			_float_note(leader, "%d gold is gone" % amount, UiKit.WORSE)
			_write("[color=#ff8a8a]%d gold is gone for good.[/color]" % amount)
		&"freeze":
			_fx.rise(_token_center(leader), HandCard.ICE)
			_float_note(leader, "Freezes %d" % amount, HandCard.ICE)
			_sound("reaction", -4.0)
		&"lock", &"unlock":
			var locks: bool = event["step"] == &"lock"
			_float_note(event["target"], "Skill locked" if locks else "Unlocked", ThreatPanel.TRICK_INK if locks else UiKit.BETTER)
			_fx.rise(_token_center(event["target"]), ThreatPanel.TRICK_TRIM if locks else BattleFx.LIGHT_GLOW)
			_sound("recipe_stop")
		&"tax":
			_float_note("player", "Tax: %d energy" % amount, ThreatPanel.TRICK_INK)
		&"bomb":
			_add_bomb(event)
		&"explode":
			var at := _token_center(event["target"])
			_fx.explosion(at, 1.8)
			_fx.shake(12.0, 0.5)
			_float_note(event["target"], "Boom!", ThreatPanel.TRICK_INK)
			_sound("recipe_boom")
			for id: String in event["targets"]:
				_fx.shot_hit(_token_center(id), ThreatPanel.TRICK_INK)
			_write("[color=#ffa45c]The bomb explodes: %d%% of max HP.[/color]" % amount)
		&"end":
			_write("[color=#7fe08a]The %s is stopped.[/color]" % rules.data.display_name)


## The bomb of a Bomber stands on the field like an enemy, its turns in big digits.
func _add_bomb(event: Dictionary) -> void:
	var unit := _unit_by_id(event["target"])
	if unit == null or _tokens.has(unit.id):
		return
	var token := UnitToken.new()
	token.setup(unit.display_name, unit.element, unit.data.art, 1, true)
	token.unit_id = unit.id
	token.mouse_filter = Control.MOUSE_FILTER_PASS
	token.tooltip_text = "%s\n%s" % [unit.display_name, sim.trick_rules.status()["text"]]
	token.clicked.connect(show_enemy.bind(unit.id))
	_board.add_token(token, event["cell"])
	_tokens[unit.id] = token
	token.set_hp(event["hp"], unit.max_hp)
	token.fade_in()
	_fx.rise(_token_center(unit.id), ThreatPanel.TRICK_INK)
	_sound("recipe_put")


## A short word over a unit or the You bar.
func _float_note(unit_id: String, text: String, color: Color) -> void:
	if unit_id == "player":
		_you_figure.pop_note(text.replace("\n", ", "), color)
		return
	var token: UnitToken = _tokens.get(unit_id)
	if token != null:
		token.pop_note(text, color)


## Block that was taken away: a shield with a minus number, no words.
func _float_block_lost(unit_id: String, lost: int) -> void:
	var text := "-%s" % UiKit.number(lost)
	if unit_id == "player":
		_you_figure.pop_blocked(text)
	elif _tokens.has(unit_id):
		_tokens[unit_id].pop_blocked(text)


## True if the text of a "buff" event is bad for who gets it.
static func is_bad_note(text: String) -> bool:
	if text.contains("damage taken") or text.contains("miss chance") or text.contains("does not wear off"):
		return not text.begins_with("-")
	return text.begins_with("-")


## Units that join during the fight (spirits) get their token; later events move and hurt it.
func _add_summons(event: Dictionary) -> void:
	for index in (event["targets"] as Array).size():
		var unit := _unit_by_id(event["targets"][index])
		if unit == null or _tokens.has(unit.id):
			continue
		var token := SpiritArt.token(unit)
		_board.add_token(token, event["cells"][index]) # Where it appeared, it may have walked since.
		_tokens[unit.id] = token
		token.set_hp(unit.max_hp, unit.max_hp)
		token.fade_in()


## A fallen hero stands up again on its (maybe new) cell.
func _on_revived(event: Dictionary) -> void:
	var token: UnitToken = _tokens.get(event["unit"])
	var unit := _unit_by_id(event["unit"])
	if token == null or unit == null:
		return
	token.cell = event["cell"]
	_stop_glide(token)
	token.position = _board.token_position(token, event["cell"])
	token.fade_in()
	token.set_hp(event["hp"], unit.max_hp)
	token.set_mark(CardData.Element.NEUTRAL)
	token.set_mana(unit.mana, unit.max_mana)
	_show_statuses(event["unit"])
	token.pop_note("Revived!", Color("ffe38a"))
	_fx.rise(_token_center(event["unit"]), BattleFx.LIGHT_GLOW)
	_write("[color=#ffe38a]%s is revived[/color]" % _name_of(event["unit"]))


# ---------------------------------------------------------------- spell effects

## Aimed spells land on their area: one big fireball, or an impact of their element; lines get
## a few smaller ones in quick succession along the line.
## Healing and buffs only get a rising glow on who they reach. Other fire spells throw a
## fireball at every enemy they damage. With fireballs the sim waits until they land, then
## the hits play with hit-stop, slow motion and screen shake. Returns true if it took over
## the remaining events.
func _spell_fx(event: Dictionary, rest: Array[Dictionary]) -> bool:
	var card := CardDB.get_card(StringName(event.get("card_id", "")))
	if card == null:
		return false
	var aim: Vector2 = event.get("aim", BattleSim.NO_AIM)
	var aimed := aim != BattleSim.NO_AIM
	var radius: float = event.get("radius", 0.0)
	var shape: CardData.AimShape = event.get("shape", CardData.AimShape.CIRCLE)
	var line := aimed and shape != CardData.AimShape.CIRCLE
	var group := UiKit.spell_group_of(card)
	var friendly := group == CardData.SpellGroup.HEALING or group == CardData.SpellGroup.BUFF
	var targets: Array[String] = [] # Damaged enemies.
	var reached: Array[String] = [] # Everyone the card did something to.
	for later in rest:
		if later["type"] == "spell":
			break
		var id: String = later.get("target", later.get("unit", ""))
		if later["type"] in ["damage", "heal", "block", "shield", "status", "buff", "cleanse", "revived", "mana"] \
				and (_tokens.has(id) or id == "player") and not reached.has(id):
			reached.append(id)
		if later["type"] == "damage" and _tokens.has(id) and not targets.has(id):
			var unit := _unit_by_id(id)
			if unit != null and unit.team == BattleSim.Team.ENEMY:
				targets.append(id)
	var fireballs := card.element == CardData.Element.FIRE and not friendly and not targets.is_empty()
	if not fireballs:
		if aimed:
			AimCircle.pulse(_board, aim, radius, UiKit.element_color(card.element), shape)
		if friendly:
			for id in reached:
				_fx.rise(_token_center(id), UiKit.element_color(card.element))
			if reached.is_empty() and aimed:
				_fx.rise(_aim_center(aim), UiKit.element_color(card.element))
			return false
		var points: Array[Vector2] = []
		for id in reached:
			points.append(_token_center(id))
		if line:
			var debuff := group == CardData.SpellGroup.DEBUFF
			_along_line(aim, shape, func(at: Vector2, index: int) -> void:
				var hit: Array[Vector2] = []
				if index == 1:
					hit = points # The units get their own effect once.
				_fx.impact(card.element, at, hit, AimCircle.half_axes(minf(radius, 1.0)), debuff))
		elif aimed:
			_fx.impact(card.element, _aim_center(aim), points, AimCircle.half_axes(radius),
				group == CardData.SpellGroup.DEBUFF)
		elif card.element == CardData.Element.WATER:
			for target in targets:
				_fx.splash(_token_center(target))
		elif card.element == CardData.Element.NEUTRAL:
			for target in targets:
				_fx.slash(_token_center(target))
		return false
	_write("You cast [b]%s[/b]" % event["name"])
	_fx_hold = true
	var origin := _token_center("player")
	var on_water := func(target: String) -> bool:
		var unit := _unit_by_id(target)
		return unit != null and unit.element == CardData.Element.WATER
	var land := func() -> void:
		_apply_events(rest)
		_hit_stop()
	if aimed:
		var at := _aim_center(aim)
		_fx.fireball(origin, at, func() -> void:
			AimCircle.pulse(_board, aim, radius, UiKit.element_color(card.element), shape)
			if line:
				_along_line(aim, shape, func(spot: Vector2, _index: int) -> void:
					_fx.explosion(spot, 0.9))
			else:
				_fx.explosion(at, 1.0 + 0.4 * radius)
			for target in targets:
				if on_water.call(target):
					_fx.steam_burst(_token_center(target))
			land.call())
		return true
	var landed := [0]
	for n in targets.size():
		var target := targets[n]
		var steams: bool = on_water.call(target)
		var impact := func() -> void:
			var at := _token_center(target)
			_fx.explosion(at, 1.0)
			if steams:
				_fx.steam_burst(at)
			landed[0] += 1
			if landed[0] == targets.size():
				land.call()
		get_tree().create_timer(0.09 * n).timeout.connect(func() -> void:
			_fx.fireball(origin, _token_center(target), impact))
	return true


func _aim_center(aim: Vector2) -> Vector2:
	return _fx.to_local(_board.global_position + BoardView.aim_to_point(aim))


## Calls `burst(at, index)` at 3 to 5 spots along the line, one shortly after the other.
func _along_line(aim: Vector2, shape: CardData.AimShape, burst: Callable) -> void:
	var row := shape == CardData.AimShape.ROW
	var length := BattleSim.BOARD_WIDTH if row else BattleSim.BOARD_HEIGHT
	var count := clampi(roundi(length / 2.0), 3, 5)
	for i in count:
		var along := -0.5 + length * (i + 0.5) / count
		var at := _aim_center(Vector2(along, aim.y) if row else Vector2(aim.x, along))
		if i == 0:
			burst.call(at, i)
		else:
			get_tree().create_timer(0.08 * i).timeout.connect(burst.bind(at, i))


## How fast the turn plays: events, tokens, numbers and effects. The play seconds of the chest
## rating stay real seconds.
func pace() -> float:
	return speed * TURN_PACE


## Real seconds between two steps of a unit, so that steps in a row join into one glide.
func _step_time(unit_id: String) -> float:
	return _unit_by_id(unit_id).move_ticks / float(BattleSim.TICKS_PER_SECOND) / pace()


## Moves a token from where it is now to its cell at a steady pace. The walk ends if no
## next step follows within a tick.
func _glide(token: UnitToken, time: float) -> void:
	_stop_glide(token)
	var tween := token.create_tween()
	tween.tween_property(token, "position", _board.token_position(token, token.cell), time)
	tween.tween_interval(1.0 / BattleSim.TICKS_PER_SECOND / pace())
	tween.tween_callback(token.stop_walk)
	_glides[token.unit_id] = tween


func _stop_glide(token: UnitToken) -> void:
	var tween: Tween = _glides.get(token.unit_id)
	if tween != null:
		tween.kill()
	_glides.erase(token.unit_id)
	token.stop_walk()


## An Assassin leaps in an arc to its new cell and lands in a puff of dust.
func _on_jump(event: Dictionary) -> void:
	var token: UnitToken = _tokens.get(event["unit"])
	if token == null:
		return
	_stop_glide(token)
	var start := _board.token_position(token, event["from"])
	var end := _board.token_position(token, event["to"])
	var landing := _board.global_position + BoardView.cell_center(event["to"])
	token.cell = event["to"]
	token.position = start
	token.set_meta(&"jumping", true)
	var tween := token.create_tween()
	tween.tween_method(func(share: float) -> void:
		token.position = start.lerp(end, share) - Vector2(0, sin(share * PI) * JUMP_HEIGHT), 0.0, 1.0, JUMP_SECONDS / pace())
	tween.tween_callback(func() -> void:
		token.remove_meta(&"jumping")
		_marks.puff(landing))
	_glides[token.unit_id] = tween


## A unit that attacks, casts or falls while on its way covers the rest quickly.
func _hurry_glide(token: UnitToken) -> void:
	if token.has_meta(&"jumping"):
		return
	token.stop_walk()
	var tween: Tween = _glides.get(token.unit_id)
	if tween != null and tween.is_running() \
			and not token.position.is_equal_approx(_board.token_position(token, token.cell)):
		_glide(token, 0.1 / pace())


## Status chips over a unit; the full names are in its tooltip.
func _show_statuses(unit_id: String) -> void:
	var token: UnitToken = _tokens.get(unit_id)
	var unit := _unit_by_id(unit_id)
	if token != null and unit != null:
		token.show_unit(unit)


## A hero casts an equipped skill or a fused combo: play its effect on the targets.
func _on_skill(event: Dictionary) -> void:
	var caster: UnitToken = _tokens.get(event["unit"])
	if caster != null:
		caster.play_cast(_cell_of(event.get("target", "")), pace())
		_hurry_glide(caster)
		var owner_unit := _unit_by_id(event["unit"])
		caster.set_mana(0, owner_unit.max_mana if owner_unit != null else 1)
		caster.pop_number(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
	elif _from_you(event["unit"]):
		if event["unit"] == "player":
			_you_bar.set_mana(0, sim.commander.max_mana)
		_you_figure.cast(pace())
		_you_figure.pop(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
	var by := sim.find_unit(event["unit"])
	if event.has("area") and by != null and by.team == BattleSim.Team.PLAYER:
		AimCircle.flash(_board, event["area"], UiKit.element_color(by.element))
	var color := "#c9b8ff" if event["combo"] else "#5ab4ff"
	_write("[color=%s]%s casts [b]%s[/b]%s[/color]" % [color, _name_of(event["unit"]), event["name"], "  (%s!)" % event.get("kind", "combo") if event["combo"] else ""])
	_fx.skill(String(event["fx"]), _token_center(event["unit"]), _effect_points(event), event["combo"])
	if event["combo"] and not _busy():
		_hit_stop()


## A second element on a marked enemy: the combo effect with its name.
func _on_reaction(event: Dictionary) -> void:
	var token: UnitToken = _tokens.get(event["target"])
	if token != null:
		token.pop_number(event["name"], Color("ffe9a8"), 16)
	_sound("reaction", -2.0)
	_write("[color=#ffe9a8]Reaction: [b]%s[/b] on %s[/color]" % [event["name"], _name_of(event["target"])])
	_fx.skill(String(event["fx"]), _token_center(event["unit"]), _effect_points(event), true)


## Where a skill or reaction lands: allies, all foes or the target.
func _effect_points(event: Dictionary) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var caster := sim.find_unit(event["unit"])
	for unit in sim.units:
		if not _tokens.has(unit.id):
			continue
		var is_ally := caster != null and unit.team == caster.team
		var wanted: bool = (event["allies"] and is_ally and unit.is_alive() and not unit.summoned) \
			or (not is_ally and ((event["aoe"] and unit.is_alive()) or unit.id == event["target"]))
		if wanted:
			points.append(_token_center(unit.id))
	# A solo player is their own ally.
	if event["allies"] and points.is_empty() and caster != null and caster.team == BattleSim.Team.PLAYER:
		points.append(_token_center("player"))
	return points


## You, or a companion: a hero without a token whose skill comes from your figure.
func _from_you(unit_id: String) -> bool:
	if unit_id == "player":
		return true
	var unit := sim.find_unit(unit_id) if sim != null else null
	return unit != null and unit.companion


## The player's cell outside the board; (-1, -1) for units without a token.
func _cell_of(unit_id: String) -> Vector2i:
	if unit_id == "player":
		return BattleSim.PLAYER_CELL
	var token: UnitToken = _tokens.get(unit_id)
	return token.cell if token != null else Vector2i(-1, -1)


## The same on the screen.
func _token_point(unit_id: String) -> Vector2:
	return _fx.to_global(_token_center(unit_id))


func _token_center(unit_id: String) -> Vector2:
	if _from_you(unit_id):
		return _fx.to_local(_you_figure.chest())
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


func _unit_by_id(unit_id: String) -> BattleUnit:
	for unit in sim.units:
		if unit.id == unit_id:
			return unit
	return null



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


## A Detonate went off; a brewed recipe sends the same event but has its own boom.
func _is_detonate(event: Dictionary) -> bool:
	return event["type"] == "mult" and event["id"] == TeamMult.DETONATE and not _brew_events


## Strong element hits are bigger with "!", weak ones small and grey, crits gold. A hit of
## your side that takes a large part of an enemy gets a big or a mega number (HitSize).
func _on_damage(event: Dictionary, loud: bool = true) -> void:
	var color := Color("ffd23f") if event.get("crit", false) else Color("ff6b6b")
	var effect: int = event.get("effect", 0)
	var font_size := 22
	if effect > 0:
		font_size = 29
	elif effect < 0:
		font_size = 17
		color = Color("a9b2b5")
	var grade := hit_grade(event)
	if grade == HitSize.Size.BIG:
		font_size = BIG_HIT_FONT
	if grade == HitSize.Size.MEGA:
		_sound("mega", -6.0 if _detonating else 0.0, 150)
		if loud:
			_fx.shake(4.0, 0.2)
	elif event.get("crit", false):
		_sound("crit", -2.0)
	else:
		_sound("hit", -13.0 if effect < 0 else -7.0, 30)
	_on_hp_change(event["target"], event["hp"], -event["amount"], color, font_size, "!" if effect > 0 else "",
		grade == HitSize.Size.MEGA)


## Only hits on enemies that are not resisted count as big.
func hit_grade(event: Dictionary) -> HitSize.Size:
	var unit := sim.find_unit(event["target"])
	if unit == null or unit.team != BattleSim.Team.ENEMY or int(event.get("effect", 0)) < 0:
		return HitSize.Size.NORMAL
	return HitSize.grade(event["amount"], unit.max_hp, unit.is_boss)


func _on_hp_change(unit_id: String, hp: int, delta: int, color: Color, font_size: int = 18, suffix: String = "",
		mega: bool = false) -> void:
	if unit_id == "player":
		if _you_hp >= 0:
			_you_hp = hp
		_refresh_from_commander()
		if delta != 0:
			var shown := signi(delta) * PlayerHp.to_hp(absi(delta))
			_you_figure.pop("%s%s%s" % ["+" if delta > 0 else "", UiKit.number(shown), suffix], color, font_size)
		if delta < 0:
			_you_figure.hurt(pace())
		return
	var token: UnitToken = _tokens.get(unit_id)
	var unit := sim.find_unit(unit_id)
	if token != null and unit != null:
		token.set_hp(hp, unit.max_hp)
		if delta < 0:
			token.take_hit(-delta, unit.max_hp, pace())
		if delta != 0:
			# Long while you play your cards, shorter in a fast turn.
			var seconds := UnitToken.NUMBER_TIME if sim.planning else maxf(UnitToken.NUMBER_TIME / pace(), 0.6)
			_number_left = maxf(_number_left, seconds)
			var text := "%s%s%s" % ["+" if delta > 0 else "", UiKit.number(delta), suffix]
			if mega:
				_number_left = maxf(_number_left, seconds + UnitToken.MEGA_EXTRA)
				token.pop_mega(text, seconds + UnitToken.MEGA_EXTRA)
			else:
				token.pop_number(text, color, font_size, seconds, _ultimate.number_shift())


## Block that took (part of) a hit floats as its own number with a shield.
func _show_blocked(unit_id: String, blocked: int, word: String = "Blocked") -> void:
	if blocked <= 0:
		return
	if unit_id == "player":
		_you_figure.pop_blocked("%s %s" % [word, UiKit.number(PlayerHp.to_hp(blocked))])
		_refresh_from_commander()
	elif _tokens.has(unit_id):
		_tokens[unit_id].pop_blocked("%s %s" % [word, UiKit.number(blocked)])


func _on_block(unit_id: String) -> void:
	if unit_id == "player":
		_refresh_from_commander()


func _refresh_from_commander() -> void:
	var c := sim.commander
	if _you_hp < 0:
		_last_you_hp = c.hp
	_you_bar.show_hp(PlayerHp.to_hp(c.hp if _you_hp < 0 else _you_hp), PlayerHp.to_hp(c.max_hp), BlockShields.yours(c.block), UnitToken.badges_of(c),
		PlayerHp.to_hp(c.shield))


func _name_of(unit_id: String) -> String:
	var unit := sim.find_unit(unit_id) if sim != null else null
	return unit.display_name if unit != null else unit_id


## Big words over the field that fade by themselves.
## The rest waits for HaloWisp's halo to cover the field.
func _show_world_end(event: Dictionary, rest: Array[Dictionary]) -> void:
	for shot in _shots.duplicate(): # What still flies lands first.
		_land_shot(shot, false)
	_write(WorldEndFx.log_line(event))
	var healed: Array[Vector2] = []
	for later in rest:
		if later["type"] == "heal" and event.get("blessed", false):
			healed.append(_token_center(later["target"]))
	for old in find_children("WorldEndFx*", "", false, false):
		old.free()
	_fx_hold = true
	var halo := WorldEndFx.new(BoardView.cell_center(Vector2i(3, 5)), event, func() -> void:
		_fx.shake(12.0, 0.6)
		_sound("detonate")
		_fx_hold = false
		_apply_events(rest), healed)
	halo.speed = speed
	add_child(halo)


## An element broke loose: banner and a picture on every target; nothing waits for it.
func _show_surge(event: Dictionary) -> void:
	var spots: Array[Vector2] = []
	for id: String in event["targets"]:
		if _tokens.has(id):
			spots.append(_token_center(id))
	var show := SurgeFx.new(event, spots, find_children("SurgeFx*", "", false, false).size())
	show.speed = speed
	add_child(show, true)
	_write("[color=#%s][b]%s![/b][/color]" % [UiKit.element_color(event["element"]).lightened(0.25).to_html(false), event["name"]])
	_fx.shake(8.0, 0.3)
	_sound("detonate", -3.0)


func _banner(words: String, color: Color) -> void:
	var old := get_node_or_null("Banner")
	if old != null:
		remove_child(old)
		old.queue_free()
	var banner := UiKit.title(words)
	banner.name = "Banner"
	banner.z_index = 70
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.position = Vector2(0, 150)
	banner.size = Vector2(1280, 80)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 66)
	banner.add_theme_color_override("font_color", color)
	banner.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	banner.add_theme_constant_override("outline_size", 16)
	add_child(banner)
	var tween := banner.create_tween()
	tween.tween_interval(1.2)
	tween.tween_property(banner, "modulate:a", 0.0, 0.5)
	tween.tween_callback(banner.queue_free)


func _write(line: String) -> void:
	_log.append_text(line + "\n")


func _end_battle(event: Dictionary) -> void:
	phase = Phase.DONE
	_aim.cancel()
	close_enemy()
	_clear_preview()
	_clear_queued()
	_hand_count.visible = false
	for token: UnitToken in _tokens.values():
		token.set_intent([])
	_you_intent.show_parts([])
	_danger.clear()
	_own_marks.sync()
	_own_marks.show_pay(0)
	_plans.clear()
	_intent_lines.show_arrows([])
	if event["player_hp"] <= 0:
		_you_figure.die(pace())
	var team := sim.team_stats()
	_stats.show_rows(team)
	_stats.visible = false
	_log.visible = false
	_mult_view.hide()
	_charm_bar.hide()
	if _slot != null:
		_slot.hide()
	_drop_slot_drag()
	_turn.hide()
	_rail.clear()
	_rail.hide()
	_sort.hide()
	_player_tiles.hide()
	_range.hide_range()
	_note.hide()
	_tag.hide()
	_hand_view.hide()
	_refresh_hand()
	var winner: String = event["winner"]
	var won: bool = winner == "player" and event["player_hp"] > 0
	if not won and RunState.owns_save:
		RunSave.clear() # Quitting on this screen does not bring the lost run back.
	var enemy_elements: Array = []
	for unit in sim.units:
		if unit.team == BattleSim.Team.ENEMY and not enemy_elements.has(unit.element):
			enemy_elements.append(unit.element)
	_sync_threats()
	_threats.hide()
	_show_earned(sim.gold_earned())
	RunState.note_fight(sim.unlock_facts())
	var gold := RunState.roll_battle_gold(sim.gold_earned()) if won else 0
	RunState.log_fight(sim, won, gold)
	RunEndView.lost_cause = "Lost to WISPHALO" if sim.lost_to_world_end else ""
	if sim.lost_to_world_end:
		_write("[color=#ff6b6b]WISPHALO took you.[/color]")
	elif won and sim.world_end_percent(sim.turn) > 0 and sim.living(BattleSim.Team.PLAYER).is_empty():
		_write("[color=#ffd36b]Both sides fell: you win.[/color]")
		var line := get_node_or_null("WorldEndFx/Banner/Line") as Label
		if line != null:
			line.text = "Both sides fell: you win"
	var mult_best := sim.mult.best
	var sources := sim.source_stats()
	_outro = func() -> void:
		var panel := VictoryPanel.new().setup(won, event["seconds"], gold, team,
			sources, enemy_elements, CardDB.library, mult_best, RunState.current_encounter().kind,
			_interest_after(), sim.mult.rows())
		if won:
			var kind := clampi(RunState.current_encounter().kind, 0, RunState.rules.fast_win_turns.size() - 1)
			panel.show_fast_win(sim.turn, RunState.fast_gold(sim.turn), RunState.rules.fast_win_turns[kind] - 1)
			panel.show_gold_parts(sim.gold_rows())
		panel.name = "VictoryPanel"
		panel.confirmed.connect(func() -> void:
			if won:
				RunState.note_pace(sim.turn, _play_seconds)
			EventBus.go_to(RunState.finish_battle(winner, event["player_hp"], _fallen_heroes(), _hero_wounds(),
				sim.tick / float(BattleSim.TICKS_PER_SECOND))))
		add_child(panel)
	_outro_time = 0.0
	_outro_quiet = 0.0
	_outro_block = Control.new()
	_outro_block.name = "OutroBlock"
	_outro_block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outro_block.z_index = 100
	_outro_block.gui_input.connect(func(input: InputEvent) -> void:
		if input is InputEventMouseButton and input.pressed and input.button_index == MOUSE_BUTTON_LEFT:
			skip_outro())
	add_child(_outro_block)


## Interest counts what a thief or a toll left you.
func _interest_after() -> int:
	var step := RunState.rules.interest_step
	return mini(maxi(RunState.gold - sim.gold_lost(), 0) / step, RunState.rules.interest_max) if step > 0 else 0


## The effects of the last blow play out before the Victory screen.
func _advance_outro(delta: float) -> void:
	_outro_time += delta
	_fusion.advance(delta * pace())
	_bond_fx.advance(delta * pace())
	var playing := _fx_hold or _number_left > 0.0 or _fx.get_child_count() > 0 or is_instance_valid(_recipe_fx) \
		or _fusion.playing() or _bond_fx.playing() or _boss_fx.playing() or _ultimate.playing()
	_outro_quiet = 0.0 if playing else _outro_quiet + delta
	if (_outro_quiet >= OUTRO_HOLD and _outro_time >= OUTRO_MIN) or _outro_time >= OUTRO_MAX:
		skip_outro()


## Ends the wait after a fight and shows the Victory screen.
func skip_outro() -> void:
	if not _outro.is_valid():
		return
	var show_panel := _outro
	_outro = Callable()
	_outro_block.queue_free()
	var banner := get_node_or_null("Banner")
	if banner != null: # Not over the Victory screen.
		banner.queue_free()
	_fusion.clear()
	_bond_fx.clear()
	_boss_fx.clear()
	_ultimate.clear()
	show_panel.call()


# ---------------------------------------------------------------- enemies and previews

## Opens the panel of an enemy in the fight.
func show_enemy(unit_id: String) -> void:
	if phase != Phase.FIGHT or _aim.active() or _busy():
		return
	var unit := _unit_by_id(unit_id)
	if unit == null or not unit.is_alive():
		return
	var token: UnitToken = _tokens.get(unit_id)
	_open_info(sim, unit, token, true)


## Before the fight there is no sim yet: one without your side gives the same enemy numbers.
func _enemy_look() -> BattleSim:
	var look := BattleSim.new(RunState.rules, 1, 1, [], RunState.current_encounter(), RunState.floor_number(), [], 0,
		RunState.act, null, {}, _board.layout,
		RunState.player_class.enemy_hp_factor(RunState.act) if RunState.player_class != null else 1.0,
		RunState.player_class.enemy_attack_factor(RunState.act) if RunState.player_class != null else 1.0)
	RunState.prepare_sim(look) # The sim of the fight takes its place later.
	return look


func _show_waiting_enemy(token: UnitToken) -> void:
	if not preparing() or _team.held != null:
		return
	var look := _enemy_look()
	for unit in look.units:
		if unit.team == BattleSim.Team.ENEMY and unit.cell == token.cell:
			_team.select(null)
			_open_info(look, unit, token, false)
			return


func _open_info(from: BattleSim, unit: BattleUnit, token: UnitToken, fighting: bool) -> void:
	close_enemy()
	var picture: Texture2D = token.body_picture().get("texture") if token != null else null
	_info = EnemyInfo.new().setup(from, unit, picture, fighting)
	_info.position = ENEMY_INFO_AT
	_info.z_index = 4
	add_child(_info)
	_sync_left()


func close_enemy() -> void:
	if _info == null:
		return
	remove_child(_info)
	_info.queue_free()
	_info = null


## While you plan: over every enemy what it does this turn, over your units and You the skills that come for them.
## Gone while the turn runs.
func _show_intents() -> void:
	if sim == null or phase != Phase.FIGHT:
		return
	_plans = EnemyPlans.all(sim) if sim.planning and not _busy() else {}
	var coming := EnemyPlans.skills_on(_plans)
	for unit in sim.units:
		var token: UnitToken = _tokens.get(unit.id)
		if token != null:
			token.set_intent(IntentTag.of_plan(_plans.get(unit.id, {})) if unit.team == BattleSim.Team.ENEMY
				else IntentTag.of_incoming(coming.get(unit.id, {})))
	_you_intent.show_parts(IntentTag.of_incoming(coming.get(sim.commander.id, {}), sim.commander))
	_you_intent.position = _token_point(sim.commander.id) + Vector2(-roundf(_you_intent.size.x / 2.0), -YOU_INTENT_UP)
	_danger.update(sim, _plans)


## Arrows for the unit under the mouse: whom this enemy goes for, or who goes for this unit of yours.
func _show_arrows(hovered: Dictionary) -> void:
	var id := ""
	if sim != null and not _plans.is_empty() and _info == null and not _aim.active():
		if hovered.get("you", false):
			id = sim.commander.id
		elif hovered.get("token") != null:
			id = hovered["token"].unit_id
		elif hovered.get("unit") != null:
			id = hovered["unit"].id
	_intent_lines.show_arrows(IntentLines.arrows_for(_plans, id, _token_point) if id != "" else ([] as Array[Dictionary]))


## Expected damage over the enemies for the card or skill being aimed or hovered.
func _sync_preview() -> void:
	var card: CardInstance = null
	var unit: BattleUnit = null
	var aim := BattleSim.NO_AIM
	var focus: BattleUnit = null
	if sim.planning and not _busy() and _info == null:
		if _aim.active():
			card = _aim.card
			unit = _aim.skill
			aim = _aimed_at()
			focus = _aim.focus()
		else:
			var hovered := _hand_view.hovered_card()
			if hovered != null and hovered.unit != null:
				unit = hovered.unit if hovered.refusal == "" else null
			elif hovered != null:
				card = hovered.instance if hovered.refusal == "" else null
			elif _hover_unit != null and sim.is_holding(_hover_unit):
				unit = _hover_unit
			elif _player_tiles.hovered_index() >= 0:
				card = sim.player_skills[_player_tiles.hovered_index()]
	var key: Array = [card, unit, aim, focus, sim.tick, sim.command_log.size()]
	if key == _preview_key:
		return
	_preview_key = key
	var entries := {}
	if unit != null:
		entries = DamagePreview.skill(sim, unit, aim, focus)
	elif card != null:
		entries = DamagePreview.card(sim, card, aim, focus)
	for other in sim.units:
		if other.team == BattleSim.Team.ENEMY and _tokens.has(other.id):
			_tokens[other.id].set_preview(entries.get(other.id, {}), other.hp, other.max_hp)


func _clear_preview() -> void:
	_preview_key.clear()
	for token: UnitToken in _tokens.values():
		token.set_preview({})


## The sound of a basic attack of a hero or of a Player who fights; "" for everyone else.
func _attack_sound(unit_id: String) -> String:
	if unit_id == "player":
		var class_id := String(RunState.player_class.id) if RunState.player_class != null else ""
		return "attack_" + class_id if Sfx.VARIANTS.has("attack_" + class_id) else ""
	var unit := _unit_by_id(unit_id)
	if unit == null or unit.team != BattleSim.Team.PLAYER or unit.card == null:
		return ""
	var id := "attack_" + String(UnitData.UnitClass.keys()[unit.data.unit_class]).to_lower()
	return id if Sfx.VARIANTS.has(id) else ""
