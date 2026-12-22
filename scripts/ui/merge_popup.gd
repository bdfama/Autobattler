class_name MergePopup
extends Control
## Confirm merging two heroes or fusing two skills. Shows A + B = result as portraits, the stats
## as old -> new, every skill slot as old -> new and what else is gained (green) or lost (red).
## Click a portrait to choose the hero that stays. All numbers come from RunState.merge_preview
## and a simulated team before and after (`stat_changes`, `skill_changes`, `gains`, `losses`).
## Changes nothing itself; emits `confirmed`.

signal confirmed(keep: CardInstance, other: CardInstance)

const PORTRAIT := 72.0

var keep: CardInstance
var other: CardInstance
## Set for two heroes on the board: swaps their places instead of merging.
var on_swap: Callable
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
			var old_mana: int = casts.map(func(c: CardData) -> int: return c.skill_mana).min()
			rows.append(_change("mana", "Mana for You to cast it (heroes use their own mana bar)", old_mana, combo.mana, "", true))
		return rows.filter(func(r: Dictionary) -> bool: return r["id"] != "mana" or r["better"] != 0)
	var units := _units(p_keep, p_other, result)
	var before: BattleUnit = units[0]
	var after: BattleUnit = units[1]
	rows.append(_change("heart", "Max HP", before.max_hp, after.max_hp))
	rows.append(_change("sword", "Attack", before.attack, after.attack))
	rows.append(_change("magic", "Magic damage", before.magic_power, after.magic_power, "%"))
	rows.append(_change("skill", "Skills it casts", _skills_of(p_keep).size(), _skills_of(result).size()))
	rows.append(_change("slot", "Slots for loose skills", p_keep.item_slots(), result.item_slots()))
	var ticks := float(BattleSim.TICKS_PER_SECOND)
	for row: Dictionary in [
			_change("speed", "Seconds per attack", snappedf(before.attack_ticks / ticks, 0.1), snappedf(after.attack_ticks / ticks, 0.1), "s", true),
			_change("range", "Attack range", before.attack_range, after.attack_range),
			_change("crit", "Crit chance", before.crit_chance, after.crit_chance, "%"),
			_change("armor", "Damage resist", before.armor, after.armor, "%"),
			_change("resist", "Magic resist", before.magic_resist, after.magic_resist, "%")]:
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


## What the hero or skill card casts now: {"parts", "text"} per skill, first its own half.
static func _skills_of(card: CardInstance) -> Array[Dictionary]:
	var combo := card.fused_combo()
	if combo != null:
		var level := mini(card.level, card.part_level)
		return [_skill(combo.display_name, EffectIcons.of_effects(combo.effects, level, combo.element_a), combo.build_description(level),
			combo.element_a, combo.mana)]
	return _half_skills(card, false) + _half_skills(card, true)


