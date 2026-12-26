class_name MergePopup
extends Control
## Confirm merging two heroes, merging two spells or fusing two skills. Two heroes: the one that stays with its own
## skills at the left; at the right the fusion skill, every skill of the other (click one away) and
## the choice of a Detonate,
## below the stats and what is lost. Click a portrait to choose the hero that stays. Two skill
## cards: A + B = result, the stats and every skill as old -> new.
## The popup of two heroes stays narrow, MergeMorph plays at both sides of it.
## Two spells: like two heroes, with the spell that leads (its element and name come first) at the
## left, what both do, the skill they set off together and the choice of a perk at the right.
## All numbers come from RunState.merge_preview / spell_merge_preview and a simulated team before and after
## (`stat_changes`, `skill_changes`, `gains`, `losses`). Changes nothing itself; emits `confirmed`.

## `choice`: "pick" (heroes: HeroSkill index of the Detonate, spells: the perk; -1 = the default),
## "dropped" (skills of the other hero clicked away), "detonate" (spells).
signal confirmed(keep: CardInstance, other: CardInstance, choice: Dictionary)

const PORTRAIT := 72.0
## Widest the popup of two heroes gets.
const MAX_WIDTH := 670.0
const LEFT_WIDTH := 164.0
const RIGHT_WIDTH := 434.0

var keep: CardInstance
var other: CardInstance
## Set for two heroes on the board: swaps their places instead of merging.
var on_swap: Callable
## Heroes: HeroSkill index of the Detonate; spells: the perk (RunState.spell_merge_perks); -1 = the default.
var pick: int = -1
## Skills of `other` that were clicked away.
var dropped: Array[int] = []
## The merged spell becomes a Detonate.
var detonate: bool = false
## The animation behind the panel; it lives as long as the popup.
var _morph: MergeMorph


func setup(p_keep: CardInstance, p_other: CardInstance) -> MergePopup:
	keep = p_keep
	other = p_other
	return self


func _ready() -> void:
	_build()


static func _is_hero(card: CardInstance) -> bool:
	return card.data.kind == CardData.Kind.HERO


static func _is_spell(card: CardInstance) -> bool:
	return card.data.is_castable()


## The result with the choices made so far.
func _preview() -> CardInstance:
	if _is_spell(keep):
		return RunState.spell_merge_preview(keep, other, maxi(pick, 0), detonate)
	return RunState.merge_preview(keep, other, dropped, pick)


# ---------------------------------------------------------------- what changes

## Rows {"id", "icon", "name", "old", "new", "better": 1 / 0 / -1, "minor"}. Minor ones only get
## a row when they get worse, else they are in the tooltip. Heroes are compared with the one
## that stays.
static func stat_changes(p_keep: CardInstance, p_other: CardInstance) -> Array[Dictionary]:
	var result := RunState.merge_preview(p_keep, p_other)
	var rows: Array[Dictionary] = [_change("level", "Level", p_keep.level, result.level)]
	if not _is_hero(p_keep):
		rows.append(_change("slot", "Slots these skills take on a hero", 2, 1, "", true))
		var casts: Array = [p_keep.data, p_other.data].filter(func(c: CardData) -> bool: return not c.is_passive())
		var combo := result.fused_combo()
		if combo != null:
			var old_turns: int = casts.map(func(c: CardData) -> int: return SkillInfo.card_turns(c)).min()
			rows.append(_change("mana", "Turns until it is ready for You (heroes use their own bar)", old_turns, 1, "", true))
		return rows.filter(func(r: Dictionary) -> bool: return r["id"] != "mana" or r["better"] != 0)
	var units := _units(p_keep, p_other, result)
	var before: BattleUnit = units[0]
	var after: BattleUnit = units[1]
	var old := HeroStatBlock.of_unit(before)
	var new := HeroStatBlock.of_unit(after)
	for key in HeroStatBlock.KEYS: # The six of every screen, always shown.
		rows.append(_change(HeroStatBlock.ICONS[key], HeroStatBlock.LABELS[key], snappedf(old[key], 0.1), snappedf(new[key], 0.1),
			"%" if key == &"crit" else ""))
	rows.append(_change("block", "Block at the start", UnitToken.start_block(before), UnitToken.start_block(after)))
	rows.append(_change("skill", "Skills it casts", _skill_count(p_keep), _skill_count(result)))
	rows.append(_change("slot", "Slots for loose skills", p_keep.item_slots(), result.item_slots()))
	for row: Dictionary in [
			_change("range", "Attack range", before.attack_range, after.attack_range),
			_change("up", "Strength", before.strength_total(), after.strength_total())]:
		if row["better"] != 0:
			row["minor"] = true
			rows.append(row)
	return rows


