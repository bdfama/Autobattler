class_name SkillInfo
extends RefCounted
## A hero skill wherever it shows as a name or icons: hovering opens a popup next to it with
## the name, the turns it charges and the full colored text. `attach` works on any Control.
## An info is {"title", "text", "element", "turns"}; 0 turns = passive. A damaging hero skill
## also has "shape" (CardData.AimShape), shown as a symbol in the popup.


static func make(title: String, text: String, element: int, turns: int) -> Dictionary:
	return {"title": title, "text": text, "element": element, "turns": turns}


## Turns an enemy or hero ability (UnitData.ability_mana) charges.
static func ability_turns(mana: int) -> int:
	if mana <= 0:
		return 0
	return 3 if mana >= CardDB.rules.slow_ability_mana else 2 if mana >= CardDB.rules.heavy_ability_mana else 1


## Turns a skill card on a hero or You charges; 0 for a passive.
static func card_turns(data: CardData) -> int:
	return data.skill_turns() if data.gear_skill == &"" else HeroMoveData.by_id(data.gear_skill).charge


## Skill `index` of a class hero card (of its merged half with `of_part`).
static func of_hero(card: CardInstance, index: int, of_part: bool = false) -> Dictionary:
	var unit := card.part.unit if of_part else card.data.unit
	var info := make(unit.skill_names[index], HeroSkill.describe(unit, index, card.level, unit.skill_power_at(card.level)),
		unit.element, HeroSkill.charge_turns(index))
	info["combo_type"] = HeroSkill.combo_type(index)
	if HeroSkill.TEMPLATES[index].has("damage"):
		info["shape"] = HeroSkill.shape_of(unit, index)
	return info


const ULTIMATE_LINE := "Ultimate · free"
const CHIPS_PER_COLUMN := 6
## The word of a hero's own ULTIMATE: it shows gold wherever it is listed.
const LEGENDARY_WORD := "LEGENDARY ULTIMATE"
## What fills the meter of an ultimate (PlayerClassData.ultimate_gains).
const GAIN_WORDS := {"hero_skill": "%d%% per hero skill you play", "kill": "%d%% per enemy that falls",
	"card": "%d%% per card you play", "detonate": "%d%% more for a Detonate"}


## One of your own skills (data/player_skills). An ultimate also tells about its meter and its awakenings.
static func of_player(card: CardInstance) -> Dictionary:
	var info := make(card.data.display_name, card.data.build_description(card.level), card.data.element, 0)
	info["turns"] = card.data.player_charge_turns()
	info["combo_type"] = card.data.combo_type
	if card.data.ultimate:
		info["ultimate"] = true
		info["text"] = "\n".join([base_text(card)] + ultimate_notes(card))
	return info


## The text of an ultimate without its awakenings.
static func base_text(card: CardInstance) -> String:
	var text := card.data.build_description(card.level)
	for stage in range(1, UltimateRules.STAGES + 1):
		text = text.replace(" " + card.data.awakening_text(stage), "")
	return text


static func meter_text(data: CardData) -> String:
	var parts: PackedStringArray = []
	var gains := PlayerClassData.gains_for(data)
	for key: String in GAIN_WORDS:
		if float(gains.get(key, 0.0)) > 0.0:
			parts.append(GAIN_WORDS[key] % roundi(gains[key] / UltimateRules.FULL * 100.0))
	return ", ".join(parts)


## How the meter fills, that it stays, and each awakening: awake, or until which boss it sleeps.
static func ultimate_notes(card: CardInstance) -> Array[String]:
	var notes: Array[String] = ["Meter: %s. It stays between fights." % meter_text(card.data)]
	var awake := UltimateRules.stage_of(card.level)
	for stage in range(1, UltimateRules.STAGES + 1):
		var text := card.data.awakening_text(stage)
		if text != "":
			notes.append(("Awakened %s: %s" % ["I".repeat(stage), text]) if stage <= awake else ("Asleep until boss %d: %s" % [stage, text]))
	return notes


## The fusion skill of a merged hero (cast before the others), {} when there is none.
static func of_fusion(card: CardInstance) -> Dictionary:
	if card.part == null or card.data.unit == null or card.uses_kit():
		return {}
	var unit := card.data.unit
	var fusion := CardDB.fusion_of(unit)
	if fusion == null:
		return {}
	var info := make(fusion.display_name, fusion.describe(unit, card.level), unit.element,
		1 if unit.hero_class != null else 0)
	info["fusion"] = true
	return info


## What the two elements of a merged spell add on top of both halves, {} when nothing.
static func of_spell_merge(card: CardInstance) -> Dictionary:
	if not card.data.is_merged_spell():
		return {}
	var combo := card.data.merge_combo()
	if combo != null:
		return make(combo.display_name, combo.build_description(card.effect_level()), card.data.element, 0)
	if card.data.has_same_element_bonus():
		return make("Pure %s" % CardData.element_name(card.data.element), card.data.merge_text(card.effect_level()), card.data.element, 0)
	return {}


