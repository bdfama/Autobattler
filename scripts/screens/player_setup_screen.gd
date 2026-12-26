class_name PlayerSetupScreen
extends Control
## After choosing a Player, before the run: the Player large at the right, and at the left what you
## take along: your two skills, the deck and the card design. What is locked shows a padlock and
## how to open it. Tabs: click or Q/E; Enter starts (not while editing the deck), Esc goes back. The Deck tab is the
## DeckEditorView over the whole screen; "Done" or Esc returns to the tab before.

enum Tab { SKILLS, DECK, LOOKS }

const DIR := "res://art/ui/player_setup/"
const TAB_NAMES: Array[String] = ["Skills", "Deck", "Card design"]
const KEYS: Array[String] = ["Q", "W"]
const LEFT := 56.0
const WIDTH := 640.0
const PANEL_TOP := 178.0
const PANEL_HEIGHT := 384.0
## The big picture (344x384) is drawn at 2x, cut off by the right and bottom edge.
const FIGURE := Rect2(690, -6, 688, 768)
const TILE := 112.0
## Width for all skill tiles: a big pool gets smaller ones.
const TILES_WIDTH := 640.0
const EMBERS := 30
const LOCKED_TINT := Color(0.42, 0.42, 0.46)
## The two groups of the skill tab, and the text box below their tiles.
const SKILL_GROUPS: Array[String] = ["Ultimate", "Signature"]
const SKILL_TEXT := Rect2(0, 172, WIDTH, 226)

var player_class: PlayerClassData
var tab: Tab = Tab.SKILLS
var deck: Array[CardData] = []
## Only while the Deck tab is open.
var editor: DeckEditorView
## The skill in the text box.
var shown_skill: CardData
var _header: Control
var _panel: Control
var _nav: Control
var _figure: TextureRect
var _embers: Control
var _start: Button
var _time: float = 0.0
var _tab_before: Tab = Tab.SKILLS


func _ready() -> void:
	player_class = CardDB.get_class_data(StringName(SaveManager.last_class))
	deck = SaveManager.get_deck(player_class)
	shown_skill = SaveManager.get_player_skills(player_class)[0]
	var backdrop := _picture(player_class.setup_background, Rect2(0, 0, 1280, 720))
	add_child(backdrop)
	_figure = _picture(player_class.big_art, FIGURE)
	_figure.name = "BigPlayer"
	add_child(_figure)
	_embers = Control.new()
	_embers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_embers.draw.connect(_draw_embers)
	add_child(_embers)
	_header = _box("Header", Vector2(LEFT, 14))
	_panel = _box("Panel", Vector2(LEFT, PANEL_TOP))
	_nav = _box("Nav", Vector2(222, 586))
	var back := RibbonButton.new().setup("Back", Color("24474e"), true, Vector2(182, 64), 32)
	back.name = "Back"
	back.position = Vector2(0, 612)
	back.pressed.connect(_back)
	add_child(back)
	_start = RibbonButton.new().setup("Start run", Color("b3522a"), false, Vector2(290, 78), 44)
	_start.name = "Start"
	_start.position = Vector2(990, 604)
	_start.pressed.connect(_play)
	add_child(_start)
	if player_class.id == &"warrior": # The tutorial is David's.
		_add_tutorial_button()
	if OS.is_debug_build():
		var locks := UiKit.button("", func() -> void: SaveManager.set_ignore_locks(not SaveManager.ignore_locks), 150)
		locks.name = "DevLocks"
		locks.focus_mode = Control.FOCUS_NONE
		locks.position = Vector2(1118, 8)
		locks.tooltip_text = "Only in the development version: play as a new player with everything locked, or with everything open."
		add_child(locks)
	SaveManager.locks_changed.connect(_on_locks_changed)
	refresh()


