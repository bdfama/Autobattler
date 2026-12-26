class_name PanelDock
extends Control
## Panels over the board that can be moved and closed, for any Control: drag one by its top edge,
## double click that edge for its own place, the small cross closes it. A closed panel with an
## icon becomes a small button in a row under the header at the right; the others have a button
## of their own (`on_close`). Places are kept in SaveManager.panel_places.

## The height of the edge a panel is dragged by.
const GRIP := 20.0
const CROSS := 18.0
const CHIP := Vector2(36, 30)
## The row of closed panels, right under the header.
const ROW_AT := Vector2(1268, 54)
const MARGIN := 4.0

## Nothing can be closed or moved (the tutorial).
var locked: bool = false
## Not now: a popup, the end of the fight. No crosses, no buttons, no drags.
var paused: bool = false
var _entries: Dictionary = {} ## id -> {"panel", "home", "icon", "title", "on_close", "used", "cross", "chip"}
## id -> {"x", "y", "closed"}
var _places: Dictionary
var _save: Callable
var _drag: StringName = &""
var _grab := Vector2.ZERO
var _moved: bool = false


## `places` is read and kept up to date; `save` (func(id, place)) keeps a change.
func setup(places: Dictionary, save: Callable) -> PanelDock:
	name = "PanelDock"
	z_index = 4
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_places = places.duplicate(true)
	_save = save
	return self


## `home` (func() -> Vector2) is where it stands when not moved. `icon` "" without a button of
## its own here. `on_close` (func()) instead of being remembered as closed; `closable` false for
## a panel with its own cross. `used` (func() -> bool) false: leave it alone.
func add(id: StringName, panel: Control, home: Callable, icon: String = "", title: String = "",
		on_close: Callable = Callable(), used: Callable = Callable()) -> void:
	if _entries.has(id) and _entries[id]["panel"] == panel:
		return
	var entry := {"panel": panel, "home": home, "icon": icon, "title": title, "on_close": on_close, "used": used,
		"cross": null, "chip": null}
	_entries[id] = entry
	if icon != "" or on_close.is_valid():
		entry["cross"] = _button("Cross_%s" % id, "close", 12, Vector2(CROSS, CROSS), "Close", close.bind(id))
	if icon != "":
		entry["chip"] = _button("Chip_%s" % id, icon, 20, CHIP, "Show %s" % title, open.bind(id))


