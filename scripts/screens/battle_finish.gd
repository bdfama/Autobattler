class_name BattleFinish
extends RefCounted
## The end of a fight: putting the fight away, the quiet wait and the Victory screen.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen
## Length of the "you_die" sound: the Victory screen's own sound waits for it (unless you click on).
const DEATH_SOUND := 1.3


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## Surviving heroes keep their damage: CardInstance -> fraction of HP missing.
func _hero_wounds() -> Dictionary:
	var wounds := {}
	if screen.sim == null:
		return wounds
	for unit in screen.sim.units:
		if unit.team == BattleSim.Team.PLAYER and unit.card != null and unit.is_alive():
			wounds[unit.card] = 1.0 - float(unit.hp) / maxf(unit.max_hp, 1)
	return wounds


func _fallen_heroes() -> Array[CardInstance]:
	var fallen: Array[CardInstance] = []
	if screen.sim == null:
		return fallen
	for unit in screen.sim.units:
		if unit.team == BattleSim.Team.PLAYER and unit.card != null and not unit.is_alive():
			fallen.append(unit.card)
	return fallen


func _end_battle(event: Dictionary) -> void:
	screen.phase = BattleScreen.Phase.DONE
	BattleWisp.of(screen).end_fight()
	screen._aim.cancel()
	screen._look.close_enemy()
	screen._look._clear_preview()
	screen._cards._clear_queued()
	screen._plate.hide_hand()
	for token: UnitToken in screen._tokens.values():
		token.set_intent([])
	screen._you_intent.show_parts([])
	screen._danger.clear()
	screen._own_marks.sync()
	screen._own_marks.show_pay(0)
	screen._plans.clear()
	screen._intent_lines.show_arrows([])
	if event["player_hp"] <= 0:
		screen._portrait.die(screen.pace())
		screen._play._sound("you_die", -4.0)
	var team := screen.sim.team_stats()
	screen._stats.show_rows(team)
	screen._stats.visible = false
	screen._log.visible = false
	screen._mult_view.hide()
	if screen._slot != null:
		screen._slot.hide()
	screen._slots._drop_slot_drag()
	screen._turn.hide()
	screen._panels.allies.clear()
	screen._panels.allies.hide()
	screen._sort.hide()
	screen._player_tiles.hide()
	screen._range.hide_range()
	screen._note.hide()
	screen._tag.hide()
	screen._hand_view.hide()
	screen._refresh_hand()
	var winner: String = event["winner"]
	var won: bool = winner == "player" and event["player_hp"] > 0
	if won and screen._slot != null: # Before any checkpoint or reward changes the deck.
		RunRecipes.keep(RunState, screen.sim.recipes.carried())
	if not won and RunState.owns_save:
		RunSave.clear() # Quitting on this screen does not bring the lost run back.
	var enemy_elements: Array = []
	for unit in screen.sim.units:
		if unit.team == BattleSim.Team.ENEMY and not enemy_elements.has(unit.element):
			enemy_elements.append(unit.element)
	screen._threat._sync_threats()
	screen._threats.hide()
	screen._threat._show_earned(screen.sim.gold_earned())
	RunState.note_fight(screen.sim.unlock_facts())
	var gold := RunState.roll_battle_gold(screen.sim.gold_earned()) if won else 0
	var stolen: Array[CardData] = []
	if won:
		stolen = RunState.steal_items(screen.sim.counts.stolen_items)
	RunState.log_fight(screen.sim, won, gold)
	RunEndView.lost_cause = "Lost to WISPHALO" if screen.sim.lost_to_world_end else ""
	if screen.sim.lost_to_world_end:
		screen._write("[color=#ff6b6b]WISPHALO took you.[/color]")
	elif won and screen.sim.world_end_percent(screen.sim.turn) > 0 and screen.sim.living(BattleSim.Team.PLAYER).is_empty():
		screen._write("[color=#ffd36b]Both sides fell: you win.[/color]")
		var line := screen.get_node_or_null("WorldEndFx/Banner/Line") as Label
		if line != null:
			line.text = "Both sides fell: you win"
	var mult_best := screen.sim.mult.best
	var sources := screen.sim.source_stats()
	screen._outro = func() -> void:
		var panel := VictoryPanel.new().setup(won, event["seconds"], gold, team,
			sources, enemy_elements, CardDB.library, mult_best, RunState.current_encounter().kind,
			_interest_after(), screen.sim.mult.rows())
		if won:
			panel.show_fast_win(screen.sim.turn, RunState.fast_gold(screen.sim.turn), RunState.fast_turns() - 1)
			panel.show_gold_parts(screen.sim.gold_rows())
			panel.show_stolen(stolen)
		panel.name = "VictoryPanel"
		panel.confirmed.connect(func() -> void:
			if won:
				RunState.note_pace(screen.sim.turn, screen._play_seconds)
			EventBus.go_to(RunState.finish_battle(winner, event["player_hp"], _fallen_heroes(), _hero_wounds(),
				screen.sim.tick / float(BattleSim.TICKS_PER_SECOND))))
		screen.add_child(panel)
	screen._outro_time = 0.0
	screen._outro_quiet = 0.0
	screen._outro_block = Control.new()
	screen._outro_block.name = "OutroBlock"
	screen._outro_block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen._outro_block.z_index = 100
	screen._outro_block.gui_input.connect(func(input: InputEvent) -> void:
		if input is InputEventMouseButton and input.pressed and input.button_index == MOUSE_BUTTON_LEFT:
			skip_outro())
	screen.add_child(screen._outro_block)


## Interest counts what a thief or a toll left you.
func _interest_after() -> int:
	var step := RunState.rules.interest_step
	return mini(maxi(RunState.gold - screen.sim.gold_lost(), 0) / step, RunState.rules.interest_max) if step > 0 else 0


## The effects of the last blow play out before the Victory screen.
func _advance_outro(delta: float) -> void:
	screen._outro_time += delta
	screen._fusion.advance(delta * screen.pace())
	var playing := screen._fx_hold or screen._number_left > 0.0 or screen._fx.get_child_count() > 0 or is_instance_valid(screen._recipe_fx) \
		or screen._fusion.playing() or screen._boss_fx.playing() or screen._ultimate.playing() or wisp_speaks()
	screen._outro_quiet = 0.0 if playing else screen._outro_quiet + delta
	var least := maxf(screen.OUTRO_MIN, DEATH_SOUND) if screen._portrait.dead else screen.OUTRO_MIN
	if (screen._outro_quiet >= screen.OUTRO_HOLD and screen._outro_time >= least) or screen._outro_time >= screen.OUTRO_MAX:
		skip_outro()


## HaloWisp says or still has to say something about the last blow (PERFECT, a cheer, a Detonate), or a
## Legendary card of his still plays.
func wisp_speaks() -> bool:
	return screen._wisp.speaks() or BattleWisp.of(screen).busy()


## Ends the wait after a fight and shows the Victory screen.
func skip_outro() -> void:
	if not screen._outro.is_valid():
		return
	var show_panel := screen._outro
	screen._outro = Callable()
	screen._outro_block.queue_free()
	var banner := screen.get_node_or_null("Banner")
	if banner != null: # Not over the Victory screen.
		banner.queue_free()
	screen._fusion.clear()
	screen._boss_fx.clear()
	screen._ultimate.clear()
	screen._wisp.clear()
	BattleWisp.of(screen).clear()
	show_panel.call()