func _process(delta: float) -> void:
	_time += delta
	_figure.position.y = FIGURE.position.y + roundf(sin(_time * 1.4) + 1.0) * 2.0 # Breathes.
	_embers.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		if editor == null: # In the editor Enter belongs to the search field.
			_play()
	elif event.is_action_pressed("ui_cancel"):
		if editor != null:
			show_tab(_tab_before)
		else:
			_back()
	elif editor == null and event is InputEventKey and event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode in [KEY_Q, KEY_E]:
		show_tab(posmod(tab + (1 if (event as InputEventKey).keycode == KEY_E else -1), Tab.size()) as Tab)
	else:
		return
	accept_event()


func show_tab(p_tab: Tab) -> void:
	if p_tab == Tab.DECK and tab != Tab.DECK:
		_tab_before = tab
	tab = p_tab
	Sfx.play("card")
	if tab == Tab.DECK:
		_open_editor()
	else:
		_close_editor()
	refresh()


## Builds everything that depends on the choices again.
func refresh() -> void:
	for box: Control in [_header, _panel, _nav]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_fill_header()
	match tab:
		Tab.SKILLS:
			_fill_skills()
		Tab.LOOKS:
			_fill_looks()
	_fill_nav()
	var problem := CardDB.library.validate_deck(deck, player_class)
	_start.disabled = problem != ""
	_start.tooltip_text = problem
	var locks := get_node_or_null("DevLocks") as Button
	if locks != null:
		locks.text = "Dev: all open" if SaveManager.ignore_locks else "Dev: locks on"


# --- Header and bottom row ---


func _fill_header() -> void:
	var title := UiKit.title(player_class.display_name)
	title.name = "Name"
	title.add_theme_font_size_override("font_size", 84)
	title.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	title.add_theme_constant_override("outline_size", 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(0, -8)
	_header.add_child(title)
	var numbers := HBoxContainer.new()
	numbers.name = "Numbers"
	numbers.position = Vector2(300, 26)
	numbers.add_theme_constant_override("separation", 26)
	_header.add_child(numbers)
	for entry: Array in [["heart", UiKit.number(player_class.max_hp), "Your HP"],
			["coin", str(player_class.starting_gold), "Starting gold"], ["gem", str(SaveManager.gems), "Gems, earned in runs"]]:
		numbers.add_child(UiKit.stat(entry[0], entry[1], 24, UiKit.INK, entry[2]))
	var words := UiKit.label(player_class.description, 17, UiKit.INK)
	words.name = "Description"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.position = Vector2(0, 86)
	words.size = Vector2(WIDTH, 24)
	_header.add_child(words)
	if player_class.passive != null:
		var passive := UiKit.label("%s: %s" % [player_class.passive.display_name, player_class.passive_text()], 17, UiKit.GOLD)
		passive.name = "Passive"
		passive.position = Vector2(0, 86 + 24 * maxi(words.get_line_count(), 1))
		_header.add_child(passive)


func _fill_nav() -> void:
	var pool := player_class.skill_pool
	var open_skills := pool.filter(SaveManager.is_skill_unlocked).size()
	var cards := DeckEditorView.collection(player_class)
	var open_cards := cards.filter(DeckEditorView.usable.bind(player_class)).size()
	var looks := _looks()
	var open_looks := looks.filter(func(l: CardLook) -> bool: return _look_open(l)).size()
	var counts: Array[Vector2i] = [Vector2i(open_skills, pool.size()), Vector2i(open_cards, cards.size()), Vector2i(open_looks, looks.size())]
	for i in TAB_NAMES.size():
		var b := Button.new()
		b.name = "Tab_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(i * 158, 0)
		b.size = Vector2(146, 114)
		b.tooltip_text = TAB_NAMES[i]
		var on := i == tab
		var style := UiKit.panel_style(Color("3d2a18") if on else UiKit.INSET, Color("ffd76a") if on else UiKit.TRIM, 3 if on else 2)
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, style)
		b.pressed.connect(show_tab.bind(i))
		_nav.add_child(b)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 4)
		row.position = Vector2(8, 12)
		row.size = Vector2(130, 60)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		for part in _nav_pictures(i):
			row.add_child(part)
		var words := UiKit.heading("Deck %d/%d" % [deck.size(), _deck_size()] if i == Tab.DECK else TAB_NAMES[i], 17, UiKit.INK)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.position = Vector2(4, 80)
		words.size = Vector2(138, 26)
		b.add_child(words)
		if counts[i].x < counts[i].y:
			b.add_child(_lock_count(counts[i]))


