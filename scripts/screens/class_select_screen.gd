extends Control
## Pick who you play as before a run: two slanted halves, the chosen one wider and lit, and
## HaloWisp with a remark in between. Click a half or use left and right; Enter goes on to
## Player setup, Esc goes back.

## Where the dividing line crosses the middle of the screen with the left and with the right Player chosen.
const SPLIT: Array[float] = [758.0, 522.0]
const LEAN := 45.0
const GAP := 3.0
const SLIDE := 0.6
const NAME_COLORS := {&"warrior": Color("ffb066"), &"mage": Color("cdb4ff")}
const CREAM := Color("fdf0d8")
const DARK := Color("170f22")
const TEXT_WIDTH := 430.0
const TEXT_TOP := 200.0
const TEXT_BOTTOM := 650.0
const SPEECH := Rect2(475, 187, 330, 100)
const SPELL_KINDS: Array[CardData.Kind] = [CardData.Kind.SPELL]
const SKILL_KINDS: Array[CardData.Kind] = [CardData.Kind.SKILL, CardData.Kind.ITEM]
const START_TEXT := "You start with your cards and pick a relic, a hero and a skill. Win fights to get the rest."
## For a Player whose hero and item come with the deck (PlayerClassData.hero_limit, item_limit).
const START_TEXT_HERO := "You start with your cards, your hero and your item, and pick a relic. Win fights to get the rest."

var selected: int = 0
var _classes: Array[PlayerClassData] = []
var _halves: Array[PlayerSelectHalf] = []
var _columns: Array[VBoxContainer] = [] ## The texts per half; the chosen one is "Info".
var _wisp: HaloWispFigure
var _words: Label
var _lean: float = 0.0 ## 0: the left Player is chosen, 1: the right one.
var _slide: Tween


