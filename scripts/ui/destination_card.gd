class_name DestinationCard
extends Button
## One of the fights of a world on the map: role, picture, enemies, the rule of a boss and
## what you get. The next fight is raised and has the "Fight" button;
## won ones are dimmed, later ones calmer. A world has three, centred by the map. Pressing the card fights.

signal fight_chosen

const WIDTH := 360.0
const HEIGHT := 468.0
const RAISE := 8.0
const PAD := 12.0
const INNER := WIDTH - PAD * 2.0
const PICTURE_HEIGHT := 128.0
const FOOT := 44.0
const DONE_DIM := Color(0.55, 0.6, 0.62)
const LATER_DIM := Color(0.8, 0.84, 0.85)
## Enemy feet on the island floor, from the middle of the picture.
const SPOTS := {1: [Vector2(0, 0)], 2: [Vector2(-52, -6), Vector2(52, 6)],
	3: [Vector2(-68, -2), Vector2(62, -14), Vector2(2, 8)]}
## Chip words that differ from ChoiceKit.text.
const REWARD_WORDS := {&"spells": "Extra spell + merge room", &"reward": "Card"}

var node: MapNode
var state: StringName = &"later" ## &"won", &"next" or &"later".


static func state_of(index: int) -> StringName:
	if RunState.visited.has(index):
		return &"won"
	return &"next" if RunState.available_nodes().has(index) else &"later"


func setup(p_node: MapNode) -> DestinationCard:
	node = p_node
	name = "Card_%d" % node.index
	state = state_of(node.index)
	focus_mode = Control.FOCUS_NONE
	tooltip_text = WorldInfo.tooltip(node)
	var next := state == &"next"
	size = Vector2(WIDTH, HEIGHT + (RAISE if next else 0.0))
	var style := PixelFrame.create(UiKit.PANEL if next else UiKit.INSET, UiKit.GOLD if next else UiKit.TRIM, 3 if next else 2)
	var lit := PixelFrame.create(UiKit.DEEP_TEAL, UiKit.GOLD, 3)
	for look: String in ["normal", "pressed", "disabled"]:
		add_theme_stylebox_override(look, style)
	add_theme_stylebox_override("hover", lit if next else style)
	pressed.connect(func() -> void:
		if state == &"next":
			fight_chosen.emit())
	var column := VBoxContainer.new()
	column.name = "Column"
	column.position = Vector2(PAD, 12)
	column.size = Vector2(INNER, room())
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_add_head(column)
	_add_picture(column)
	_add_enemies_and_rule(column)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	if state == &"next" or state == &"later":
		_add_rewards(column)
	_add_foot()
	if state == &"won":
		modulate = DONE_DIM
	ready.connect(_fit, CONNECT_ONE_SHOT)
	return self


## Height between the top of the card and its buttons.
func room() -> float:
	return size.y - FOOT - 20.0


## A full card (a boss with two bans) gives up room step by step, until it fits: first the
## picture, then words that move to the tooltip. Bans and the trick always stay;
## only the trick of round 1 may end as just its name.
func _fit() -> void:
	await get_tree().process_frame # The wrapped texts know their height now.
	if not is_inside_tree():
		return
	var column := get_node("Column") as VBoxContainer
	var steps: Array[Callable] = [_shrink_picture.bind(76.0)]
	if node.type == MapNode.Type.ELITE:
		steps.append(_to_tooltip.bind("Hunters"))
	# Who the Elites are is what you plan for: their names stay as long as they can.
	var elites := node.encounter != null and WorldInfo.elite_count(node.encounter) > 0
	if not elites:
		steps.append(_to_tooltip.bind("Enemies"))
	steps.append_array([_to_tooltip.bind("ChestSoFar"), _to_tooltip.bind("BossRule/*/Text"),
			_shrink_picture.bind(56.0), _shrink_picture.bind(40.0), _shrink_picture.bind(0.0),
			_to_tooltip.bind("OpeningTrick/*/Text")])
	if elites:
		steps.append_array([_to_tooltip.bind("Hunters"), _to_tooltip.bind("Enemies")])
	for step in steps:
		# Not column.size: a Control grows to its minimum size on its own.
		if column.get_combined_minimum_size().y <= room():
			return
		step.call()


