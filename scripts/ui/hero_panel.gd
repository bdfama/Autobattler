class_name HeroPanel
extends PanelContainer
## Everything about one hero: picture, what it does, its stats and its gear slots.

const SIZE := Vector2(860, 308)
## A hybrid shows the skills of both halves side by side.
const HYBRID_SIZE := Vector2(1180, 308)
## Stats and gear, right of the skill texts.
const SIDE_WIDTH := 4 * 70.0 + 8.0

## Shown wherever attacks per turn are.
const STEP_TIP := "A step costs one attack"
const STAT_NAMES := {
	"heart": "HP", "block": "Block at the start", "sword": "Attack", "speed": "APT: attacks per turn. " + STEP_TIP, "range": "Attack range",
	"crit": "CRIT: chance that an attack, CARD or SKILL deals more damage", "attack": "ATTACK: basic attacks and CARDs", "armor": "DEFENSE: each point takes 1% off basic attacks, at most 60%", "up": "Strength", "magic": "Skill power", "mana": "Turns until a skill is ready",
}

## "Skills" was clicked.
signal skills_requested(hero: CardInstance)

## The gear slot icons of the shown hero (also the empty and locked ones).
var slots: Array[PieceIcon] = []


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	var style := UiKit.panel_style().roomy()
	style.content_margin_top = 12 # The text and six stat rows have to fit the fixed height.
	style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", style)


