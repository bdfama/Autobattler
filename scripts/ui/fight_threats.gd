class_name FightThreats
extends VBoxContainer
## The bans of the boss or the trick of an Epic beside the field: with their rule while you prepare, as
## chips with a live note in the fight ("Thief  12 gold stolen, 2 turns left"). The full text is the tooltip.

const PLAN_RIGHT := 1268.0
const PLAN_WIDTH := 380.0
## Left of the hero tiles.
const FIGHT_RIGHT := 1140.0
## A chip that gets wider puts its note on a second line.
const LINE_WIDTH := 256.0
const FONT := 15
const PAD := 12.0
const SIGN := 14
const OFF_INK := Color("9aa7a8")

## Distance from the top of the screen, below the panel of the boss.
var top: float = 56.0:
	set(value):
		top = value
		place()
## How many passive names a list shows before "+n"; 0 = all of them.
var passive_limit: int = 0:
	set(value):
		if value == passive_limit:
			return
		passive_limit = value
		_rebuild()
## While preparing: the bans and tricks keep only their title, the text stays in the tooltip.
var titles_only: bool = false:
	set(value):
		if value == titles_only:
			return
		titles_only = value
		_rebuild()
## With titles only: they stand side by side.
var titles_in_row: bool = false:
	set(value):
		if value == titles_in_row:
			return
		titles_in_row = value
		_rebuild()
## Right edge in the fight; further left when hero tiles would lie under it.
var fight_right: float = FIGHT_RIGHT:
	set(value):
		if value != fight_right:
			fight_right = value
			place()
var _fighting: bool = false
var _look: BattleSim
var _later: BattleSim
## The rows as last shown, so chips are only built again when something changed.
var _shown: Array[Dictionary] = []


func _init() -> void:
	name = "Threats"
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 2


## The rules of the fight that is coming. `look` has not started; `later` looks at round 2.
func show_plan(look: BattleSim, later: BattleSim = null) -> void:
	_fighting = false
	_look = look
	_later = later
	_clear()
	for from: BattleSim in ([look] if later == null else [look, later]):
		for row in rows_of(from):
			var panel := ThreatPanel.trick(from.trick_rules.data, RunState.act, PLAN_WIDTH) if row["trick"] \
				else ThreatPanel.ban(row, PLAN_WIDTH)
			panel.name = "Threat_%s" % row["id"]
			(panel.find_child("Text", true, false) as Control).visible = not titles_only
			if row["off"]:
				var note := UiKit.label(row["note"], FONT, UiKit.BETTER)
				note.name = "Note"
				note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				panel.get_child(0).add_child(note)
			add_child(panel)
	if titles_in_row and get_child_count() > 1:
		_stand_in_row()
	_add_elite_passives(look, later)
	place()


func _stand_in_row() -> void:
	var row := HBoxContainer.new()
	row.name = "Titles"
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panels := get_children()
	for panel: Control in panels:
		remove_child(panel)
		panel.custom_minimum_size.x = floorf((PLAN_WIDTH - 4.0 * (panels.size() - 1)) / panels.size())
		row.add_child(panel)
	add_child(row)


## One panel for the passives of every Elite, a line each; their texts are in the tooltip.
func _add_elite_passives(look: BattleSim, later: BattleSim) -> void:
	var lines := PackedStringArray()
	var texts := PackedStringArray()
	var rows := passive_rows(look)
	if later != null:
		# What a win switched off belongs to the first Elite of the whole fight only.
		var first_had_elite := look.units.any(func(u: BattleUnit) -> bool: return u.is_elite)
		for row in passive_rows(later, not first_had_elite):
			row["name"] = "%s (Round 2)" % row["name"]
			rows.append(row)
	for row in rows:
		lines.append("%s: %s" % [row["name"], PassiveLines.short_names(row["list"], passive_limit)])
		texts.append("%s\n%s" % [row["name"], row["text"]])
	if lines.is_empty():
		return
	var panel := ThreatPanel.passives("Elite passives", "\n".join(lines), "\n".join(texts), PLAN_WIDTH)
	panel.name = "Threat_passives"
	add_child(panel)


func _rebuild() -> void:
	if _fighting:
		var rows := _shown
		_clear()
		for row in rows:
			add_child(_passive_chip(row) if row.has("passive") else _chip(row))
		place()
	elif _look != null:
		show_plan(_look, _later)