func _ready() -> void:
	_classes.assign(CardDB.all_classes().slice(0, SPLIT.size()))
	var gap := ColorRect.new() # Shows as the dividing line between the halves.
	gap.color = PlayerSelectHalf.BACK
	gap.size = PlayerSelectHalf.SCREEN
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gap)
	for i in _classes.size():
		var half := PlayerSelectHalf.new().setup(_classes[i], i == 1)
		half.name = "Player_%s" % _classes[i].id
		half.pressed.connect(select.bind(i))
		add_child(half)
		_halves.append(half)
	_columns.resize(_classes.size())
	_wisp = HaloWispFigure.new(3)
	_wisp.name = "Wisp"
	_wisp.position = Vector2(640 - _wisp.size.x / 2.0, 14)
	add_child(_wisp)
	_add_speech()
	var back := UiKit.button("Back", _back, 112)
	back.name = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(24, 660)
	add_child(back)
	var last := 0
	for i in _classes.size():
		if String(_classes[i].id) == SaveManager.last_class:
			last = i
	_show(last, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		select(maxi(selected - 1, 0))
	elif event.is_action_pressed("ui_right"):
		select(mini(selected + 1, _classes.size() - 1))
	elif event.is_action_pressed("ui_accept"):
		_choose(_classes[selected])
	elif event.is_action_pressed("ui_cancel"):
		_back()
	else:
		return
	accept_event()


func select(index: int) -> void:
	if index != selected:
		Sfx.play("card")
		_show(index, true)


func _show(index: int, moving: bool) -> void:
	selected = index
	for column in _columns: # All first, so the new names are free.
		if column != null:
			remove_child(column)
			column.queue_free()
	for i in _classes.size():
		_halves[i].lit = i == index
		_fill_column(i)
	_words.text = PlayerSelectLines.pick(_classes[index].id, not SaveManager.is_class_unlocked(_classes[index]), _words.text)
	if _slide != null:
		_slide.kill()
	if moving:
		_wisp.cast()
		_slide = create_tween()
		_slide.tween_method(_apply_lean, _lean, float(index), SLIDE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_apply_lean(index)


func _apply_lean(lean: float) -> void:
	_lean = lean
	var split := lerpf(SPLIT[0], SPLIT[1], lean)
	for i in _halves.size():
		var side := -GAP if i == 0 else GAP
		_halves[i].set_shape(split + LEAN + side, split - LEAN + side, 1.0 - lean if i == 0 else lean)
		_columns[i].position.x = 48.0 if i == 0 else split + 70.0


func _add_speech() -> void:
	var box := Panel.new()
	box.name = "Speech"
	box.position = SPEECH.position
	box.size = SPEECH.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = CREAM
	style.border_color = DARK
	style.set_border_width_all(4)
	box.add_theme_stylebox_override("panel", style)
	box.draw.connect(func() -> void:
		var middle := SPEECH.size.x / 2.0
		box.draw_colored_polygon(PackedVector2Array([Vector2(middle - 13, 1), Vector2(middle, -13), Vector2(middle + 13, 1)]), DARK)
		box.draw_colored_polygon(PackedVector2Array([Vector2(middle - 8, 5), Vector2(middle, -5), Vector2(middle + 8, 5)]), CREAM))
	add_child(box)
	_words = UiKit.label("", 22, DARK)
	_words.name = "Words"
	_words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_constant_override("line_spacing", 0)
	box.add_child(_words)


## The texts at the foot of a half. The chosen one also has the numbers and the Choose button.
func _fill_column(index: int) -> void:
	var player_class := _classes[index]
	var chosen := index == selected
	var open := SaveManager.is_class_unlocked(player_class)
	var column := VBoxContainer.new()
	column.name = "Info" if chosen else "Other"
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	column.position.y = TEXT_TOP
	column.size = Vector2(TEXT_WIDTH, TEXT_BOTTOM - TEXT_TOP)
	add_child(column)
	_columns[index] = column

	var title := _line(column, player_class.player_name, 96, NAME_COLORS.get(player_class.id, UiKit.GOLD), 10)
	var kind := _line(column, player_class.display_name, 28, CREAM, 6)
	var words := _line(column, player_class.description if open else
		"Win a run with the %s to unlock." % CardDB.get_class_data(player_class.unlocked_by).display_name, 19, CREAM, 4)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = TEXT_WIDTH
	if chosen:
		title.name = "Name"
		kind.name = "Kind"
		words.name = "Description"
		_add_numbers(column, player_class)
	var skills := _row(column, 18)
	for card in SaveManager.get_player_skills(player_class):
		skills.add_child(_skill(card, chosen))
	if not chosen:
		words.modulate.a = 0.55
		skills.modulate.a = 0.55
		return
	skills.name = "Skills"
	var next := UiKit.primary_button("Choose" if open else "Locked", _choose.bind(player_class), 190)
	next.name = "Play"
	next.disabled = not open
	next.focus_mode = Control.FOCUS_NONE
	next.top_level = true # Bottom right of the screen, whichever half is chosen.
	next.position = Vector2(1066, 660)
	column.add_child(next)


func _add_numbers(column: VBoxContainer, player_class: PlayerClassData) -> void:
	var numbers := _row(column, 18)
	numbers.name = "Numbers"
	numbers.add_child(UiKit.stat("heart", str(player_class.max_hp), 22, UiKit.INK, "Your HP"))
	numbers.add_child(UiKit.stat("coin", str(player_class.starting_gold), 22, UiKit.INK, "Starting gold"))
	if player_class.passive != null:
		var tip := "%s: %s" % [player_class.passive.display_name, player_class.passive_text()]
		for bonus: Array in _bonuses(player_class.passive):
			numbers.add_child(UiKit.stat(bonus[0], bonus[1], 22, UiKit.BETTER, tip))
	var deck := SaveManager.get_deck(player_class)
	var cards := _row(column, 18)
	cards.name = "Deck"
	for entry: Array in [["hero", "Heroes", [CardData.Kind.HERO]], ["magic", "Spells", SPELL_KINDS],
			["block", "Cards for yourself", [CardData.Kind.PLAYER]], ["skill", "Skills and items", SKILL_KINDS]]:
		var count := deck.filter(func(c: CardData) -> bool: return c.kind in entry[2]).size()
		if count > 0:
			cards.add_child(UiKit.stat(entry[0], str(count), 22, UiKit.INK,
				"%s in your deck\n%s" % [entry[1], START_TEXT_HERO if player_class.hero_limit > 0 else START_TEXT]))


func _line(column: VBoxContainer, text: String, size_px: int, color: Color, outline: int) -> Label:
	var label := UiKit.label(text, size_px, color)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_constant_override("line_spacing", 0)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(label)
	return label


func _row(column: VBoxContainer, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override("separation", gap)
	column.add_child(row)
	return row


## A skill as its picture and name. On the chosen half it opens the skill's popup;
## on the other one a click goes through to the half.
func _skill(card: CardData, chosen: bool) -> Control:
	var chip := HBoxContainer.new()
	chip.name = "SkillChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_constant_override("separation", 8)
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = DARK
	style.border_color = UiKit.TRIM_LIGHT
	style.set_border_width_all(2)
	style.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", style)
	var picture := TextureRect.new()
	picture.texture = card.art
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = Vector2(36, 36)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	chip.add_child(frame)
	var title := UiKit.label(card.display_name, 22, CREAM)
	title.add_theme_color_override("font_outline_color", DARK)
	title.add_theme_constant_override("outline_size", 4)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(title)
	if chosen:
		SkillInfo.attach(chip, SkillInfo.of_player(CardInstance.new(card)))
	return chip


## The passive as icon and number; what has no icon is only in the tooltip.
static func _bonuses(passive: RelicData) -> Array:
	var result: Array = []
	for effect in passive.effects:
		if effect is ClassStatRelicEffect:
			if effect.hp_per_world != 0:
				result.append(["heart", "%+d/world" % effect.hp_per_world])
			if effect.strength_per_world != 0:
				result.append(["up", "%+d/world" % effect.strength_per_world])
		elif effect is EnergyBonusRelicEffect:
			result.append(["mana", "%+d" % effect.amount])
	return result


func _back() -> void:
	EventBus.go_to("main_menu")


func _choose(player_class: PlayerClassData) -> void:
	if not SaveManager.is_class_unlocked(player_class):
		return
	SaveManager.set_last_class(player_class)
	EventBus.go_to("player_setup")