func show_empty() -> void:
	_clear()
	var hint := UiKit.label("Click a hero", 16, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(hint)


static func size_for(hero: CardInstance) -> Vector2:
	var hybrid := hero != null and not hero.is_you and hero.part != null and hero.part.unit != null
	return HYBRID_SIZE if hybrid else SIZE


## `unit` holds the stats to show: a live unit during a fight, else RunState.preview_unit().
func show_hero(hero: CardInstance, unit: BattleUnit) -> void:
	_clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	row.add_child(_identity(hero))
	var blocks := blocks_of(hero, unit)
	var texts := _text_box(blocks[0], blocks[1])
	var gold := gold_lines(hero)
	if not gold.is_empty(): # Under the first column of skills.
		texts.get_child(0).get_child(0).add_child(gold_row(gold))
	row.add_child(texts)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	side.add_theme_constant_override("separation", 8)
	side.add_child(_stats(unit, hero.is_you))
	if not hero.is_you or hero.item_slots() > 0:
		side.add_child(_gear(hero))
	row.add_child(side)
	# Unwrapped text can stretch the panel for a moment; it never shrinks by itself.
	set_deferred(&"size", custom_minimum_size)


func _clear() -> void:
	slots.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _identity(hero: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(120, 0)
	column.add_theme_constant_override("separation", 0)
	var picture := PieceIcon.make_you_picture(64) if hero.is_you else PieceIcon.make_hero_picture(hero.data, 112,
		48 if hero.data.unit.hero_class != null else 64, UnitSprite.merged_look(hero), hero.level, 40)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(picture)
	if hero.is_you:
		column.add_child(_centered(PlayerClassData.you_name(), 16, UiKit.GOLD))
		if RunState.player_class != null:
			column.add_child(_centered(RunState.player_class.display_name, 13, UiKit.INK))
		return column
	var name_label := _centered(hero.data.display_name, 16, UiKit.GOLD)
	name_label.add_theme_font_override("font", UiKit.heading_font())
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size = Vector2(120, 0) # Else it wraps per letter before layout.
	column.add_child(name_label)
	if hero.bond > 0 and RunState.rules.hearts_enabled:
		var hearts := BondHearts.create(hero.bond, 2)
		hearts.name = "Hearts"
		column.add_child(hearts)
	column.add_child(_centered("Level %d %s" % [hero.level, UnitData.class_name_of(hero.data.unit.unit_class)], 13, UiKit.INK))
	column.add_child(_centered("Best in: %s" % UnitData.zone_name(hero.data.unit.preferred_zone), 13, UiKit.MUTED))
	if hero.origin != CardInstance.Origin.NONE:
		var origin := _centered(hero.origin_name(), 13, UiKit.origin_color(hero.origin).lightened(0.35))
		origin.mouse_filter = Control.MOUSE_FILTER_PASS
		origin.tooltip_text = "Merge one Nature and one Mech hero into a Hybrid."
		column.add_child(origin)
	if hero.data.unit.hero_class != null:
		var choose := UiKit.button("Skills" if not hero.uses_kit() else "All it does", func() -> void: skills_requested.emit(hero), 90)
		choose.name = "Skills"
		choose.custom_minimum_size.y = 0
		choose.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		choose.tooltip_text = "See its CARDs, ULTIMATE, SKILLs and PASSIVEs, also those of the next levels." if hero.uses_kit() else "See all skills of this hero. From level 3 you choose which 3 it uses."
		column.add_child(choose)
	return column


## The named texts of a hero or you: [own blocks, blocks of the merged-in half].
## A block is {"name", "text", "element"} with "title", "info" and "fusion" where they apply.
static func blocks_of(hero: CardInstance, stats: BattleUnit) -> Array:
	return [_you_blocks(hero, stats), []] if hero.is_you else _hero_blocks(hero, stats)


static func _you_blocks(you: CardInstance, stats: BattleUnit) -> Array:
	var blocks := _cast_blocks(stats)
	blocks.append_array(_passive_blocks(you))
	if you.items.is_empty() and you.item_slots() > 0:
		blocks.append(_block("Give yourself a skill to fight along.", CardData.Element.NEUTRAL))
	return blocks


## The gold traits of a hero's classes at its level (both halves of a merged one, each once).
static func gold_lines(hero: CardInstance) -> PackedStringArray:
	var lines: PackedStringArray = []
	if hero.is_you:
		return lines
	for data: CardData in [hero.data, hero.part]:
		if data == null or data.unit == null or data.unit.hero_class == null:
			continue
		var text := data.unit.hero_class.gold_text(hero.level, RunState.rules)
		if text != "" and not lines.has(text):
			lines.append(text)
	return lines


## A coin with the gold traits beside it.
static func gold_row(lines: PackedStringArray) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "GoldTrait"
	row.add_theme_constant_override("separation", 6)
	var coin := UiKit.icon("coin", 16)
	coin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(coin)
	var text := "\n".join(lines)
	var words := RulesText.create(text, CardData.Element.NEUTRAL, 0.0, 15)
	words.name = "Words"
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.tooltip_text = text
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(words)
	return row


## One block of the text column: the name on its own line, its effect below.
static func _block(line: String, element: CardData.Element) -> Dictionary:
	var colon := line.find(": ")
	if colon < 0:
		return {"name": "", "text": line, "element": element}
	return {"name": line.left(colon), "text": line.substr(colon + 2), "element": element}


static func _cast_blocks(stats: BattleUnit) -> Array:
	var blocks: Array = []
	for cast in stats.skill_casts:
		var block := {"name": "Combo skill" if cast["combo"] else "Skill", "text": "", "title": cast["name"],
			"element": CardData.Element.NEUTRAL}
		var info := _cast_info(stats.card, cast["name"])
		if not info.is_empty():
			block["info"] = info
		blocks.append(block)
	return blocks


## The popup of a skill that comes from equipped gear.
static func _cast_info(holder: CardInstance, title: String) -> Dictionary:
	if holder == null:
		return {}
	for gear in holder.items:
		var combo := gear.fused_combo()
		if combo != null and combo.display_name == title:
			var level := mini(gear.level, gear.part_level)
			return SkillInfo.make(title, combo.build_description(level), combo.element_a, 1)
		for half: Array in [[gear.data, gear.level], [gear.part, gear.part_level]]:
			var data: CardData = half[0]
			if data != null and data.display_name == title:
				return SkillInfo.make(title, data.build_description(half[1]), data.element, SkillInfo.card_turns(data))
	return {}


static func _passive_blocks(holder: CardInstance) -> Array:
	var blocks: Array = []
	for gear in holder.items:
		if gear.data.is_passive():
			blocks.append({"name": gear.data.display_name, "element": gear.data.element,
				"text": gear.data.build_description(gear.level).trim_prefix("Passive: ")})
		if gear.part != null and gear.part.is_passive():
			blocks.append({"name": gear.part.display_name, "element": gear.part.element,
				"text": gear.part.build_description(gear.part_level).trim_prefix("Passive: ")})
	return blocks


## The texts: a block per skill or passive, in one column or two (a hybrid's halves),
## scrolling only when they don't fit.
func _text_box(blocks: Array, second: Array = []) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Texts"
	scroll.custom_minimum_size = Vector2(240, 0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	scroll.add_child(columns)
	for list: Array in [blocks, second]:
		if list.is_empty():
			continue
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 4)
		columns.add_child(column)
		for entry: Dictionary in list:
			column.add_child(_block_view(entry))
	return scroll


func _block_view(entry: Dictionary) -> Control:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	if entry["name"] != "":
		var title: String = entry["name"]
		if entry.has("title"):
			title += ": " + String(entry["title"])
		var color := UiKit.FUSION_TRIM if entry.get("fusion", false) else UiKit.GOLD
		if SkillInfo.is_legendary(entry.get("info", {})):
			title = "LEGENDARY · " + title
			color = SkillInfo.legendary_color()
		var name_label := UiKit.heading(title, 16, color)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.custom_minimum_size = Vector2(150, 0) # Else it wraps per letter before layout.
		block.add_child(name_label)
	if entry["text"] != "":
		var text := RulesText.create(entry["text"], entry["element"], 0.0, 15)
		text.tooltip_text = entry["text"]
		text.mouse_filter = Control.MOUSE_FILTER_PASS
		block.add_child(text)
	if entry.has("info"):
		for child: Control in block.get_children():
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SkillInfo.attach(block, entry["info"])
	return block


## Ability and on-hit passive of a hero, plus those of the hero merged into it.
static func hero_lines(hero: CardInstance) -> PackedStringArray:
	if hero.uses_kit():
		return PackedStringArray(SkillText.rows(hero).map(func(r: Dictionary) -> String: return "%s: %s" % [r["title"], r["text"]]))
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


static func _hero_blocks(hero: CardInstance, stats: BattleUnit) -> Array:
	var blocks: Array = []
	var merged: Array = []
	var element := hero.data.element
	var in_part := false
	for line in hero_lines(hero):
		if line.begins_with("Merged with") and hero.part != null: # Only splits the halves.
			element = hero.part.element
			in_part = true
			continue
		(merged if in_part else blocks).append(_block(line, element))
	for half: Array in [[blocks, false], [merged, true]]: # Both halves can have a skill of the same name.
		for block: Dictionary in half[0]:
			for info: Dictionary in SkillInfo.of_card(hero, half[1]):
				if info["title"] == block["name"]:
					block["info"] = info
					block["element"] = info["element"] # An item's SKILL keeps its own element.
					block["fusion"] = info.get("fusion", false)
	# Next to the one skill of the other half, so both columns stay short.
	if not merged.is_empty():
		for block: Dictionary in blocks.duplicate():
			if block.get("fusion", false):
				blocks.erase(block)
				merged.push_front(block)
	var extra := _cast_blocks(stats)
	extra.append_array(_passive_blocks(hero))
	for perk in hero.perks if not hero.uses_kit() else []:
		extra.append({"name": perk.display_name, "text": perk.build_description(), "element": hero.data.element})
	blocks.append_array(extra)
	if blocks.is_empty():
		blocks.append(_block("No ability. Equip a skill to give it one.", element))
	return [blocks, merged]


## "hp/max" as shown: You count in points in a fight, so yours go back to HP.
static func hp_text(unit: BattleUnit) -> String:
	if unit.is_commander:
		return "%d/%d" % [PlayerHp.to_hp(unit.hp), PlayerHp.to_hp(unit.max_hp)]
	return "%d/%d" % [unit.hp, unit.max_hp]


## Hits per turn: "2", or with one decimal for a fraction ("2.4").
static func hits_text(hits: float) -> String:
	return str(snappedf(hits, 0.1)).trim_suffix(".0")


## What a stat is; for the skill power also where it comes from.
static func stat_tip(id: String, unit: BattleUnit) -> String:
	if unit.kit and id == "magic":
		return "MAGIC: what spells, heals and many SKILLs are calculated from"
	if unit.kit and id == "sword":
		return STAT_NAMES["attack"]
	if unit.kit and id == "armor":
		return STAT_NAMES["armor"]
	if id != "magic":
		return STAT_NAMES.get(id, "")
	return "Skill power: how hard its skills hit, heal and Block. " + unit.data.hero_class.power_source()


## [icon id, value] per stat. A hero: the six of HeroStatBlock first, the rest after them.
static func stat_rows(unit: BattleUnit, you: bool) -> Array:
	var block := str(BlockShields.yours(UnitToken.start_block(unit)) if unit.is_commander else UnitToken.start_block(unit))
	var rows: Array = []
	if you:
		# Without gear you don't attack; with it you reach the whole board.
		var fights := unit.attack > 0
		rows = [["heart", hp_text(unit)], ["block", block], ["sword", str(unit.attack) if fights else "-"],
			["speed", hits_text(unit.hits_per_turn()) if fights else "-"], ["range", "all" if fights else "-"],
			["crit", "%d%%" % unit.crit_chance]]
	else:
		var stats := HeroStatBlock.of_unit(unit)
		for key in HeroStatBlock.KEYS:
			rows.append([HeroStatBlock.ICONS[key], hp_text(unit) if key == &"hp" else HeroStatBlock.text(stats, key)])
		rows.append_array([["block", block], ["range", str(unit.attack_range)]])
	if unit.strength_total() != 0:
		rows.append(["up", str(unit.strength_total())])
	if you and rows.size() % 2 == 1:
		rows.append(["mana", str(maxi(roundi(float(unit.max_mana) / GameRules.CHARGE_PER_TURN), 1)) if unit.max_mana > 0 else "-"])
	return rows


func _stats(unit: BattleUnit, you: bool) -> Control:
	var rows := stat_rows(unit, you)
	if you:
		# Two stats per line: the first half on the left, the second half on the right.
		var half := rows.size() / 2
		var pairs: Array = []
		for i in half:
			pairs.append_array([rows[i], rows[i + half]])
		return _icon_grid(pairs, unit, 4, 76)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.add_child(HeroStatBlock.grid(HeroStatBlock.of_unit(unit), 2, 15, true, {&"hp": hp_text(unit)}))
	var extra := rows.slice(HeroStatBlock.KEYS.size())
	column.add_child(_icon_grid(extra, unit, extra.size() * 2, 34))
	return column


func _icon_grid(rows: Array, unit: BattleUnit, columns: int, width: float) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", -3)
	for entry: Array in rows:
		var key := UiKit.icon(entry[0], 16)
		key.tooltip_text = stat_tip(entry[0], unit)
		key.mouse_filter = Control.MOUSE_FILTER_PASS
		key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(key)
		var value := UiKit.label(entry[1], 15, UiKit.INK)
		value.custom_minimum_size = Vector2(width, 0)
		value.tooltip_text = stat_tip(entry[0], unit)
		value.mouse_filter = Control.MOUSE_FILTER_PASS
		if entry[1].begins_with("-"):
			value.add_theme_color_override("font_color", Color("ff6b6b"))
		grid.add_child(value)
	return grid


func _gear(hero: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.add_child(UiKit.heading("Skills %d/%d" % [hero.items.size(), hero.item_slots()], 15))
	var rules := RunState.rules
	# Four slots fit on a row; more (relics, later acts) scroll.
	var count := maxi(RunState.max_level_of(hero.data) if hero.data != null else rules.max_level, hero.item_slots())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(SIDE_WIDTH, PieceIcon.SIZE.y + 2)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	scroll.add_child(grid)
	for i in count:
		var icon := PieceIcon.new()
		icon.slot = i
		icon.locked = i >= hero.item_slots()
		icon.setup(hero.items[i] if i < hero.items.size() else null, slot_caption(hero, i))
		if icon.locked:
			icon.modulate = Color(1, 1, 1, 0.45)
		grid.add_child(icon)
		slots.append(icon)
	return column


## What an empty or locked gear slot says.
static func slot_caption(hero: CardInstance, index: int) -> String:
	if index < hero.item_slots():
		return "Empty"
	return "Act %d" % (index - RunState.rules.you_slots + 2) if hero.is_you else "Level %d" % (index + 1)


func _centered(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func element_icon(element: CardData.Element, side: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load(RulesText.ICON % CardData.element_name(element).to_lower())
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(side, side)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