## The fusion skill with its full text, set apart from the other skills.
static func fusion_box(info: Dictionary, width: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Fusion"
	var style := UiKit.panel_style(UiKit.FUSION_BG, UiKit.FUSION_TRIM, 2).roomy()
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	box.add_child(UiKit.heading(info["title"], 20, UiKit.FUSION_INK))
	var text := RulesText.create(info["text"], info["element"], width - 24, 14)
	box.add_child(text)
	return panel


## Every skill the card casts now: the fusion skill first, then its own half.
static func of_card(card: CardInstance, of_part: bool = false) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if card.uses_kit():
		return list if of_part else SkillText.rows(card)
	var source := card.part if of_part else card.data
	if source == null or source.unit == null:
		return list
	if not of_part and not of_fusion(card).is_empty():
		list.append(of_fusion(card))
	var unit := source.unit
	if unit.hero_class != null:
		for index in card.active_skills(of_part):
			list.append(of_hero(card, index, of_part))
	elif unit.has_ability():
		var level := card.part_level if of_part else card.level
		list.append(make(unit.ability_name, unit.ability_text(level), unit.element, ability_turns(unit.ability_mana)))
	return list


## Whether an info or kit row is a hero's own ULTIMATE (CardInstance.kit_rows).
static func is_legendary(info: Dictionary) -> bool:
	return String(info.get("word", "")).contains("ULTIMATE")


static func legendary_color() -> Color:
	return UiKit.rarity_color(CardData.Rarity.LEGENDARY)


## The gold block of a hero's ULTIMATE; `row` is one of kit_rows().
static func legendary_box(row: Dictionary, width: float, text_size: int = 16) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Legendary"
	var style := UiKit.panel_style(Color("3d2b0c"), legendary_color(), 4).roomy()
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(UiKit.rarity_gem(CardData.Rarity.LEGENDARY, 22))
	head.add_child(UiKit.heading(LEGENDARY_WORD, 15, legendary_color()))
	var title := UiKit.heading(row["title"], 22, legendary_color().lightened(0.35))
	title.name = "Title"
	head.add_child(title)
	# "ULTIMATE · 2 energy · once per fight", with "Level 3: " before one still to come.
	var word := UiKit.label(String(row["word"]).replace("ULTIMATE · ", ""), 15, UiKit.MUTED)
	word.name = "Word"
	head.add_child(word)
	var text := RulesText.create(row["text"], row["element"], width - 28, text_size, UiKit.INK, true)
	box.add_child(text)
	return panel


static func attach(control: Control, info: Dictionary) -> void:
	control.tooltip_text = "" # The popup replaces it.
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.set_meta(&"skill_info", info)
	control.mouse_entered.connect(show_for.bind(control, info))
	control.mouse_exited.connect(CardReadout.hide_for.bind(control))
	control.tree_exiting.connect(CardReadout.hide_for.bind(control))


static func show_for(control: Control, info: Dictionary) -> void:
	CardReadout.show_for(control, info["title"], _kind_line(info),
		info["text"], legendary_color() if is_legendary(info) else UiKit.SKILL_COLOR, info["element"], "", true, info.get("shape", -1))
	if info.has("combo_type"):
		mark_type(info["combo_type"])


static func _kind_line(info: Dictionary) -> String:
	if info.has("word"):
		return "LEGENDARY %s" % info["word"] if is_legendary(info) else info["word"]
	if info.get("ultimate", false):
		return ULTIMATE_LINE
	return GameRules.ready_every_text(info["turns"]) if info["turns"] > 0 else "Passive"


## Puts the combo type icon behind the first line under the title of the open readout.
## It leaves with that text.
static func mark_type(type: CardData.ComboType) -> void:
	var readout: CardReadout = CardReadout._instance
	if not is_instance_valid(readout):
		return
	var line: Label = readout._subtitle
	for old in line.get_children():
		old.free()
	var text := line.text
	var icon := CardFace.combo_icon(type, 20)
	var first := text.get_slice("\n", 0)
	var width := line.get_theme_font("font").get_string_size(first, HORIZONTAL_ALIGNMENT_LEFT, -1,
		line.get_theme_font_size("font_size")).x
	line.add_child(icon)
	icon.position = Vector2(width + 6, 0)
	line.draw.connect(func() -> void:
		if is_instance_valid(icon):
			icon.visible = line.text == text)


## The chips of a hero's skills; more than CHIPS_PER_COLUMN stand in two columns, so a hero
## with SKILLs from its items stays on the screen.
static func chips(infos: Array[Dictionary]) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "Chips"
	grid.columns = 2 if infos.size() > CHIPS_PER_COLUMN else 1
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	for info in infos:
		var made := chip(info)
		made.size_flags_horizontal = Control.SIZE_FILL
		(made.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(made)
	return grid


## The name of a skill on a small framed strip with the popup.
static func chip(info: Dictionary, size: int = 15) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "SkillChip"
	var style := StyleBoxFlat.new()
	var fusion: bool = info.get("fusion", false)
	style.bg_color = UiKit.FUSION_BG if fusion else Color(UiKit.SKILL_COLOR, 0.22)
	style.border_color = UiKit.FUSION_TRIM if fusion else UiKit.SKILL_COLOR
	style.set_border_width_all(2 if fusion else 1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	var legendary := is_legendary(info)
	if legendary:
		style.bg_color = Color("3d2b0c")
		style.border_color = legendary_color()
		style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := UiKit.label(info["title"], size, legendary_color().lightened(0.35) if legendary else UiKit.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	attach(panel, info)
	return panel
