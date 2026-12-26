class_name EnemyInfo
extends PanelContainer
## What an enemy is and does, left of the field: stats, element strengths, ability and statuses.
## The fight waits while it is open.

const WIDTH := 320.0
const TEXT := WIDTH - 24.0

var unit_id: String = ""


## `sim` is only read. `picture` may be null.
func setup(sim: BattleSim, unit: BattleUnit, picture: Texture2D, fighting: bool) -> EnemyInfo:
	name = "EnemyInfo"
	unit_id = unit.id
	add_theme_stylebox_override("panel", UiKit.big_panel_style())
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)

	var top := _row(column, 10)
	var portrait: Control = PortraitView.create(unit.data, Vector2(96, 96))
	if portrait == null and picture != null:
		var rect := TextureRect.new()
		rect.texture = picture
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = Vector2(96, 96)
		portrait = rect
	if portrait != null:
		top.add_child(portrait)
	var head := VBoxContainer.new()
	top.add_child(head)
	var title := UiKit.heading(unit.display_name, 19, UiKit.GOLD)
	UiKit.fit_label(title, TEXT - 106.0, 15)
	head.add_child(title)
	var kind := _row(head, 6)
	kind.add_child(HeroPanel.element_icon(unit.element, 22))
	kind.add_child(UiKit.label("%s · Lv %d" % [CardData.element_name(unit.element), unit.level], 15))
	head.add_child(UiKit.stat("heart", "%s/%s" % [UiKit.number(unit.hp), UiKit.number(unit.max_hp)], 17, UiKit.INK, "HP"))
	var block := unit.block if fighting else UnitToken.start_block(unit)
	if block > 0:
		head.add_child(UiKit.stat("block", UiKit.number(block), 15, UiKit.INK,
			"Block" if fighting else "Block at the start"))

	var bomb := unit.flags.has(TrickRules.BOMB)
	if sim.trick_rules != null and (bomb or sim.trick_rules.leader == unit):
		_trick(column, sim.trick_rules, fighting)
	if bomb: # It only waits.
		_elements(column, "Weak to", Matchup.weak_to(sim, unit))
		return self
	if UnitData.HUNT_TEXTS.has(unit.data.hunt) and unit.team == BattleSim.Team.ENEMY:
		var hunt := UiKit.label(UnitData.HUNT_TEXTS[unit.data.hunt], 15, ThreatPanel.BAN_INK)
		hunt.name = "Hunt"
		hunt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hunt.custom_minimum_size.x = TEXT
		column.add_child(hunt)

	var stats := _row(column, 18)
	stats.add_child(UiKit.stat("sword", UiKit.number(unit.attack), 17, UiKit.INK, "Attack"))
	if unit.strength_total() != 0:
		stats.add_child(UiKit.stat("up", str(unit.strength_total()), 17, UiKit.INK, "Strength"))
	stats.add_child(UiKit.stat("speed", "%s APT" % HeroPanel.hits_text(unit.hits_per_turn()), 17, UiKit.INK, "APT: attacks per turn. " + HeroPanel.STEP_TIP))
	stats.add_child(UiKit.stat("range", str(unit.attack_range), 17, UiKit.INK, "Range"))
	column.add_child(UiKit.label(HeroPanel.STEP_TIP, 15))

	if unit.team == BattleSim.Team.PLAYER: # Charmed or taken over: it plans nothing against you.
		var yours := UiKit.label("Fights for you.", 16, UiKit.BETTER)
		yours.name = "Yours"
		column.add_child(yours)
		return self
	if fighting and sim.planning:
		var plan: Dictionary = EnemyPlans.all(sim)[unit.id]
		_this_turn(column, plan)
		if DangerView.hits_you(sim, unit, plan):
			var goes := UiKit.label("Goes for %s this turn." % PlayerClassData.you_name(), 15, ThreatPanel.BAN_INK)
			goes.name = "Marked"
			column.add_child(goes)
		elif DangerView.runs_to_you(sim, unit, plan):
			var runs := UiKit.label("Runs to %s this turn." % PlayerClassData.you_name(), 15, ThreatPanel.BAN_INK)
			runs.name = "Marked"
			column.add_child(runs)

	_elements(column, "Strong against", strong_against(sim, unit.element))
	_elements(column, "Weak to", Matchup.weak_to(sim, unit))

	column.add_child(HSeparator.new())
	var ability := ability_of(unit)
	var ready_line := ""
	if unit.max_mana > 0:
		var turns := FightCards.turns_left(sim, unit) if fighting else ceili(float(unit.max_mana) / GameRules.CHARGE_PER_TURN)
		ready_line = ready_text(turns, fighting)
	var extra := extra_skills(sim, unit)
	if extra.is_empty():
		_passives(column, unit, TEXT)
		column.add_child(UiKit.heading(ability["name"], 16, UiKit.SKILL_COLOR.lightened(0.3)))
		column.add_child(RulesText.create(ability["text"], unit.element, TEXT, 15))
		if ready_line != "":
			column.add_child(UiKit.label(ready_line, 15, UiKit.GOLD))
		var after := EnemyPlans.other_ability_text(unit)
		if after != "":
			column.add_child(UiKit.heading("Next: %s" % unit.other_ability_name, 16, UiKit.SKILL_COLOR.lightened(0.3)))
			column.add_child(RulesText.create(after, unit.element, TEXT, 15))
	else:
		_skill_list(column, unit, ability, ready_line, extra)
	for effect in unit.data.on_hit_effects:
		if effect != null:
			column.add_child(RulesText.create("On hit: %s." % effect.describe(0), unit.element, TEXT, 15))

	var badges := UnitToken.badges_of(unit)
	if not badges.is_empty():
		column.add_child(HSeparator.new())
		for status: int in badges:
			var line := RulesText.create("%s: %s" % [UnitToken.status_label(status, badges[status]),
				status_text(sim.rules, status, badges[status], sim, unit)], CardData.Element.NEUTRAL, TEXT, 15)
			line.name = "Status%d" % status
			column.add_child(line)
	return self