static func _change(id: String, title: String, old: float, new: float, unit: String = "", low_is_good: bool = false) -> Dictionary:
	var diff := snappedf(new - old, 0.1)
	return {"id": id, "icon": id, "name": title, "old": Effect.number(old) + unit, "new": Effect.number(new) + unit,
		"minor": false, "better": signi(int(signf(diff))) * (-1 if low_is_good else 1)}


## The kept hero before and after. On the board both stand on its cell among the team, so the
## numbers match the hero panel; else both are taken alone, without a zone bonus.
static func _units(p_keep: CardInstance, p_other: CardInstance, result: CardInstance) -> Array[BattleUnit]:
	if RunState.is_on_board(p_keep):
		var old_team: Array = []
		var new_team: Array = []
		for cell: Vector2i in RunState.board:
			var hero: CardInstance = RunState.board[cell]
			old_team.append({"card": hero, "cell": cell})
			if hero != p_other:
				new_team.append({"card": result if hero == p_keep else hero, "cell": cell})
		var before := _find(old_team, p_keep)
		var after := _find(new_team, result)
		if before != null and after != null:
			return [before, after]
	var front := p_keep.data.unit.preferred_zone == UnitData.Zone.FRONT
	var spot := Vector2i(0, BattleSim.BOARD_HEIGHT - 1 if front else BattleSim.PLAYER_FIRST_ROW)
	return [_find([{"card": p_keep, "cell": spot}], p_keep), _find([{"card": result, "cell": spot}], result)]


static func _find(team: Array, card: CardInstance) -> BattleUnit:
	for unit in RunState._preview_sim(team, 1).units:
		if unit.card == card:
			return unit
	return null


static func _skill_count(hero: CardInstance) -> int:
	return SkillInfo.of_card(hero).size() + SkillInfo.of_card(hero, true).size()


## What the skill card does now: {"parts", "text"} per skill, first its own half.
static func _skills_of(card: CardInstance) -> Array[Dictionary]:
	var combo := card.fused_combo()
	if combo != null:
		var level := mini(card.level, card.part_level)
		return [_skill(combo.display_name, EffectIcons.of_effects(combo.effects, level, combo.element_a), combo.build_description(level),
			combo.element_a, 1)]
	return _half_skills(card, false) + _half_skills(card, true)


static func _half_skills(card: CardInstance, of_part: bool) -> Array[Dictionary]:
	var source := card.part if of_part else card.data
	if source == null:
		return []
	var level := card.part_level if of_part else card.level
	return [_skill(source.display_name, EffectIcons.of_skill_card(source, level), source.build_description(level),
		source.element, SkillInfo.card_turns(source))]


static func _skill(title: String, parts: Array[Dictionary], text: String, element: int, turns: int) -> Dictionary:
	return {"kind": "skill", "parts": parts, "text": "%s\n%s" % [title, text], "info": SkillInfo.make(title, text, element, turns)}