func _shrink_picture(height: float) -> void:
	var window := get_node("Column/Picture") as Control
	window.visible = height > 0.0
	window.custom_minimum_size.y = height
	# The picture stays on its floor: what is cut off is sky.
	for child: Control in window.get_children():
		if not child.has_meta("at"):
			child.set_meta("at", child.position)
		child.position = child.get_meta("at") + Vector2(0, roundf((height - PICTURE_HEIGHT) * 0.75))
		if child.has_meta("feet"): # Enemies get smaller too, so their heads stay in.
			child.pivot_offset = child.get_meta("feet")
			child.scale = Vector2.ONE * height / PICTURE_HEIGHT


## Hides a part of the card; its words go to the card's tooltip.
func _to_tooltip(path: String) -> void:
	var parts := path.split("/*/")
	var part := get_node("Column").find_child(parts[0], true, false) as Control
	if part != null and parts.size() > 1:
		part = part.find_child(parts[1], true, false) as Control
	if part == null or not part.visible:
		return
	part.visible = false
	match parts[0]:
		"Enemies":
			tooltip_text += "\n" + (part as Label).text
		"Hunters":
			for line: Label in part.get_children():
				tooltip_text += "\n" + line.text
		"ChestSoFar":
			tooltip_text += "\n" + (part as Label).text
		"OpeningTrick":
			var trick := node.opening.trick
			tooltip_text += "\n%s: %s" % [trick.display_name, trick.describe(RunState.act)]
		"BossRule":
			var rule := node.encounter.rule
			tooltip_text += "\n%s: %s" % [rule.display_name, rule.text(RunState.act)]


## Gold range of this fight, as RunState.finish_battle rolls it.
func gold_text() -> String:
	var bonus := RunState.perk_bonus(&"gold_per_win")
	if node.type == MapNode.Type.ELITE:
		bonus += RunState.rules.epic_bonus_gold
	var factor := RunState.rules.gold_factor
	return "%d-%d" % [roundi(node.encounter.gold_min * factor) + bonus, roundi(node.encounter.gold_max * factor) + bonus]


func _add_head(column: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var icon := TextureRect.new()
	icon.texture = WorldInfo.big_icon_of(node)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 28)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var role := UiKit.heading(WorldInfo.role_of(node), 24, UiKit.GOLD if state == &"next" else UiKit.INK)
	role.name = "Role"
	role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(role)


func _add_enemies_and_rule(column: VBoxContainer) -> void:
	var encounter := node.encounter
	if encounter == null:
		return
	var title := _line(WorldInfo.place_title(encounter), 20, UiKit.INK, UiKit.heading_font())
	title.name = "PlaceName"
	column.add_child(title)
	UiKit.fit_label(title, INNER, 15)
	var element := HBoxContainer.new()
	element.name = "Element"
	element.alignment = BoxContainer.ALIGNMENT_CENTER
	element.add_theme_constant_override("separation", 6)
	element.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(element)
	element.add_child(MultView.element_icon(encounter.main_element(), 20))
	var said := CardData.element_name(encounter.main_element())
	var boss := node.type == MapNode.Type.BOSS
	if boss and encounter.rule != null:
		said += " · %s" % BossRuleData.form_name(RunState.act)
	if node.opening != null:
		said += " · 2 rounds"
	element.add_child(_line(said, 15, UiKit.INK))
	var enemies := _line(WorldInfo.enemies_text(encounter) if node.opening == null \
			else RoundPeek.both(node.opening, encounter), 15, UiKit.MUTED)
	enemies.name = "Enemies"
	enemies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enemies.custom_minimum_size.x = INNER
	column.add_child(enemies)
	_add_elite_passives(column)
	if boss:
		var rule := BossRulePanel.create(encounter, RunState.act, INNER)
		if rule != null:
			(rule.find_child("Who", true, false) as Control).visible = false # The card says who.
			rule.mouse_filter = Control.MOUSE_FILTER_PASS
			column.add_child(rule)
	if node.type != MapNode.Type.FIGHT:
		var extra := VBoxContainer.new() # A boss's bans, an Epic's trick.
		extra.name = "Extras"
		extra.add_theme_constant_override("separation", 3)
		extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(extra)
		if node.opening != null and node.opening.trick != null:
			var first := ThreatPanel.trick(node.opening.trick, RunState.act, INNER)
			first.name = "OpeningTrick"
			extra.add_child(first)
		if boss:
			_add_bans(extra)
		elif encounter.trick != null:
			extra.add_child(ThreatPanel.trick(encounter.trick, RunState.act, INNER))
	_add_hunters(column)


