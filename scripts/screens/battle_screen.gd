class_name BattleScreen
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
## The Mult, left of the field.
const MULT_AT := Vector2(16, 108)
const BIG_HIT_FONT := 36
const SLOT_AT := Vector2(934, 414)
const TURN_AT := Vector2(1128, 600)
const TAUNT_AT := Vector2(16, 250)
## How long the fight effects keep moving after something happened while the sim stands still.
const FX_WINDOW := 2.0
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
var _mult_view: MultView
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
## The parts of this screen, in their own files; the state stays here.
var _play: BattlePlayback = BattlePlayback.new(self)
var _stage: BattleStage = BattleStage.new(self)
var _threat: BattleThreatShow = BattleThreatShow.new(self)
var _prep: BattlePreparation = BattlePreparation.new(self)
var _slots: BattleSlot = BattleSlot.new(self)
var _cards: BattleHandShow = BattleHandShow.new(self)
var _look: BattlePreviews = BattlePreviews.new(self)
var _finish: BattleFinish = BattleFinish.new(self)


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
	_prep._show_prep_board()
	_refresh_hand()
	_show_start_mult()
	_you_bar.show_hp(RunState.hp, RunState.max_hp, 0)
	_write("[color=#d9a531]%s[/color] — %s" % [RunState.current_encounter().display_name, RunState.current_encounter().describe()])
	_team.equip_screen.show_foes(RunState.current_encounter(), RunState.act)
	_prep.open_place()


func _build_ui() -> void:
	_board = BoardView.new()
	_board.layout = RunState.board_layout()
	_board.show_spots = true
	var sky := BattleBackdrop.new()
	sky.island = _board.layout.island
	add_child(sky)
	_board.can_drop_check = _prep._can_drop
	_board.dropped.connect(_prep._on_drop)
	_board.empty_clicked.connect(_prep._on_field_clicked)
	add_child(_board)
	_fusion = FusionFx.new().setup(_board, _tokens)
	add_child(_fusion)

	_mult_view = MultView.new()
	_mult_view.position = MULT_AT
	_mult_view.z_index = 2
	add_child(_mult_view)
	_you_figure = PlayerFigure.new() # Set up with the bar; here it stays behind the panels.
	add_child(_you_figure)

	_header = UiKit.run_header(self, 200, false)
	_header.z_index = 2 # The island runs under the header.
	_threat._add_earned_stat()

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
	_threats.show_plan(_look._enemy_look())
	_threat._place_threats()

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
	_team.hero_cost = _prep._hero_cost
	_team.affordable = func(hero: CardInstance) -> bool: return _prep._hero_cost(hero) <= energy
	_team.popup_host = self
	_team.changed.connect(_prep._on_team_changed)
	_team.notice.connect(func(text: String) -> void: _hint.text = text)
	_team.held_changed.connect(_prep._on_held_changed)
	_team.bench_requested.connect(_prep._bench_hero)
	_team.can_swap = func(field: CardInstance, bench: CardInstance) -> bool:
		return _prep._can_swap(RunState.hero_cell(field), bench)
	_team.swap_places = func(field: CardInstance, bench: CardInstance) -> void:
		_prep._swap_with_bench(RunState.hero_cell(field), bench)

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
	_heroes_button = UiKit.button("Heroes", _prep.show_heroes, 100)
	_heroes_button.name = "HeroesView"
	_hand_button = UiKit.button("Hand", _prep.show_hand, 70)
	_hand_button.name = "Hand"
	for button: Button in [_heroes_button, _hand_button]:
		button.toggle_mode = true
		switches.add_child(button)
	_merge_button = UiKit.button("Merge", _prep._open_spell_merge, 86)
	_merge_button.name = "MergeSpells"
	_merge_button.tooltip_text = "Two spells become one much stronger spell. You get one merge after each fight."
	switches.add_child(_merge_button)
	_turn = TurnControl.new()
	_turn.position = TURN_AT
	_turn.visible = false
	_turn.pressed.connect(end_turn)
	add_child(_turn)
	var actions := _control_row(510)
	_equip_button = UiKit.button("Equip", _prep.open_equip, 90)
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
	_team.equip_screen.place_pressed.connect(_prep.open_place)
	_team.equip_screen.start_pressed.connect(_start_fight)
	_team.equip_screen.merge_pressed.connect(_prep._open_spell_merge)

	_danger = DangerView.new().setup(_you_bar, _tokens, _hint, _stage._token_point)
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
			_look.close_enemy()
			_team.show_details(false) # It would lie over the field.
		_cards._sync_aim_tiles()
		_cards._update_hint()
		_sync_range()
		var aim := _aimed_at()
		if aim != _chip_aim:
			_chip_aim = aim
			_cards._show_cards())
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
	_player_tiles.hover_changed.connect(_cards._update_hint)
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
	_hand_view.skill_pressed.connect(_slots._on_skill_card_pressed)
	_hand_view.card_input.connect(func(event: InputEvent, view: HandCard) -> void:
		var press := event as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT and _slots._can_slot_card(view.instance):
			_slot_drag = view.instance
		if press != null and not press.pressed and press.button_index == MOUSE_BUTTON_LEFT \
				and not view.covers_point(press.global_position):
			_cards._refuse_drag(view.instance, press.global_position)
		# A card you can't pay, let go on the field.
		if press != null and not press.pressed and press.button_index == MOUSE_BUTTON_LEFT \
				and _cards._energy_short(view.instance) != "" and not view.covers_point(press.global_position) \
				and _board.cell_at(press.global_position) != Vector2i(-1, -1) and not _ui_covers(press.global_position):
			_cards._deny(view.instance)
		_aim.card_input(event, view))
	_hand_view.hover_changed.connect(func(_view: HandCard) -> void:
		_sync_range()
		_cards._update_hint())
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
	_cards._show_cards()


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


