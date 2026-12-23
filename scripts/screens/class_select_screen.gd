extends Control
## Pick who you play as before a run: a dark hall where the light falls on the chosen player
## and the other one is a shadow. Click a figure or use left and right; Enter plays, Esc goes back.

const DIR := "res://art/ui/player_select/"
## The two places in the hall: the middle of the plinth's top, and its light and beam.
const PLACES: Array[Dictionary] = [
	{"feet": Vector2(380, 526), "side": "left"},
	{"feet": Vector2(900, 526), "side": "right"},
]
const PANEL := Rect2(156, 566, 1000, 136)
const FADE := 0.28
const DUST := 14
const SPELL_KINDS: Array[CardData.Kind] = [CardData.Kind.SPELL]
const SKILL_KINDS: Array[CardData.Kind] = [CardData.Kind.SKILL, CardData.Kind.ITEM]

var selected: int = 0
var _classes: Array[PlayerClassData] = []
var _figures: Array[SelectFigure] = []
var _lights: Array[Array] = [] ## Per place: the lit hall and the beam.
var _dust: Control
var _info: Panel
var _time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_classes.assign(CardDB.all_classes().slice(0, PLACES.size()))
	_layer("hall")
	for i in _classes.size():
		_lights.append([_layer("light_" + PLACES[i]["side"])])
	for i in _classes.size():
		# Both look at the middle of the hall.
		var figure := SelectFigure.new().setup(_classes[i], PLACES[i]["feet"], i == 1)
		figure.name = "Player_%s" % _classes[i].id
		figure.pressed.connect(select.bind(i))
		add_child(figure)
		_figures.append(figure)
	for i in _classes.size():
		_lights[i].append(_layer("beam_" + PLACES[i]["side"]))
	_dust = Control.new()
	_dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dust.draw.connect(_draw_dust)
	add_child(_dust)
	var heading := UiKit.title("Choose your player")
	heading.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	heading.add_theme_constant_override("outline_size", 10)
	heading.position = Vector2(0, 8)
	heading.size = Vector2(1280, 48)
	add_child(heading)
	_info = Panel.new()
	_info.name = "Info"
	_info.position = PANEL.position
	_info.size = PANEL.size
	_info.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL, UiKit.TRIM, 2))
	add_child(_info)
	var back := UiKit.button("Back", _back, 112)
	back.name = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.position = Vector2(24, PANEL.end.y - 44)
	add_child(back)
	var last := 0
	for i in _classes.size():
		if String(_classes[i].id) == SaveManager.last_class:
			last = i
	_show(last, false)


func _process(delta: float) -> void:
	_time += delta
	_dust.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		select(maxi(selected - 1, 0))
	elif event.is_action_pressed("ui_right"):
		select(mini(selected + 1, _classes.size() - 1))
	elif event.is_action_pressed("ui_accept"):
		_play(_classes[selected])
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
	for i in _classes.size():
		var on := i == index
		_figures[i].set_lit(on, moving)
		for light: TextureRect in _lights[i]:
			if moving:
				light.create_tween().tween_property(light, "modulate:a", 1.0 if on else 0.0, FADE)
			else:
				light.modulate.a = 1.0 if on else 0.0
	_fill_info(_classes[index])


func _layer(file: String) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = load(DIR + file + ".png")
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.size = Vector2(1280, 720)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


## Specks that sink through the light.
func _draw_dust() -> void:
	var middle: float = PLACES[selected]["feet"].x
	for i in DUST:
		var way := fposmod(_time / 6.0 + i * 0.137, 1.0)
		var at := Vector2(middle - 70 + (i * 53) % 140, 90 + (i * 97) % 300 + way * 130)
		_dust.draw_rect(Rect2(at.snapped(Vector2(2, 2)), Vector2(4, 4)), Color(1.0, 0.91, 0.69, sin(way * PI) * 0.7))