## Fusing two skill cards, per skill what happens: {"from": the card it belongs to, "state",
## "old": skills, "new": skills}. "change": another version replaces it; "new": the kept card
## gets it as it is. A skill of the kept card that stays the same is left out.
static func skill_changes(p_keep: CardInstance, p_other: CardInstance) -> Array[Dictionary]:
	var result := RunState.merge_preview(p_keep, p_other)
	var list: Array[Dictionary] = []
	if result.fused_combo() != null:
		return [{"from": p_keep, "state": "change", "old": _skills_of(p_keep) + _skills_of(p_other), "new": _skills_of(result)}]
	for card: CardInstance in [p_keep, p_other]:
		var entry := {"from": card, "state": "change", "old": _half_skills(card, false), "new": _half_skills(result, card == p_other)}
		if entry["old"][0]["text"] == entry["new"][0]["text"]:
			if card == p_keep:
				continue
			entry["state"] = "new"
			entry["old"] = []
		list.append(entry)
	return list


static func _line(kind: String, icon: String, label: String, tip: String) -> Dictionary:
	return {"kind": kind, "icon": icon, "label": label, "text": tip}


## Green items next to the skills: the other's perks and a perk to pick.
static func gains(p_keep: CardInstance, p_other: CardInstance) -> Array[Dictionary]:
	var result := RunState.merge_preview(p_keep, p_other)
	var list: Array[Dictionary] = []
	for perk in p_other.perks if not p_keep.uses_kit() else []:
		list.append(_line("perk", "level", perk.display_name, "Perk of %s\n%s" % [p_other.data.display_name, perk.build_description()]))
	# A hero's fusion skill comes instead of the perk pick.
	var fusion := _is_hero(p_keep) and CardDB.fusion_of(p_keep.data.unit) != null
	if result.level > maxi(p_keep.level, p_other.level) and not fusion and not CardDB.perks_for(p_keep.data.kind).is_empty():
		list.append(_line("pick", "level", "Pick a perk", "The level-up lets you choose a perk."))
	return list


## Red items next to the skills: the hero that goes, its place and skill slots of the team.
static func losses(p_keep: CardInstance, p_other: CardInstance) -> Array[Dictionary]:
	var result := RunState.merge_preview(p_keep, p_other)
	var list: Array[Dictionary] = []
	if _is_hero(p_keep):
		var tip := "%s leaves your team." % p_other.data.display_name
		if not p_other.items.is_empty():
			tip += " Its loose skills go back to your bag."
		list.append(_line("hero", "hero", p_other.data.display_name, tip))
		if RunState.is_on_board(p_keep) and RunState.is_on_board(p_other):
			list.append(_line("board", "sword", "-1 fighter", "Both are on the board: one hero less fights."))
		var slots := result.item_slots() - p_keep.item_slots() - p_other.item_slots()
		if slots < 0:
			list.append(_line("slots", "slot", "%d in team" % slots, "The two heroes have %d skill slots together, the result has %d." % [
				p_keep.item_slots() + p_other.item_slots(), result.item_slots()]))
	return list


# ---------------------------------------------------------------- the popup

func _build() -> void:
	for child in get_children():
		if child == _morph:
			continue
		remove_child(child)
		child.queue_free()
	var column := UiKit.popup_column(self, 12 if keep.data.kind == CardData.Kind.SKILL else 6)
	var result := _preview()
	# A fixed order, so choosing the other hero does not move them.
	var first := keep if keep.uid < other.uid else other
	var second := other if first == keep else keep
	if _morph == null:
		_morph = MergeMorph.new()
		add_child(_morph)
	move_child(_morph, 1) # Above the shade, below the panel.
	_morph.setup(first, second, result)
	if _is_hero(keep):
		_build_heroes(column, result)
	elif _is_spell(keep):
		_build_spells(column, result)
	else:
		_build_skills(column, first, second, result)