## The Mult makes way for the hero summary and Details.
func _sync_left() -> void:
	if _slot != null:
		_slot.visible = phase == Phase.FIGHT
	var free := phase != Phase.DONE and _info == null and not _team.summary.visible and not _team.hero_panel.visible
	_mult_view.visible = free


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


# ---------------------------------------------------------------- what is on screen


func _gui_input(event: InputEvent) -> void: # The sky around the island.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_prep._on_field_clicked()


## Texts of the granted cards: those of a hero follow its stats.
var _granted_texts: Array = []


## A drag starts or ends: the row and the hand make room or come back.
func _notification(what: int) -> void:
	if _board == null or not preparing():
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		_prep._sync_prep_ui.call_deferred() # The drag may have started on something that hides.
		_cards._update_hint.call_deferred()
	elif what == NOTIFICATION_DRAG_END:
		_after_drag.call_deferred()


func _after_drag() -> void:
	if preparing():
		_prep._update_spots(_prep._carried(), get_global_mouse_position())
		_prep._sync_prep_ui()


## Two heroes that would merge if this fight's merge weren't used only swap places.
func _note_no_merge(a: CardInstance, b: CardInstance) -> void:
	if RunState.merges_left > 0 or not RunState.are_mergeable_heroes(a, b):
		return
	await get_tree().process_frame # The end of the drag clears the hint.
	if is_inside_tree() and preparing():
		_team.notice.emit(RunState.NO_MERGE_LEFT)


# ---------------------------------------------------------------- hand

## The hand and what hangs on it: cards, energy, hint.
func _refresh_hand() -> void:
	_cards._show_cards()
	_cards._update_energy_label()
	if _aim.card != null and not hand.has(_aim.card) and not (sim != null and sim.is_own_skill(_aim.card)):
		_aim.cancel()
	_cards._update_hint()


# ---------------------------------------------------------------- hover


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
	_cards._sync_queued()
	_threat._sync_threats()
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
		return _slots.brew_slot(true)
	_aim.cancel()
	_look.close_enemy()
	_slots._drop_slot_drag()
	_hand_view.toss(deck.hand.filter(func(c: CardInstance) -> bool: return not deck.kept.has(c) and not c.data.is_castable()))
	deck.end_turn()
	sim.end_turn()
	_accumulator = 0.0
	Sfx.play("card", 0.8)
	_refresh_hand()
	return true


# ---------------------------------------------------------------- Mult and skill cards

## Before the fight: the Mult every fight starts at.
func _show_start_mult() -> void:
	if not preparing():
		return
	_mult_view.set_value(1.0)


## After something happened in the fight: the order, the skill cards and the hand.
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
	_show_taunt()
	_cards._show_cards()
	_look._show_intents()
	_preview_key.clear()
	if _info != null:
		var shown := _unit_by_id(_info.unit_id)
		if shown == null or not shown.is_alive():
			_look.close_enemy()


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
		_cards._refuse(_hand_view.card_for_unit(unit), sim.next_cast(unit).get("name", ""), sim.skill_refusal(unit))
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
			_cards._refuse(null, card.data.display_name, sim.own_skill_refusal(index))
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
	_look.close_enemy()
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
	_cards._update_energy_label()
	_mult_view.push_trail(data.element, data.combo_type, breaks)
	Sfx.play("card")
	_play._apply_events(sim.take_events())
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
	_play._apply_events(sim.take_events())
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