static func _half_skills(card: CardInstance, of_part: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var source := card.part if of_part else card.data
	if source == null:
		return list
	var level := card.part_level if of_part else card.level
	if not _is_hero(card):
		return [_skill(source.display_name, EffectIcons.of_skill_card(source, level), source.build_description(level),
			source.element, 0 if source.is_passive() else source.skill_mana)]
	var unit := source.unit
	if unit.hero_class != null:
		for index in card.active_skills(of_part): # Both halves cast at the level of the hero.
			list.append(_skill(unit.skill_names[index], EffectIcons.of_hero_skill(unit, index, card.level),
				HeroSkill.describe(unit, index, card.level, unit.skill_power_at(card.level)), unit.element, unit.hero_class.skill_mana))
	elif unit.has_ability():
		list.append(_skill(unit.ability_name, EffectIcons.of_effects(unit.ability_effects, level, unit.element), unit.ability_text(level),
			unit.element, unit.ability_mana))
	return list


static func _skill(title: String, parts: Array[Dictionary], text: String, element: int, mana: int) -> Dictionary:
	return {"kind": "skill", "parts": parts, "text": "%s\n%s" % [title, text], "info": SkillInfo.make(title, text, element, mana)}


## Per skill slot what happens: {"from": the card it belongs to, "state", "old": skills, "new":
## skills}. A slot keeps its place in the cast order, so slot n turns into slot n of the result.
## "change": another version replaces it; "new": the kept piece gets it as it is; "lost": nothing
## replaces it. A slot of the kept piece that stays the same is left out.
static func skill_changes(p_keep: CardInstance, p_other: CardInstance) -> Array[Dictionary]:
	var result := RunState.merge_preview(p_keep, p_other)
	var list: Array[Dictionary] = []
	if result.fused_combo() != null:
		return [{"from": p_keep, "state": "change", "old": _skills_of(p_keep) + _skills_of(p_other), "new": _skills_of(result)}]
	for card: CardInstance in [p_keep, p_other]:
		var old := _half_skills(card, false)
		var new := _half_skills(result, card == p_other)
		for i in maxi(old.size(), new.size()):
			var entry := {"from": card, "state": "change", "old": old.slice(i, i + 1), "new": new.slice(i, i + 1)}
			if i >= new.size():
				entry["state"] = "lost"
			elif i >= old.size():
				entry["state"] = "new"
			elif old[i]["text"] == new[i]["text"]:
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
	for perk in p_other.perks:
		list.append(_line("perk", "level", perk.display_name, "Perk of %s\n%s" % [p_other.data.display_name, perk.build_description()]))
	if result.level > maxi(p_keep.level, p_other.level) and not CardDB.perks_for(p_keep.data.kind).is_empty():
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
	var column := UiKit.popup_column(self, 12)
	var result := RunState.merge_preview(keep, other)
	# A fixed order, so choosing the other hero does not move them.
	var first := keep if keep.uid < other.uid else other
	var second := other if first == keep else keep
	if _morph == null:
		_morph = MergeMorph.new()
		add_child(_morph)
	move_child(_morph, 1) # Above the shade, below the panel.
	_morph.setup(first, second, result)
	var heading := UiKit.heading("Merge heroes?" if _is_hero(keep) else "Fuse skills?", 26)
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
	var extra := HBoxContainer.new()
	extra.alignment = BoxContainer.ALIGNMENT_CENTER
	extra.add_theme_constant_override("separation", 8)
	column.add_child(extra)
	for item in losses(keep, other):
		extra.add_child(_chip(item, UiKit.WORSE))
	for item in gains(keep, other):
		extra.add_child(_chip(item, UiKit.BETTER))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	var merge := UiKit.primary_button("Merge" if _is_hero(keep) else "Fuse", func() -> void:
		queue_free()
		confirmed.emit(keep, other), 180)
	buttons.add_child(merge)
	if on_swap.is_valid():
		buttons.add_child(UiKit.button("Swap places", func() -> void:
			queue_free()
			on_swap.call(), 150))
	buttons.add_child(UiKit.button("Cancel", queue_free, 150))
	var warning := UiKit.label("Can't be undone", 15, UiKit.WORSE.lerp(UiKit.MUTED, 0.35))
	warning.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	buttons.add_child(warning)


func _keep(hero: CardInstance) -> void:
	if hero != keep:
		other = keep
		keep = hero
	_build.call_deferred()


## Picture, name, level and origin. The two heroes are buttons: the gold one stays.
func _portrait(piece: CardInstance, result: bool) -> Control:
	var hero := _is_hero(piece)
	var choice := hero and not result
	var stays := piece == keep
	var button := Button.new()
	button.custom_minimum_size = Vector2(176, 146)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP if choice else Control.MOUSE_FILTER_IGNORE
	var normal: StyleBox = StyleBoxEmpty.new()
	if choice:
		button.name = "Keep%d" % piece.uid
		button.tooltip_text = "%s stays" % piece.data.display_name if stays else "Keep %s instead" % piece.data.display_name
		button.pressed.connect(_keep.bind(piece))
		normal = UiKit.panel_style(UiKit.DEEP_TEAL if stays else UiKit.INSET, UiKit.GOLD if stays else UiKit.TEAL, 4 if stays else 1)
	elif result:
		normal = UiKit.panel_style(UiKit.INSET, UiKit.BETTER.darkened(0.25), 2)
	for state: String in ["normal", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, normal)
	button.add_theme_stylebox_override("hover", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.GOLD, 2) if choice and not stays else normal)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var picture := PieceIcon.make_picture(piece.data, PORTRAIT, PieceIcon.is_hybrid(piece), piece.level)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(picture)
	if hero and piece.origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(piece.origin)
		badge.position = Vector2(PORTRAIT - badge.size.x + 6, PORTRAIT - 14)
		picture.add_child(badge)
	elif result and piece.part != null:
		var second := PieceIcon.make_picture(piece.part, PORTRAIT * 0.5)
		second.position = Vector2(PORTRAIT - 26, PORTRAIT - 30)
		picture.add_child(second)
	var title := UiKit.heading(piece.base_name(), 16, UiKit.GOLD)
	UiKit.fit_label(title, 160, 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	line.add_child(UiKit.stat("level", str(piece.level), 15, UiKit.BETTER if result else UiKit.INK))
	if choice:
		line.add_child(UiKit.label("Stays" if stays else "Keep?", 15, UiKit.GOLD if stays else UiKit.MUTED))
	return button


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


## A row per skill slot: whose it is, the dimmed old skill, the new one.
func _add_skills(parent: Control, changes: Array[Dictionary]) -> void:
	var heroes := _is_hero(keep)
	var grid := _grid(parent, 4 if heroes else 3)
	grid.name = "Skills"
	var last: CardInstance = null
	for change in changes:
		var from: CardInstance = change["from"]
		if heroes:
			if from != last:
				var picture := PieceIcon.make_picture(from.data, 26)
				picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				picture.mouse_filter = Control.MOUSE_FILTER_PASS
				picture.tooltip_text = from.data.display_name
				grid.add_child(picture)
			else:
				grid.add_child(Control.new())
		last = from
		var state: String = change["state"]
		var arrow: Control = UiKit.icon("up", 16) if state == "new" else UiKit.icon("down", 16)
		if state == "change":
			arrow = UiKit.heading("→", 18, UiKit.MUTED)
		var before := _chips(change["old"], UiKit.WORSE if state == "lost" else UiKit.MUTED)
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
