class_name BattleHandShow
extends RefCounted
## What the hand, the rail and the hint show: the rows of the cards, refusals and waiting skills.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## Deck cards and ready hero skills as items of the hand; the rail, the sort panel and the
## player skills with them.
func _show_cards() -> void:
	var fighting := screen.sim != null and screen.phase == BattleScreen.Phase.FIGHT
	var items: Array[Dictionary] = []
	for card in screen.hand:
		var data := card.data
		var refusal := _refusal(card)
		var frozen := refusal != "" and screen.sim.trick_rules != null and screen.sim.trick_rules.frozen.has(card)
		var cost := screen.deck.cost_of(card) if fighting else card.get_cost()
		var mark := ":frozen" if frozen else ""
		# Its own stack for a loose Bridge and for every cost HaloWisp gave.
		if fighting and screen.deck.loose.has(card):
			mark += ":loose"
		if fighting and screen.sim.wisp_cards.costs.has(card):
			mark += ":w%d" % cost
		var item := {"key": "c:%s:%d%s" % [data.id, card.level, mark], "card": card, "element": int(data.element),
			"type": int(data.combo_type) if data.has_combo_type() else -1, "info": FightCards.card_face(card),
			"dimmed": not (cost <= screen.energy and screen._is_playable_now(card)),
			"short": _energy_short(card), "refusal": refusal, "frozen": frozen, "taxed": cost > card.get_cost(),
			"toll": _toll_of(card)}
		if cost != card.get_cost():
			item["info"]["cost"] = str(cost)
		if fighting and data.is_castable() and refusal == "":
			_add_outlook(item, screen.sim.outlook(card, screen._aimed_at() if screen._aim.card == card else BattleSim.NO_AIM))
		items.append(item)
	var charging: Array[Dictionary] = []
	var own: Array[Dictionary] = []
	if fighting:
		for row in screen.sim.skill_cards():
			charging.append(row)
			if not row["ready"]:
				continue
			var unit: BattleUnit = row["unit"]
			var item := {"key": "s:%s" % row["id"], "unit": unit, "element": row["element"], "type": int(row["combo_type"]),
				"info": FightCards.skill_face(unit, row), "dimmed": not (row["playable"] and screen.sim.planning),
				"urgency": 0.0 if row["playable"] else 1.0, "refusal": screen.sim.skill_refusal(unit)}
			_add_outlook(item, screen.sim.outlook_skill(unit, screen._aimed_at() if screen._aim.skill == unit else BattleSim.NO_AIM))
			items.append(item)
		for row in screen.sim.player_skill_cards():
			var skill: CardInstance = row["card"]
			row["type"] = int(row["combo_type"])
			row["aiming"] = screen._aim.card == skill
			row["short"] = row["ready"] and skill.get_cost() > screen.energy
			row["refusal"] = screen.sim.own_skill_refusal(row["index"])
			if row["ready"] and row["refusal"] == "":
				_add_outlook(row, screen.sim.outlook(skill, screen._aimed_at() if screen._aim.card == skill else BattleSim.NO_AIM))
			own.append(row)
	screen._sort.refresh(items)
	if screen._slot != null:
		screen._slot.closed = screen.sim.slot_refusal(null)
		screen._slot.refresh(screen._slots._slot_changeable())
	if fighting:
		screen._rail_rows = charging
		_refresh_rail()
		screen._player_tiles.refresh(own)
	elif screen.preparing():
		screen._player_tiles.refresh(_waiting_skill_rows())
	screen._hand_view.sim = screen.sim if fighting else null
	screen._hand_view.set_items(items)
	screen._show_turn()
	screen._heat_hand()


## Your own skills as they stand before the fight.
func _waiting_skill_rows() -> Array[Dictionary]:
	var look := screen._look._enemy_look()
	look.use_player_skills(RunState.player_skills, RunState.ultimate_charge)
	var rows := look.player_skill_cards()
	for row in rows:
		row["type"] = int(row["combo_type"])
	return rows


## The rail: the charging skills and, while something is aimed, every other living hero.
func _refresh_rail() -> void:
	screen._rail_aiming = screen._aim.active()
	var others: Array[BattleUnit] = []
	if screen._rail_aiming:
		for unit in screen.sim.living(BattleSim.Team.PLAYER):
			if not screen._rail_rows.any(func(row: Dictionary) -> bool: return row["unit"] == unit):
				others.append(unit)
	screen._rail.quiet = screen._rail_aiming
	screen._rail.refresh(screen.sim, screen._rail_rows, screen._sort.minimized and screen._slot == null, others)
	_mark_tiles()