func _nav_pictures(i: int) -> Array[Control]:
	var parts: Array[Control] = []
	match i:
		Tab.SKILLS:
			for skill in SaveManager.get_player_skills(player_class):
				parts.append(_art(skill.art, 58))
		Tab.DECK:
			for card: CardData in deck.slice(0, 3):
				parts.append(DeckParts.card_picture(card, 40))
		Tab.LOOKS:
			var look := CardLook.for_class(player_class)
			for element: CardData.Element in [player_class.element, CardData.Element.LIGHT]:
				parts.append(_art(load(look.frame_path(element, CardData.ComboType.CHAIN)), 42, 62))
	return parts


## "3/5" with a padlock, on the corner of a tab.
func _lock_count(count: Vector2i) -> Control:
	var plate := OfferTile.plate(UiKit.OUTLINE, UiKit.DISABLED_TEXT, 5)
	plate.name = "Locks"
	plate.tooltip_text = "%d of %d unlocked" % [count.x, count.y]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.add_child(DeckParts.padlock(1))
	row.add_child(UiKit.heading("%d/%d" % [count.x, count.y], 15, Color("ffd9a0")))
	plate.add_child(row)
	plate.ready.connect(func() -> void:
		plate.size = plate.get_combined_minimum_size()
		plate.position = Vector2(154 - plate.size.x, -14))
	return plate


func _deck_size() -> int:
	return player_class.deck_size()


# --- Skills ---


func _fill_skills() -> void:
	var chosen := SaveManager.get_player_skills(player_class)
	var side := minf(TILE, floorf((TILES_WIDTH - 26.0) / player_class.skill_pool.size()) - 10.0)
	var x := 0.0
	for slot in 2:
		var head := HBoxContainer.new()
		head.position = Vector2(x, 8)
		head.add_theme_constant_override("separation", 7)
		_panel.add_child(head)
		head.name = SKILL_GROUPS[slot]
		head.add_child(UiKit.heading(SKILL_GROUPS[slot], 22, UiKit.GOLD))
		var choose := UiKit.label("choose 1", 16, UiKit.MUTED)
		choose.size_flags_vertical = Control.SIZE_SHRINK_END
		head.add_child(choose)
		for skill in player_class.skill_pool:
			if skill.ultimate == (slot == 0):
				var tile := _skill_tile(skill, chosen.has(skill), KEYS[slot], side)
				tile.position = Vector2(x, 46)
				_panel.add_child(tile)
				x += side + 10
		x += 26
	_panel.add_child(_skill_text())


func _skill_tile(skill: CardData, chosen: bool, key: String, side: float) -> Button:
	var open := SaveManager.is_skill_unlocked(skill)
	var b := _bare_button("Skill_%s" % skill.id, Vector2(side, side))
	b.add_child(TeamScreen.frame("frame_large_hot" if chosen else ("frame_large_brass" if open else "frame_large_dim"), b.size, 24 if side >= 96.0 else 20, 2))
	if chosen:
		b.add_child(_glow_rim(b.size))
	var art := _picture(skill.art, Rect2(14, 14, side - 28, side - 28), true)
	art.name = "Art"
	b.add_child(art)
	if not open:
		art.modulate = LOCKED_TINT
		b.add_child(_centered_padlock(b.size, 3))
	if chosen:
		var badge := OfferTile.plate(Color("ffd76a"), UiKit.OUTLINE, 6)
		badge.name = "Key"
		badge.add_child(UiKit.heading(key, 17, Color("1c1200")))
		badge.position = Vector2(side - 22, -8)
		b.add_child(badge)
	b.mouse_entered.connect(_show_skill.bind(skill))
	b.pressed.connect(func() -> void:
		shown_skill = skill
		SaveManager.set_player_skill(player_class, skill)
		Sfx.play("card")
		refresh())
	return b


