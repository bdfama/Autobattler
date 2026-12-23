class_name SortPanel
extends Control
## Filters and sorting of the hand, bottom right. "-" folds it into a "Sort" button that shows
## the active filters; S does both.

## Sort, filter or the folded state changed.
signal changed

const AT := Vector2(996, 440)
const WIDTH := 276.0
const CLOSED_AT := Vector2(1148, 528)
const CHOSEN := Color("8a4a26")
const SORT_NAMES := {"element": "Element", "type": "Type", "fit": "Best fit"}

var sort_by: String = "element"
var filter_element: int = -1
var filter_type: int = -1
var minimized: bool = false
var _box := PanelContainer.new()
var _open := Button.new()
var _open_icons := HBoxContainer.new()
var _elements: Dictionary = {} ## element -> Button
var _types: Dictionary = {} ## type -> Button
var _sorts: Dictionary = {} ## sort -> Button


func _init() -> void:
	name = "SortPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.name = "Box"
	_box.position = AT
	_box.custom_minimum_size = Vector2(WIDTH, 0)
	var style := UiKit.panel_style(Color("10242b"), UiKit.TRIM, 2)
	style.set_content_margin_all(6)
	_box.add_theme_stylebox_override("panel", style)
	add_child(_box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_box.add_child(column)
	var elements := _row(column)
	for element: int in FightHand.ELEMENT_ORDER.slice(0, 6):
		var chip := _chip(elements, 34, func() -> void:
			filter_element = -1 if filter_element == element else element
			changed.emit())
		chip.name = "Filter_%s" % CardData.element_name(element as CardData.Element).to_lower()
		chip.tooltip_text = CardData.element_name(element as CardData.Element)
		_picture(chip, MultView.element_icon(element, 26))
		_elements[element] = chip
	var types := _row(column)
	for type: int in [CardData.ComboType.CHAIN, CardData.ComboType.BRIDGE, CardData.ComboType.DETONATE]:
		var chip := _chip(types, 34, func() -> void:
			filter_type = -1 if filter_type == type else type
			changed.emit())
		chip.name = "Type_%s" % CardData.combo_type_name(type as CardData.ComboType).to_lower()
		_picture(chip, CardFace.combo_icon(type as CardData.ComboType, 28))
		chip.tooltip_text = "%s\n%s" % [CardData.combo_type_name(type as CardData.ComboType), CardData.combo_type_text(type as CardData.ComboType)]
		_types[type] = chip
	var sorts := _row(column)
	var label := UiKit.small_label("Sort", 14, UiKit.MUTED)
	label.custom_minimum_size.x = 36
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sorts.add_child(label)
	for key: String in FightHand.SORTS:
		var chip := _chip(sorts, 26, func() -> void:
			sort_by = key
			changed.emit())
		chip.name = "SortBy_%s" % key
		chip.text = SORT_NAMES[key]
		_sorts[key] = chip
	var fold := _chip(sorts, 26, toggle)
	fold.name = "SortMin"
	fold.text = "-"
	fold.tooltip_text = "Minimize (S)"
	fold.size_flags_horizontal = Control.SIZE_FILL
	fold.custom_minimum_size.x = 30

	_open.name = "SortOpen"
	_open.position = CLOSED_AT
	_open.size = Vector2(124, 44)
	_open.focus_mode = Control.FOCUS_NONE
	_open.tooltip_text = "Sort and filter (S)"
	_open.pressed.connect(toggle)
	add_child(_open)
	_open_icons.set_anchors_preset(Control.PRESET_FULL_RECT)
	_open_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	_open_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open.add_child(_open_icons)


func _row(column: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	return row


func _chip(row: HBoxContainer, height: float, on_pressed: Callable) -> Button:
	var chip := Button.new()
	chip.custom_minimum_size = Vector2(0, height)
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.focus_mode = Control.FOCUS_NONE
	chip.add_theme_font_size_override("font_size", 14)
	chip.pressed.connect(on_pressed)
	row.add_child(chip)
	return chip


func _picture(chip: Button, icon: TextureRect) -> void:
	icon.name = "Icon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(2, 3)
	chip.add_child(icon)
	var number := HandCard._pixel_label(17)
	number.name = "Count"
	number.add_theme_color_override("font_outline_color", Color.BLACK)
	number.add_theme_constant_override("outline_size", 4)
	number.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	number.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	number.grow_vertical = Control.GROW_DIRECTION_BEGIN
	chip.add_child(number)


func toggle() -> void:
	minimized = not minimized
	changed.emit()


func set_choice(p_sort: String, element: int, type: int, p_minimized: bool) -> void:
	sort_by = p_sort
	filter_element = element
	filter_type = type
	minimized = p_minimized


## Highlights the choice and counts the cards of the hand per element and type.
func refresh(items: Array[Dictionary]) -> void:
	_box.visible = not minimized
	_open.visible = minimized
	for element: int in _elements:
		var amount := items.filter(func(i: Dictionary) -> bool: return i["element"] == element).size()
		_show(_elements[element], filter_element == element, amount)
	for type: int in _types:
		var amount := items.filter(func(i: Dictionary) -> bool: return i["type"] == type).size()
		_show(_types[type], filter_type == type, amount)
	for key: String in _sorts:
		_mark(_sorts[key], sort_by == key)
	var state := [filter_element, filter_type]
	if _open_icons.get_meta(&"state", []) == state:
		return
	_open_icons.set_meta(&"state", state)
	for child in _open_icons.get_children():
		_open_icons.remove_child(child)
		child.queue_free()
	_open_icons.add_child(UiKit.small_label("Sort", 15, UiKit.INK))
	if filter_element >= 0:
		_open_icons.add_child(MultView.element_icon(filter_element, 26))
	if filter_type >= 0:
		var icon := CardFace.combo_icon(filter_type as CardData.ComboType, 26)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_open_icons.add_child(icon)


func _show(chip: Button, on: bool, amount: int) -> void:
	(chip.get_node("Count") as Label).text = str(amount)
	(chip.get_node("Icon") as CanvasItem).modulate.a = 1.0 if amount > 0 or on else 0.4
	_mark(chip, on)


func _mark(chip: Button, on: bool) -> void:
	if chip.has_meta(&"on") and chip.get_meta(&"on") == on:
		return
	chip.set_meta(&"on", on)
	var style := StyleBoxFlat.new()
	style.bg_color = CHOSEN if on else Color("0c1b21")
	style.border_color = Color("ffd23c") if on else Color("3f5a5e")
	style.set_border_width_all(2)
	for state: String in ["normal", "hover", "pressed"]:
		chip.add_theme_stylebox_override(state, style)


func covers(point: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	var shown: Control = _open if minimized else _box
	return shown.get_global_rect().has_point(point)
