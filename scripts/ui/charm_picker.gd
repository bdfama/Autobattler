class_name CharmPicker
extends Control
## Full-screen overlay: take 1 of the offered charms ("Take_<i>") or skip. With all seats full
## it then asks which seat to replace ("Replace_<i>"). Emits `finished` with a message ("" when
## skipped) and frees itself.

signal finished(message: String)

const CHOICE_WIDTH := 270

var _title: String
var _charms: Array[CharmData] = []
## func(index: int, replace_index: int) -> bool
var _take: Callable
var _skip: Callable
var _body: VBoxContainer
var _done: bool = false


func setup(title: String, charms: Array[CharmData], take: Callable, skip: Callable = Callable()) -> CharmPicker:
	_title = title
	_charms = charms.duplicate()
	_take = take
	_skip = skip
	name = "CharmPicker"
	return self


## The offer of the run (start, elites and bosses).
static func open_offer(host: Control) -> CharmPicker:
	if RunState.charm_offer.is_empty():
		return null
	var picker := CharmPicker.new().setup("Choose a charm", RunState.charm_offer, RunState.take_charm_offer, RunState.skip_charm_offer)
	host.add_child(picker)
	return picker


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_body = UiKit.centered_column(self, 20)
	_show_choices()


func _clear() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _heading(text: String) -> Label:
	var label := UiKit.title(text)
	_body.add_child(label)
	return label


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_body.add_child(row)
	return row


func _show_choices() -> void:
	_clear()
	_heading(_title)
	var row := _row()
	for i in _charms.size():
		var panel := _charm_panel(_charms[i], "CharmChoice_%d" % i, 128)
		var take := UiKit.primary_button("Take", _pick.bind(i), 140)
		take.name = "Take_%d" % i
		take.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		(panel.get_child(0) as VBoxContainer).add_child(take)
		row.add_child(panel)
	if not RunState.charms.is_empty():
		var yours := _row()
		yours.add_child(UiKit.heading("Yours", 20))
		var bar := CharmBar.new().setup(false)
		yours.add_child(bar)
	var skip := UiKit.button("Skip", _finish.bind(""), 140)
	skip.name = "Skip"
	skip.tooltip_text = "Take no charm"
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(skip)


func _show_seats(index: int) -> void:
	_clear()
	var chosen := _charms[index]
	_heading("Replace which charm?")
	_row().add_child(_charm_panel(chosen, "Chosen", 64))
	var row := _row()
	row.add_theme_constant_override("separation", 10)
	for seat in RunState.charms.size():
		var button := UiKit.button("", _replace.bind(index, seat), 150)
		button.name = "Replace_%d" % seat
		button.custom_minimum_size = Vector2(160, 124)
		button.tooltip_text = CharmBar.tooltip_of(RunState.charms[seat])
		var column := VBoxContainer.new()
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(_art(RunState.charms[seat], 64))
		var label := UiKit.label(RunState.charms[seat].display_name, 16)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
		button.add_child(column)
		row.add_child(button)
	var back := UiKit.button("Back", _show_choices, 140)
	back.name = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(back)


func _art(charm: CharmData, side: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = charm.art
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(side, side)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _charm_panel(charm: CharmData, node_name: String, side: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	var style := UiKit.panel_style(UiKit.PANEL, UiKit.rarity_color(charm.rarity), 3)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.tooltip_text = CharmBar.tooltip_of(charm)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(_art(charm, side))
	var title := UiKit.heading(charm.display_name, 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var tag := UiKit.rarity_tag(charm.rarity, 16, 16)
	tag.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(tag)
	var text := RulesText.create(charm.build_description(), CardData.Element.NEUTRAL, CHOICE_WIDTH - 40, 17)
	text.name = "Text"
	text.custom_minimum_size = Vector2(CHOICE_WIDTH - 40, 66)
	column.add_child(text)
	return panel


func _pick(index: int) -> void:
	if _done:
		return
	if RunState.charms.size() >= RunState.rules.charm_seats:
		_show_seats(index)
		return
	_replace(index, -1)


func _replace(index: int, seat: int) -> void:
	if _done or not _take.call(index, seat):
		return
	Sfx.play("relic")
	_finish("%s gained." % _charms[index].display_name)


func _finish(message: String) -> void:
	if _done:
		return
	_done = true
	if message == "" and _skip.is_valid():
		_skip.call()
	finished.emit(message)
	queue_free()
