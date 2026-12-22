class_name RelicList
extends Control
## Popup where you equip relics: the slots, the relic bag and the details of one relic.
## A click selects a relic and shows it; a second click or the button in the detail area
## equips or unequips. A selected bag relic that does not fit lights up the slots it can
## take over; clicking one swaps.

const SLOT_WIDTH := 104
const TILE_HEIGHT := 118
const GAP := 6
const WIDTH := SLOT_WIDTH * 9 + GAP * 8 ## Room for 6 slots plus 3 of the Anvil.
const HINT := "Click a relic to read it. Click it again to equip or unequip it."

var _selected: RelicData
var _hovered: RelicData
var _message: String = ""
var _counter: Label
var _slots: HBoxContainer
var _bag_title: Label
var _bag: HFlowContainer
var _bag_hint: Label
var _blessings: HFlowContainer
var _name: Label
var _info: Label
var _text: RichTextLabel
var _note: Label
var _action: Button
var _cancel: Button


static func open(parent: Control) -> RelicList:
	var popup := RelicList.new()
	parent.add_child(popup)
	return popup


func _ready() -> void:
	var column := UiKit.popup_column(self, 8)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	column.add_child(top)
	var heading := UiKit.title("Your relics")
	heading.add_theme_font_override("font", UiKit.heading_font())
	heading.add_theme_font_size_override("font_size", 28)
	top.add_child(heading)
	_counter = UiKit.label("", 20, UiKit.MUTED)
	_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_counter)
	top.add_child(UiKit.button("Close", queue_free, 120))
	if RunState.relics_locked:
		column.add_child(UiKit.label("A fight is on: relics can't be swapped now.", 15, Color("e08ab4")))
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", GAP)
	_slots.custom_minimum_size = Vector2(WIDTH, TILE_HEIGHT)
	column.add_child(_slots)
	_bag_title = UiKit.label("", 17, UiKit.GOLD)
	column.add_child(_bag_title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(WIDTH + 12, TILE_HEIGHT * 2 + GAP)
	column.add_child(scroll)
	var inside := VBoxContainer.new()
	scroll.add_child(inside)
	_bag_hint = UiKit.label("Your bag is empty. Relics that don't fit in your slots wait here.", 15, UiKit.MUTED)
	inside.add_child(_bag_hint)
	_bag = HFlowContainer.new()
	_bag.custom_minimum_size = Vector2(WIDTH, 0)
	_bag.add_theme_constant_override("h_separation", GAP)
	_bag.add_theme_constant_override("v_separation", GAP)
	inside.add_child(_bag)
	_blessings = HFlowContainer.new()
	_blessings.custom_minimum_size = Vector2(WIDTH, 0)
	column.add_child(_blessings)
	column.add_child(_detail_panel())
	RunState.changed.connect(_refresh)
	_refresh()


func _detail_panel() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BACKGROUND, UiKit.DEEP_TEAL, 2).roomy())
	panel.custom_minimum_size = Vector2(WIDTH, 156)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	_name = UiKit.label("", 19)
	texts.add_child(_name)
	_info = UiKit.label("", 13, UiKit.MUTED)
	texts.add_child(_info)
	_text = RulesText.create("", CardData.Element.NEUTRAL, WIDTH - 190, 15)
	_text.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.add_child(_text)
	_note = _wrapped(14, UiKit.SAND)
	texts.add_child(_note)
	var buttons := VBoxContainer.new()
	buttons.custom_minimum_size = Vector2(130, 0)
	row.add_child(buttons)
	_action = UiKit.button("", _act, 130)
	_action.name = "Action"
	buttons.add_child(_action)
	_cancel = UiKit.button("Cancel", _select.bind(null), 130)
	buttons.add_child(_cancel)
	return panel


func _wrapped(font_size: int, color: Color) -> Label:
	var label := UiKit.label("", font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 190, 0)
	return label