func _build_heroes(column: VBoxContainer, result: CardInstance) -> void:
	var text := "%s: level %d!" % [keep.base_name(), result.level] if result.level > keep.level else "Merge heroes?"
	var heading := UiKit.title(text)
	heading.add_theme_font_size_override("font_size", 30)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)
	body.add_child(_kept_side(result))
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = RIGHT_WIDTH
	right.add_theme_constant_override("separation", 2)
	body.add_child(right)
	var fusion := SkillInfo.of_fusion(result)
	if not fusion.is_empty():
		right.add_child(UiKit.heading("New skill", 18))
		right.add_child(SkillInfo.fusion_box(fusion, RIGHT_WIDTH))
	else:
		right.alignment = BoxContainer.ALIGNMENT_CENTER # Just the choice, next to the hero.
	_add_choice(right, result)

	var stats := HFlowContainer.new()
	stats.name = "Stats"
	stats.alignment = FlowContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("h_separation", 14)
	stats.add_theme_constant_override("v_separation", 2)
	var rows := stat_changes(keep, other)
	for i in rows.size():
		if rows[i]["id"] == "skill": # With the choices made here.
			rows[i] = _change("skill", rows[i]["name"], _skill_count(keep), _skill_count(result))
	_add_stat_line(stats, rows)
	column.add_child(stats)
	var neutral := UiKit.label("Merged heroes are neutral. Their cards keep their elements.", 15, UiKit.GOLD)
	neutral.name = "Neutral"
	neutral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(neutral)
	_add_extra(column)
	_add_buttons(column, "Merge", 150)


func _build_spells(column: VBoxContainer, result: CardInstance) -> void:
	var heading := UiKit.title("%s: level %d!" % [result.base_name(), result.level])
	heading.add_theme_font_override("font", UiKit.title_font()) # So fit_label measures with it.
	heading.add_theme_font_size_override("font_size", 30)
	UiKit.fit_label(heading, LEFT_WIDTH + RIGHT_WIDTH, 18)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)
	var side := VBoxContainer.new()
	side.name = "Kept"
	side.custom_minimum_size.x = LEFT_WIDTH
	side.add_theme_constant_override("separation", 6)
	body.add_child(side)
	side.add_child(_hero_button(keep, 112.0))
	var leads := UiKit.label("Leads: its element counts for the combo.", 15, UiKit.MUTED)
	leads.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leads.custom_minimum_size.x = LEFT_WIDTH
	leads.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(leads)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(space)
	side.add_child(_hero_button(other, 44.0))

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = RIGHT_WIDTH
	right.add_theme_constant_override("separation", 4)
	body.add_child(right)
	right.add_child(UiKit.heading("Does both", 18))
	var halves := HBoxContainer.new()
	halves.name = "Halves"
	halves.add_theme_constant_override("separation", 6)
	right.add_child(halves)
	var width := (RIGHT_WIDTH - 6) / 2.0
	for half in result.data.halves:
		var panel := PanelContainer.new()
		panel.custom_minimum_size.x = width
		panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.TEAL, 1).roomy())
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		panel.add_child(box)
		var title := UiKit.heading(half.display_name, 16, UiKit.INK)
		UiKit.fit_label(title, width - 28, 12)
		box.add_child(title)
		var text := half.build_description(result.effect_level())
		if half.is_aimed(): # Both land in one area.
			for shape: String in ["in the circle", "in the row", "in the column", "in a cross"]:
				text = text.replace(shape, ["in the circle", "in the row", "in the column", "in a cross"][_area_word(result.data)])
		box.add_child(RulesText.create(text, half.element, width - 28, 14))
		halves.add_child(panel)
	var extra := SkillInfo.of_spell_merge(result)
	if not extra.is_empty():
		right.add_child(UiKit.heading("New skill", 18))
		right.add_child(SkillInfo.fusion_box(extra, RIGHT_WIDTH))
	if CardData.can_become_detonate(keep.data, other.data):
		var types := _grid_of(right, "Play it as", 2)
		for on: bool in [false, true]:
			var type := CardData.ComboType.DETONATE if on else CardData.merge_of(keep.data, other.data).combo_type
			_option_button(types, "Type%d" % int(on), {"title": CardData.combo_type_name(type), "element": result.data.element,
				"type": type, "short": "Double Mult, then the combo restarts." if on else "Keeps the combo going.",
				"text": CardData.combo_type_text(type)}, detonate == on, func() -> void: _set_detonate(on))
	var options: Array[Dictionary] = []
	var perks := RunState.spell_merge_perks(keep, other)
	for i in perks.size():
		options.append({"index": i, "title": perks[i].display_name, "element": result.data.element, "text": perks[i].build_description()})
	if not options.is_empty():
		var grid := _grid_of(right, "Choose 1", 3)
		for option in options:
			_option_button(grid, "Option%d" % option["index"], option, option["index"] == maxi(pick, 0), _choose.bind(option["index"]))

	var stats := HFlowContainer.new()
	stats.name = "Stats"
	stats.alignment = FlowContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("h_separation", 18)
	_add_stat_line(stats, spell_stat_changes(keep, result))
	column.add_child(stats)
	_add_buttons(column, "Merge", 150)


