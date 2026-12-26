class_name BossRulePanel
extends PanelContainer
## The boss of this world and its one rule (BossRuleData): on the map from the start of the
## world, beside the board while you place, and in the fight as a small panel with the state.

const DANGER := Color("ff6b5a")
const SOON_TURNS := 1

var _text: RichTextLabel
var _state: HBoxContainer
var _shown: String = "" ## What _state shows now, so it is only rebuilt when that changes.
var _gain: Label ## What a growing boss gains at the start of the next turn.
var _next: Label ## The extra skill of this turn's fighting.
var _passives: Label ## The names; the texts are in the tooltip.
var _list: Array[Dictionary] = []


## Width of the passive names once the fight has narrowed the panel.
const FIGHT_NAMES := 196.0


## Null for an encounter without a rule. `width` in pixels, `act` picks the form; `passives` as
## PassiveLines.of_boss().
static func create(encounter: EncounterData, act: int, width: float, passives: Array[Dictionary] = []) -> BossRulePanel:
	if encounter == null or encounter.rule == null or encounter.enemies.is_empty():
		return null
	var panel := BossRulePanel.new()
	panel._build(encounter, act, width)
	panel._add_passives(passives, width)
	return panel


func _add_passives(passives: Array[Dictionary], width: float) -> void:
	if passives.is_empty():
		return
	_list = passives
	tooltip_text += "\nPassives:\n%s" % PassiveLines.texts(passives)
	_passives = UiKit.label("Passives: %s" % PassiveLines.names(passives), 15, ThreatPanel.TRICK_INK)
	_passives.name = "Passives"
	_passives.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passives.custom_minimum_size.x = width - 24.0
	_passives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := _text.get_parent()
	column.add_child(_passives)
	column.move_child(_passives, _text.get_index() + 1)


## While preparing under little room: title, name and passives; the rule stays in the tooltip.
func set_short() -> void:
	_text.visible = false
	reset_size()


## Shows the first `limit` passive names and "+n"; all of them with 0.
func limit_passives(limit: int) -> void:
	if _passives != null:
		_passives.text = "Passives: %s" % PassiveLines.short_names(_list, limit)
		reset_size()


func _build(encounter: EncounterData, act: int, width: float) -> void:
	name = "BossRule"
	var rule := encounter.rule
	var unit := encounter.enemies[0].unit
	custom_minimum_size.x = width
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "%s (%s)\n%s: %s" % [unit.display_name, BossRuleData.form_name(act), rule.display_name, rule.text(act)]
	var extra := BossSkills.of(unit.id, act)
	if not extra.is_empty():
		var names := PackedStringArray([unit.ability_name if SaveManager.has_seen_boss_skill(StringName("%s_signature" % unit.id)) else "?"])
		for skill in extra:
			names.append(skill.display_name if SaveManager.has_seen_boss_skill(skill.id) else "?")
		tooltip_text += "\nSkills: %s" % ", ".join(names)
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.94), UiKit.TRIM, 2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 7
	style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	top.add_child(MultView.element_icon(unit.element, 20))
	top.add_child(UiKit.heading(rule.display_name, 16))
	var who := UiKit.label("%s, %s" % [unit.display_name, BossRuleData.form_name(act).to_lower()], 15, UiKit.INK)
	who.name = "Who"
	top.add_child(who)
	_text = RulesText.create(rule.text(act), CardData.Element.NEUTRAL, width - 24.0, 15)
	_text.name = "Text"
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_text)
	_state = HBoxContainer.new()
	_state.name = "State"
	_state.add_theme_constant_override("separation", 5)
	_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state.visible = false
	column.add_child(_state)
	_gain = UiKit.label("", 15, UiKit.INK)
	_gain.name = "Gain"
	_gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gain.visible = false
	column.add_child(_gain)
	_next = UiKit.label("", 16, DANGER)
	_next.name = "Next"
	_next.mouse_filter = Control.MOUSE_FILTER_PASS
	_next.visible = false
	column.add_child(_next)


