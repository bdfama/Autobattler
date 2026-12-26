class_name EnemyTile
extends UnitTile
## One enemy of the EnemyList: a UnitTile with what it does this turn (IntentTag parts), whom it
## hits, and a red tag when it goes for David.

const HP := Color("c9302f")
const HP_LIGHT := Color("ff7b6b")
## The faces of whom it hits: side in a full and a lower tile.
const AIM := 19.0
const AIM_SMALL := 16.0

## The red tag: it hits or runs to David this turn.
var marked: bool = false
## IntentTag parts of this turn.
var plan: Array[Dictionary] = []
## Ids of whom it takes HP from this turn (TurnForecast), most first.
var aims: Array[String] = []
var _aim_faces: Array[Control] = []
var _aim_you: int = -1 ## Which of the faces is David's.


func setup(shown: BattleUnit, sprite: Texture2D, tall: float) -> EnemyTile:
	name = "Foe_%s" % shown.id
	_place_face(shown, sprite, tall)
	return self


## What the list found out about it; draws again only when something changed.
func show_state(p_hp: int, p_max_hp: int, p_marked: bool, p_plan: Array[Dictionary], p_statuses: Dictionary,
		p_selected: bool, p_valid: bool, p_over: bool) -> void:
	var now := [p_hp, p_max_hp, p_marked, p_plan, p_statuses, p_selected, p_valid, p_over]
	if now == _state:
		return
	_state = now.duplicate(true)
	hp = p_hp
	max_hp = p_max_hp
	marked = p_marked
	plan = p_plan
	statuses = p_statuses
	selected = p_selected
	valid = p_valid
	over = p_over
	queue_redraw()


## `build` gives the face of one of yours: func(unit id, side) -> Control with meta "name".
func set_aims(ids: Array[String], build: Callable) -> void:
	if ids == aims:
		return
	aims = ids
	for face in _aim_faces:
		remove_child(face)
		face.queue_free()
	_aim_faces.clear()
	_aim_you = -1
	var compact := not is_full()
	var side := minf(AIM_SMALL, size.y - 6.0) if compact else AIM
	for i in mini(ids.size(), 1 if compact else 2):
		var face: Control = build.call(ids[i], side)
		if ids[i] == "player":
			_aim_you = i
		_aim_faces.append(face)
		add_child(face)
	queue_redraw()


## The faces that show, left to right.
func aim_faces() -> Array[Control]:
	return _aim_faces


## In a compact tile David's face stands for the red tag: there is no room for both.
func _tag_shows() -> bool:
	return marked and not (not is_full() and _aim_you >= 0)


## The faces at the right of the plan's line, ending at `right`; returns where the plan ends.
func _draw_aims(right: float, at: float) -> float:
	if _aim_faces.is_empty():
		return right
	var x := right
	var rest := aims.size() - _aim_faces.size()
	if rest > 0:
		var more := "+%d" % rest
		x -= _width(more, 14)
		_text(Vector2(x, at + 5.0), more, UiKit.INK, 14)
		x -= 1.0
	for i in range(_aim_faces.size() - 1, -1, -1):
		var face := _aim_faces[i]
		var side := face.size.x
		x -= side + 1.0
		face.position = Vector2(x, at - side / 2.0).round()
		draw_rect(Rect2(face.position, face.size).grow(1.5), Color("ff5b4d") if i == _aim_you else BRASS)
		draw_rect(Rect2(face.position, face.size), UiKit.OUTLINE)
		x -= 3.0
	return x - 2.0


func _get_tooltip(_at_position: Vector2) -> String:
	if valid:
		return ""
	var lines: PackedStringArray = ["%s: %s/%s HP" % [unit.display_name, UiKit.number(hp), UiKit.number(max_hp)]]
	for status: int in statuses:
		lines.append(UnitToken.status_label(status, statuses[status]))
	if not _aim_faces.is_empty():
		lines.append("Hits %s%s" % [", ".join(_aim_faces.map(func(face: Control) -> String: return face.get_meta(&"name"))),
			"" if aims.size() == _aim_faces.size() else " and more"])
	return "\n".join(lines)


func _draw() -> void:
	_draw_box(selected or _hover or over, Color.TRANSPARENT)
	var left := text_left()
	var right := size.x - (10.0 if is_full() else 6.0)
	var tall := size.y
	var name_at := roundf(tall * 0.23) if is_full() else (roundf(tall * 0.30) if not is_slim() else slim_at())
	var tag_width := 0.0
	if _tag_shows():
		var who := PlayerClassData.you_name()
		tag_width = _width(who, 15) + (18.0 if is_full() else 8.0)
		if is_full():
			var tag := Rect2(right - tag_width + 3.0, name_at - 10.0, tag_width, 20)
			draw_style_box(UiKit.panel_style().picture("tag"), tag)
			_text(Vector2(tag.position.x + 9, tag.position.y + 14), who, Color("ffe9dd"), 15)
		else:
			var tag := Rect2(right - tag_width, name_at - 8.0, tag_width, 16)
			draw_rect(tag, Color("8e2320"))
			_text(Vector2(tag.position.x + 4, tag.position.y + 13), who, Color("ffe9dd"), 15)
	if is_full():
		_draw_name(unit.display_name, left, name_at, right - left - tag_width - 2.0, 17)
		_draw_bar(Rect2(left, roundf(tall * 0.40), right - left, clampf(roundf(tall * 0.15), 5.0, 10.0)), HP, HP_LIGHT)
		var row := roundf(tall * 0.75)
		var after := _draw_hp(left, row)
		_draw_extras(after, _draw_aims(right, row), row)
		return
	var room := minf(100.0, right - left - tag_width - 2.0)
	var used := _draw_name(unit.display_name, left, name_at, room if not is_slim() else 70.0, _slim_font() if is_slim() else 15)
	var end := _draw_aims(right - tag_width - (3.0 if tag_width > 0.0 else 0.0), name_at)
	if is_slim():
		var after := _draw_hp(left + minf(maxf(used, 58.0), 70.0) + 5.0, name_at)
		_draw_extras(after, end, name_at)
		_draw_bar(_slim_bar(), HP, HP_LIGHT)
		return
	_draw_extras(left + used + 6.0, end, name_at)
	var row := roundf(tall * 0.70)
	var after := _draw_hp(left, row)
	_draw_bar(Rect2(maxf(after, left + 62.0), row - 3.0, size.x - 8.0 - maxf(after, left + 62.0), 6.0), HP, HP_LIGHT)


## The plan at the right, the statuses between `left` and it.
func _draw_extras(left: float, right: float, at: float) -> void:
	var x := right
	for i in range(plan.size() - 1, -1, -1):
		var part: Dictionary = plan[i]
		var wide := _width(part["text"], 16)
		if x - wide - ICON - 2.0 < left:
			break
		x -= wide
		_text(Vector2(x, at + 5.0), part["text"], part["color"], 16)
		x -= ICON + 2.0
		_icon(part["icon"], x, at)
		x -= 6.0
	_draw_statuses(left, x, at)
