class_name FallenShow
extends Control
## Fallen heroes in the fight: a line over the place where one fell ("Killed by Worldeater: Magma
## Breath") and a chip with its name and cause that stays through the next planning.

const LINE_SECONDS := 3.0
const CHIPS_AT := Vector2(278, 154)

var _screen: BattleScreen
var _chips := VBoxContainer.new()
var _lines: Dictionary = {} ## unit id -> [Label, seconds left]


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
	if by != "":
		return "Killed by %s%s" % [by, "" if cause == "" else ": " + cause]
	return "Fell" if cause == "" else "Killed by %s" % cause


func add(event: Dictionary) -> void:
	var id: String = event["unit"]
	remove(id)
	var who := _screen._name_of(id)
	var cause: String = event.get("cause", "")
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
	chip.add_child(UiKit.label("%s: %s" % [who, cause if cause != "" else "fell"], 15, UiKit.INK))
	_chips.add_child(chip)
	if not _screen._tokens.has(id):
		return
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
			chip.queue_free()


func _process(delta: float) -> void:
	if _screen.sim == null:
		return
	sync()
	for id: String in _lines.keys():
		_lines[id][1] -= delta
		if _lines[id][1] <= 0.0:
			(_lines[id][0] as Label).queue_free()
			_lines.erase(id)
