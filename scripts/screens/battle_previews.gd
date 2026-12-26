class_name BattlePreviews
extends RefCounted
## What the player can look at: hover light, the enemy panel, intents, arrows and previews.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen
var _tipping: TippingPreview ## Looks after itself once it is there.


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## The one unit a click would go to with the pointer on `control`: {"token": UnitToken},
## {"you": true} or {"unit": BattleUnit}; {} when a click there does nothing for a unit.
## While aiming it is the target under the pointer instead.
func hover_target(control: Control) -> Dictionary:
	if screen.phase == BattleScreen.Phase.DONE or screen._slot_drag != null or screen._skill_drag != null:
		return {}
	if screen._aim.active():
		var focus := screen._aim.focus()
		if focus == null:
			return {}
		return {"you": true} if focus.is_commander else {"unit": focus}
	if screen.preparing() and not screen._prep._carried().is_empty():
		return {}
	var node: Node = control
	while node != null and node != screen:
		if node is BoardCell:
			var standing := (node as BoardCell).board.token_on((node as BoardCell).cell)
			return _clickable_token(standing) if standing != null else {}
		if node is UnitToken:
			return _clickable_token(node)
		if node == screen._you_bar or node == screen._you_figure:
			return {"you": true}
		if node is RailTile:
			var tile := node as RailTile
			var ready: bool = tile.in_hand and screen.sim.planning and screen._aim.can_play_skill.call(tile.unit)
			return {"unit": tile.unit} if ready else {}
		node = node.get_parent()
	return {}


func _clickable_token(token: UnitToken) -> Dictionary:
	if token.modulate.a <= 0.5 or token.clicked.get_connections().is_empty():
		return {}
	if screen.phase == BattleScreen.Phase.FIGHT and token.is_enemy():
		var unit := screen._unit_by_id(token.unit_id)
		if screen._busy() or unit == null or not unit.is_alive():
			return {}
	return {"token": token}


## Lights up what hover_target() names: the token and its rail tile together, or You.
func light(target: Dictionary) -> void:
	var nodes: Array[Node] = []
	if target.get("you", false):
		nodes.append(screen._you_bar)
	var unit: BattleUnit = target.get("unit")
	var token: UnitToken = target.get("token")
	if token != null and screen.sim != null and screen.phase == BattleScreen.Phase.FIGHT:
		unit = screen._unit_by_id(token.unit_id)
	if unit != null:
		token = screen._tokens.get(unit.id)
		if screen._rail.visible and screen._rail.tile_of(unit) != null:
			nodes.append(screen._rail.tile_of(unit))
	if token != null:
		nodes.append(token)
	for old in screen._lit:
		if is_instance_valid(old) and not nodes.has(old):
			old.call(&"set_hover", false)
	for node in nodes:
		node.call(&"set_hover", true)
	screen._lit = nodes


func _sync_hover() -> void:
	if _tipping == null and screen.sim != null:
		_tipping = TippingPreview.new().setup(screen)
		screen.add_child(_tipping)
		LegendShow.of(screen) # Its marks look after themselves.
	var control := screen.get_viewport().gui_get_hovered_control()
	var target := hover_target(control)
	light(target)
	_show_arrows(target)
	var pointing := control if not target.is_empty() else null
	if pointing == screen._hand_cursor:
		return
	if is_instance_valid(screen._hand_cursor) and not screen._hand_cursor is RailTile:
		screen._hand_cursor.mouse_default_cursor_shape = Control.CURSOR_ARROW
	screen._hand_cursor = pointing
	if pointing != null:
		pointing.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	screen.get_viewport().update_mouse_cursor_state()


