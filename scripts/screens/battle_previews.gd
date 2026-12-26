class_name BattlePreviews
extends RefCounted
## What the player can look at: hover light, the enemy panel, intents, arrows and previews.
## Part of BattleScreen, which keeps the state.

## With more living enemies than this, plans over the board show for one enemy at a time.
const CROWD := 5

var screen: BattleScreen
## The enemies before the fight, for their list.
var _waiting: BattleSim
var _tipping: TippingPreview ## Looks after itself once it is there.
var _loss := HeroLoss.new()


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
		if node is EnemyTile:
			var unit := (node as EnemyTile).unit
			return {"unit": unit} if screen.preparing() or (unit.is_alive() and not screen._busy()) else {}
		if node is BoardCell:
			var standing := (node as BoardCell).board.token_on((node as BoardCell).cell)
			return _clickable_token(standing) if standing != null else {}
		if node is UnitToken:
			return _clickable_token(node)
		if node == screen._you_bar or node == screen._portrait:
			return {"you": true}
		if node is AllyTile:
			var tile := node as AllyTile
			return {"unit": tile.unit} if tile.fallen == "" and not screen._busy() else {}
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


## Lights up what hover_target() names: the token and its tile together, or You.
func light(target: Dictionary) -> void:
	var nodes: Array[Node] = []
	if target.get("you", false):
		nodes.append(screen._you_bar)
	var unit: BattleUnit = target.get("unit")
	var token: UnitToken = target.get("token")
	if token != null and screen.sim != null and screen.phase == BattleScreen.Phase.FIGHT:
		unit = screen._unit_by_id(token.unit_id)
	if unit != null:
		token = screen._board.token_on(unit.cell) if screen.preparing() else screen._tokens.get(unit.id)
		if screen._panels.allies.visible and screen._panels.allies.tile_of(unit.id) != null:
			nodes.append(screen._panels.allies.tile_of(unit.id))
		if screen._foe_list.tile_of(unit.id) != null:
			nodes.append(screen._foe_list.tile_of(unit.id))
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
	var foe := ""
	if target.get("token") != null and (target["token"] as UnitToken).is_enemy():
		foe = (target["token"] as UnitToken).unit_id
	elif target.get("unit") != null and (target["unit"] as BattleUnit).team == BattleSim.Team.ENEMY:
		foe = (target["unit"] as BattleUnit).id
	if foe != screen._focus_foe:
		screen._focus_foe = foe
		_show_intents()
	_show_arrows(target)
	var pointing := control if not target.is_empty() else null
	if pointing == screen._hand_cursor:
		return
	if is_instance_valid(screen._hand_cursor) and not screen._hand_cursor is AllyTile:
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


## The details of an enemy are open; the fight waits meanwhile.
func enemy_open() -> bool:
	return screen._team.details.shown() == &"enemy"


## Opens the details of an enemy in the fight.
func show_enemy(unit_id: String) -> void:
	if screen.phase != BattleScreen.Phase.FIGHT or screen._aim.active() or screen._busy():
		return
	var unit := screen._unit_by_id(unit_id)
	if unit == null or not unit.is_alive():
		return
	var token: UnitToken = screen._tokens.get(unit_id)
	_open_info(screen.sim, unit, token, true)


## A click on a tile of the enemy list.
func open_tile(tile: UnitTile) -> void:
	if screen.phase == BattleScreen.Phase.FIGHT:
		show_enemy(tile.unit.id)
	elif screen.preparing() and screen._team.held == null and _waiting != null:
		screen._team.select(null)
		_open_info(_waiting, tile.unit, screen._board.token_on(tile.unit.cell), false)