func _button(node_name: String, icon: String, side: int, at_size: Vector2, tip: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.icon = UiKit.icon_texture(icon, side)
	button.texture_filter = UiKit.picture_filter(button.icon, side)
	button.add_theme_constant_override("icon_max_width", side)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = UiKit.INSET.lightened(0.15) if state == "hover" else UiKit.INSET
		style.border_color = UiKit.GOLD if state == "hover" else UiKit.TRIM
		style.set_border_width_all(2)
		style.set_content_margin_all(1)
		button.add_theme_stylebox_override(state, style)
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tip
	button.size = at_size
	button.visible = false
	button.pressed.connect(pressed)
	add_child(button)
	return button


func is_closed(id: StringName) -> bool:
	return not locked and bool(_places.get(String(id), {}).get("closed", false))


## Some panel is closed and has its button in the row.
func row_shows() -> bool:
	return _entries.keys().any(func(id: StringName) -> bool: return is_closed(id) and _relevant(_entries[id]) and _entries[id]["chip"] != null)


func close(id: StringName) -> void:
	if locked or not _entries.has(id):
		return
	var entry: Dictionary = _entries[id]
	if (entry["on_close"] as Callable).is_valid():
		entry["on_close"].call()
	else:
		_keep(id, "closed", true)
		(entry["panel"] as Control).visible = false
	sync()


func open(id: StringName) -> void:
	_keep(id, "closed", false)
	if _entries.has(id):
		(_entries[id]["panel"] as Control).visible = true
	sync()


## Back to where it stands by itself.
func reset(id: StringName) -> void:
	var place: Dictionary = _places.get(String(id), {})
	place.erase("x")
	place.erase("y")
	_places[String(id)] = place
	_save.call(String(id), place)
	sync()


func _keep(id: StringName, key: String, value: Variant) -> void:
	var place: Dictionary = _places.get(String(id), {})
	place[key] = value
	_places[String(id)] = place
	_save.call(String(id), place)


func _relevant(entry: Dictionary) -> bool:
	var panel: Variant = entry["panel"]
	if not is_instance_valid(panel):
		return false
	var used: Callable = entry["used"]
	return not used.is_valid() or used.call()


## Where a panel stands now: its own place unless moved, always on screen and under the header.
func _spot(id: StringName, entry: Dictionary) -> Vector2:
	var panel: Control = entry["panel"]
	var place: Dictionary = _places.get(String(id), {})
	var at: Vector2 = entry["home"].call()
	if not locked and place.has("x"):
		at = Vector2(place["x"], place["y"])
	return _on_screen(at, panel.size)


static func _on_screen(at: Vector2, extent: Vector2) -> Vector2:
	return Vector2(clampf(at.x, 0.0, maxf(1280.0 - extent.x, 0.0)),
		clampf(at.y, UiKit.HEADER_HEIGHT + MARGIN, maxf(720.0 - extent.y, UiKit.HEADER_HEIGHT + MARGIN))).round()


## Puts the panels, their crosses and the buttons where they belong.
func sync() -> void:
	var chips: Array[Button] = []
	for id: StringName in _entries:
		var entry: Dictionary = _entries[id]
		var cross: Button = entry["cross"]
		var chip: Button = entry["chip"]
		var relevant := _relevant(entry)
		var closed := is_closed(id)
		if relevant:
			var panel: Control = entry["panel"]
			if closed:
				panel.visible = false
			var at := _spot(id, entry)
			if not panel.position.is_equal_approx(at):
				panel.position = at
		var shows: bool = relevant and not paused and not locked
		if cross != null:
			cross.visible = shows and (entry["panel"] as Control).is_visible_in_tree() and (entry["panel"] as Control).modulate.a > 0.0
			if cross.visible:
				var panel: Control = entry["panel"]
				cross.position = Vector2(clampf(panel.position.x + panel.size.x - 14.0, 0.0, 1276.0 - cross.size.x),
					maxf(panel.position.y - 9.0, UiKit.HEADER_HEIGHT)).round()
		if chip != null:
			chip.visible = shows and closed
			if chip.visible:
				chips.append(chip)
	for i in chips.size():
		chips[i].position = ROW_AT - Vector2((chips.size() - i) * (CHIP.x + 4.0) - 4.0, 0)


## True on a cross or a button of a closed panel.
func covers(point: Vector2) -> bool:
	return get_children().any(func(c: Control) -> bool: return c.visible and c.get_global_rect().has_point(point))


func is_dragging() -> bool:
	return _drag != &""


func _process(_delta: float) -> void:
	sync()


func _input(event: InputEvent) -> void:
	if _drag != &"":
		var motion := event as InputEventMouseMotion
		var button := event as InputEventMouseButton
		if motion != null:
			var panel: Control = _entries[_drag]["panel"]
			var at := _on_screen(motion.global_position - _grab, panel.size)
			if not at.is_equal_approx(panel.position):
				_moved = true
				var place: Dictionary = _places.get(String(_drag), {})
				place["x"] = at.x
				place["y"] = at.y
				_places[String(_drag)] = place
				panel.position = at
				sync()
			get_viewport().set_input_as_handled()
		elif button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			if _moved:
				_save.call(String(_drag), _places[String(_drag)])
			_drag = &""
			get_viewport().set_input_as_handled()
		return
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT or locked or paused:
		return
	var id := _grip_at(press.global_position)
	if id == &"":
		return
	get_viewport().set_input_as_handled()
	if press.double_click:
		reset(id)
		return
	_drag = id
	_moved = false
	_grab = press.global_position - (_entries[id]["panel"] as Control).global_position


## The panel whose top edge is at `point` with nothing over it that takes the click.
func _grip_at(point: Vector2) -> StringName:
	if covers(point):
		return &""
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered is BaseButton:
		return &""
	var found: StringName = &""
	for id: StringName in _entries:
		var entry: Dictionary = _entries[id]
		if not _relevant(entry):
			continue
		var panel: Control = entry["panel"]
		if panel.is_visible_in_tree() and panel.modulate.a > 0.0 and panel.size.y > 0.0 \
				and Rect2(panel.global_position, Vector2(panel.size.x, minf(GRIP, panel.size.y))).has_point(point):
			found = id
	return found