## The hero the preparation marks the enemies for: the one dragged or under the pointer, else the
## selected one.
func _pointed_hero() -> CardInstance:
	var carried: CardInstance = screen._prep._carried().get("card")
	if carried == null and screen._prep._carried().has("hero_cell"):
		carried = RunState.board.get(screen._prep._carried()["hero_cell"])
	if carried != null and carried.data.kind == CardData.Kind.HERO:
		return carried
	var node: Node = screen.get_viewport().gui_get_hovered_control()
	while node != null and node != screen:
		if node is BoardCell:
			node = (node as BoardCell).board.token_on((node as BoardCell).cell)
			if node == null:
				break
		if node is UnitToken:
			return node.get_meta(&"hero", null)
		if node is HeroRowCard:
			return (node as HeroRowCard).piece
		node = node.get_parent()
	return screen._team.selected


## The crystals that the hovered or aimed card or own skill would use blink.
func _preview_energy() -> void:
	var cost := 0
	if screen.phase == BattleScreen.Phase.FIGHT and screen.sim != null and screen.sim.planning:
		var card := screen._aim.card if screen._aim.active() else null
		if card == null and screen._player_tiles.hovered_index() >= 0:
			card = screen.sim.player_skills[screen._player_tiles.hovered_index()]
		var hovered := screen._hand_view.hovered_card()
		if card == null and hovered != null and hovered.refusal == "":
			card = hovered.instance
		if card != null and card.data.is_castable():
			cost = card.get_cost() if screen.sim.is_own_skill(card) else screen.deck.cost_of(card)
	screen._meter.preview(cost)


## HP an Abyssal Oath takes now, while it is aimed or the pointer is on it; 0 for anything else.
func _oath_price() -> int:
	if screen.sim == null or not screen.sim.planning or screen._busy():
		return 0
	var card := screen._aim.card if screen._aim.active() else null
	if card == null and not screen._aim.active() and screen._player_tiles.hovered_index() >= 0:
		card = screen.sim.player_skills[screen._player_tiles.hovered_index()]
	if card == null or PlayerSkillRules.mode_of(card.data) != PlayerSkillEffect.Mode.OATH:
		return 0
	return PlayerHp.to_hp(screen.sim.ultimates.oath_price(screen.sim, PlayerSkillRules.effect_of(card.data)))


## Opens the panel of an enemy in the fight.
func show_enemy(unit_id: String) -> void:
	if screen.phase != BattleScreen.Phase.FIGHT or screen._aim.active() or screen._busy():
		return
	var unit := screen._unit_by_id(unit_id)
	if unit == null or not unit.is_alive():
		return
	var token: UnitToken = screen._tokens.get(unit_id)
	_open_info(screen.sim, unit, token, true)


## Before the fight there is no sim yet: one without your side gives the same enemy numbers.
## `second`: of round 2 of a fight in two rounds, with the boss's bans.
func _enemy_look(second: bool = false) -> BattleSim:
	var look := BattleSim.new(RunState.rules, 1, 1, [], RunState.current_encounter() if second else RunState.first_encounter(), RunState.floor_number(), [], 0,
		RunState.act, null, {}, screen._board.layout,
		RunState.player_class.enemy_hp_factor(RunState.act) if RunState.player_class != null else 1.0,
		RunState.player_class.enemy_attack_factor(RunState.act) if RunState.player_class != null else 1.0)
	if not second:
		RunState.prepare_sim(look) # The sim of the fight takes its place later.
	elif RunState.map[RunState.current_node].type == MapNode.Type.BOSS:
		look.use_bans(RunState.bans.duplicate(true), RunState.rules.ban_breaker_turns if RunState.has_ban_breaker else 0)
	return look


func _show_waiting_enemy(token: UnitToken) -> void:
	if not screen.preparing() or screen._team.held != null:
		return
	var look := _enemy_look()
	for unit in look.units:
		if unit.team == BattleSim.Team.ENEMY and unit.cell == token.cell:
			screen._team.select(null)
			_open_info(look, unit, token, false)
			return


func _open_info(from: BattleSim, unit: BattleUnit, token: UnitToken, fighting: bool) -> void:
	close_enemy()
	var picture: Texture2D = token.body_picture().get("texture") if token != null else null
	screen._info = EnemyInfo.new().setup(from, unit, picture, fighting)
	screen._info.position = screen.ENEMY_INFO_AT
	screen._info.z_index = 4
	screen.add_child(screen._info)
	screen._sync_left()


func close_enemy() -> void:
	if screen._info == null:
		return
	screen.remove_child(screen._info)
	screen._info.queue_free()
	screen._info = null


## While you plan: over every enemy what it does this turn, over your units and You the skills that come for them.
## Gone while the turn runs.
func _show_intents() -> void:
	if screen.sim == null or screen.phase != BattleScreen.Phase.FIGHT:
		return
	screen._plans = EnemyPlans.all(screen.sim) if screen.sim.planning and not screen._busy() else {}
	var coming := EnemyPlans.skills_on(screen._plans)
	for unit in screen.sim.units:
		var token: UnitToken = screen._tokens.get(unit.id)
		if token != null:
			token.set_intent(IntentTag.of_plan(screen._plans.get(unit.id, {})) if unit.team == BattleSim.Team.ENEMY
				else IntentTag.of_incoming(coming.get(unit.id, {})))
	screen._you_intent.show_parts(IntentTag.of_incoming(coming.get(screen.sim.commander.id, {}), screen.sim.commander,
		IntentTag.burn_on(screen._plans, screen.sim.commander)))
	screen._you_intent.position = screen._stage._token_point(screen.sim.commander.id) + Vector2(-roundf(screen._you_intent.size.x / 2.0), -screen.YOU_INTENT_UP)
	screen._danger.update(screen.sim, screen._plans)


## Arrows for the unit under the mouse: whom this enemy goes for, or who goes for this unit of yours.
func _show_arrows(hovered: Dictionary) -> void:
	var id := ""
	if screen.sim != null and not screen._plans.is_empty() and screen._info == null and not screen._aim.active():
		if hovered.get("you", false):
			id = screen.sim.commander.id
		elif hovered.get("token") != null:
			id = hovered["token"].unit_id
		elif hovered.get("unit") != null:
			id = hovered["unit"].id
	screen._intent_lines.show_arrows(IntentLines.arrows_for(screen._plans, id, screen._stage._token_point) if id != "" else ([] as Array[Dictionary]))


## Expected damage over the enemies for the card or skill being aimed or hovered.
func _sync_preview() -> void:
	var card: CardInstance = null
	var unit: BattleUnit = null
	var aim := BattleSim.NO_AIM
	var focus: BattleUnit = null
	if screen.sim.planning and not screen._busy() and screen._info == null:
		if screen._aim.active():
			card = screen._aim.card
			unit = screen._aim.skill
			aim = screen._aimed_at()
			focus = screen._aim.focus()
		else:
			var hovered := screen._hand_view.hovered_card()
			if hovered != null and hovered.unit != null:
				unit = hovered.unit if hovered.refusal == "" else null
			elif hovered != null:
				card = hovered.instance if hovered.refusal == "" else null
			elif screen._hover_unit != null and screen.sim.is_holding(screen._hover_unit):
				unit = screen._hover_unit
			elif screen._player_tiles.hovered_index() >= 0:
				card = screen.sim.player_skills[screen._player_tiles.hovered_index()]
	var key: Array = [card, unit, aim, focus, screen.sim.tick, screen.sim.command_log.size()]
	if key == screen._preview_key:
		return
	screen._preview_key = key
	var entries := {}
	if unit != null:
		entries = DamagePreview.skill(screen.sim, unit, aim, focus)
	elif card != null:
		entries = DamagePreview.card(screen.sim, card, aim, focus)
	for other in screen.sim.units:
		if other.team == BattleSim.Team.ENEMY and screen._tokens.has(other.id):
			screen._tokens[other.id].set_preview(entries.get(other.id, {}), other.hp, other.max_hp)


func _clear_preview() -> void:
	screen._preview_key.clear()
	for token: UnitToken in screen._tokens.values():
		token.set_preview({})