## Eternal: the passives of each Elite, a line each, both rounds.
func _add_elite_passives(column: VBoxContainer) -> void:
	var list := VBoxContainer.new()
	list.name = "ElitePassives"
	list.add_theme_constant_override("separation", 0)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for encounter: EncounterData in [node.opening, node.encounter]:
		if encounter == null:
			continue
		for slot in encounter.enemies:
			if slot == null or not slot.elite:
				continue
			for text in _elite_passive_lines(slot):
				var line := _line(text, 15, UiKit.SAND)
				line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				line.custom_minimum_size.x = INNER
				list.add_child(line)
	if list.get_child_count() == 0:
		list.free()
		return
	column.add_child(list)


## The one place for an Elite's passives (and the switched-off relics on it) on the map card:
## "Name: passive, passive". Empty until the passives are on main.
func _elite_passive_lines(_slot: EncounterSlot) -> PackedStringArray:
	return PackedStringArray()


## This world's bans, and that the Ban Breaker holds them off.
func _add_bans(extra: VBoxContainer) -> void:
	for i in RunState.bans.size():
		var panel := ThreatPanel.ban(RunState.bans[i], INNER)
		panel.name = "Ban_%d" % i
		extra.add_child(panel)
	if RunState.has_ban_breaker and not RunState.bans.is_empty():
		var line := _line("Ban Breaker: off for %d turns" % RunState.rules.ban_breaker_turns, 15, UiKit.BETTER)
		line.name = "Breaker"
		extra.add_child(line)


## One line per kind of enemy that does not just walk to the nearest.
func _add_hunters(column: VBoxContainer) -> void:
	var hunters := node.encounter.hunters()
	for unit in (node.opening.hunters() if node.opening != null else [] as Array[UnitData]):
		if not hunters.has(unit):
			hunters.append(unit)
	if hunters.is_empty() or node.type == MapNode.Type.BOSS:
		return
	var list := VBoxContainer.new()
	list.name = "Hunters"
	list.add_theme_constant_override("separation", 0)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(list)
	for unit in hunters:
		var said: String = UnitData.HUNT_TEXTS[unit.hunt]
		var line := _line("%s: %s%s" % [unit.display_name, said.left(1).to_lower(), said.substr(1)], 15, UiKit.SAND)
		line.name = "Hunter_%s" % unit.id
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = INNER
		list.add_child(line)


func _add_rewards(column: VBoxContainer) -> void:
	if node.encounter == null:
		return
	var boss := node.type == MapNode.Type.BOSS
	var flow := HFlowContainer.new()
	flow.name = "Rewards"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 0)
	flow.custom_minimum_size.x = INNER
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(flow)
	var gold := _chip(UiKit.icon("coin", 16), gold_text(), UiKit.COIN_COLOR)
	gold.name = "Gold"
	flow.add_child(gold)
	if boss and not RunState.is_eternal():
		var chest := _chip(ChoiceKit.icon(&"relic"), "Chest", UiKit.GOLD)
		chest.name = "ChestHint"
		chest.tooltip_text = ("A relic and gold" if RunState.places_heroes() else "Relics and cards") + ". Chest class: fewer turns and less time give more."
		chest.mouse_filter = Control.MOUSE_FILTER_PASS
		flow.add_child(chest)
	for choice: Dictionary in RunState.choices_ahead(node.index).get(node.index, []):
		var id: StringName = choice["id"]
		if boss and (id == &"relic" or id == &"reward"):
			continue # In the chest.
		var chip := _chip(ChoiceKit.icon(id), REWARD_WORDS.get(id, ChoiceKit.text(choice)), UiKit.GOLD if ChoiceKit.HEADLINE.has(id) else UiKit.INK)
		chip.name = "Choice_%s" % id
		flow.add_child(chip)
	if not boss:
		return
	var heal := _chip(UiKit.icon("heal", 16), "Full heal", UiKit.INK)
	heal.name = "FullHeal"
	flow.add_child(heal)
	var progress := RunState.chest_progress()
	if progress.is_empty() or RunState.is_eternal():
		return
	var turns: int = progress["turns"]
	var so_far := _line("Chest so far: %s, %d turn%s, %s" % [ChestRating.letter(progress["grade"]),
		turns, "" if turns == 1 else "s", ChestView.clock(ceili(progress["seconds"]))], 15, UiKit.MUTED)
	so_far.name = "ChestSoFar"
	column.add_child(so_far)


