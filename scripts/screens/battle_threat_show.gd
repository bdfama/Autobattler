class_name BattleThreatShow
extends RefCounted
## The gold of the fight and what the bans of a boss and the tricks of an Epic do on screen.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## The bans and tricks stand under the boss rule, or under the names of the enemies.
func _place_threats() -> void:
	var top := screen.MONITOR_AT.y
	var panels := screen._rounds.right_bottom()
	if panels > 0.0:
		top = panels + 4.0
	elif screen._foes.visible:
		top = screen._foes.position.y + screen._foes.get_minimum_size().y + 4.0
	if not is_equal_approx(screen._threats.top, top):
		screen._threats.top = top
	_make_room_for_bench()


## The bench places move down under tall panels, but stay above the buttons.
func _make_room_for_bench() -> void:
	var bench := screen._bench_places
	if bench == null or not screen.preparing():
		return
	var low := screen._rounds.right_bottom() if screen._threats.is_empty() else screen._threats.bottom()
	var last := screen.BENCH_END - bench.get_combined_minimum_size().y
	bench.position.y = clampf(low + 6.0, screen.BENCH_TOP, maxf(screen.BENCH_TOP, last))


## The rail and the damage monitor keep clear of the boss rule panel and of each other.
func _place_side_panels() -> void:
	_place_threats()
	var panels := screen._rounds.right_bottom()
	var top := panels + 6.0 if panels > 0.0 else screen.MONITOR_AT.y
	screen._rail.set_top(maxf(top, ChargeRail.TOP))
	if not screen._threats.is_empty():
		top = screen._threats.bottom() + 4.0
	screen._stats.position = Vector2(minf(screen.MONITOR_AT.x, screen._rail.position.x - 6.0 - screen.MONITOR_WIDTH), top)


## The gold of this fight beside the gold in the header; hidden until something is earned.
func _add_earned_stat() -> void:
	screen._earned_stat = UiKit.stat("coin", "+0", 20, UiKit.COIN_COLOR, screen.GOLD_TIP)
	screen._earned_stat.name = "Earned"
	screen._earned_stat.visible = false
	screen._header.add_child(screen._earned_stat)
	screen._header.move_child(screen._earned_stat, screen._header.get_node("Gold").get_index() + 1)


func _show_earned(amount: int) -> void:
	screen._earned = amount
	(screen._earned_stat.get_node("Value") as Label).text = "+%s" % UiKit.number(amount)
	screen._earned_stat.visible = amount > 0


## A coin and "+n" over the enemy it came from, else the hero, else the recipe slot or You.
func _on_gold(event: Dictionary) -> void:
	_show_earned(screen._earned + int(event["amount"]))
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
	screen.add_child(pop)
	pop.size = pop.get_combined_minimum_size()
	pop.position = _free_pop_place(origin - Vector2(pop.size.x / 2.0, pop.size.y), pop.size)
	screen._gold_pops.append(pop)
	UiKit.float_away(pop)
	screen._number_left = maxf(screen._number_left, 1.1)
	screen._play._sound("coin", -6.0, 120)


## Above the damage numbers of a unit.
func _gold_origin(event: Dictionary) -> Vector2:
	for id: String in [event["at"], event["unit"]]:
		var token: UnitToken = screen._tokens.get(id)
		if token != null:
			return token.head() + Vector2(0, -28)
	if event["kind"] == GoldRules.RECIPE and screen._slot != null and screen._slot.visible:
		return screen._slot.global_position + Vector2(screen._slot.size.x / 2.0, 0)
	return screen._you_figure.chest() + Vector2(0, -70)


## The nearest place at or above `from` where no other coin is, under the header.
func _free_pop_place(from: Vector2, area: Vector2) -> Vector2:
	screen._gold_pops = screen._gold_pops.filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.is_queued_for_deletion())
	var top := UiKit.HEADER_HEIGHT + 6.0
	var first := Vector2(clampf(from.x, 4.0, screen.size.x - area.x - 4.0), maxf(from.y, top))
	for column: int in [0, 1, -1, 2, -2, 3, -3]:
		for row in 4:
			var at := first + Vector2(column * (area.x + 8.0), -row * (area.y + 2.0))
			var rect := Rect2(at, area)
			if at.y >= top and at.x >= 0.0 and at.x + area.x <= screen.size.x \
					and not screen._gold_pops.any(func(p: Control) -> bool: return rect.intersects(Rect2(p.position, p.size))):
				return at
	return first


## The freezer picks its cards of this turn once they are in the hand.
func _freeze_hand() -> void:
	if screen.sim.trick_rules != null:
		screen.sim.trick_rules.freeze(screen.deck.hand)


## The gold you would keep if the fight ended now.
func _show_gold() -> void:
	(screen._header.get_node("Gold/Value") as Label).text = str(RunState.gold - mini(screen.sim.gold_lost(), RunState.gold))


## Chips, marks on the units and the gold follow the state of the sim.
func _sync_threats() -> void:
	_show_gold()
	screen._threats.show_fight(screen.sim)
	var trick := screen.sim.trick_rules
	var hostage := screen.sim.ban_rules.hostage if screen.sim.ban_rules != null else null
	for unit in screen.sim.units:
		var token: UnitToken = screen._tokens.get(unit.id)
		if token == null:
			continue
		token.set_captured(unit == hostage)
		if trick != null:
			token.set_locked(unit == trick.jailed)
			token.set_countdown(trick.turns_to_blast(screen.sim) if unit == trick.bomb else 0)
			if unit == trick.leader:
				token.set_title(trick.data.display_name if trick.works() else "")


func _on_ban(event: Dictionary) -> void:
	var data := BanRules.data_of(event["id"])
	screen._threats.show_fight(screen.sim)
	screen._threats.flash(event["id"])
	match event["step"]:
		&"on":
			var title := data.title(event["element"])
			screen._stage._float_note(screen.sim.ban_rules.boss.id, title, ThreatPanel.BAN_INK)
			screen._play._sound("recipe_wrong", -4.0, 300)
			screen._write("[color=#ff8a7a]%s: %s[/color]" % [title, data.describe(event["element"])])
		&"toll":
			_pop_gold(-event["amount"], screen._you_figure.chest() + Vector2(0, -70))
			screen._play._sound("coin", -6.0, 120)
		&"spent":
			screen._stage._float_note("player", "No Detonates left", ThreatPanel.BAN_INK)
			screen._play._sound("recipe_wrong", -4.0, 300)
		&"hold":
			screen._stage._float_note(event["unit"], "Hostage!", ThreatPanel.BAN_INK)
			screen._fx.rise(screen._stage._token_center(event["unit"]), ThreatPanel.BAN_TRIM)
			screen._write("[color=#ff8a7a]%s is held hostage.[/color]" % screen._name_of(event["unit"]))
		&"free":
			screen._stage._float_note(event["unit"], "Free again!", UiKit.BETTER)
			screen._fx.rise(screen._stage._token_center(event["unit"]), BattleFx.LIGHT_GLOW)
			screen._play._sound("relic")
			screen._write("[color=#7fe08a]%s is free again.[/color]" % screen._name_of(event["unit"]))
		&"end":
			screen._write("[color=#7fe08a]%s is over.[/color]" % data.display_name.format({"element": "Element"}))


## Dummy effects made of what other effects use.
func _on_trick(event: Dictionary) -> void:
	var rules := screen.sim.trick_rules
	var leader: String = event["unit"]
	var amount: int = event.get("amount", 0)
	screen._threats.show_fight(screen.sim)
	screen._threats.flash(event["id"])
	if event["step"] in [&"curse", &"steal", &"freeze", &"lock", &"bomb"] and screen._tokens.has(leader):
		screen._tokens[leader].play_cast(Vector2i(-1, -1), screen.pace())
	match event["step"]:
		&"curse":
			screen._stage._float_note(leader, "+1 %s" % rules.data.curse.display_name, ThreatPanel.TRICK_INK)
			screen._fx.rise(screen._stage._token_center(leader), ThreatPanel.TRICK_TRIM)
			screen._play._sound("recipe_miss", -6.0)
		&"steal":
			_pop_gold(-amount, screen._you_figure.chest() + Vector2(0, -70))
			screen._stage._float_note(leader, "Steals %d gold" % amount, UiKit.COIN_COLOR)
			screen._play._sound("coin", -2.0)
			screen._write("[color=#ffa45c]%s steals %d gold.[/color]" % [screen._name_of(leader), amount])
		&"return":
			_pop_gold(amount, screen._stage._token_point(leader) + Vector2(0, -40))
			screen._play._sound("coin", 0.0)
			screen._write("[color=#7fe08a]You get %d gold back.[/color]" % amount)
		&"lost":
			screen._stage._float_note(leader, "%d gold is gone" % amount, UiKit.WORSE)
			screen._write("[color=#ff8a8a]%d gold is gone for good.[/color]" % amount)
		&"freeze":
			screen._fx.rise(screen._stage._token_center(leader), HandCard.ICE)
			screen._stage._float_note(leader, "Freezes %d" % amount, HandCard.ICE)
			screen._play._sound("reaction", -4.0)
		&"lock", &"unlock":
			var locks: bool = event["step"] == &"lock"
			screen._stage._float_note(event["target"], "Skill locked" if locks else "Unlocked", ThreatPanel.TRICK_INK if locks else UiKit.BETTER)
			screen._fx.rise(screen._stage._token_center(event["target"]), ThreatPanel.TRICK_TRIM if locks else BattleFx.LIGHT_GLOW)
			screen._play._sound("recipe_stop")
		&"tax":
			screen._stage._float_note("player", "Tax: %d energy" % amount, ThreatPanel.TRICK_INK)
		&"bomb":
			_add_bomb(event)
		&"explode":
			var at := screen._stage._token_center(event["target"])
			screen._fx.explosion(at, 1.8)
			screen._fx.shake(12.0, 0.5)
			screen._stage._float_note(event["target"], "Boom!", ThreatPanel.TRICK_INK)
			screen._play._sound("recipe_boom")
			for id: String in event["targets"]:
				screen._fx.shot_hit(screen._stage._token_center(id), ThreatPanel.TRICK_INK)
			screen._write("[color=#ffa45c]The bomb explodes: %d%% of max HP.[/color]" % amount)
		&"end":
			screen._write("[color=#7fe08a]The %s is stopped.[/color]" % rules.data.display_name)


## The bomb of a Bomber stands on the field like an enemy, its turns in big digits.
func _add_bomb(event: Dictionary) -> void:
	var unit := screen._unit_by_id(event["target"])
	if unit == null or screen._tokens.has(unit.id):
		return
	var token := UnitToken.new()
	token.setup(unit.display_name, unit.element, unit.data.art, 1, true)
	token.unit_id = unit.id
	token.mouse_filter = Control.MOUSE_FILTER_PASS
	token.tooltip_text = "%s\n%s" % [unit.display_name, screen.sim.trick_rules.status()["text"]]
	token.clicked.connect(screen._look.show_enemy.bind(unit.id))
	screen._board.add_token(token, event["cell"])
	screen._tokens[unit.id] = token
	token.set_hp(event["hp"], unit.max_hp)
	token.fade_in()
	screen._fx.rise(screen._stage._token_center(unit.id), ThreatPanel.TRICK_INK)
	screen._play._sound("recipe_put")