func _show_skill(skill: CardData) -> void:
	shown_skill = skill
	var old := _panel.get_node_or_null("SkillText")
	if old != null:
		_panel.remove_child(old)
		old.queue_free()
		_panel.add_child(_skill_text())


func _skill_text() -> Control:
	var box := _plate("SkillText", SKILL_TEXT)
	var head := HBoxContainer.new()
	head.position = Vector2(18, 10)
	head.add_theme_constant_override("separation", 9)
	head.add_child(MultView.element_icon(shown_skill.element, 26))
	head.add_child(UiKit.heading(shown_skill.display_name, 22))
	head.add_child(CardFace.combo_icon(shown_skill.combo_type, 26))
	box.add_child(head)
	var seconds := UiKit.label(SkillInfo.ULTIMATE_LINE if shown_skill.ultimate
		else GameRules.ready_every_text(shown_skill.player_charge_turns()), 16, UiKit.MUTED)
	seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	seconds.position = Vector2(WIDTH - 218, 13)
	seconds.size = Vector2(200, 24)
	box.add_child(seconds)
	var text := "Choose one each time." if not shown_skill.choices.is_empty() else shown_skill.build_description(1)
	var words := RulesText.create(text, shown_skill.element, WIDTH - 36, 17)
	words.name = "Words"
	words.position = Vector2(18, 44)
	box.add_child(words)
	if shown_skill.ultimate:
		_add_awakenings(box)
	for i in shown_skill.choices.size():
		_add_form(box, shown_skill.choices[i], 74.0 + i * 56.0)
	if not SaveManager.is_skill_unlocked(shown_skill):
		var goal := _goal_row(shown_skill.id)
		goal.position = Vector2(18, SKILL_TEXT.size.y - 36)
		box.add_child(goal)
	return box


## What each boss adds to the ultimate, and how its meter fills.
func _add_awakenings(box: Control) -> void:
	var color := UiKit.element_color(shown_skill.element)
	var y := 96.0
	for stage in range(1, UltimateRules.STAGES + 1):
		var row := HBoxContainer.new()
		row.name = "Awakening_%d" % stage
		row.position = Vector2(14, y)
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(AwakeningPopup.gem(true, color))
		var boss := UiKit.heading("Boss %d" % stage, 16, color.lightened(0.45))
		boss.custom_minimum_size.x = 52
		row.add_child(boss)
		var words := RulesText.create(shown_skill.awakening_text(stage), shown_skill.element, WIDTH - 116, 15)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		box.add_child(row)
		y += 28.0
	if SaveManager.is_skill_unlocked(shown_skill):
		var meter := UiKit.label("Meter: %s. It stays between fights." % SkillInfo.meter_text(shown_skill), 15, UiKit.MUTED)
		meter.name = "Meter"
		meter.position = Vector2(18, SKILL_TEXT.size.y - 36)
		box.add_child(meter)


## One of the cards a skill lets you choose from: picture, name and text.
func _add_form(box: Control, form: CardData, y: float) -> void:
	var color := UiKit.element_color(form.element)
	var art := FormChoice.round_art(form.art, Vector2(44, y + 24), 48, Color.WHITE, color)
	art.name = "Form_%s" % form.id
	box.add_child(art)
	var title := HBoxContainer.new()
	title.position = Vector2(80, y)
	title.add_theme_constant_override("separation", 7)
	title.add_child(MultView.element_icon(form.element, 20))
	title.add_child(UiKit.heading(form.display_name, 17, color.lightened(0.45)))
	box.add_child(title)
	var words := RulesText.create(form.build_description(1), form.element, WIDTH - 100, 16)
	words.position = Vector2(80, y + 24)
	box.add_child(words)


## Padlock, what to do for it, and how far you are.
func _goal_row(id: StringName) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Goal"
	row.add_theme_constant_override("separation", 11)
	row.add_child(DeckParts.padlock(2))
	var goal := SaveManager.goal_of(id)
	if goal == null:
		return row
	row.add_child(UiKit.label(goal.text, 16, Color("ffd9a0")))
	if goal.need > 1:
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(90, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = goal.need
		bar.value = SaveManager.progress_of(id)
		row.add_child(bar)
		row.add_child(UiKit.heading("%d/%d" % [SaveManager.progress_of(id), goal.need], 16, Color("ffd9a0")))
	return row


# --- Deck ---


func _open_editor() -> void:
	if editor != null:
		return
	editor = DeckEditorView.new().setup(player_class, deck)
	add_child(editor)
	move_child(editor, 0) # So its "Start" is found before the hidden one of the setup.
	var done := UiKit.button("Done", func() -> void: show_tab(_tab_before), 0)
	done.name = "Done"
	editor.add_action(done)
	var start := UiKit.primary_button("Start run", _play, 0)
	start.name = "Start"
	editor.add_action(start, true)
	editor.deck_changed.connect(_on_deck_changed)
	editor.other_class_pasted.connect(func(made: Dictionary) -> void:
		editor.refuse("This is a %s deck. Go back and choose that Player first." % (made["player_class"] as PlayerClassData).display_name))
	for child: CanvasItem in get_children():
		child.visible = child == editor


func _close_editor() -> void:
	if editor == null:
		return
	remove_child(editor)
	editor.queue_free()
	editor = null
	for child: CanvasItem in get_children():
		child.visible = true


## A complete deck is saved at once.
func _on_deck_changed() -> void:
	deck = editor.deck
	if CardDB.library.validate_deck(deck, player_class) == "":
		SaveManager.set_deck(player_class, deck)


# --- Card design ---


## The class's own look first, then the ones to earn; looks of other classes are not shown.
func _looks() -> Array:
	var result: Array = [CardDB.card_looks.get(player_class.card_look)]
	for look: CardLook in CardDB.card_looks.values():
		if not look.unlocked_by_default and not result.has(look):
			result.append(look)
	return result


func _look_open(look: CardLook) -> bool:
	return look.id == player_class.card_look or SaveManager.owns_look(look.id)


func _fill_looks() -> void:
	var example := CardView.new().setup(_example_card(), 1, false)
	var info := example._face_info()
	example.free()
	var current := CardLook.for_class(player_class)
	var x := 6.0
	for look: CardLook in _looks():
		var open := _look_open(look)
		var b := _bare_button("Look_%s" % look.id, Vector2(180, 270))
		b.position = Vector2(x, 14)
		var face := CardFace.make(info, 180, look)
		b.add_child(face)
		if look == current:
			face.set_glow(Color("ffc14a"), 1.0)
		if not open:
			face.set_dimmed(true)
			b.add_child(_centered_padlock(b.size, 4))
		b.pressed.connect(func() -> void:
			if open:
				SaveManager.set_card_look(player_class.id, look.id)
				refresh())
		_panel.add_child(b)
		var title := UiKit.heading(look.display_name, 20)
		var goal := SaveManager.goal_of(look.id)
		var note := UiKit.label("In use" if look == current else ("Click to use" if open or goal == null else goal.text), 16,
			UiKit.MUTED if open else Color("ffd9a0"))
		for line: Array in [[title, 296.0], [note, 324.0]]:
			var l: Label = line[0]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.position = Vector2(x - 10, line[1])
			l.size = Vector2(200, 26)
			_panel.add_child(l)
		x += 214


func _example_card() -> CardData:
	for card in deck:
		if card.is_castable():
			return card
	return player_class.skill_pool[0]


# --- Leaving ---


func _on_locks_changed() -> void:
	deck = SaveManager.get_deck(player_class)
	if editor != null:
		editor.set_deck(deck)
	refresh()


func _back() -> void:
	EventBus.go_to("class_select")


func _play() -> void:
	if CardDB.library.validate_deck(deck, player_class) != "":
		return
	SaveManager.set_deck(player_class, deck)
	SaveManager.last_played = String(player_class.id)
	SaveManager.set_last_class(player_class)
	RunState.start_run(player_class)
	EventBus.go_to("map")


# --- Tutorial ---


## Above Start run; a gold rim until the tutorial was finished or skipped.
func _add_tutorial_button() -> void:
	var button := UiKit.button("Tutorial", TutorialGuide.begin, 190)
	button.name = "Tutorial"
	button.focus_mode = Control.FOCUS_NONE
	button.position = Vector2(1040, 546)
	button.size = Vector2(190, 44)
	button.tooltip_text = "Learn the game in a real run. Your own deck stays as it is."
	add_child(button)
	if not SaveManager.tutorial_done:
		var rim := _rim(button.size + Vector2(8, 8), UiKit.GOLD, 3)
		rim.name = "NewRim"
		rim.position = Vector2(-4, -4)
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(rim)


# --- Small parts ---


func _box(node_name: String, at: Vector2) -> Control:
	var box := Control.new()
	box.name = node_name
	box.position = at
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	return box


func _picture(texture: Texture2D, rect: Rect2, smooth: bool = false) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = CardFace.smooth(texture) if smooth else texture
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = rect.position
	picture.size = rect.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


func _art(texture: Texture2D, width: float, height: float = 0.0) -> TextureRect:
	var side := Vector2(width, height if height > 0.0 else width)
	var picture := _picture(texture, Rect2(Vector2.ZERO, side), true)
	picture.custom_minimum_size = side
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return picture


func _bare_button(node_name: String, area: Vector2) -> Button:
	var b := Button.new()
	b.name = node_name
	b.size = area
	b.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.15, 1.15, 1.15))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	return b