## The column left of the field: your heroes and under them the living enemies, and what each
## tile says.
func _sync_foes() -> void:
	var list := screen._foe_list
	list.visible = screen.phase == BattleScreen.Phase.PLACE or screen.phase == BattleScreen.Phase.FIGHT
	if not list.visible:
		screen._panels.allies.visible = false
		return
	var sim := screen.sim
	if screen.preparing():
		if _waiting == null:
			_waiting = _enemy_look()
		sim = _waiting
	var units: Array[BattleUnit] = []
	for unit in sim.units:
		if unit.team != BattleSim.Team.ENEMY:
			continue
		var token: UnitToken = screen._tokens.get(unit.id)
		# It leaves when its last hit has landed.
		if screen.preparing() or (token != null and token.shown_hp() > 0 and (unit.is_alive() or not screen._shots.is_empty())):
			units.append(unit)
	var allies := screen._panels.ally_units(units.size())
	var layout := TileList.share(allies.size(), units.size())
	screen._panels.show_allies(allies, layout, _loss)
	var top := TileList.TOP + (0.0 if allies.is_empty() else TileList.height_of(allies.size(), layout) + TileList.BLOCK_GAP)
	list.place(units, func(unit: BattleUnit) -> Texture2D:
		var token: UnitToken = screen._board.token_on(unit.cell)
		return token.body_picture().get("texture") if token != null else null, layout, top)
	var aim := screen._aim
	var focus := aim.focus() if aim.active() else null
	for tile: EnemyTile in list.tiles():
		var unit := tile.unit
		var plan: Dictionary = {} if screen.preparing() else screen._plans.get(unit.id, {})
		var marked := not plan.is_empty() and (DangerView.hits_you(sim, unit, plan) or DangerView.runs_to_you(sim, unit, plan))
		var hp := unit.hp if screen.preparing() else (screen._tokens[unit.id] as UnitToken).shown_hp()
		tile.show_state(hp, unit.max_hp, marked, IntentTag.of_plan(plan), UnitToken.badges_of(unit),
			enemy_open() and screen._team.details.enemy_id() == unit.id, aim.active() and aim.tile_valid(unit),
			aim.active() and focus == unit)
	if screen.sim != null and not screen.preparing():
		_show_aims() # Tiles made anew have no faces yet.


## Before the fight there is no sim yet: one without your side gives the same enemy numbers.
## `second`: of round 2 of a fight in two rounds, with the boss's bans.
func _enemy_look(second: bool = false) -> BattleSim:
	var look := BattleSim.new(RunState.rules, 1, 1, [], RunState.current_encounter() if second else RunState.first_encounter(), RunState.floor_number(), [], 0,
		RunState.act, null, {}, screen._board.layout,
		RunState.player_class.enemy_hp_factor(RunState.act) if RunState.player_class != null else 1.0,
		RunState.player_class.enemy_attack_factor(RunState.act) if RunState.player_class != null else 1.0)
	if not second:
		RunState.prepare_sim(look) # The sim of the fight takes its place later.
		return look
	look.use_passives(RunState.map[RunState.current_node].passives.get("main", {}))
	if RunState.map[RunState.current_node].type == MapNode.Type.BOSS:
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
	var picture: Texture2D = token.body_picture().get("texture") if token != null else null
	screen._shown_unit = null
	screen._team.details.position = DetailsPanel.AT
	screen._team.details.show_enemy(from, unit, picture, fighting)
	screen._sync_left()


func close_enemy() -> void:
	if enemy_open():
		screen._team.details.close()