## In the planning: which extra skill comes in the fighting of this turn, "?" until you saw it.
func show_next(sim: BattleSim) -> void:
	var skill: BossSkillData = sim.boss_skills.next() if sim.planning and sim.boss_skills != null else null
	var seen := skill != null and SaveManager.has_seen_boss_skill(skill.id)
	var text := "" if skill == null else "This turn: %s" % (skill.display_name if seen else "?")
	if text == _next.text and _next.visible == (skill != null):
		return
	_next.text = text
	_next.visible = skill != null
	_next.tooltip_text = "" if skill == null else BossSkills.text(skill) if seen else "Not seen yet"
	reset_size()


## In the fight: the state instead of the text, which stays in the tooltip.
func show_status(status: Dictionary) -> void:
	if not _state.visible:
		_text.visible = false
		_state.visible = true
		# Narrow, so it stays left of the hero tiles; the name is in the tooltip.
		(find_child("Who", true, false) as Control).visible = false
		custom_minimum_size.x = 0
		if _passives != null:
			_passives.custom_minimum_size.x = FIGHT_NAMES
		# Wrapped labels know their height only once laid out.
		minimum_size_changed.connect(reset_size)
		_gain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_gain.custom_minimum_size.x = FIGHT_NAMES
		reset_size()
	var line := _line_of(status)
	var gain := gain_line(status.get("next", {}))
	var key := str(line) + str(status.get("elements", [])) + gain
	if key == _shown:
		return
	_shown = key
	_gain.text = gain
	_gain.visible = gain != ""
	for child in _state.get_children():
		_state.remove_child(child)
		child.queue_free()
	for element: int in status.get("elements", []):
		if element != CardData.Element.NEUTRAL:
			_state.add_child(MultView.element_icon(element, 20))
	_state.add_child(UiKit.label(line[0], 16, DANGER if line[1] else UiKit.INK))
	reset_size() # Also shrinks again: what lies below follows bottom().


## Where the panel ends on screen, with the text it has now.
func bottom() -> float:
	return position.y + get_combined_minimum_size().y


## "" for a boss that does not grow; `gains` as BossGrowth.gains().
static func gain_line(gains: Dictionary) -> String:
	var words := PackedStringArray()
	for key: String in gains:
		words.append("+%d %s" % [gains[key], key.capitalize()])
	return "" if words.is_empty() else "Next turn: %s" % ", ".join(words)


## [text, whether it is a warning]
static func _line_of(status: Dictionary) -> Array:
	match status["id"]:
		&"devour":
			var left: int = status["turns_left"]
			var words := "Bite in %d turns" % left
			if left <= 2:
				words = "Bite at the end of %s turn" % ("this" if left <= 1 else "next")
			if status["would_choke"]:
				return ["%s:\nhe will choke" % words, false] # Two lines: one would reach the hero tiles.
			return [words, left <= SOON_TURNS]
		&"six_hands":
			return ["%d of %d hands closed" % [status["closed"], status["hands"]], status["closed"] > 0]
		&"fair_duel":
			return ["His hits: x%.1f" % status["factor"], status["factor"] >= status["cap"] - 0.05]
		&"dizzying_dust":
			return ["%d / %d Chain cards" % [status["count"], status["cards"]], status["count"] >= status["cards"]]
	return ["", false]


## The word that pops over the boss for a `boss_rule` event; "" for none.
static func note_of(event: Dictionary) -> String:
	match event["step"]:
		&"bite":
			return "Devour!"
		&"choke":
			return "Chokes!"
		&"hand_open":
			return "Hand opened"
		&"hand_close":
			return "Hand closed"
		&"strike":
			return "Strikes back!"
		&"dizzy":
			return "Dizzy!"
		&"grow":
			return "Grows!"
	return ""
