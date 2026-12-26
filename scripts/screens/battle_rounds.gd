class_name BattleRounds
extends RefCounted
## Fights in two rounds on screen: who comes next, the entrance of round 2, and the enemy names,
## boss rule and tokens that change with it. Part of BattleScreen, which keeps the state.

## How fast a running turn plays out once round 1 has nobody left.
const HURRY := 6.0
## How far above its cell a new enemy drops in from.
const DROP := 70.0
const ARRIVE_SECONDS := 0.45
## Right edge of the panels in the fight, left of the hero tiles (FightThreats.FIGHT_RIGHT).
const FIGHT_RIGHT := FightThreats.FIGHT_RIGHT

var screen: BattleScreen
## Null in a fight of one round, and once round 2 is there.
var peek: RoundPeek


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


static func two_rounds() -> bool:
	return RunState.first_encounter() != RunState.current_encounter()


## Top right while preparing: the enemies' names, or both rounds, and the rule of a boss.
func add_foes() -> void:
	var encounter := RunState.current_encounter()
	var foes := screen._outlined_label(14, UiKit.INK)
	foes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # Before the text, or it widens the label.
	foes.text = "%s: %s" % [encounter.display_name, encounter.describe()]
	foes.position = Vector2(962, 56)
	foes.size = Vector2(306, 60)
	foes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	screen.add_child(foes)
	screen._foes = foes
	var top := 56.0
	if two_rounds():
		foes.visible = false
		peek = RoundPeek.create(RunState.first_encounter(), encounter)
		peek.position = Vector2(1268.0 - RoundPeek.WIDTH, top)
		peek.z_index = 2
		screen.add_child(peek)
		peek.keep_width()
		top = peek.bottom() + 4.0
	screen._boss_rule = BossRulePanel.create(encounter, RunState.act, 380.0,
		PassiveLines.of_boss(RunState.map[RunState.current_node]))
	if screen._boss_rule != null:
		foes.visible = false
		screen._boss_rule.position = Vector2(888, top)
		screen._boss_rule.z_index = 2
		screen.add_child(screen._boss_rule)


## The words for the log and the equip screen.
func show_names() -> void:
	var last := RunState.current_encounter()
	var first := RunState.first_encounter()
	var lines := [first] if first == last else [first, last]
	for i in lines.size():
		var encounter: EncounterData = lines[i]
		screen._write("%s[color=#d9a531]%s[/color] — %s" % ["" if lines.size() == 1 else "Round %d: " % (i + 1),
			encounter.display_name, encounter.describe()])
	screen._team.equip_screen.show_foes(last, RunState.act, null if first == last else first)


## Where the lowest of the panels of the rounds and the boss ends; 0 without any.
func right_bottom() -> float:
	var low := 0.0
	if peek != null and peek.visible:
		low = peek.bottom()
	if screen._boss_rule != null and screen._boss_rule.visible:
		low = maxf(low, screen._boss_rule.bottom())
	return low


## Every frame of the fight: the label at the turn counter and which panels show.
func sync() -> void:
	var sim := screen.sim
	var next := sim.next_encounter()
	screen._turn.show_round(sim.round, sim.rounds(),
		"Last round." if next == null else "Next: %s" % WorldInfo.enemies_text(next))
	if peek != null and next != null:
		peek.set_compact()
		peek.position = Vector2(FIGHT_RIGHT - peek.get_combined_minimum_size().x, 56)
	if screen._boss_rule != null and sim.rounds() > 1:
		screen._boss_rule.visible = next == null
		screen._boss_rule.position.y = 56.0


## How much faster the running turn plays: nothing is left to fight, round 2 waits for its end.
func hurry() -> float:
	var sim := screen.sim
	if sim.planning or sim.next_encounter() == null or not sim.living(BattleSim.Team.ENEMY).is_empty():
		return 1.0
	return HURRY


