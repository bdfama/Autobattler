class_name BattleStage
extends RefCounted
## What units do on the field during the playback: walking, jumping, skills, spells and short words.
## Part of BattleScreen, which keeps the state.

var screen: BattleScreen


func _init(owner_screen: BattleScreen) -> void:
	screen = owner_screen


## A short word over a unit or the You bar.
func _float_note(unit_id: String, text: String, color: Color) -> void:
	if unit_id == "player":
		screen._you_figure.pop_note(text.replace("\n", ", "), color)
		return
	var token: UnitToken = screen._tokens.get(unit_id)
	if token != null:
		token.pop_note(text, color)


## Block that was taken away: a shield with a minus number, no words.
func _float_block_lost(unit_id: String, lost: int) -> void:
	var text := "-%s" % UiKit.number(lost)
	if unit_id == "player":
		screen._you_figure.pop_blocked(text)
	elif screen._tokens.has(unit_id):
		screen._tokens[unit_id].pop_blocked(text)


## True if the text of a "buff" event is bad for who gets it.
static func is_bad_note(text: String) -> bool:
	if text.contains("damage taken") or text.contains("miss chance") or text.contains("does not wear off"):
		return not text.begins_with("-")
	return text.begins_with("-")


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
				and (screen._tokens.has(id) or id == "player") and not reached.has(id):
			reached.append(id)
		if later["type"] == "damage" and screen._tokens.has(id) and not targets.has(id):
			var unit := screen._unit_by_id(id)
			if unit != null and unit.team == BattleSim.Team.ENEMY:
				targets.append(id)
	var fireballs := card.element == CardData.Element.FIRE and not friendly and not targets.is_empty()
	if not fireballs:
		if aimed:
			AimCircle.pulse(screen._board, aim, radius, UiKit.element_color(card.element), shape)
		if friendly:
			for id in reached:
				screen._fx.rise(_token_center(id), UiKit.element_color(card.element))
			if reached.is_empty() and aimed:
				screen._fx.rise(_aim_center(aim), UiKit.element_color(card.element))
			return false
		var points: Array[Vector2] = []
		for id in reached:
			points.append(_token_center(id))
		if line:
			var debuff := group == CardData.SpellGroup.DEBUFF
			_along_line(aim, shape, radius, func(at: Vector2, index: int) -> void:
				var hit: Array[Vector2] = []
				if index == 1:
					hit = points # The units get their own effect once.
				screen._fx.impact(card.element, at, hit, AimCircle.half_axes(minf(radius, 1.0)), debuff))
		elif aimed:
			screen._fx.impact(card.element, _aim_center(aim), points, AimCircle.half_axes(radius),
				group == CardData.SpellGroup.DEBUFF)
		elif card.element == CardData.Element.WATER:
			for target in targets:
				screen._fx.splash(_token_center(target))
		elif card.element == CardData.Element.NEUTRAL:
			for target in targets:
				screen._fx.slash(_token_center(target))
		return false
	screen._write("You cast [b]%s[/b]" % event["name"])
	screen._fx_hold = true
	var origin := _token_center("player")
	var on_water := func(target: String) -> bool:
		var unit := screen._unit_by_id(target)
		return unit != null and unit.element == CardData.Element.WATER
	var land := func() -> void:
		screen._play._apply_events(rest)
		screen._hit_stop()
	if aimed:
		var at := _aim_center(aim)
		screen._fx.fireball(origin, at, func() -> void:
			AimCircle.pulse(screen._board, aim, radius, UiKit.element_color(card.element), shape)
			if line:
				_along_line(aim, shape, radius, func(spot: Vector2, _index: int) -> void:
					screen._fx.explosion(spot, 0.9))
			else:
				screen._fx.explosion(at, 1.0 + 0.4 * radius)
			for target in targets:
				if on_water.call(target):
					screen._fx.steam_burst(_token_center(target))
			land.call())
		return true
	var landed := [0]
	for n in targets.size():
		var target := targets[n]
		var steams: bool = on_water.call(target)
		var impact := func() -> void:
			var at := _token_center(target)
			screen._fx.explosion(at, 1.0)
			if steams:
				screen._fx.steam_burst(at)
			landed[0] += 1
			if landed[0] == targets.size():
				land.call()
		screen._after(0.09 * n, func() -> void:
			screen._fx.fireball(origin, _token_center(target), impact))
	return true