## The state now; call it as often as you like.
func show_fight(sim: BattleSim) -> void:
	var rows := rows_of(sim)
	rows.append_array(passive_rows(sim))
	if _fighting and rows == _shown:
		return
	_fighting = true
	_shown = rows
	_clear()
	for row in rows:
		add_child(_passive_chip(row) if row.has("passive") else _chip(row))
	place()


## {"id", "name", "text", "note", "off", "trick"} of everything that works against you in this fight.
static func rows_of(sim: BattleSim) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if sim.ban_rules != null:
		for ban in sim.ban_rules.status():
			var note: String = ban["note"]
			if ban["off"] and ban["turns_left"] > 0:
				note = "Off, starts in %s" % BanRules._turns(ban["turns_left"])
			elif ban["off"] and ban["id"] == &"hostage" and sim.ban_rules.boss.is_alive():
				note = "Back in the fight"
			rows.append({"id": ban["id"], "element": ban["element"], "name": ban["name"], "text": ban["text"], "note": note,
				"off": ban["off"], "trick": false})
	if sim.trick_rules != null:
		var trick := sim.trick_rules.status()
		rows.append({"id": trick["id"], "name": trick["name"], "text": trick["text"], "note": trick["note"],
			"off": not trick["active"], "trick": true})
	return rows


## An Elite's passives, a row per living enemy that has any; a boss's stand on its own panel.
static func passive_rows(sim: BattleSim, breaks: bool = true) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for unit in sim.living(BattleSim.Team.ENEMY):
		var found := UnitPassives.rows(unit)
		if breaks:
			found.append_array(PassiveLines.off_rows_of(sim, unit))
		if unit.is_boss or found.is_empty():
			continue
		rows.append({"id": "passives_%s" % unit.id, "name": unit.display_name, "note": PassiveLines.names(found),
			"text": PassiveLines.texts(found), "list": found, "passive": true})
	return rows


func _passive_chip(row: Dictionary) -> PanelContainer:
	var panel := ThreatPanel.passives(row["name"],
		PassiveLines.short_names(row["list"], passive_limit), row["text"], LINE_WIDTH)
	panel.name = "Threat_%s" % row["id"]
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	return panel


func is_empty() -> bool:
	return get_child_count() == 0


func bottom() -> float:
	return top + (0.0 if is_empty() else get_combined_minimum_size().y)


func chip(id: StringName) -> Control:
	return get_node_or_null("Threat_%s" % id) as Control


## The chip lights up: its ban or trick just did something.
func flash(id: StringName) -> void:
	var at := chip(id)
	if at == null or not is_inside_tree():
		return
	at.modulate = Color(1.8, 1.8, 1.5)
	at.create_tween().tween_property(at, "modulate", Color.WHITE, 0.4)


func _chip(row: Dictionary) -> PanelContainer:
	var off: bool = row["off"]
	var trick: bool = row["trick"]
	var ink := OFF_INK if off else (ThreatPanel.TRICK_INK if trick else ThreatPanel.BAN_INK)
	var panel := PanelContainer.new()
	panel.name = "Threat_%s" % row["id"]
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.tooltip_text = "%s\n%s%s" % [row["name"], row["text"], "\n%s." % row["note"] if row["note"] != "" else ""]
	var fill := ThreatPanel.TRICK_FILL if trick else ThreatPanel.BAN_FILL
	var trim := ThreatPanel.TRICK_TRIM if trick else ThreatPanel.BAN_TRIM
	var style := UiKit.panel_style(UiKit.INSET if off else fill, Color("55605f") if off else trim, 2)
	style.content_margin_left = PAD
	style.content_margin_right = PAD
	style.content_margin_top = 5
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)
	if not trick:
		var mark := ThreatPanel.forbidden_sign(SIGN)
		mark.modulate.a = 0.4 if off else 1.0
		line.add_child(mark)
	var words := BoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var title := UiKit.heading(row["name"], FONT, ink)
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(title)
	if row["note"] != "":
		var note := UiKit.label(row["note"], FONT, UiKit.INK if not off else OFF_INK)
		note.name = "Note"
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(note)
		words.vertical = panel.get_combined_minimum_size().x > LINE_WIDTH
	words.add_theme_constant_override("separation", -3 if words.vertical else 8)
	return panel


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


## Sizes and places the column again.
func place() -> void:
	size = Vector2.ZERO
	size = get_combined_minimum_size()
	position = Vector2((fight_right if _fighting else PLAN_RIGHT) - size.x, top)