static func _area_word(data: CardData) -> int:
	if data.aim_shape == CardData.AimShape.CROSS:
		return 3
	return 1 if data.aim_shape == CardData.AimShape.ROW else (2 if data.aim_shape == CardData.AimShape.COLUMN else 0)


## Level and energy.
static func spell_stat_changes(p_keep: CardInstance, result: CardInstance) -> Array[Dictionary]:
	var rows: Array[Dictionary] = [_change("level", "Level", p_keep.level, result.level),
		_change("mana", "Energy", p_keep.get_cost(), result.get_cost(), "", true)]
	return rows


## The kept hero and the skills it has after the merge; the other hero below, to keep instead.
func _kept_side(result: CardInstance) -> Control:
	var side := VBoxContainer.new()
	side.name = "Kept"
	side.custom_minimum_size.x = LEFT_WIDTH
	side.add_theme_constant_override("separation", 4)
	side.add_child(_hero_button(keep, 112.0))
	var keeps := UiKit.heading("Keeps", 17)
	keeps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(keeps)
	var own := SkillInfo.of_card(result).filter(func(i: Dictionary) -> bool: return not i.get("fusion", false))
	var chips := SkillInfo.chips(own)
	chips.size_flags_horizontal = Control.SIZE_FILL
	for chip: Control in chips.get_children():
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(chips)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(space)
	side.add_child(_hero_button(other, 44.0))
	return side


## A hero as a button: the kept one (gold) large, the other one as a small row.
func _hero_button(hero: CardInstance, picture_size: float) -> Button:
	var stays := hero == keep
	var button := Button.new()
	button.name = "Keep%d" % hero.uid
	button.custom_minimum_size = Vector2(LEFT_WIDTH, picture_size + (52 if stays else 14))
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = ("%s leads" if _is_spell(hero) else "%s stays") % hero.data.display_name if stays \
		else ("Let %s lead" if _is_spell(hero) else "Keep %s instead") % hero.data.display_name
	button.pressed.connect(_keep.bind(hero))
	var normal := UiKit.panel_style(UiKit.DEEP_TEAL if stays else UiKit.INSET, UiKit.GOLD if stays else UiKit.TEAL, 3 if stays else 1)
	for state: String in ["normal", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, normal)
	button.add_theme_stylebox_override("hover", normal if stays else UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.GOLD, 2))
	var box: BoxContainer = VBoxContainer.new() if stays else HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2 if stays else 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var picture := PieceIcon.make_hero_picture(hero.data, picture_size, picture_size, UnitSprite.merged_look(hero), hero.level)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	if hero.origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(hero.origin)
		badge.position = Vector2(picture_size - badge.size.x + 4, picture_size - 12)
		picture.add_child(badge)
	var title := UiKit.heading(hero.base_name(), 17 if stays else 15, UiKit.GOLD if stays else UiKit.INK)
	UiKit.fit_label(title, LEFT_WIDTH - (20 if stays else picture_size + 28), 12)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if stays:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(title)
	else:
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(title)
		words.add_child(UiKit.label("Lead instead?" if _is_spell(hero) else "Keep instead?", 15, UiKit.MUTED))
		box.add_child(words)
	return button