## The token of a unit of the sim, on its cell unless another is given.
func add_token(unit: BattleUnit, cell := unit.cell) -> UnitToken:
	var token := UnitToken.new()
	token.body_scale = unit.data.board_scale
	token.setup(unit.display_name, unit.element, unit.data.art, unit.level,
		unit.team == BattleSim.Team.ENEMY, unit.card.items.size() if unit.card else 0)
	if unit.card != null:
		token.set_origin(unit.card.origin, false, UnitSprite.merged_look(unit.card)) # The badge only helps with merging.
	token.mouse_filter = Control.MOUSE_FILTER_PASS
	token.tooltip_text = screen._prep._unit_tip(unit.display_name, unit.level)
	token.unit_id = unit.id
	token.set_animation(unit.data.sprite_frames)
	screen._board.add_token(token, cell)
	token.set_hp(unit.hp, unit.max_hp)
	token.set_mana(unit.mana, unit.max_mana)
	screen._tokens[unit.id] = token
	if unit.is_boss:
		token.set_meta(&"boss", true) # FusionFx: control on a boss ends sooner.
	if unit.card != null:
		token.clicked.connect(screen._select_unit.bind(unit))
	elif unit.team == BattleSim.Team.ENEMY:
		token.clicked.connect(screen._look.show_enemy.bind(unit.id))
	return token


## A unit that joins the running fight appears on `cell`; it may have walked or been hit since.
func add_newcomer(unit: BattleUnit, cell: Vector2i, hp: int, ink: Color) -> UnitToken:
	var token := add_token(unit, cell)
	token.set_hp(hp, unit.max_hp)
	token.fade_in()
	screen._fx.rise(screen._stage._token_center(unit.id), ink)
	screen._play._sound("recipe_put")
	return token


## An enemy called more enemies to its side.
func on_called(event: Dictionary) -> void:
	var names := PackedStringArray()
	for index in (event["units"] as Array).size():
		var unit := screen._unit_by_id(event["units"][index])
		if unit == null or screen._tokens.has(unit.id):
			continue
		add_newcomer(unit, event["cells"][index], unit.max_hp, UiKit.element_color(unit.element))
		screen._stage._show_statuses(unit.id)
		names.append(unit.display_name)
	if not names.is_empty():
		screen._write("[color=#ffa45c]%s calls %s.[/color]" % [screen._name_of(event["unit"]), ", ".join(names)])


## Round 2 is here. Hand, energy, Mult and meters stay as they are.
func on_round_start(event: Dictionary) -> void:
	for shot in screen._shots.duplicate(): # What still flies lands first.
		screen._play._land_shot(shot, false)
	screen._look.close_enemy()
	_clear_fallen()
	if peek != null:
		peek.visible = false
	for id: String in event["units"]:
		var unit := screen._unit_by_id(id)
		if unit != null and unit.is_alive() and not screen._tokens.has(id):
			_arrive(add_token(unit))
			screen._stage._show_statuses(id)
	sync()
	screen._threat._freeze_hand()
	screen._threats.show_fight(screen.sim)
	screen._threat._place_side_panels()
	screen._refresh_hand()
	var who := RunState.current_encounter().display_name
	screen.add_child(RoundBanner.create(event["round"], who))
	screen._write("[color=#ffd36b]— Round %d: %s —[/color]" % [event["round"], who])
	screen._play._sound("recipe_boom", -6.0)


## The dead enemies of round 1 leave the field; its trick leaves no lock or title behind.
func _clear_fallen() -> void:
	for id: String in screen._tokens.keys():
		var token: UnitToken = screen._tokens[id]
		token.set_locked(false)
		token.set_countdown(0)
		token.set_title("")
		var unit := screen._unit_by_id(id)
		if unit == null or unit.team != BattleSim.Team.ENEMY or unit.is_alive():
			continue
		screen._stage._stop_glide(token)
		screen._tokens.erase(id)
		token.mouse_filter = Control.MOUSE_FILTER_IGNORE
		token.unit_id = ""
		token.fade_out()
		screen._after(0.7, func() -> void:
			if is_instance_valid(token):
				token.queue_free())


## It drops onto its cell.
func _arrive(token: UnitToken) -> void:
	token.position.y -= DROP
	token.fade_in()
	screen._stage._glide(token, ARRIVE_SECONDS)