func _refresh() -> void:
	if _selected != null and not (RunState.relics.has(_selected) or RunState.relic_bag.has(_selected) or _blessing(_selected) >= 0):
		_selected = null
	_hovered = null
	_counter.text = "Slots %d/%d" % [RunState.relic_slots_used(), RunState.relic_slots()]
	for box: Control in [_slots, _bag, _blessings]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var swaps := _swaps()
	for relic in RunState.relics:
		_slots.add_child(_tile(relic, "Slot_", swaps.has(relic)))
	for i in RunState.relic_slots() - RunState.relic_slots_used():
		_slots.add_child(_free_slot())
	_bag_title.text = "Relic bag (%d)" % RunState.relic_bag.size()
	_bag_hint.visible = RunState.relic_bag.is_empty()
	for relic in RunState.relic_bag:
		_bag.add_child(_tile(relic, "Bag_", false))
	_blessings.visible = not RunState.blessings.is_empty()
	if _blessings.visible:
		_blessings.add_child(UiKit.label("Blessings:", 14, UiKit.MUTED))
	for blessing in RunState.blessings:
		var relic: RelicData = blessing["relic"]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = "%s (%d fights left)" % [relic.display_name, blessing["fights"]]
		b.pressed.connect(_select.bind(relic))
		_blessings.add_child(b)
	_show_detail()


func _tile(relic: RelicData, prefix: String, swap: bool) -> Button:
	var size := RunState.relic_size(relic)
	var color := UiKit.rarity_color(relic.rarity)
	var b := Button.new()
	b.name = prefix + String(relic.id)
	b.custom_minimum_size = Vector2(SLOT_WIDTH * size + GAP * (size - 1), TILE_HEIGHT)
	b.focus_mode = Control.FOCUS_NONE
	var selected := relic == _selected
	var border := Color.WHITE if selected else (UiKit.GOLD if swap else color)
	var width := 4 if selected or swap else 2
	var fill := UiKit.DEEP_TEAL if selected else (UiKit.GOLD.darkened(0.6) if swap else UiKit.BLUE_DARK.lightened(0.05))
	b.add_theme_stylebox_override("normal", UiKit.panel_style(fill, border, width))
	b.add_theme_stylebox_override("pressed", UiKit.panel_style(fill, border, width))
	b.add_theme_stylebox_override("hover", UiKit.panel_style(fill.lightened(0.12), border, width))
	var inside := VBoxContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	inside.add_theme_constant_override("separation", 0)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inside)
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(64, 64)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(picture)
	var icon := UiKit.relic_icon(relic, 64)
	icon.size = Vector2(64, 64)
	picture.add_child(icon)
	var stacks := UiKit.stack_badge(relic, 16)
	if stacks != null:
		picture.add_child(stacks)
	var title := UiKit.label(relic.display_name, 12, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if size == 1: # Room for two lines: a name is never cut off.
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size = Vector2(0, 40)
		if UiKit.text_font().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.MIN_TEXT_SIZE).x > SLOT_WIDTH - 10:
			title.add_theme_font_size_override("font_size", 13)
	inside.add_child(title)
	if size > 1:
		var mark := UiKit.label("%d slots" % size, 11, UiKit.MUTED)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.add_child(mark)
	if swap:
		var tag := UiKit.label("Swap", 12, UiKit.GOLD)
		tag.position = Vector2(6, 3)
		b.add_child(tag)
	b.pressed.connect(_click.bind(relic))
	b.mouse_entered.connect(_hover.bind(relic))
	b.mouse_exited.connect(_hover.bind(null))
	return b


func _free_slot() -> Control:
	var slot := PanelContainer.new()
	slot.name = "Free"
	slot.custom_minimum_size = Vector2(SLOT_WIDTH, TILE_HEIGHT)
	slot.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0, 0, 0, 0.35), UiKit.MUTED.darkened(0.4), 1))
	var text := UiKit.label("Free", 14, UiKit.MUTED.darkened(0.2))
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot.add_child(text)
	return slot


## The equipped relics the selected bag relic can take over, when it does not simply fit.
func _swaps() -> Array[RelicData]:
	var list: Array[RelicData] = []
	if _selected == null or not RunState.relic_bag.has(_selected) or RunState.equip_problem(_selected) == "":
		return list
	for relic in RunState.relics:
		if RunState.equip_problem(_selected, relic) == "":
			list.append(relic)
	return list