# ---------------------------------------------------------------- pick up and place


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
			_look.close_enemy()
			get_viewport().set_input_as_handled()
			return
		if press != null and press.pressed and not _info.get_global_rect().has_point(press.global_position):
			_look.close_enemy() # The click still does what it does.
	if _slot != null and _slots._slot_input(event as InputEventMouse):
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
			_prep._deselect()
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _ui_covers(event.global_position):
		return # The bench, bag and gear slots handle their own clicks.
	var carried := _prep._carried()
	var cell := _board.cell_at(event.global_position)
	var token := _board.token_at(event.global_position)
	if token != null:
		cell = _board.drop_target(token.cell, event.global_position, carried)
	if cell == Vector2i(-1, -1):
		return
	if _prep._can_drop(cell, carried):
		_prep._on_drop(cell, carried)
	elif _prep._places_full(_team.held):
		_hint.text = _prep._places_hint()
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
	var panels: Array[Control] = [_info, _boss_rule, _threats, _stats, _log, _start_button, _equip_button, _heroes_button, _hand_button, _merge_button, _plate, _meter, _you_bar, _you_figure, _mult_view, _slot, _turn, _bench_places]
	return _team.covers(point) or _hand_view.covers(point) or _rail.covers(point) or _sort.covers(point) \
		or _player_tiles.covers(point) or TutorialGuide.covers(point) or panels.any(func(c: Control) -> bool:
		return c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(point))


func _is_playable_now(card: CardInstance) -> bool:
	return phase == Phase.FIGHT and sim.planning and card.data.is_castable() \
		and _cards._refusal(card) == ""


func _on_card_clicked(card: CardInstance) -> void:
	if card.data.kind == CardData.Kind.CURSE:
		_hint.text = _slots._curse_hint(card)
	elif preparing():
		_hint.text = "Cards are played during the fight."
	elif _aim.card == card:
		_aim.cancel()
	elif phase == Phase.FIGHT and not sim.planning:
		_hint.text = "Wait for your turn."
	elif _cards._refusal(card) != "":
		_cards._refuse(_hand_view.card_of(card), card.data.display_name, _cards._refusal(card))
	elif deck.cost_of(card) > energy:
		_cards._deny(card)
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
	_play._apply_events(sim.take_events())
	deck.put_away(card)
	_refresh_hand()
	return true


# ---------------------------------------------------------------- recipe slot

func _busy() -> bool:
	return _fx_hold or _brewing or (_boss_fx != null and _boss_fx.holding()) or (_ultimate != null and _ultimate.active())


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
		brew.respin = _slots._respin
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
			points.append(_stage._token_center(unit.id))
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
	_play._apply_events(sim.take_events())
	_brew_events = false
	_refresh_hand()
	if then_end:
		while _fx_hold:
			await get_tree().process_frame
		end_turn() # Does nothing when the fight is over.


## New cards have come into the hand: they slide in, and the curses among them strike.
func _on_new_hand() -> void:
	Sfx.play("card")
	var drawn := deck.last_drawn.duplicate()
	for card: CardInstance in drawn:
		_play._trigger_if_curse.call_deferred(card)
	_refresh_hand()
	_hand_view.deal(drawn)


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
	_prep._deselect()
	_look.close_enemy()
	phase = Phase.FIGHT
	_board.show_zones = false
	_board.highlight_cells([] as Array[Vector2i])
	_board.show_spots = false
	_board.landing = Vector2i(-1, -1)
	_prep._sync_granted()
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
	sim.hold_skills = true
	sim.use_player_skills(RunState.player_skills, RunState.ultimate_charge)
	sim.use_companions(RunState.companions())
	RunState.prepare_sim(sim)
	sim.set_bench(RunState.bench())
	deck.bind(sim)
	_slots._add_slot()
	_threats.show_fight(sim)
	_threat._place_side_panels()
	_marks.sim = sim
	_own_marks.sim = sim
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
		token.tooltip_text = _prep._unit_tip(unit.display_name, unit.level)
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
			token.clicked.connect(_look.show_enemy.bind(unit.id))
	_refresh_from_commander()
	_you_bar.set_mana(sim.commander.mana, sim.commander.max_mana)
	_write("[color=#d9a531]— Fight! —[/color]")
	_stats.show_rows(sim.team_stats())
	_mult_view.refresh(sim.mult)
	_play._apply_events(sim.start())
	_threat._freeze_hand()
	_play._apply_events(sim.take_events())
	for unit in sim.units: # Block and Strength are there from the first moment.
		_stage._show_statuses(unit.id)
	for card in hand.duplicate():
		_play._trigger_if_curse(card)
	_refresh_hand()


