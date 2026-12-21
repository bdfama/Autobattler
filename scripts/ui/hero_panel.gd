class_name HeroPanel
extends PanelContainer
## Everything about one hero: picture, what it does, its stats and its gear slots.

const SIZE := Vector2(760, 192)
const ELEMENTS: Array[CardData.Element] = [CardData.Element.WATER, CardData.Element.NATURE, CardData.Element.FIRE, CardData.Element.SHADOW]

## The gear slot icons of the shown hero (also the empty and locked ones).
var slots: Array[PieceIcon] = []


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BLUE_DARK, UiKit.TEAL, 2))


func show_empty() -> void:
	_clear()
	var hint := UiKit.label("Click a hero to see its stats and gear.", 16, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(hint)


## `unit` holds the stats to show: a live unit during a fight, else RunState.preview_unit().
func show_hero(hero: CardInstance, unit: BattleUnit) -> void:
	_clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	row.add_child(_identity(hero))
	row.add_child(_abilities(hero, unit))
	row.add_child(_stats(unit))
	row.add_child(_gear(hero))


func _clear() -> void:
	slots.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _identity(hero: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(120, 0)
	column.add_theme_constant_override("separation", 2)
	var picture := PieceIcon.make_picture(hero.data, 96)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(picture)
	column.add_child(_centered(hero.data.display_name, 16, UiKit.GOLD))
	column.add_child(_centered("Level %d %s" % [hero.level, UnitData.class_name_of(hero.data.unit.unit_class)], 13, UiKit.INK))
	column.add_child(_centered("Best in: %s" % UnitData.zone_name(hero.data.unit.preferred_zone), 13, UiKit.MUTED))
	return column


func _abilities(hero: CardInstance, stats: BattleUnit) -> Control:
	var unit := hero.data.unit
	var parts: PackedStringArray = []
	if unit.has_ability():
		parts.append(unit.ability_text(hero.level))
	for effect in unit.on_hit_effects:
		if effect != null:
			parts.append("Passive: on hit, %s." % effect.describe(hero.level - 1).to_lower())
	for cast in stats.skill_casts:
		parts.append("%s: %s" % ["Combo skill" if cast["combo"] else "Skill", cast["name"]])
	for gear in hero.items:
		if gear.data.is_passive():
			parts.append("%s: %s" % [gear.data.display_name, gear.data.build_description(gear.level).trim_prefix("Passive: ")])
	for perk in hero.perks:
		parts.append("%s: %s" % [perk.display_name, perk.build_description()])
	if parts.is_empty():
		parts.append("No ability. Equip a skill to give it one.")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(178, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var text := UiKit.label("\n".join(parts), 13, UiKit.INK)
	text.add_theme_constant_override("line_spacing", -1)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)
	return scroll


func _stats(unit: BattleUnit) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	var rows: Array = [
		["HP", "%d/%d" % [unit.hp, unit.max_hp]],
		["Attack", str(unit.attack)],
		["Speed", "%.1fs" % (float(unit.attack_ticks) / BattleSim.TICKS_PER_SECOND)],
		["Range", str(unit.attack_range)],
		["Crit", "%d%%" % unit.crit_chance],
		["Magic dmg", "+%d%%" % unit.magic_power],
		["Dmg resist", "%d%%" % unit.armor],
		["Magic res.", "%d%%" % unit.magic_resist],
	]
	for element in ELEMENTS:
		rows.append(["%s res." % CardData.element_name(element), "%d%%" % unit.resists.get(element, 0)])
	# Two stats per line: the first half on the left, the second half on the right.
	var half := rows.size() / 2
	for i in half:
		for entry: Array in [rows[i], rows[i + half]]:
			grid.add_child(UiKit.label(entry[0], 13, UiKit.MUTED))
			var value := UiKit.label(entry[1], 13, UiKit.INK)
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.custom_minimum_size = Vector2(38, 0)
			if entry[1].begins_with("-"):
				value.add_theme_color_override("font_color", Color("ff6b6b"))
			grid.add_child(value)
	return grid


func _gear(hero: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.add_child(UiKit.label("Skills %d/%d" % [hero.items.size(), hero.item_slots()], 15, UiKit.GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	column.add_child(grid)
	for i in RunState.rules.max_level:
		var icon := PieceIcon.new()
		icon.slot = i
		icon.locked = i >= hero.item_slots()
		icon.setup(hero.items[i] if i < hero.items.size() else null, "Level %d" % (i + 1) if icon.locked else "Empty")
		if icon.locked:
			icon.modulate = Color(1, 1, 1, 0.45)
		grid.add_child(icon)
		slots.append(icon)
	return column


func _centered(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