func _fill_info(player_class: PlayerClassData) -> void:
	for child in _info.get_children():
		_info.remove_child(child)
		child.queue_free()
	var title := UiKit.title(player_class.display_name)
	title.name = "Name"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(26, 8)
	title.size = Vector2(300, 46)
	_info.add_child(title)
	var words := UiKit.label(player_class.description, 15, UiKit.MUTED)
	words.name = "Description"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.position = Vector2(26, 54)
	words.size = Vector2(320, 70)
	_info.add_child(words)

	var numbers := _stat_row(26, 24)
	numbers.add_child(UiKit.stat("heart", str(player_class.max_hp), 20, UiKit.INK, "Your HP"))
	numbers.add_child(UiKit.stat("coin", str(player_class.starting_gold), 20, UiKit.INK, "Starting gold"))
	if player_class.passive != null:
		var tip := "%s: %s" % [player_class.passive.display_name, player_class.passive_text()]
		for bonus: Array in _bonuses(player_class.passive):
			numbers.add_child(UiKit.stat(bonus[0], bonus[1], 20, UiKit.BETTER, tip))
	var deck := SaveManager.get_deck(player_class)
	var cards := _stat_row(62, 22)
	cards.name = "Deck"
	for entry: Array in [["hero", "Heroes", [CardData.Kind.HERO]], ["magic", "Spells", SPELL_KINDS],
			["block", "Cards for yourself", [CardData.Kind.PLAYER]], ["skill", "Skills and items", SKILL_KINDS]]:
		var count := deck.filter(func(c: CardData) -> bool: return c.kind in entry[2]).size()
		if count > 0:
			cards.add_child(UiKit.stat(entry[0], str(count), 18, UiKit.INK, "%s in your deck\n%s" % [entry[1], _start_text(deck)]))

	var skills := _stat_row(100, 8)
	skills.name = "Skills"
	for card in player_class.skills:
		skills.add_child(SkillInfo.chip(SkillInfo.of_player(CardInstance.new(card))))

	var open := SaveManager.is_class_unlocked(player_class)
	var play := UiKit.primary_button("Play" if open else "Locked", _play.bind(player_class), 190)
	play.name = "Play"
	play.disabled = not open
	if not open:
		words.text = "Win a run with the %s to unlock." % CardDB.get_class_data(player_class.unlocked_by).display_name
	var edit := UiKit.button("Edit deck", _edit_deck.bind(player_class), 190)
	edit.name = "EditDeck"
	edit.disabled = not open
	var y := 18.0
	for button: Button in [play, edit]:
		button.focus_mode = Control.FOCUS_NONE
		button.position = Vector2(PANEL.size.x - 26 - 190, y)
		_info.add_child(button)
		y += button.get_combined_minimum_size().y + 10


func _stat_row(y: float, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.position = Vector2(374, y)
	row.add_theme_constant_override("separation", gap)
	_info.add_child(row)
	return row


## The passive as icon and number; what has no icon is only in the tooltip.
static func _bonuses(passive: RelicData) -> Array:
	var result: Array = []
	for effect in passive.effects:
		if effect is ClassStatRelicEffect:
			if effect.hp_percent != 0:
				result.append(["heart", "%+d%%" % effect.hp_percent])
			if effect.attack_percent != 0:
				result.append(["sword", "%+d%%" % effect.attack_percent])
		elif effect is EnergyBonusRelicEffect:
			result.append(["mana", "%+d" % effect.amount])
	return result


## Which heroes and gear of the deck a run starts with.
static func _start_text(deck: Array[CardData]) -> String:
	var heroes := deck.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO).size()
	var gear := deck.filter(func(c: CardData) -> bool: return c.is_gear()).size()
	var parts: PackedStringArray = []
	for entry: Array in [[mini(heroes, CardDB.rules.starting_heroes), "hero", "heroes"], [mini(gear, CardDB.rules.starting_gear), "skill", "skills"]]:
		if entry[0] > 0:
			parts.append("%d random %s" % [entry[0], entry[1] if entry[0] == 1 else entry[2]])
	if parts.is_empty():
		return "You start with only your cards."
	return "You start with %s from it. Win fights to get the rest." % " and ".join(parts)


func _back() -> void:
	EventBus.go_to("main_menu")


func _play(player_class: PlayerClassData) -> void:
	if not SaveManager.is_class_unlocked(player_class):
		return
	SaveManager.last_played = String(player_class.id)
	SaveManager.set_last_class(player_class)
	RunState.start_run(player_class)
	EventBus.go_to("map")


func _edit_deck(player_class: PlayerClassData) -> void:
	SaveManager.set_last_class(player_class)
	EventBus.go_to("deck_builder")