## All skills of the other hero at the new level, each a button that puts it away or back, and the
## Detonate to choose. A hero without a class only brings its ability.
func _add_choice(parent: Control, result: CardInstance) -> void:
	var unit := result.part.unit
	var choices := result.skill_choices(true)
	if result.uses_kit():
		parent.add_child(UiKit.heading("Gets the CARDs and PASSIVEs of both", 18))
		var skills := result.move_skills().size()
		if skills > HeroMoveData.MAX_SKILLS:
			parent.add_child(UiKit.label("You choose which %d of these %d own SKILLs stay." % [HeroMoveData.MAX_SKILLS, skills], 15, UiKit.MUTED))
		return
	if unit.hero_class == null:
		var gets := SkillInfo.of_card(result, true)
		if not gets.is_empty():
			parent.add_child(UiKit.heading("Gets", 18))
			for info: Dictionary in gets:
				parent.add_child(SkillInfo.chip(info))
	else:
		var grid := _grid_of(parent, "Gets all. Click away what you don't want.", 3)
		for index in choices:
			_option_button(grid, "Option%d" % index, _skill_option(unit, index, result.level), not dropped.has(index), _toggle.bind(index))
	if result.has_detonate():
		var grid := _grid_of(parent, "Choose a Detonate", 3)
		for index in HeroSkill.DETONATES:
			_option_button(grid, "Detonate%d" % index, _skill_option(result.data.unit, index, result.level),
				result.detonate_skill() == index, _choose.bind(index))


static func _skill_option(unit: UnitData, index: int, level: int) -> Dictionary:
	var short := HeroSkill.describe_short(unit, index, level, unit.skill_power_at(level))
	if BattleSim.hero_pairs and HeroSkill.TEMPLATES[index].has("trigger"):
		short += ", sets off a strong mark" if HeroSkill.TEMPLATES[index].has("amplify") else ", sets off its mark"
	return {"title": unit.skill_names[index], "element": unit.element, "type": HeroSkill.combo_type(index), "short": short,
		"text": HeroSkill.describe(unit, index, level, unit.skill_power_at(level))}


func _grid_of(parent: Control, title: String, columns: int) -> GridContainer:
	parent.add_child(UiKit.heading(title, 18))
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid


## `option`: "title", "text", "element" and optional "short" (shown instead of the text, which is
## then in the tooltip) and "type" (a CardData.ComboType: its icon behind the title).
func _option_button(grid: GridContainer, id: String, option: Dictionary, on: bool, pressed: Callable) -> void:
	var width := floorf((RIGHT_WIDTH - 6 * (grid.columns - 1)) / grid.columns)
	var button := Button.new()
	button.name = id
	button.set_meta(&"picked", on)
	button.custom_minimum_size = Vector2(width, 0)
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_FILL
	button.tooltip_text = option["text"]
	var style := UiKit.panel_style(UiKit.DEEP_TEAL if on else UiKit.INSET, UiKit.GOLD if on else UiKit.TEAL, 3 if on else 1)
	for state: String in ["normal", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override("hover", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.SAND, 2))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 11
	box.offset_right = -11
	box.offset_top = 6
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not on:
		box.modulate.a = 0.55
	button.add_child(box)
	var typed := option.has("type")
	var title := UiKit.heading(option["title"], 16, UiKit.INK)
	UiKit.fit_label(title, width - (44 if typed else 22), 11)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	if typed:
		var icon := CardFace.combo_icon(option["type"], 18)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(width - 28, 9)
		button.add_child(icon)
	box.add_child(RulesText.create(option.get("short", option["text"]), option["element"], width - 22, 14))
	# Buttons don't grow with their children, so follow the text's height.
	var fit := func() -> void: button.custom_minimum_size.y = box.get_combined_minimum_size().y + 13
	box.minimum_size_changed.connect(fit)
	fit.call()
	button.pressed.connect(pressed)
	grid.add_child(button)