## "Fight" on the next one, else what became of it.
func _add_foot() -> void:
	var y := size.y - FOOT - 8.0
	if state != &"next":
		var said: String = {&"won": "Won", &"later": ""}[state]
		if said != "":
			var done := _line(said, 26, UiKit.BETTER if state == &"won" else UiKit.MUTED, UiKit.heading_font())
			done.name = "State"
			done.position = Vector2(PAD, y)
			done.size = Vector2(INNER, FOOT)
			done.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			add_child(done)
		return
	var row := HBoxContainer.new()
	row.name = "Buttons"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.position = Vector2(PAD, y)
	row.size = Vector2(INNER, FOOT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var fight := UiKit.primary_button("Fight", func() -> void: fight_chosen.emit(), 200)
	fight.name = "Fight"
	fight.focus_mode = Control.FOCUS_NONE
	row.add_child(fight)


func _line(text: String, font_size: int, color: Color, font: Font = null) -> Label:
	var l := UiKit.label(text, font_size, color)
	if font != null:
		l.add_theme_font_override("font", font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _chip(icon: TextureRect, text: String, color: Color) -> HBoxContainer:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var words := _line(text, 15, color)
	words.name = "Value"
	chip.add_child(words)
	return chip


func _add_picture(column: VBoxContainer) -> void:
	var window := Control.new()
	window.name = "Picture"
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.custom_minimum_size = Vector2(INNER, PICTURE_HEIGHT)
	window.modulate = LATER_DIM if state == &"later" else Color.WHITE
	column.add_child(window)
	var area := Vector2(INNER, PICTURE_HEIGHT)
	var middle := Vector2(area.x * 0.5, area.y - 22.0).snappedf(2.0)
	var element := String(WorldInfo.WORLD_ELEMENT[WorldInfo.world_of(RunState.act)])
	if node.encounter != null:
		element = WorldInfo.element_name_of(node.encounter.main_element())
	var world: String = {"fire": "ember", "dark": "spire", "lightning": "storm", "light": "light", "water": "water"}.get(element, "verdant")
	if node.encounter != null and node.encounter.arena() != &"":
		element = String(node.encounter.arena())
		world = element
	_picture(window, load(WorldInfo.ART + "sky_%s.png" % world), Vector2(-520, -300), 2.0)
	var island: Texture2D = load(WorldInfo.ART + "card_%s.png" % element)
	_picture(window, island, (middle + Vector2(0, 4) - island.get_size()).snappedf(2.0), 2.0)
	if node.encounter != null:
		_add_enemies(window, middle)


func _add_enemies(window: Control, middle: Vector2) -> void:
	var slots: Array = node.encounter.enemies.filter(func(s: EncounterSlot) -> bool: return s != null and s.unit != null)
	var scale_by := 2.0
	if node.type == MapNode.Type.BOSS:
		# The biggest one stands for the fight.
		slots.sort_custom(func(a: EncounterSlot, b: EncounterSlot) -> bool: return a.unit.board_scale > b.unit.board_scale)
		slots = slots.slice(0, 1)
		scale_by = 3.0
	slots = slots.slice(0, 3)
	var spots: Array = SPOTS.get(slots.size(), [])
	var order: Array = range(slots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return spots[a].y < spots[b].y)
	for i: int in order:
		var art: Texture2D = slots[i].unit.art
		if art == null:
			continue
		var facing := art.resource_path.get_base_dir() + "/south-west.png"
		if ResourceLoader.exists(facing):
			art = load(facing)
		var used := art.get_image().get_used_rect()
		var feet: Vector2 = middle + spots[i]
		# In half steps, so the whole body stays inside the picture.
		var times := clampf(floorf((feet.y - 4.0) / used.size.y * 2.0) / 2.0, 0.5, scale_by)
		var at := (feet - Vector2(used.get_center().x, used.end.y) * times).snappedf(2.0)
		_picture(window, art, at, times).set_meta("feet", feet - at)


func _picture(parent: Control, texture: Texture2D, at: Vector2, times: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = texture.get_size() * times
	rect.position = at
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect
