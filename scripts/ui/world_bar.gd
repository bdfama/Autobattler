class_name WorldBar
extends Control
## The run at the bottom of the map: a block per world with a dot per fight, the boss (this
## world's and beaten ones, "?" later) and what that boss gives. In Eternal only this world.

const HEIGHT := 134.0
const GAP := 8.0
const DOT := 14.0
const DOT_COLORS := {&"done": Color("7fd96b"), &"now": Color("ffc94a"), &"ahead": Color("496566"), &"skipped": Color("9a7ad0")}
const DOT_WORDS := {&"done": "won", &"now": "next", &"ahead": "to come", &"skipped": "skipped"}


## The worlds shown.
static func worlds() -> Array:
	if RunState.is_eternal():
		return [RunState.act]
	return range(1, RunState.rules.worlds_per_run + 1)


## One state per fight of `world`: &"done", &"now", &"ahead" or &"skipped".
static func dots(world: int) -> Array[StringName]:
	var result: Array[StringName] = []
	var count := RunState.act_floors()
	if world == RunState.act:
		for node in RunState.map:
			var state := DestinationCard.state_of(node.index)
			result.append({&"won": &"done", &"skipped": &"skipped", &"next": &"now", &"later": &"ahead"}[state])
		return result
	# A past world: a fight missing from the log of a logged world was skipped.
	var won := {}
	for fight: Dictionary in RunState.fights():
		if int(fight["act"]) == world:
			won[int(fight["floor"])] = true
	for i in count:
		var state: StringName = &"ahead"
		if world < RunState.act:
			state = &"skipped" if i == 1 and not won.is_empty() and not won.has(2) else &"done"
		result.append(state)
	return result


## What the boss of `world` gives, short.
static func gives(world: int) -> String:
	if RunState.is_eternal():
		return "Endless worlds"
	if not RunState.places_heroes():
		return "Extra spell + merge room"
	var rules := RunState.rules
	var slot: int = rules.start_slots + world
	if slot > mini(rules.max_slots, RunState.roster_limit()):
		return "A chest"
	return "%d%s hero slot" % [slot, {1: "st", 2: "nd", 3: "rd"}.get(slot, "th")]


static func boss_of(world: int) -> EncounterData:
	if world == RunState.act:
		return RunState.boss_encounter()
	if world > RunState.act:
		return null
	var id: StringName = RunState.final_boss_id if world == RunState.rules.worlds_per_run else RunState.boss_ids[world - 1]
	return CardDB.final_boss_encounter(id)


func build(width: float) -> WorldBar:
	name = "WorldBar"
	size = Vector2(width, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var list := worlds()
	var wide := (width - GAP * (RunState.rules.worlds_per_run - 1)) / RunState.rules.worlds_per_run
	var total := list.size() * wide + (list.size() - 1) * GAP
	for i in list.size():
		var block := _block(list[i], wide)
		block.position = Vector2((width - total) / 2.0 + i * (wide + GAP), 0)
		add_child(block)
	return self


func _block(world: int, wide: float) -> Panel:
	var current := world == RunState.act
	var block := Panel.new()
	block.name = "World_%d" % world
	block.size = Vector2(wide, HEIGHT)
	block.add_theme_stylebox_override("panel",
		UiKit.panel_style(Color(UiKit.PANEL if current else UiKit.INSET, 0.95), UiKit.GOLD if current else UiKit.TRIM, 2))
	var names: Array = RunState.rules.act_names
	var title := UiKit.heading(RunState.act_name() if current else (String(names[world - 1]) if world <= names.size() else "World %d" % world),
		16, UiKit.GOLD if current else UiKit.INK)
	title.name = "Name"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	block.add_child(title)
	UiKit.fit_label(title, wide - 12, 14)
	title.position = Vector2(6, 6)
	title.size = Vector2(wide - 12, 22)
	var states := dots(world)
	var row := Control.new()
	row.name = "Dots"
	row.position = Vector2((wide - states.size() * (DOT + 10.0) + 10.0) / 2.0, 34)
	row.size = Vector2(states.size() * (DOT + 10.0) - 10.0, DOT)
	row.set_meta("states", states)
	var words: PackedStringArray = []
	for i in states.size():
		words.append("Fight %d: %s" % [i + 1, DOT_WORDS[states[i]]])
	row.tooltip_text = "\n".join(words)
	row.draw.connect(func() -> void:
		for i in states.size():
			var center := Vector2(i * (DOT + 10.0) + DOT / 2.0, DOT / 2.0)
			row.draw_circle(center, DOT / 2.0 + 2.0, UiKit.OUTLINE)
			row.draw_circle(center, DOT / 2.0, DOT_COLORS[states[i]])
			if states[i] == &"skipped":
				row.draw_line(center + Vector2(-5, 5), center + Vector2(5, -5), UiKit.OUTLINE, 2.0))
	block.add_child(row)
	_add_boss(block, boss_of(world))
	var said := UiKit.label(gives(world), 14, UiKit.INK if world >= RunState.act else UiKit.MUTED)
	said.add_theme_font_size_override("font_size", 14)
	said.name = "Gives"
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	said.position = Vector2(70, 60)
	said.size = Vector2(wide - 76, 64)
	block.add_child(said)
	return block


func _add_boss(block: Panel, encounter: EncounterData) -> void:
	var area := Rect2(8, 62, 56, 60)
	if encounter == null or encounter.enemies.is_empty() or encounter.enemies[0].unit.art == null:
		var unknown := UiKit.title("?")
		unknown.name = "Unknown"
		unknown.position = area.position
		unknown.size = area.size
		unknown.tooltip_text = "The boss of this world is not known yet"
		unknown.mouse_filter = Control.MOUSE_FILTER_PASS
		block.add_child(unknown)
		return
	var unit := encounter.enemies[0].unit
	var picture := AtlasTexture.new()
	picture.atlas = unit.art
	picture.region = unit.art.get_image().get_used_rect()
	var rect := TextureRect.new()
	rect.name = "Boss"
	rect.texture = picture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.position = area.position
	rect.size = area.size
	rect.tooltip_text = unit.display_name
	block.add_child(rect)
