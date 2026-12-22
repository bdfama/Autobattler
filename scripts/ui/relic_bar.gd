class_name RelicBar
extends HBoxContainer
## The relics in the run header: used/slots and one icon per equipped relic, named
## "Relic_<id>" so a fight can flash them. Click opens RelicList. Follows RunState.changed.

const MAX_ICONS := 9

var _host: Control
var _shown: Array = []


## `host` gets the popup, so a refresh of this bar leaves it alone.
func setup(host: Control) -> RelicBar:
	_host = host
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	RunState.changed.connect(refresh)
	refresh()
	return self


func refresh() -> void:
	var free := UiKit.can_equip_from_bag()
	var state := [RunState.relics.duplicate(), RunState.relic_bag.size(), RunState.blessings.size(),
		RunState.relic_stacks.duplicate(), RunState.relic_slots(), free]
	if state == _shown:
		return
	_shown = state
	for child in get_children():
		remove_child(child) # So the new icons get the plain "Relic_<id>" names.
		child.queue_free()
	if RunState.relics.is_empty() and RunState.relic_bag.is_empty() and RunState.blessings.is_empty():
		add_child(UiKit.label("Relics: none", 16, UiKit.MUTED))
		return
	add_child(_text_button("%d/%d" % [RunState.relic_slots_used(), RunState.relic_slots()], UiKit.MUTED,
		"Relic slots used. Click for your relics."))
	if free:
		var marker := _text_button("!", UiKit.GOLD, "A relic slot is free")
		marker.name = "FreeSlot"
		marker.add_theme_font_override("font", UiKit.title_font())
		marker.add_theme_font_size_override("font_size", UiKit.font_size(30))
		add_child(marker)
	for relic in RunState.relics.slice(0, MAX_ICONS):
		add_child(_icon(relic))
	var more: PackedStringArray = []
	if RunState.relics.size() > MAX_ICONS:
		more.append("+%d" % (RunState.relics.size() - MAX_ICONS))
	if not RunState.relic_bag.is_empty():
		more.append("Bag %d" % RunState.relic_bag.size())
	if not RunState.blessings.is_empty():
		more.append("Blessings %d" % RunState.blessings.size())
	if not more.is_empty():
		add_child(_text_button(" · ".join(more), UiKit.MUTED, ""))


func _icon(relic: RelicData) -> Button:
	var b := Button.new()
	b.name = "Relic_%s" % relic.id
	b.custom_minimum_size = Vector2(34, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.focus_mode = Control.FOCUS_NONE
	var style := UiKit.panel_style(UiKit.BLUE_DARK, UiKit.rarity_color(relic.rarity), 2)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.tooltip_text = "%s\n%s" % [relic.display_name, relic.build_description()]
	var icon := UiKit.relic_icon(relic, 30)
	icon.position = Vector2(2, 2)
	icon.size = Vector2(30, 30)
	b.add_child(icon)
	var stacks := UiKit.stack_badge(relic, 11)
	if stacks != null:
		b.add_child(stacks)
	b.pressed.connect(_open)
	return b


func _text_button(text: String, color: Color, tip: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_color_override("font_color", color)
	b.pressed.connect(_open)
	return b


func _open() -> void:
	RelicList.open(_host)