func _aim_center(aim: Vector2) -> Vector2:
	return screen._fx.to_local(screen._board.global_position + BoardView.aim_to_point(aim))


## Calls `burst(at, index)` at 3 to 5 spots along the line, one shortly after the other.
func _along_line(aim: Vector2, shape: CardData.AimShape, radius: float, burst: Callable) -> void:
	if shape == CardData.AimShape.CROSS:
		_along_cross(aim, AimCircle.cross_reach(radius), burst)
		return
	var row := shape == CardData.AimShape.ROW
	var length := BattleSim.BOARD_WIDTH if row else BattleSim.BOARD_HEIGHT
	var count := clampi(roundi(length / 2.0), 3, 5)
	for i in count:
		var along := -0.5 + length * (i + 0.5) / count
		var at := _aim_center(Vector2(along, aim.y) if row else Vector2(aim.x, along))
		if i == 0:
			burst.call(at, i)
		else:
			screen._after(0.08 * i, burst.bind(at, i))


## A burst on the middle of a cross, then outwards along both arms. Only the middle is `index` 1,
## the one that carries the effect on the units.
func _along_cross(aim: Vector2, reach: int, burst: Callable) -> void:
	var middle := aim.round()
	var floor_area := Rect2(-0.5, -0.5, BattleSim.BOARD_WIDTH, BattleSim.BOARD_HEIGHT)
	burst.call(_aim_center(middle), 1)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for i in range(1, reach + 1):
			if floor_area.has_point(middle + way * i):
				screen._after(0.08 * i, burst.bind(_aim_center(middle + way * i), 0))


## Real seconds between two steps of a unit, so that steps in a row join into one glide.
## A runner's glide never takes longer than its own, shorter step.
func step_seconds(unit_id: String) -> float:
	var unit := screen._unit_by_id(unit_id)
	var ticks := float(unit.move_ticks)
	if runs(unit):
		ticks = minf(ticks, MoveRules.step_time(screen.sim, unit, MarkRules.RUN))
	return ticks / BattleSim.TICKS_PER_SECOND / screen.pace()


## A marked walker on its way to You, the step that gets it there included: its steps are quicker.
func runs(unit: BattleUnit) -> bool:
	var marks := screen.sim.marks
	return unit != null and marks != null and marks.goes_for_you(unit) and marks.kind_of(unit) == MarkRules.Kind.WALKER


## Moves a token from where it is now to its cell at a steady pace. The walk ends if no
## next step follows within a tick.
func _glide(token: UnitToken, time: float) -> void:
	_stop_glide(token)
	var tween := token.create_tween()
	tween.tween_property(token, "position", screen._board.token_position(token, token.cell), time)
	tween.tween_interval(1.0 / BattleSim.TICKS_PER_SECOND / screen.pace())
	tween.tween_callback(token.stop_walk)
	screen._glides[token.unit_id] = tween


func _stop_glide(token: UnitToken) -> void:
	var tween: Tween = screen._glides.get(token.unit_id)
	if tween != null:
		tween.kill()
	screen._glides.erase(token.unit_id)
	token.stop_walk()


## An Assassin leaps in an arc to its new cell and lands in a puff of dust.
func _on_jump(event: Dictionary) -> void:
	var token: UnitToken = screen._tokens.get(event["unit"])
	if token == null:
		return
	_stop_glide(token)
	var start := screen._board.token_position(token, event["from"])
	var end := screen._board.token_position(token, event["to"])
	var landing := screen._board.global_position + BoardView.cell_center(event["to"])
	token.cell = event["to"]
	token.position = start
	token.set_meta(&"jumping", true)
	var tween := token.create_tween()
	tween.tween_method(func(share: float) -> void:
		token.position = start.lerp(end, share) - Vector2(0, sin(share * PI) * screen.JUMP_HEIGHT), 0.0, 1.0, screen.JUMP_SECONDS / screen.pace())
	tween.tween_callback(func() -> void:
		token.remove_meta(&"jumping")
		screen._marks.puff(landing))
	screen._glides[token.unit_id] = tween