func _choose(index: int) -> void:
	pick = index
	_build.call_deferred()


func _toggle(index: int) -> void:
	if dropped.has(index):
		dropped.erase(index)
	else:
		dropped.append(index)
	_build.call_deferred()


func _set_detonate(on: bool) -> void:
	detonate = on
	_build.call_deferred()


## The main stats on one line, each icon old -> new; the rest is in the tooltip.
func _add_stat_line(parent: Control, rows: Array[Dictionary]) -> void:
	var minor: PackedStringArray = []
	for row in rows:
		if row["minor"] and row["better"] >= 0:
			minor.append("%s %s → %s" % [row["name"], row["old"], row["new"]])
	var more := "\n".join(minor)
	for row in rows:
		if row["minor"] and row["better"] >= 0:
			continue
		var better: int = row["better"]
		var color := UiKit.BETTER if better > 0 else (UiKit.WORSE if better < 0 else UiKit.INK)
		var item := HBoxContainer.new()
		item.name = "Stat_%s" % row["id"]
		item.add_theme_constant_override("separation", 3)
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		item.tooltip_text = row["name"] + ("\n\n" + more if more != "" else "")
		item.add_child(UiKit.icon(row["icon"], 16))
		if row["icon"] in HeroStatBlock.ICONS.values():
			item.add_child(UiKit.label(row["name"], 15, UiKit.MUTED))
		item.add_child(UiKit.heading(row["old"], 16, UiKit.MUTED))
		item.add_child(UiKit.heading("→", 16, UiKit.MUTED))
		item.add_child(UiKit.heading(row["new"], 16, color))
		parent.add_child(item)


func _add_extra(column: Control) -> void:
	var extra := HFlowContainer.new()
	extra.name = "Extra"
	extra.alignment = FlowContainer.ALIGNMENT_CENTER
	extra.add_theme_constant_override("h_separation", 8)
	extra.add_theme_constant_override("v_separation", 4)
	column.add_child(extra)
	for item in losses(keep, other):
		extra.add_child(_chip(item, UiKit.WORSE))
	for item in gains(keep, other):
		extra.add_child(_chip(item, UiKit.BETTER))


func _add_buttons(column: Control, verb: String, width: int) -> void:
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	var merge := UiKit.primary_button(verb, func() -> void:
		queue_free()
		confirmed.emit(keep, other, {"pick": pick, "dropped": dropped, "detonate": detonate}), width)
	merge.name = "Confirm"
	buttons.add_child(merge)
	if on_swap.is_valid():
		buttons.add_child(UiKit.button("Swap places", func() -> void:
			queue_free()
			on_swap.call(), 140))
	buttons.add_child(UiKit.button("Cancel", queue_free, 120))
	var warning := UiKit.label("Can't be undone", 15, UiKit.WORSE.lerp(UiKit.MUTED, 0.35))
	warning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	buttons.add_child(warning)


func _build_skills(column: VBoxContainer, first: CardInstance, second: CardInstance, result: CardInstance) -> void:
	var heading := UiKit.heading("Fuse skills?", 26)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 16)
	column.add_child(top)
	top.add_child(_portrait(first, false))
	top.add_child(_sign("+"))
	top.add_child(_portrait(second, false))
	top.add_child(_sign("="))
	top.add_child(_portrait(result, true))

	var body := HBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 12)
	column.add_child(body)
	_add_stats(body, stat_changes(keep, other))
	var changes := skill_changes(keep, other)
	if not changes.is_empty():
		_add_skills(body, changes)
	_add_extra(column)
	_add_buttons(column, "Fuse", 180)


func _keep(hero: CardInstance) -> void:
	if hero == keep:
		return
	other = keep
	keep = hero
	pick = -1
	dropped.clear()
	_build.call_deferred()