## While you plan: over every enemy what it does this turn, over your units and You the skills that come for them.
## Gone while the turn runs.
func _show_intents() -> void:
	if screen.sim == null or screen.phase != BattleScreen.Phase.FIGHT:
		return
	screen._plans = EnemyPlans.all(screen.sim) if screen.sim.planning and not screen._busy() else {}
	_loss.update(screen.sim, not screen._plans.is_empty())
	var coming := EnemyPlans.skills_on(screen._plans)
	var focus := screen._focus_foe
	if focus == "" and enemy_open():
		focus = screen._team.details.enemy_id()
	var crowded := screen.sim.living(BattleSim.Team.ENEMY).size() > CROWD
	screen._danger.only = focus if crowded else null
	for unit in screen.sim.units:
		var token: UnitToken = screen._tokens.get(unit.id)
		if token == null:
			continue
		if unit.team != BattleSim.Team.ENEMY:
			var entry := _loss.of(unit.id)
			token.set_intent(HeroLoss.tag_of(entry, coming.get(unit.id, {})) if unit.is_alive() else ([] as Array[Dictionary]))
			token.set_loss(entry.get("total", 0), unit.max_hp)
		else:
			var shown: Array[Dictionary] = []
			if not crowded or unit.id == focus:
				shown = IntentTag.of_plan(screen._plans.get(unit.id, {}))
			token.set_intent(shown)
	# What David loses stands in the line over your plate; here only what Block stops and new Burn.
	var on_you: Dictionary = coming.get(screen.sim.commander.id, {}).duplicate()
	if not on_you.is_empty() and on_you["damage"] > 0:
		on_you["count"] = on_you["stopped"]
	screen._you_intent.show_parts(IntentTag.of_incoming(on_you, screen.sim.commander,
		IntentTag.burn_on(screen._plans, screen.sim.commander)))
	screen._you_intent.position = screen._stage._token_point(screen.sim.commander.id) + Vector2(-roundf(screen._you_intent.size.x / 2.0), -screen.YOU_INTENT_UP)
	screen._danger.update(screen.sim, screen._plans, _loss.of(screen.sim.commander.id))
	var names := {}
	for unit in screen.sim.units:
		names[unit.id] = unit.display_name
	screen._team.details.show_forecast(_loss.data, names, screen.sim.commander.hp)
	_show_aims()


## The faces in the enemy list: whom each one takes HP from this turn.
func _show_aims() -> void:
	for tile: EnemyTile in screen._foe_list.tiles():
		tile.set_aims(_loss.hit_by(tile.unit.id), _face_of_target)


func _face_of_target(unit_id: String, side: float) -> Control:
	var unit := screen._unit_by_id(unit_id)
	if unit_id == screen.sim.commander.id:
		var portrait := PlayerClassData.you_portrait()
		var box := Control.new()
		box.clip_contents = true
		box.size = Vector2(side, side)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if portrait != null:
			var picture := EnemyTile._picture(portrait, side * 1.5)
			picture.position = Vector2(-side * 0.25, -side * 0.12).round()
			box.add_child(picture)
		box.set_meta(&"name", PlayerClassData.you_name())
		return box
	var token: UnitToken = screen._tokens.get(unit_id)
	var face := EnemyTile.face_of(unit, token.body_picture().get("texture") if token != null else null, side)
	face.set_meta(&"name", unit.display_name)
	return face


## David lights up softly for a hovered card or own skill that can go on him, and fully for the
## tutorial step about it. A held one lights him through the YouBar (SpellAim).
func _sync_david_light() -> void:
	var strength := 0.0
	var words := true
	if screen.phase == BattleScreen.Phase.FIGHT and screen.sim != null:
		if TutorialGuide.showing(&"f_david"):
			strength = 1.0
		elif screen.sim.planning and not screen._busy() and not screen._aim.active():
			var card: CardInstance = null
			var hovered := screen._hand_view.hovered_card()
			var own := screen._player_tiles.hovered_index()
			if hovered != null and hovered.unit == null and hovered.refusal == "" \
					and screen.deck.cost_of(hovered.instance) <= screen.energy:
				card = hovered.instance
			elif own >= 0 and screen.can_use_player_skill(own):
				card = screen.sim.player_skills[own]
			if card != null and card.data.is_castable() and DavidTarget.can(screen.sim, card):
				strength = 0.55
	# Tipping Point would double his number: lit, but nothing can be dropped on him.
	if strength == 0.0 and _tipping != null and screen.sim != null and _tipping.lit() == screen.sim.commander.id:
		strength = 1.0
		words = false
	screen._portrait.light_softly(strength, words)


## Arrows for the unit under the mouse: whom this enemy goes for, or who goes for this unit of yours.
func _show_arrows(hovered: Dictionary) -> void:
	var id := ""
	if screen.sim != null and not screen._plans.is_empty() and not enemy_open() and not screen._aim.active():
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
	if screen.sim.planning and not screen._busy() and not enemy_open():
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
			var tile := screen._foe_list.tile_of(other.id)
			if tile != null:
				tile.set_preview(entries.get(other.id, {}))


func _clear_preview() -> void:
	screen._preview_key.clear()
	for token: UnitToken in screen._tokens.values():
		token.set_preview({})
	for tile in screen._foe_list.tiles():
		tile.set_preview({})