func _blessing(relic: RelicData) -> int:
	for i in RunState.blessings.size():
		if RunState.blessings[i]["relic"] == relic:
			return i
	return -1


func _click(relic: RelicData) -> void:
	if relic == _selected:
		_act()
	elif _swaps().has(relic):
		_swap(_selected, relic)
	else:
		_select(relic)


func _select(relic: RelicData) -> void:
	_selected = relic
	_message = ""
	_refresh()


func _hover(relic: RelicData) -> void:
	_hovered = relic
	_show_detail()


## What the button does: equip or unequip the selected relic.
func _act() -> void:
	if _selected == null or RunState.relics_locked:
		return
	if RunState.relic_bag.has(_selected):
		if RunState.equip_problem(_selected) == "":
			_swap(_selected, null)
	elif RunState.relics.has(_selected):
		_unequip(_selected)


func _swap(relic: RelicData, replaces: RelicData) -> void:
	var gear := RunState.you.items.size()
	_selected = null
	if RunState.equip_relic(relic, replaces) != "":
		return
	var text := "Equipped %s." % relic.display_name if replaces == null \
		else "Swapped %s for %s." % [replaces.display_name, relic.display_name]
	_finish_change(text, gear)


func _unequip(relic: RelicData) -> void:
	var gear := RunState.you.items.size()
	var bagged := RunState.relic_bag.duplicate()
	_selected = null
	if not RunState.unequip_relic(relic):
		return
	var text := "%s moved to your relic bag." % relic.display_name
	var others: PackedStringArray = []
	for other in RunState.relic_bag:
		if other != relic and not bagged.has(other):
			others.append(other.display_name)
	if not others.is_empty():
		text += " No room without it, so these went to the bag too: %s." % ", ".join(others)
	_finish_change(text, gear)


func _finish_change(text: String, gear_before: int) -> void:
	var lost := gear_before - RunState.you.items.size()
	if lost > 0:
		text += " You lost gear slots: %d of your gear went back to your bag." % lost
	_message = text
	_refresh()


func _show_detail() -> void:
	var relic := _hovered if _hovered != null else _selected
	var mine := relic != null and relic == _selected
	_name.visible = relic != null
	_info.visible = relic != null
	_text.visible = relic != null
	var equipped := mine and RunState.relics.has(relic)
	var bagged := mine and RunState.relic_bag.has(relic)
	_action.visible = (equipped or bagged) and not RunState.relics_locked
	_action.text = "Unequip" if equipped else "Equip"
	_action.disabled = bagged and RunState.equip_problem(relic) != ""
	_cancel.visible = mine
	var note := _message
	if bagged and not RunState.relics_locked and RunState.equip_problem(relic) != "":
		note = RunState.equip_problem(relic) + (" Click a highlighted relic to swap them." if not _swaps().is_empty()
			else " No single swap works: unequip relics first to free slots.")
	_note.text = note if note != "" or relic != null else HINT
	_note.visible = _note.text != "" and (_hovered == null or mine)
	if relic == null:
		return
	_name.text = relic.display_name
	_name.add_theme_color_override("font_color", UiKit.rarity_color(relic.rarity))
	var index := _blessing(relic)
	if index >= 0:
		_info.text = "Blessing · %d fights left" % RunState.blessings[index]["fights"]
	else:
		var size := RunState.relic_size(relic)
		var info := "%s · %d slot%s" % [CardData.Rarity.keys()[relic.rarity].capitalize(), size, "" if size == 1 else "s"]
		var max_stacks := UiKit.max_stacks(relic)
		if max_stacks > 0:
			info += " · Stacks %d/%d" % [RunState.relic_stacks.get(relic.id, 0), max_stacks]
		_info.text = info + (" · Equipped" if RunState.relics.has(relic) else " · In your bag")
	RulesText.set_text(_text, relic.build_description())
	_text.tooltip_text = relic.build_description()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _selected != null:
			_select(null)
		else:
			queue_free()
		get_viewport().set_input_as_handled()