## Shows a hero with its live stats; refreshed twice per second during the fight.
func _select_unit(unit: BattleUnit) -> void:
	_shown_unit = unit
	_shown_left = 0.5
	if unit.is_commander:
		_team.select(RunState.you, unit)
	else:
		_team.select(unit.card, unit)


func _process(delta: float) -> void:
	if preparing():
		_prep._update_spots(_prep._carried(), get_global_mouse_position())
		_prep._sync_prep_ui()
		_threat._place_threats()
	_sync_left()
	_look._sync_hover()
	if preparing():
		_matchup.show_for(_look._pointed_hero(), _board, _look._enemy_look)
	_number_left = maxf(_number_left - delta, 0.0)
	_boss_fx.visible = _info == null # The enemy panel stops the show.
	if _info == null and not preparing():
		_boss_fx.advance(delta * (speed if _boss_fx.holding() else pace()))
	_ultimate.speed = speed
	_ultimate.advance(delta * speed)
	_own_marks.advance(delta)
	if _outro.is_valid():
		_finish._advance_outro(delta)
	if phase != Phase.FIGHT:
		return
	_time_play(delta)
	if not _busy():
		_own_marks.sync()
	_own_marks.show_pay(_look._oath_price())
	_sync_range()
	if _boss_rule != null and sim.boss_rules != null:
		_boss_rule.show_status(sim.boss_rules.status(sim))
		_boss_rule.show_next(sim)
	_threat._place_side_panels()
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
				_stage._show_statuses(unit.id)
			_refresh_from_commander()
		_look._show_intents()
	_show_turn()
	_look._sync_preview()
	ElementGlow.pulse(sim, _tokens, Time.get_ticks_msec() / 1000.0)
	if _busy():
		return
	var scaled := delta * pace() * _time_scale
	_fx_left = maxf(_fx_left - delta, 0.0)
	if not sim.planning or _fx_left > 0.0:
		_fusion.advance(scaled)
	if _aim.active() or _info != null:
		return
	if _nothing_left():
		_accumulator = 0.0
		_play._apply_events(sim.skip_to_end(), false)
		return
	if sim.planning:
		_accumulator = 0.0
		_play._apply_events(sim.step()) # Only hands out what is waiting.
		return
	_accumulator += scaled
	var step_time := 1.0 / BattleSim.TICKS_PER_SECOND
	while _accumulator >= step_time and phase == Phase.FIGHT and not sim.planning and not _busy():
		_accumulator -= step_time
		if _nothing_left():
			_accumulator = 0.0
			_play._apply_events(sim.skip_to_end(), false)
		else:
			_play._apply_events(sim.step())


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
	return _slotted.is_empty() and sim.nothing_left_to_do(deck.all_cards())


func _is_player_unit(unit_id: String) -> bool:
	if unit_id == "player":
		return true
	var unit := sim.find_unit(unit_id) if sim != null else null
	return unit != null and unit.team == BattleSim.Team.PLAYER


# ---------------------------------------------------------------- spell effects


## How fast the turn plays: events, tokens, numbers and effects. The play seconds of the chest
## rating stay real seconds.
func pace() -> float:
	return speed * TURN_PACE


## Calls `what` after `seconds`; dropped if the screen is gone by then. The parts of this screen
## need this: a lambda of theirs keeps its part alive and would still run.
func _after(seconds: float, what: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(_call_timed.bind(what))


func _call_timed(what: Callable) -> void:
	what.call()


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


func _refresh_from_commander() -> void:
	var c := sim.commander
	if _you_hp < 0:
		_last_you_hp = c.hp
	_you_bar.show_hp(PlayerHp.to_hp(c.hp if _you_hp < 0 else _you_hp), PlayerHp.to_hp(c.max_hp), BlockShields.yours(c.block), UnitToken.badges_of(c),
		PlayerHp.to_hp(c.shield))


func _name_of(unit_id: String) -> String:
	var unit := sim.find_unit(unit_id) if sim != null else null
	return unit.display_name if unit != null else unit_id


func _write(line: String) -> void:
	_log.append_text(line + "\n")