## While aiming, tiles that are a target glow and the others dim.
func _sync_aim_tiles() -> void:
	if screen.sim == null or screen.phase != BattleScreen.Phase.FIGHT:
		return
	if screen._aim.active() != screen._rail_aiming:
		_refresh_rail()
	else:
		_mark_tiles()


func _mark_tiles() -> void:
	for unit in screen._rail.units:
		screen._rail.tile_of(unit).set_aim((1 if screen._aim.tile_valid(unit) else -1) if screen._aim.active() else 0)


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
		var link := screen.sim.mult.link_of(item["element"], type)
		item["strip"] = ["%s + %s" % [CardData.element_name(link["from"]), CardData.element_name(link["to"])],
			outlook["skill_name"], HandCard.STRIP_BRIDGE]
		fit = 0.0
	item["fit"] = fit


func _update_hint() -> void:
	screen._look._preview_energy()
	if screen._over_slot:
		screen._hint.text = "Release to put it in the recipe slot."
	elif screen._aim.active():
		screen._hint.text = screen._aim.hint()
	elif screen.phase == BattleScreen.Phase.FIGHT:
		var hovered := screen._hand_view.hovered_card()
		if not screen.sim.planning:
			screen._hint.text = "Fight!"
		elif hovered != null and hovered.refusal != "":
			screen._hint.text = _refusal_hint(hovered.info()["title"], hovered.refusal)
		elif hovered != null and hovered.instance != null and _energy_short(hovered.instance) != "":
			screen._hint.text = _short_hint(hovered.instance)
		elif hovered != null and hovered.unit != null:
			screen._hint.text = "This skill goes off after End turn."
		elif screen._slots._slot_changeable():
			screen._hint.text = "Click a card to pick it up, or drag it to play. Right click: read it large."
		else:
			screen._hint.text = "Drag a card onto the field, then End turn."
		if screen.sim.planning and screen.sim.turn == 1 and hovered == null and RunState.places_heroes() and not BenchPlaces.benched().is_empty():
			screen._hint.text = "%s %s" % [BenchPlaces.HINT, screen._hint.text]
	elif screen.phase == BattleScreen.Phase.DONE:
		screen._hint.text = ""
	elif screen._board.layout.spots.has(screen._board.landing):
		var spot: BoardLayout.Spot = screen._board.layout.spots[screen._board.landing]
		screen._hint.text = "%s spot: %s" % [BoardLayout.spot_name(spot), BoardLayout.spot_text(spot, RunState.rules)]
	elif screen._prep._carried().has("card") and screen._prep._places_full(screen._prep._carried()["card"]) and not RunState.board.has(screen._board.landing):
		screen._hint.text = screen._prep._places_hint()
	elif screen._team.held == null:
		screen._hint.text = "Drag a hero card onto the field." if screen.phase == BattleScreen.Phase.PLACE and screen._prep._has_placeable() else ""
	elif screen._team.held.data.is_gear():
		screen._hint.text = "Click a hero, You or a skill to fuse." if BattleSim.hero_pairs else "Click a hero or You."
	elif screen._prep._hero_cost(screen._team.held) > screen.energy:
		screen._hint.text = "%d energy needed." % screen._prep._hero_cost(screen._team.held)
	else:
		screen._hint.text = "Click a yellow cell to place %s." % screen._team.held.data.display_name


## The energy meter and the hand count.
func _update_energy_label() -> void:
	screen._meter.set_energy(screen.energy, screen.deck.energy_per_hand)
	var full := screen.deck.held() >= screen.deck.hand_limit
	screen._hand_count.text = "Hand %d/%d" % [screen.deck.held(), screen.deck.hand_limit]
	screen._hand_count.add_theme_color_override("font_color", Color("ff8a5c") if full else UiKit.INK)
	screen._hand_count.visible = screen.phase != BattleScreen.Phase.DONE


## "No energy" / "Needs 2 energy" for a hand card you can't pay in your turn, else "".
func _energy_short(card: CardInstance) -> String:
	if screen.phase != BattleScreen.Phase.FIGHT or screen.sim == null or not screen.sim.planning or not card.data.is_castable() or screen.deck.cost_of(card) <= screen.energy:
		return ""
	return "No energy" if screen.energy <= 0 else "Needs %d energy" % screen.deck.cost_of(card)


## Why a boss or an Epic does not let you play this card of the hand, else "".
func _refusal(card: CardInstance) -> String:
	return screen.sim.card_refusal(card) if screen.phase == BattleScreen.Phase.FIGHT and screen.sim != null else ""


func _refusal_hint(title: String, reason: String) -> String:
	return "You can't use %s: %s." % [title, reason]


## The card (null = none) shakes and the hint says why it stays.
func _refuse(view: HandCard, title: String, reason: String) -> void:
	screen._hint.text = _refusal_hint(title, reason)
	if view != null:
		view.shake()
	Sfx.play("recipe_wrong")


## A card that is let go away from its place while a ban or trick is against that.
func _refuse_drag(card: CardInstance, at: Vector2) -> void:
	if screen.phase != BattleScreen.Phase.FIGHT or not screen.sim.planning or screen._busy():
		return
	if screen._slot != null and screen._slot.get_global_rect().has_point(at):
		if card.data.kind == CardData.Kind.CURSE:
			_refuse(screen._hand_view.card_of(card), card.data.display_name, "a curse can't go in the recipe slot")
		elif screen.sim.slot_refusal(card) != "":
			_refuse(screen._hand_view.card_of(card), card.data.display_name, screen.sim.slot_refusal(card))
		elif screen.sim.recipes.slot_wait():
			_refuse(screen._hand_view.card_of(card), card.data.display_name, "1 card per turn in the slot")
	elif _refusal(card) != "":
		_refuse(screen._hand_view.card_of(card), card.data.display_name, _refusal(card))


## Gold a toll takes when this card is played now.
func _toll_of(card: CardInstance) -> int:
	if screen.phase != BattleScreen.Phase.FIGHT or screen.sim == null or not card.data.is_castable():
		return 0
	if screen.sim.ban_rules == null or not screen.sim.ban_rules.status().any(func(b: Dictionary) -> bool: return b["id"] == &"toll" and not b["off"]):
		return 0
	return mini(int(BanRules.data_of(&"toll").value("gold")), screen.sim.purse)


func _short_hint(card: CardInstance) -> String:
	var text := "%s." % _energy_short(card)
	return text + " Drag it into the recipe slot for free." if screen._slots._can_slot_card(card) else text


## The card shakes, the energy row shakes red.
func _deny(card: CardInstance) -> void:
	screen._hint.text = _short_hint(card)
	var view := screen._hand_view.card_of(card)
	if view != null:
		view.shake()
	Sfx.play("recipe_wrong")
	screen._meter.deny()


## A mark on every hero whose played skill still has to cast, and the area it is aimed at,
## softly on the floor while you plan.
func _sync_queued() -> void:
	for unit: BattleUnit in screen.sim.everyone() + screen.sim.companions:
		if screen.sim.is_queued(unit) and not screen._queued.has(unit):
			screen._queued[unit] = {"area": _queued_area(unit)}
	for unit: BattleUnit in screen._queued.keys():
		var waits := not screen.sim.finished and (screen.sim.is_queued(unit) or screen.sim.is_walking_to_cast(unit))
		var token: UnitToken = screen._tokens.get(unit.id)
		var area: AimCircle = screen._queued[unit]["area"]
		if token != null:
			token.set_queued(waits, UiKit.element_color(unit.element))
		if area != null:
			area.visible = waits and screen.sim.planning
		if not waits:
			if area != null:
				area.queue_free()
			screen._queued.erase(unit)


func _clear_queued() -> void:
	for unit: BattleUnit in screen._queued:
		var area: AimCircle = screen._queued[unit]["area"]
		if area != null:
			area.queue_free()
		if screen._tokens.has(unit.id):
			screen._tokens[unit.id].set_queued(false)
	screen._queued.clear()


func _queued_area(unit: BattleUnit) -> AimCircle:
	var aim := screen.sim.queued_aim(unit)
	var shape := screen.sim.skill_aim(unit)
	if aim == BattleSim.NO_AIM or shape.is_empty():
		return null
	var area := AimCircle.new()
	area.name = "QueuedArea"
	area.shape = shape["shape"]
	area.radius = shape["radius"]
	area.origin = Vector2(screen.sim.cast_plan(unit, aim)["cell"])
	area.aim = aim
	area.color = UiKit.element_color(shape["element"])
	area.position = BoardView.aim_to_point(aim)
	area.modulate.a = 0.45
	screen._board.add_floor(area)
	return area