## A unit that attacks, casts or falls while on its way covers the rest quickly.
func _hurry_glide(token: UnitToken) -> void:
	if token.has_meta(&"jumping"):
		return
	token.stop_walk()
	var tween: Tween = screen._glides.get(token.unit_id)
	if tween != null and tween.is_running() \
			and not token.position.is_equal_approx(screen._board.token_position(token, token.cell)):
		_glide(token, 0.1 / screen.pace())


## Status chips over a unit; the full names are in its tooltip.
func _show_statuses(unit_id: String) -> void:
	var token: UnitToken = screen._tokens.get(unit_id)
	var unit := screen._unit_by_id(unit_id)
	if token != null and unit != null:
		token.show_unit(unit)


## A hero casts an equipped skill or a fused combo: play its effect on the targets.
func _on_skill(event: Dictionary) -> void:
	var caster: UnitToken = screen._tokens.get(event["unit"])
	if caster != null:
		caster.play_cast(_cell_of(event.get("target", "")), screen.pace())
		_hurry_glide(caster)
		var owner_unit := screen._unit_by_id(event["unit"])
		caster.set_mana(0, owner_unit.max_mana if owner_unit != null else 1)
		caster.pop_number(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
	elif _from_you(event["unit"]):
		if event["unit"] == "player":
			screen._you_bar.set_mana(0, screen.sim.commander.max_mana)
		screen._you_figure.cast(screen.pace())
		screen._you_figure.pop(event["name"], UiKit.SKILL_COLOR.lightened(0.3))
	var by := screen.sim.find_unit(event["unit"])
	if event.has("area") and by != null and by.team == BattleSim.Team.PLAYER:
		AimCircle.flash(screen._board, event["area"], UiKit.element_color(by.element))
	var color := "#c9b8ff" if event["combo"] else "#5ab4ff"
	screen._write("[color=%s]%s casts [b]%s[/b]%s[/color]" % [color, screen._name_of(event["unit"]), event["name"], "  (%s!)" % event.get("kind", "combo") if event["combo"] else ""])
	screen._fx.skill(String(event["fx"]), _token_center(event["unit"]), _effect_points(event), event["combo"])
	if event["combo"] and not screen._busy():
		screen._hit_stop()


## A second element on a marked enemy: the combo effect with its name.
func _on_reaction(event: Dictionary) -> void:
	var token: UnitToken = screen._tokens.get(event["target"])
	if token != null:
		token.pop_number(event["name"], Color("ffe9a8"), 16)
	screen._play._sound("reaction", -2.0)
	screen._write("[color=#ffe9a8]Reaction: [b]%s[/b] on %s[/color]" % [event["name"], screen._name_of(event["target"])])
	screen._fx.skill(String(event["fx"]), _token_center(event["unit"]), _effect_points(event), true)


## Where a skill or reaction lands: allies, all foes or the target.
func _effect_points(event: Dictionary) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var caster := screen.sim.find_unit(event["unit"])
	for unit in screen.sim.units:
		if not screen._tokens.has(unit.id):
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
	var unit := screen.sim.find_unit(unit_id) if screen.sim != null else null
	return unit != null and unit.companion


## The player's cell outside the board; (-1, -1) for units without a token.
func _cell_of(unit_id: String) -> Vector2i:
	if unit_id == "player":
		return BattleSim.PLAYER_CELL
	var token: UnitToken = screen._tokens.get(unit_id)
	return token.cell if token != null else Vector2i(-1, -1)


## The same on the screen.
func _token_point(unit_id: String) -> Vector2:
	return screen._fx.to_global(_token_center(unit_id))


func _token_center(unit_id: String) -> Vector2:
	if _from_you(unit_id):
		return screen._fx.to_local(screen._you_figure.chest())
	var token: UnitToken = screen._tokens.get(unit_id)
	if token == null:
		return Vector2.ZERO
	return screen._fx.to_local(token.global_position + token.size / 2.0)