func _plate(node_name: String, rect: Rect2) -> Panel:
	var plate := Panel.new()
	plate.name = node_name
	plate.position = rect.position
	plate.size = rect.size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.INSET, 0.95), UiKit.TRIM, 2))
	return plate


func _rim(area: Vector2, color: Color, width: int) -> Panel:
	var rim := Panel.new()
	rim.size = area
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(width)
	rim.add_theme_stylebox_override("panel", style)
	return rim


## The golden light around what is chosen.
func _glow_rim(area: Vector2) -> Panel:
	var rim := _rim(area, Color("ffd76a"), 3)
	var style := rim.get_theme_stylebox("panel") as StyleBoxFlat
	style.shadow_color = Color(1.0, 0.72, 0.24, 0.4)
	style.shadow_size = 14
	return rim


func _centered_padlock(area: Vector2, factor: int) -> TextureRect:
	var lock := DeckParts.padlock(factor)
	lock.position = ((area - lock.size) / 2.0).round()
	return lock


## Sparks that rise for the Warrior, stardust that sinks for the Mage.
func _draw_embers() -> void:
	var rising := player_class.element == CardData.Element.FIRE
	var plain := Color("ff9a3c") if rising else Color("b9a8ff")
	var bright := Color("ffd27a") if rising else Color("ffe9a8")
	for i in EMBERS:
		var way := fposmod(_time * (0.05 + i % 5 * 0.018) * (1.0 if rising else 0.5) + i * 0.173, 1.0)
		var at := Vector2((i * 389) % 1280 + sin(way * 7.0 + i) * 36.0, 720.0 - way * 760.0 if rising else way * 760.0)
		var strength := sin(way * PI) * (0.35 if at.x < 720.0 else 1.0)
		var side := 4.0 if i % 4 > 0 else 8.0
		_embers.draw_rect(Rect2(at.snapped(Vector2(4, 4)), Vector2(side, side)), Color(plain if i % 3 > 0 else bright, strength))
