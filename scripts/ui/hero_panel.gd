class_name HeroPanel
extends PanelContainer
## Everything about one hero: picture, what it does, its stats and its gear slots.

const SIZE := Vector2(760, 192)
const ELEMENTS: Array[CardData.Element] = [CardData.Element.WATER, CardData.Element.NATURE, CardData.Element.FIRE, CardData.Element.SHADOW, CardData.Element.LIGHT]

## "Skills" was clicked.
signal skills_requested(hero: CardInstance)

## The gear slot icons of the shown hero (also the empty and locked ones).
var slots: Array[PieceIcon] = []


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	var style := UiKit.panel_style().roomy()
	style.content_margin_top = 12 # Six stat rows have to fit the fixed height.
	style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", style)


func show_empty() -> void:
	_clear()
	var hint := UiKit.label("Click a hero to see its stats and gear.", 16, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(hint)


## `unit` holds the stats to show: a live unit during a fight, else RunState.preview_unit().
func show_hero(hero: CardInstance, unit: BattleUnit, bonus: Dictionary = {}) -> void:
	_clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.add_child(_identity(hero))
	row.add_child(_you_abilities(hero, unit, bonus) if hero.is_you else _abilities(hero, unit))
	row.add_child(_stats(unit, hero.is_you))
	row.add_child(_gear(hero))


func _clear() -> void:
	slots.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _identity(hero: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(120, 0)
	column.add_theme_constant_override("separation", 0)
	var picture := PieceIcon.make_you_picture(64) if hero.is_you else PieceIcon.make_picture(hero.data, 48 if hero.data.unit.hero_class != null else 64, PieceIcon.is_hybrid(hero))
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(picture)
	if hero.is_you:
		column.add_child(_centered("You", 16, UiKit.GOLD))
		if RunState.player_class != null:
			column.add_child(_centered(RunState.player_class.display_name, 13, UiKit.INK))
		return column
	column.add_child(_centered(hero.data.display_name, 15, UiKit.GOLD))
	column.add_child(_centered("Level %d %s" % [hero.level, UnitData.class_name_of(hero.data.unit.unit_class)], 13, UiKit.INK))
	column.add_child(_centered("Best in: %s" % UnitData.zone_name(hero.data.unit.preferred_zone), 13, UiKit.MUTED))
	if hero.origin != CardInstance.Origin.NONE:
		var origin := _centered(hero.origin_name(), 13, UiKit.origin_color(hero.origin).lightened(0.35))
		origin.mouse_filter = Control.MOUSE_FILTER_PASS
		origin.tooltip_text = "Merge one Nature and one Mech hero into a Hybrid."
		column.add_child(origin)
	if hero.data.unit.hero_class != null:
		var choose := UiKit.button("Skills", func() -> void: skills_requested.emit(hero), 90)
		choose.name = "Skills"
		choose.custom_minimum_size.y = 0
		choose.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		choose.tooltip_text = "See all skills of this hero. From level 3 you choose which 3 it uses."
		column.add_child(choose)
	return column


## You: the Lone Wolf bonus, then what your gear does.
func _you_abilities(you: CardInstance, stats: BattleUnit, bonus: Dictionary) -> Control:
	var parts: PackedStringArray = [lone_wolf_text(bonus)]
	for cast in stats.skill_casts:
		parts.append("%s: %s" % ["Combo skill" if cast["combo"] else "Skill", cast["name"]])
	parts.append_array(_passive_lines(you))
	if you.items.is_empty():
		parts.append("Give yourself a skill to fight along.")
	return _text_box(parts)


static func lone_wolf_text(bonus: Dictionary) -> String:
	var spots: int = bonus.get("spots", 0)
	if spots <= 0:
		return "Lone Wolf: no bonus with this many heroes."
	var list: PackedStringArray = []
	if bonus["attack"] > 0:
		list.append("+%d%% attack" % bonus["attack"])
	list.append("+%d%% HP" % bonus["hp"])
	list.append("+%d%% magic" % int(bonus["magic"]))
	return "Lone Wolf x%d: %s" % [spots, ", ".join(list)]


func _passive_lines(holder: CardInstance) -> PackedStringArray:
	var lines: PackedStringArray = []
	for gear in holder.items:
		if gear.data.is_passive():
			lines.append("%s: %s" % [gear.data.display_name, gear.data.build_description(gear.level).trim_prefix("Passive: ")])
		if gear.part != null and gear.part.is_passive():
			lines.append("%s: %s" % [gear.part.display_name, gear.part.build_description(gear.part_level).trim_prefix("Passive: ")])
	return lines


func _text_box(parts: PackedStringArray) -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(160, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var text := UiKit.label("\n".join(parts), 13, UiKit.INK)
	text.add_theme_constant_override("line_spacing", -1)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)
	return scroll


## Ability and on-hit passive of a hero, plus those of the hero merged into it.
static func hero_lines(hero: CardInstance) -> PackedStringArray:
	if hero.data.unit.hero_class != null:
		return hero.skill_lines()
	var lines := _unit_lines(hero.data.unit, hero.level)
	if hero.part != null and hero.part.unit != null:
		lines.append("Merged with %s Lv%d" % [hero.part.display_name, hero.part_level])
		lines.append_array(_unit_lines(hero.part.unit, hero.part_level))
	return lines


static func _unit_lines(unit: UnitData, level: int) -> PackedStringArray:
	var lines: PackedStringArray = []
	if unit.has_ability():
		lines.append(unit.ability_text(level))
	for effect in unit.on_hit_effects:
		if effect != null:
			lines.append("Passive: on hit, %s." % effect.describe(level - 1).to_lower())
	return lines


func _abilities(hero: CardInstance, stats: BattleUnit) -> Control:
	var parts := hero_lines(hero)
	for cast in stats.skill_casts:
		parts.append("%s: %s" % ["Combo skill" if cast["combo"] else "Skill", cast["name"]])
	parts.append_array(_passive_lines(hero))
	for perk in hero.perks:
		parts.append("%s: %s" % [perk.display_name, perk.build_description()])
	if parts.is_empty():
		parts.append("No ability. Equip a skill to give it one.")
	return _text_box(parts)


func _stats(unit: BattleUnit, you: bool) -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", -2)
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
	if you:
		# Without gear you don't attack; with it you reach the whole board.
		var fights := unit.attack > 0
		rows[1][1] = str(unit.attack) if fights else "-"
		rows[2][1] = rows[2][1] if fights else "-"
		rows[3][1] = "all" if fights else "-"
	for element in ELEMENTS:
		rows.append(["%s res." % CardData.element_name(element), "%d%%" % unit.resists.get(element, 0)])
	if rows.size() % 2 == 1:
		rows.append(["Mana", "%d/%d" % [unit.mana, unit.max_mana]])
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
	var rules := RunState.rules
	# Four slots fit; more (relics, later acts) scroll.
	var count := maxi(rules.max_level, hero.item_slots())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(2 * PieceIcon.SIZE.x + 8, 2 * PieceIcon.SIZE.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(grid)
	for i in count:
		var icon := PieceIcon.new()
		icon.slot = i
		icon.locked = i >= hero.item_slots()
		var caption := "Empty"
		if icon.locked:
			caption = "Act %d" % (i - rules.you_slots + 2) if hero.is_you else "Level %d" % (i + 1)
		icon.setup(hero.items[i] if i < hero.items.size() else null, caption)
		if icon.locked:
			icon.modulate = Color(1, 1, 1, 0.45)
		grid.add_child(icon)
		slots.append(icon)
	return column


func _centered(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