## Always shown in advance, name and text.
func _passives(parent: Control, unit: BattleUnit, width: float) -> void:
	var rows := UnitPassives.rows(unit)
	if rows.is_empty():
		return
	var box := VBoxContainer.new()
	box.name = "Passives"
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	box.add_child(UiKit.heading("Passives", 16, ThreatPanel.TRICK_INK))
	for row in rows:
		box.add_child(RulesText.create("%s: %s" % [row["name"], row["text"]], unit.element, width, 15))


## The trick of an Epic, on its leader and on a bomb.
func _trick(parent: Control, rules: TrickRules, fighting: bool) -> void:
	var state := rules.status()
	var box := VBoxContainer.new()
	box.name = "Trick"
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	box.add_child(UiKit.heading(state["name"], 16, ThreatPanel.TRICK_INK))
	box.add_child(RulesText.create(state["text"], CardData.Element.NEUTRAL, TEXT, 15))
	if fighting and state["note"] != "":
		var note := UiKit.label(state["note"], 15, UiKit.GOLD)
		note.name = "Note"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = TEXT
		box.add_child(note)


## The extra skills of a boss in this fight; empty for everyone else.
static func extra_skills(sim: BattleSim, unit: BattleUnit) -> Array[BossSkillData]:
	if unit.data == null or unit.team != BattleSim.Team.ENEMY:
		return []
	if sim.boss_skills != null and sim.boss_skills.boss.data == unit.data:
		return sim.boss_skills.list()
	return BossSkills.of(unit.data.id, RunState.act)


## Signature and extra skills of a boss; one you never saw is a "?". Scrolls when it gets too long.
func _skill_list(parent: Control, unit: BattleUnit, ability: Dictionary, ready_line: String, extra: Array[BossSkillData]) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Skills"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_passives(list, unit, TEXT - 12.0)
	var signature := StringName("%s_signature" % unit.data.id)
	_skill(list, unit, signature, ability["name"], ability["text"], ready_line)
	for skill in extra:
		_skill(list, unit, skill.id, skill.display_name, BossSkills.text(skill), "")
	list.resized.connect(_fit.bind(scroll, list), CONNECT_DEFERRED)


func _skill(list: Control, unit: BattleUnit, id: StringName, title: String, text: String, note: String) -> void:
	var seen := SaveManager.has_seen_boss_skill(id)
	var box := VBoxContainer.new()
	box.name = "Skill_%s" % id
	box.add_theme_constant_override("separation", 0)
	list.add_child(box)
	box.add_child(UiKit.heading(title if seen else "?", 16, UiKit.SKILL_COLOR.lightened(0.3)))
	if seen:
		box.add_child(RulesText.create(text, unit.element, TEXT - 12.0, 15))
	else:
		box.add_child(UiKit.label("Not seen yet", 15, UiKit.MUTED))
	if note != "":
		box.add_child(UiKit.label(note, 15, UiKit.GOLD))


## The list takes what the screen has left under the panel.
func _fit(scroll: ScrollContainer, list: Control) -> void:
	if not is_inside_tree():
		return
	var others := get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	var room := get_viewport_rect().size.y - global_position.y - 8.0 - others
	scroll.custom_minimum_size.y = clampf(list.get_combined_minimum_size().y, 0.0, maxf(room, 80.0))
	reset_size()


## Whom it goes for this turn, how often and how hard.
func _this_turn(parent: Control, plan: Dictionary) -> void:
	var box := VBoxContainer.new()
	box.name = "ThisTurn"
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	box.add_child(UiKit.heading("This turn", 16))
	for line in turn_lines(plan):
		var label := UiKit.label(line, 15)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = TEXT
		box.add_child(label)