## Picture, name and level of a skill card.
func _portrait(piece: CardInstance, result: bool) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(176, 146)
	frame.add_theme_stylebox_override("panel",
		UiKit.panel_style(UiKit.INSET, UiKit.BETTER.darkened(0.25), 2) if result else StyleBoxEmpty.new())
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 1)
	frame.add_child(box)
	var picture := PieceIcon.make_picture(piece.data, PORTRAIT, "", piece.level)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(picture)
	if result and piece.part != null:
		var second := PieceIcon.make_picture(piece.part, PORTRAIT * 0.5)
		second.position = Vector2(PORTRAIT - 26, PORTRAIT - 30)
		picture.add_child(second)
	var title := UiKit.heading(piece.base_name(), 16, UiKit.GOLD)
	UiKit.fit_label(title, 160, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var level := UiKit.stat("level", str(piece.level), 15, UiKit.BETTER if result else UiKit.INK)
	level.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(level)
	return frame


func _sign(text: String) -> Label:
	var label := UiKit.label(text, 34, UiKit.GOLD)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _grid(parent: Control, columns: int) -> GridContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 2).roomy())
	parent.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_child(grid)
	return grid


func _add_stats(parent: Control, rows: Array[Dictionary]) -> void:
	var grid := _grid(parent, 5)
	grid.name = "Stats"
	var minor: PackedStringArray = []
	for row in rows:
		if row["minor"] and row["better"] >= 0:
			minor.append("%s %s → %s" % [row["name"], row["old"], row["new"]])
	var more := "\n".join(minor)
	(grid.get_parent() as Control).tooltip_text = more
	for row in rows:
		if not row["minor"] or row["better"] < 0:
			_add_stat(grid, row, more)


func _add_stat(grid: GridContainer, row: Dictionary, more: String) -> void:
	var better: int = row["better"]
	var color := UiKit.BETTER if better > 0 else (UiKit.WORSE if better < 0 else UiKit.INK)
	var cells: Array[Control] = [UiKit.icon(row["icon"])]
	for entry: Array in [[row["old"], UiKit.MUTED], ["→", UiKit.MUTED], [row["new"], color]]:
		var value := UiKit.heading(entry[0], 18, entry[1])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if cells.size() == 1 else HORIZONTAL_ALIGNMENT_LEFT
		cells.append(value)
	cells.append(UiKit.icon("up" if better > 0 else "down", 16) if better != 0 else Control.new())
	for cell in cells:
		cell.name = "%s_%d" % [row["id"], cell.get_instance_id()]
		cell.tooltip_text = row["name"] + ("\n\n" + more if more != "" else "")
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(cell)


## A row per skill: the dimmed old one, the new one.
func _add_skills(parent: Control, changes: Array[Dictionary]) -> void:
	var grid := _grid(parent, 3)
	grid.name = "Skills"
	for change in changes:
		var state: String = change["state"]
		var arrow: Control = UiKit.icon("up", 16)
		if state == "change":
			arrow = UiKit.heading("→", 18, UiKit.MUTED)
		var before := _chips(change["old"], UiKit.MUTED)
		if state == "change":
			before.modulate = Color(1, 1, 1, 0.65)
		grid.add_child(before)
		grid.add_child(arrow)
		grid.add_child(_chips(change["new"], UiKit.BETTER if state == "new" else UiKit.TRIM_LIGHT))


func _chips(skills: Array, color: Color) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 5)
	for skill: Dictionary in skills:
		column.add_child(_chip(skill, color))
	return column


## One gained or lost thing on a tinted strip; the sentence is in the tooltip.
func _chip(item: Dictionary, color: Color) -> Control:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.14)
	style.border_color = Color(color, 0.8)
	style.border_width_left = 3
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	if item["kind"] == "skill":
		SkillInfo.attach(chip, item["info"])
		chip.add_child(EffectIcons.row(item["parts"]))
	else:
		chip.tooltip_text = item["text"]
		var line := UiKit.stat(item["icon"], item["label"], 15, color)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(line)
	return chip


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
