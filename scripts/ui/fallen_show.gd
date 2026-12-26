class_name FallenShow
extends Control
## Fallen heroes in the fight: a line over the place where one fell ("Killed by Worldeater: Magma
## Breath (24)"), a skull on the place and a chip with name, killer, attack or skill and damage; skull and
## chip stay through the next planning.

const LINE_SECONDS := 3.0
const SKULL := 22
const CHIPS_AT := Vector2(278, 154)

var _screen: BattleScreen
var _chips := VBoxContainer.new()
var _lines: Dictionary = {} ## unit id -> [Label, seconds left]
var _graves: Dictionary = {} ## unit id -> [skull on the place, its chip]


func setup(screen: BattleScreen) -> void:
	_screen = screen
	name = "Fallen"
	z_index = 4
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.name = "Chips"
	_chips.position = CHIPS_AT
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override("separation", 2)
	add_child(_chips)


## The words for a "died" event of a hero.
static func line_of(event: Dictionary) -> String:
	var by: String = event.get("by", "")
	var cause: String = event.get("cause", "")
	var amount: int = event.get("amount", 0)
	var damage := "" if amount <= 0 else " (%s)" % UiKit.number(amount)
	if by != "":
		return "Killed by %s%s%s" % [by, "" if cause == "" else ": " + cause, damage]
	return "Fell" if cause == "" else "Killed by %s%s" % [cause, damage]


## The words of the chip: "Name: killer, attack or skill, damage".
static func chip_of(who: String, event: Dictionary) -> String:
	var parts: PackedStringArray = []
	for key: String in ["by", "cause"]:
		if event.get(key, "") != "":
			parts.append(event[key])
	if int(event.get("amount", 0)) > 0:
		parts.append(UiKit.number(event["amount"]))
	return "%s: %s" % [who, ", ".join(parts) if not parts.is_empty() else "fell"]


func add(event: Dictionary) -> void:
	var id: String = event["unit"]
	remove(id)
	var who := _screen._name_of(id)
	var chip := PanelContainer.new()
	chip.name = "Chip_%s" % id
	chip.set_meta("unit", id)
	chip.set_meta("turn", _screen.sim.turn)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	chip.tooltip_text = "%s: %s" % [who, line_of(event)]
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.94), BossRulePanel.DANGER, 2)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 1
	style.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(UiKit.icon("boss", 16))
	row.add_child(UiKit.label(chip_of(who, event), 15, UiKit.INK))
	chip.add_child(row)
	_chips.add_child(chip)
	if not _screen._tokens.has(id):
		return
	var grave := UiKit.icon("boss", SKULL)
	grave.name = "Grave_%s" % id
	grave.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grave.position = (_screen._stage._token_center(id) - Vector2(SKULL, SKULL) / 2.0).round()
	grave.size = Vector2(SKULL, SKULL)
	add_child(grave)
	_graves[id] = [grave, chip]
	var line := UiKit.label(line_of(event), 18, BossRulePanel.DANGER.lightened(0.25))
	line.name = "Line_%s" % id
	line.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	line.add_theme_constant_override("outline_size", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	var wide := line.get_combined_minimum_size().x
	var at := _screen._stage._token_center(id)
	line.position = Vector2(clampf(at.x - wide / 2.0, 4.0, 1276.0 - wide), at.y - 40.0).round()
	# Two that fell side by side: the later line goes above the earlier one.
	var moved := true
	while moved:
		moved = false
		for other: Array in _lines.values():
			var taken := (other[0] as Label).get_rect()
			if taken.intersects(Rect2(line.position, line.get_combined_minimum_size())):
				line.position.y = taken.position.y - line.get_combined_minimum_size().y
				moved = true
	_lines[id] = [line, LINE_SECONDS]


## It stands up again.
func remove(id: String) -> void:
	for chip in _chips.get_children():
		if chip.get_meta("unit") == id:
			_chips.remove_child(chip)
			chip.queue_free()
	_bury(id)
	if _lines.has(id):
		(_lines[id][0] as Label).queue_free()
		_lines.erase(id)


## A chip goes when the fighting after the next planning starts.
func sync() -> void:
	var sim := _screen.sim
	for chip in _chips.get_children():
		var since: int = sim.turn - int(chip.get_meta("turn"))
		if since > 1 or (since == 1 and not sim.planning):
			_chips.remove_child(chip)
			_bury(chip.get_meta("unit"))
			chip.queue_free()


func _bury(id: String) -> void:
	if _graves.has(id):
		(_graves[id][0] as Control).queue_free()
		_graves.erase(id)


func _process(delta: float) -> void:
	if _screen.sim == null:
		return
	sync()
	for id: String in _lines.keys():
		_lines[id][1] -= delta
		if _lines[id][1] <= 0.0:
			(_lines[id][0] as Label).queue_free()
			_lines.erase(id)
