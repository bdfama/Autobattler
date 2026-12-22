class_name HeroSummary
extends PanelContainer
## Compact card of the selected hero (or you) in the battle screen's top left corner:
## portrait, name, HP, attack, speed and gear slots. "Details" opens the full HeroPanel.

signal details_requested

const SIZE := Vector2(318, 169)

## The gear slot icons of the shown hero.
var slots: Array[PieceIcon] = []


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	var style := UiKit.panel_style(Color(UiKit.BLUE, 0.96))
	style.content_margin_left = 16 # Text stays clear of the frame; the height is fixed.
	style.content_margin_right = 16
	add_theme_stylebox_override("panel", style)


func show_empty() -> void:
	_clear()
	var hint := UiKit.label("Click a hero to see its stats and gear.", 15, UiKit.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(hint)


## `unit` holds the stats to show, as for HeroPanel.show_hero().
func show_hero(hero: CardInstance, unit: BattleUnit) -> void:
	_clear()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var picture := PieceIcon.make_you_picture(64) if hero.is_you else PieceIcon.make_picture(hero.data, 64, PieceIcon.is_hybrid(hero))
	top.add_child(picture)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var title := "You" if hero.is_you else hero.data.display_name + (" Lv%d" % hero.level if hero.level > 1 else "")
	var name_label := UiKit.label(title, 17, UiKit.GOLD)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(name_label)
	var fights := not hero.is_you or unit.attack > 0
	info.add_child(UiKit.label("HP %d/%d" % [unit.hp, unit.max_hp], 14, UiKit.INK))
	info.add_child(UiKit.label("Attack %s" % (str(unit.attack) if fights else "-"), 14, UiKit.INK))
	info.add_child(UiKit.label("Speed %s" % ("%.1fs" % (float(unit.attack_ticks) / BattleSim.TICKS_PER_SECOND) if fights else "-"), 14, UiKit.INK))

	var details := UiKit.button("Details", details_requested.emit, 68)
	details.name = "Details"
	details.custom_minimum_size.y = 28
	details.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(details)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, PieceIcon.SIZE.y + 4)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	scroll.add_child(row)
	for i in hero.item_slots():
		var icon := PieceIcon.new()
		icon.slot = i
		icon.setup(hero.items[i] if i < hero.items.size() else null, "Empty")
		row.add_child(icon)
		slots.append(icon)


func _clear() -> void:
	slots.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
