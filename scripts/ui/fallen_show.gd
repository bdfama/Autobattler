class_name FallenShow
extends Control
## Fallen heroes in the fight: a line over the place where one fell ("Killed by Worldeater: Magma
## Breath (24)") and a skull on the place; the hero's tile (AllyList) says the same words. Skull and
## words stay through the next planning.

const LINE_SECONDS := 3.0
const SKULL := 22

var _screen: BattleScreen
var _lines: Dictionary = {} ## unit id -> [Label, seconds left]
var _graves: Dictionary = {} ## unit id -> {"words", "turn", "skull"}


func setup(screen: BattleScreen) -> void:
	_screen = screen
	name = "Fallen"
	z_index = 4
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The words for a "died" event of a hero.
static func line_of(event: Dictionary) -> String:
	var by: String = event.get("by", "")
	var cause: String = event.get("cause", "")
	var amount: int = event.get("amount", 0)
	var damage := "" if amount <= 0 else " (%s)" % UiKit.number(amount)
	if by != "":
		return "Killed by %s%s%s" % [by, "" if cause == "" else ": " + cause, damage]
	return "Fell" if cause == "" else "Killed by %s%s" % [cause, damage]


func add(event: Dictionary) -> void:
	var id: String = event["unit"]
	remove(id)
	var grave := {"words": line_of(event), "turn": _screen.sim.turn, "skull": null}
	_graves[id] = grave
	if not _screen._tokens.has(id):
		return
	var skull := UiKit.icon("boss", SKULL)
	skull.name = "Grave_%s" % id
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skull.position = (_screen._stage._token_center(id) - Vector2(SKULL, SKULL) / 2.0).round()
	skull.size = Vector2(SKULL, SKULL)
	add_child(skull)
	grave["skull"] = skull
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
	_bury(id)
	if _lines.has(id):
		(_lines[id][0] as Label).queue_free()
		_lines.erase(id)


## Who felled it, "" once it is not remembered any more.
func words(id: String) -> String:
	return _graves.get(id, {}).get("words", "")


## A skull goes when the fighting after the next planning starts.
func sync() -> void:
	var sim := _screen.sim
	for id: String in _graves.keys():
		var since: int = sim.turn - int(_graves[id]["turn"])
		if since > 1 or (since == 1 and not sim.planning):
			_bury(id)


func _bury(id: String) -> void:
	if _graves.has(id):
		if _graves[id]["skull"] != null:
			(_graves[id]["skull"] as Control).queue_free()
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