static func turn_lines(plan: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	var target: BattleUnit = plan["target"]
	if target != null and plan["hits"] > 0:
		lines.append("Attacks %s %d× for %s" % [_called(target), plan["hits"], UiKit.number(PlayerHp.shown_damage(target, plan["damage"]))])
	elif target != null:
		lines.append("Walks to %s" % _called(target))
	for skill: Dictionary in plan["skills"]:
		var seen: PackedStringArray = []
		for entry: Dictionary in skill["targets"]:
			var words := _called(entry["unit"])
			if entry["damage"] > 0:
				words += " %s" % UiKit.number(PlayerHp.shown_damage(entry["unit"], entry["damage"]))
			if entry.get("burn", 0) > 0:
				words += " Burn %d" % entry["burn"]
			seen.append(words + (" (stopped by Block)" if entry["stopped"] else ""))
		lines.append("%s: %s" % [skill["name"], ", ".join(seen)] if not seen.is_empty() else "Casts %s" % skill["name"])
	if lines.is_empty():
		lines.append("Does nothing")
	return lines


static func _called(unit: BattleUnit) -> String:
	return "You" if unit.is_commander else unit.display_name


## Elements this attack element is strong against.
static func strong_against(sim: BattleSim, element: int) -> Array[int]:
	var result: Array[int] = []
	for other in range(1, CardData.Element.size()):
		if Matchup.factor(sim, element, other) > 1.0:
			result.append(other)
	return result


## {"name", "text"} of what a full bar does.
static func ability_of(unit: BattleUnit) -> Dictionary:
	if not unit.ability_effects.is_empty():
		return {"name": unit.ability_name, "text": EnemyPlans.ability_text(unit)}
	return {"name": "No ability", "text": "Basic attacks only."}


static func ready_text(turns: int, fighting: bool) -> String:
	if not fighting:
		return "Ready after %d turn%s" % [turns, "" if turns == 1 else "s"]
	return "Casts at the end of this turn" if turns <= 1 else "Ready in %d turns" % turns


static func status_text(rules: GameRules, status: BattleUnit.Status, stacks: int, sim: BattleSim = null, unit: BattleUnit = null) -> String:
	# Your stacks on an enemy hit harder in later worlds (WorldGrowth).
	var grown := func(amount: int) -> int: return amount if sim == null or unit == null else WorldGrowth.dot(sim, unit, amount)
	match status:
		BattleUnit.Status.BURN:
			return "loses %d HP when the turn ends, then it is gone." % (grown.call(stacks * BattleUnit.BURN_POWER))
		BattleUnit.Status.POISON:
			return "can't be healed."
		BattleUnit.Status.REGEN:
			return "heals %d HP when the turn ends, then one point less." % (stacks * BattleUnit.REGEN_POWER)
		BattleUnit.Status.STRENGTH:
			return "every hit deals %d %s damage." % [absi(stacks), "more" if stacks >= 0 else "less"]
		BattleUnit.Status.WEAK:
			return "deals 35% less damage."
		BattleUnit.Status.THORNS:
			return "every hit on it deals %d damage back." % (grown.call(stacks * BattleUnit.THORNS_POWER))
		BattleUnit.Status.SILENCE:
			return "its skill makes no progress."
		BattleUnit.Status.STUN:
			return "skips its attacks, walking and skill."
		BattleUnit.Status.SHOCK:
			return "takes %d%% more damage." % roundi((rules.shock_factor - 1.0) * 100.0)
		BattleUnit.Status.RAGE:
			return "attacks %d times more per turn and has %d Strength more. Its SKILL can't be cast." % [
				roundi(BattleUnit.RAGE_HITS), BattleUnit.RAGE_STRENGTH]
		BattleUnit.Status.SLOW:
			var fewer := roundi(BattleUnit.SLOW_BOSS_HITS if unit != null and unit.is_boss else BattleUnit.SLOW_HITS)
			return "attacks %d time%s fewer per turn." % [fewer, "" if fewer == 1 else "s"]
		BattleUnit.Status.BLIND:
			return "%d%% of its attacks miss." % roundi(BattleUnit.BLIND_MISS * 100.0)
	return ""


func _row(parent: Control, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


func _elements(parent: Control, text: String, elements: Array[int]) -> void:
	var row := _row(parent, 6)
	row.name = text.replace(" ", "")
	var label := UiKit.label(text, 15)
	label.custom_minimum_size.x = 120
	row.add_child(label)
	for element in elements:
		var icon := HeroPanel.element_icon(element, 22)
		icon.tooltip_text = CardData.element_name(element)
		row.add_child(icon)
	if elements.is_empty():
		row.add_child(UiKit.label("Nothing", 15))
