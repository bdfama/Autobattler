class_name ChestView
extends Control
## The treasure chest after a boss (RunState.boss_chest): first why you got its class (turns and
## time count up, the letter stamps in), then "Open chest" shows what is in it. Everything is a
## function of one clock (advance), a click skips the running animation. The chest is a DUMMY
## drawing in code.

signal finished

enum State { INTRO, CLOSED, OPENING, OPEN }

const SCREEN := Vector2(1280, 720)
const CHEST_AT := Vector2(650, 548) ## Middle of the chest's foot.
const CHEST_HIT := Rect2(520, 360, 260, 195)
const STAMP_AT := Vector2(258, 438)
const COUNT_TIME := 0.8
const ROW_STARTS: Array[float] = [0.25, 1.25]
const STAMP_DROP := 0.22
const SHAKE_TIME := 0.3
const OPEN_TIME := 1.6
const LID_TIME := 0.35
## Per class C, B, A, S.
const SPARKS: Array[int] = [18, 36, 64, 110]
const COINS: Array[int] = [4, 10, 18, 34]

var state: State = State.INTRO
var _chest: Dictionary
var _contents: Dictionary ## relics, epic, legendary, cards, picks, extra
var _grade: int
var _tint: Color
var _time := 0.0
var _rows: Array[Dictionary] = [] ## {value, letter, total, is_time}
var _stamp_start := 0.4
var _stamped := false
var _stage: Control
var _art: Control
var _stamp: Control
var _list: VBoxContainer
var _lines: Array[Control] = []
var _open_button: Button
var _take_button: Button
var _particles: Array[Dictionary] = []


func setup(chest: Dictionary, contents: Dictionary) -> ChestView:
	_chest = chest
	_contents = contents
	_grade = int(chest.get("grade", ChestRating.Grade.C))
	_tint = color_of(_grade)
	name = "ChestView"
	return self


static func color_of(grade: int) -> Color:
	match grade:
		ChestRating.Grade.S:
			return UiKit.COIN_COLOR
		ChestRating.Grade.A:
			return UiKit.FUSION_TRIM
		ChestRating.Grade.B:
			return UiKit.element_color(CardData.Element.WATER).lightened(0.2)
	return UiKit.STONE.lerp(UiKit.TRIM, 0.55)


static func clock(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


## "Choose 1 of 3 Epic relics"; with a Legendary both are named. Lower ones only fill up when
## there are no more Epics, then no grade is promised.
static func relics_text(count: int, epic: int, legendary: int) -> String:
	if epic == count:
		return "Choose 1 of %d Epic relics" % count
	if legendary > 0 and epic + legendary == count:
		return "Choose 1 of %d relics: %d Epic, %d Legendary" % [count, epic, legendary]
	return "Choose 1 of %d relics" % count


## What the class above `grade` gives extra, "" for S. Without `cards` (classes that place
## heroes get none from the chest) they are left out.
static func next_class_text(rules: GameRules, grade: int, cards: bool = true) -> String:
	if grade >= ChestRating.Grade.S:
		return ""
	var up := grade + 1
	var parts: PackedStringArray = []
	var gold: int = rules.chest_gold[up] - rules.chest_gold[grade]
	if gold > 0:
		parts.append("+%d gold" % gold)
	for entry: Array in [
			[rules.chest_relic_options, "+%d relic to choose from", "+%d relics to choose from"],
			[rules.chest_legendary_relics, "+%d Legendary relic", "+%d Legendary relics"]] + ([
			[rules.chest_card_options, "+%d card to choose from", "+%d cards to choose from"],
			[rules.chest_card_picks, "+%d card to take", "+%d cards to take"]] if cards else []):
		var more: int = entry[0][up] - entry[0][grade]
		if more > 0:
			parts.append(String(entry[1 if more == 1 else 2]) % more)
	if parts.is_empty():
		return ""
	return "%s would add: %s" % [ChestRating.letter(up as ChestRating.Grade), ", ".join(parts)]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stage = Control.new()
	_stage.size = SCREEN
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_art = Control.new()
	_art.name = "Chest"
	_art.size = SCREEN
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_chest)
	_stage.add_child(_art)
	var title := UiKit.title("%s cleared" % _chest.get("act", "World"))
	title.name = "Cleared"
	title.position = Vector2(0, 34)
	title.size = Vector2(SCREEN.x, 48)
	title.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	title.add_theme_constant_override("outline_size", 6)
	_stage.add_child(title)
	_add_rows()
	_add_stamp()
	_add_list()
	_open_button = _button("Open chest", "OpenChest", open)
	_take_button = _button("Take the rewards", "TakeRewards", func() -> void: finished.emit())
	_make_particles()
	_apply()


func _button(text: String, node_name: String, on_pressed: Callable) -> Button:
	var b := UiKit.primary_button(text, on_pressed, 240)
	b.name = node_name
	b.position = Vector2(CHEST_AT.x - 120, 622)
	b.size = Vector2(240, 48)
	b.visible = false
	_stage.add_child(b)
	return b


func _panel(at: Vector2, width: float, node_name: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.position = at
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.94), UiKit.TRIM, 2)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	_stage.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	return column


## "Turns 18  (S: 16 or less)  A". Old saves without counted fights have no rows.
func _add_rows() -> void:
	var turns := int(_chest.get("turns", 0))
	var par := int(_chest.get("par_turns", 0))
	if turns <= 0 or par <= 0:
		return
	var rules := RunState.rules
	var column := _panel(Vector2(48, 130), 420, "Rows")
	var seconds := ceili(float(_chest.get("seconds", 0.0)))
	var limit := floori(ChestRating.max_seconds(rules, ChestRating.Grade.S, par))
	for entry: Array in [
			["Turns", turns, "(S: %d or less)" % ChestRating.max_turns(rules, ChestRating.Grade.S, par), _chest["turn_grade"], false],
			["Time", seconds, "(S: %s or less)" % clock(limit), _chest["time_grade"], true]]:
		var row := HBoxContainer.new()
		row.name = "Row_%s" % entry[0]
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(row)
		var value := UiKit.heading("", 24, UiKit.INK)
		value.name = "Value"
		value.custom_minimum_size.x = 140
		row.add_child(value)
		var target := UiKit.label(entry[2], 17, UiKit.MUTED)
		target.name = "Target"
		target.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(target)
		var grade: int = entry[3]
		var letter := UiKit.title(ChestRating.letter(grade as ChestRating.Grade))
		letter.name = "Letter"
		letter.add_theme_color_override("font_color", color_of(grade))
		letter.custom_minimum_size.x = 32
		row.add_child(letter)
		_rows.append({"name": entry[0], "value": value, "letter": letter, "total": entry[1], "is_time": entry[4]})
	_stamp_start = ROW_STARTS[1] + COUNT_TIME + 0.3


func _add_stamp() -> void:
	_stamp = Control.new()
	_stamp.name = "Stamp"
	_stamp.position = STAMP_AT - Vector2(110, 110)
	_stamp.size = Vector2(220, 220)
	_stamp.pivot_offset = _stamp.size / 2.0
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.draw.connect(_draw_stamp)
	_stage.add_child(_stamp)


func _draw_stamp() -> void:
	var middle := _stamp.size / 2.0
	var points := PackedVector2Array()
	for i in 8:
		points.append(middle + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 108.0)
	_stamp.draw_colored_polygon(points, Color(_tint.darkened(0.78), 0.96))
	points.append(points[0])
	_stamp.draw_polyline(points, UiKit.OUTLINE, 16.0)
	_stamp.draw_polyline(points, _tint, 9.0)
	var font := UiKit.title_font()
	var letter := ChestRating.letter(_grade as ChestRating.Grade)
	var wide := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 170).x
	var at := Vector2(middle.x - wide / 2.0, 144)
	_stamp.draw_string_outline(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 170, 16, UiKit.OUTLINE)
	_stamp.draw_string(font, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 170, _tint)
	var word := "CLASS"
	var small := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_stamp.draw_string(font, Vector2(middle.x - small / 2.0, 180), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UiKit.INK)


func _add_list() -> void:
	_list = _panel(Vector2(836, 130), 396, "Contents")
	var head := UiKit.heading("In this chest", 22, _tint)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.add_child(head)
	var gold := int(_chest.get("gold", 0))
	if gold > 0:
		_add_line("Gold", UiKit.icon("coin"), "+%d gold" % gold)
	var relics := int(_contents.get("relics", 0))
	if relics > 0:
		var icon := UiKit.icon("skill")
		icon.texture = load(ChoiceKit.RELIC_ICON)
		_add_line("Relics", icon, relics_text(relics, int(_contents.get("epic", 0)), int(_contents.get("legendary", 0))))
	var cards := int(_contents.get("cards", 0))
	if cards > 0:
		var icon := UiKit.icon("skill")
		icon.texture = load("res://art/icons/deck.png")
		_add_line("Cards", icon, "Choose %d of %d cards" % [int(_contents.get("picks", 1)), cards])
	var extra := String(_contents.get("extra", ""))
	if extra != "":
		_add_line("Extra", UiKit.icon("slot"), extra)
	var next := next_class_text(RunState.rules, _grade, not RunState.places_heroes())
	if next != "":
		var label := _wrapped(next, 16, UiKit.MUTED)
		label.name = "NextClass"
		_list.add_child(label)
		_lines.append(label)


func _add_line(node_name: String, icon: TextureRect, text: String) -> void:
	var row := HBoxContainer.new()
	row.name = "Line_%s" % node_name
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := _wrapped(text, 19, UiKit.INK)
	label.name = "Text"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_list.add_child(row)
	_lines.append(row)


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 300
	return label


# ---------------------------------------------------------------- the clock

func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	var before := _time
	_time += delta
	if state == State.INTRO:
		for i in _rows.size():
			var done := clampf((_time - ROW_STARTS[i]) / COUNT_TIME, 0.0, 1.0)
			if done > 0.0 and done < 1.0 and int(done * 12) != int(maxf(before - ROW_STARTS[i], 0.0) / COUNT_TIME * 12):
				Sfx.play("count")
		if _time >= _stamp_start + STAMP_DROP:
			_stamp_sound()
		if _time >= _stamp_start + STAMP_DROP + SHAKE_TIME:
			state = State.CLOSED
			_time = _stamp_start + STAMP_DROP + SHAKE_TIME
			_show_button(_open_button)
	elif state == State.OPENING and _time >= OPEN_TIME:
		state = State.OPEN
		_show_button(_take_button)
	_apply()


## Jumps to the end of the running animation.
func skip() -> void:
	if state == State.INTRO:
		advance(maxf(_stamp_start + STAMP_DROP + SHAKE_TIME - _time, 0.0) + 0.001)
	elif state == State.OPENING:
		advance(maxf(OPEN_TIME - _time, 0.0) + 0.001)


func open() -> void:
	if state != State.CLOSED:
		return
	state = State.OPENING
	_time = 0.0
	_open_button.visible = false
	Sfx.play("relic")
	Sfx.play("coin")
	if _grade == ChestRating.Grade.S:
		Sfx.play("record")
	_apply()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if state == State.INTRO or state == State.OPENING:
		skip()
	elif state == State.CLOSED and CHEST_HIT.has_point(click.position):
		open()
	accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and (state == State.INTRO or state == State.OPENING):
		skip()
		get_viewport().set_input_as_handled()


func _show_button(button: Button) -> void:
	button.visible = true
	if button.is_inside_tree():
		button.grab_focus()


func _stamp_sound() -> void:
	if not _stamped:
		_stamped = true
		Sfx.play("mega")


## Puts every node where it belongs at this time.
func _apply() -> void:
	var intro := state == State.INTRO
	for i in _rows.size():
		var row := _rows[i]
		var done := clampf((_time - ROW_STARTS[i]) / COUNT_TIME, 0.0, 1.0) if intro else 1.0
		var shown := roundi(row["total"] * done)
		(row["value"] as Label).text = "%s %s" % [row["name"], clock(shown) if row["is_time"] else str(shown)]
		(row["letter"] as Label).modulate.a = 1.0 if done >= 1.0 else 0.0
	var drop := clampf((_time - _stamp_start) / STAMP_DROP, 0.0, 1.0) if intro else 1.0
	_stamp.visible = drop > 0.0
	_stamp.scale = Vector2.ONE * lerpf(3.2, 1.0, drop * drop)
	_stamp.modulate.a = drop
	_stamp.rotation = deg_to_rad(-9.0)
	var since := _time - _stamp_start - STAMP_DROP
	_stage.position = Vector2.ZERO
	if intro and since > 0.0 and since < SHAKE_TIME:
		var strength := (4.0 + _grade * 3.0) * (1.0 - since / SHAKE_TIME)
		_stage.position = Vector2(sin(since * 95.0), cos(since * 77.0)) * strength
	var opened := state == State.OPENING or state == State.OPEN
	(_list.get_parent() as Control).visible = opened
	for i in _lines.size():
		var at := 0.45 + i * 0.22
		_lines[i].modulate.a = 1.0 if state == State.OPEN else clampf((_time - at) / 0.2, 0.0, 1.0)
	_art.queue_redraw()


# ---------------------------------------------------------------- the chest (dummy drawing)

func _make_particles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in SPARKS[_grade]:
		_particles.append({"coin": false, "v": Vector2(rng.randf_range(-190, 190), rng.randf_range(-430, -140)),
			"delay": rng.randf_range(0.0, 1.4), "life": rng.randf_range(0.7, 1.4), "size": 4.0 + 2.0 * rng.randi_range(0, 1),
			"x": rng.randf_range(-90, 90)})
	for i in COINS[_grade]:
		_particles.append({"coin": true, "v": Vector2(rng.randf_range(-230, 230), rng.randf_range(-430, -220)),
			"delay": rng.randf_range(0.0, 0.5), "floor": rng.randf_range(-6, 40), "x": rng.randf_range(-70, 70)})


## A block of the chest, in pixels from the middle of its foot.
func _block(x: float, y: float, w: float, h: float, color: Color) -> void:
	_art.draw_rect(Rect2(CHEST_AT + Vector2(x, y), Vector2(w, h)), color)


func _draw_chest() -> void:
	var opened := state == State.OPENING or state == State.OPEN
	var open_time := 0.0
	if opened:
		open_time = _time if state == State.OPENING else maxf(_time, OPEN_TIME)
	var lid := clampf(open_time / LID_TIME, 0.0, 1.0)
	var wood := _tint.darkened(0.6)
	var band := _tint
	# Glow behind the chest, in square steps.
	for i in 4:
		var side := 190.0 - i * 30.0
		_block(-side, -60 - side * 0.6, side * 2.0, side * 1.2, Color(_tint, 0.025 + 0.012 * _grade))
	_block(-150, 0, 300, 12, Color(0, 0, 0, 0.45))
	if lid > 0.0:
		var strength := lid * (0.16 + 0.05 * _grade)
		var wide := 1.0 + 0.04 * sin(open_time * 5.0)
		for i in 3:
			var top := (210.0 - i * 55.0) * wide
			var foot := 108.0 - i * 26.0
			_art.draw_colored_polygon(PackedVector2Array([CHEST_AT + Vector2(-foot, -120), CHEST_AT + Vector2(-top, -455),
				CHEST_AT + Vector2(top, -455), CHEST_AT + Vector2(foot, -120)]), Color(_tint.lightened(0.3), strength * 0.6))
	if lid >= 0.5:
		_draw_open_lid(lid, wood, band)
	else:
		_draw_closed_lid(-lid * 70.0, wood, band)
	if lid > 0.0:
		_block(-108, -132, 216, 16, Color(_tint.lightened(0.6), lid))
		for i in 11:
			_block(-100 + i * 18, -130 - (i * 7) % 3 * 5, 14, 12, UiKit.COIN_COLOR if i % 2 == 0 else UiKit.TRIM_LIGHT)
	_draw_body(wood, band)
	if opened:
		_draw_particles(open_time)


func _draw_body(wood: Color, band: Color) -> void:
	_block(-126, -126, 252, 132, UiKit.OUTLINE)
	_block(-120, -120, 240, 120, wood)
	for i in range(1, 5):
		_block(-120, -120 + i * 24, 240, 4, wood.darkened(0.35))
		_block(-120, -116 + i * 24, 240, 4, wood.lightened(0.12))
	for x: float in [-120.0, -66.0, 48.0, 102.0]:
		_block(x, -120, 18, 120, band.darkened(0.25))
		_block(x, -120, 6, 120, band)
		for y: float in [-102.0, -18.0]:
			_block(x + 6, y, 6, 6, UiKit.INK)
	_block(-120, -120, 240, 12, band)
	_block(-120, -12, 240, 12, band.darkened(0.35))
	_block(-24, -114, 48, 48, UiKit.OUTLINE)
	_block(-18, -108, 36, 36, band.lightened(0.25))
	_block(-6, -100, 12, 12, UiKit.OUTLINE)
	_block(-3, -90, 6, 12, UiKit.OUTLINE)


func _draw_closed_lid(lift: float, wood: Color, band: Color) -> void:
	var halves: Array[float] = [126.0, 126.0, 120.0, 108.0, 90.0]
	for i in halves.size():
		_block(-halves[i] - 6, -138 - i * 12 + lift - 6, halves[i] * 2.0 + 12, 24, UiKit.OUTLINE)
	for i in halves.size():
		var y := -138.0 - i * 12 + lift
		var half := halves[i]
		_block(-half, y, half * 2.0, 12, wood.lightened(0.05 * i))
		for x: float in [-66.0, 48.0]:
			_block(x, y, 18, 12, band.darkened(0.25))
			_block(x, y, 6, 12, band)
		_block(-half, y, 12, 12, band.darkened(0.25))
		_block(half - 12, y, 12, 12, band.darkened(0.25))
	_block(-126, -132 + lift, 252, 12, band)
	_block(-90, -186 + lift, 180, 6, band.lightened(0.2))


## The lid tipped back: you look at its inside.
func _draw_open_lid(open: float, wood: Color, band: Color) -> void:
	var height := 84.0 * open
	var y := -144.0 - height
	_block(-132, y - 6, 264, height + 30, UiKit.OUTLINE)
	_block(-126, y, 252, height + 18, band.darkened(0.25))
	_block(-114, y + 12, 228, maxf(height - 6, 6), wood.darkened(0.35))
	_block(-126, y, 252, 6, band.lightened(0.2))
	for x: float in [-66.0, 48.0]:
		_block(x, y + 12, 18, maxf(height - 6, 6), band.darkened(0.45))


func _draw_particles(t: float) -> void:
	const GRAVITY := 620.0
	var mouth := CHEST_AT + Vector2(0, -128)
	for p in _particles:
		var age: float = t - LID_TIME * 0.5 - p["delay"]
		if age < 0.0:
			continue
		var v: Vector2 = p["v"]
		var from := mouth + Vector2(p["x"], 0)
		if p["coin"]:
			# Flies out once and stays where it lands.
			var drop: float = CHEST_AT.y + p["floor"] - from.y
			var landing := (-v.y + sqrt(v.y * v.y + 2.0 * GRAVITY * drop)) / GRAVITY
			var flown := minf(age, landing)
			var at := (from + v * flown + Vector2(0, 0.5 * GRAVITY * flown * flown)).snapped(Vector2(2, 2))
			var thin := 1.0 if age >= landing else absf(cos(age * 11.0 + p["x"]))
			var w := maxf(snappedf(16.0 * thin, 2.0), 4.0)
			_art.draw_rect(Rect2(at - Vector2(w / 2.0 + 2, 9), Vector2(w + 4, 16)), UiKit.OUTLINE)
			_art.draw_rect(Rect2(at - Vector2(w / 2.0, 7), Vector2(w, 12)), _tint)
			_art.draw_rect(Rect2(at - Vector2(w / 2.0, 7), Vector2(w, 4)), _tint.lightened(0.5))
		else:
			var life: float = p["life"]
			var local := fmod(age, life)
			var at := (from + v * local + Vector2(0, 0.25 * GRAVITY * local * local)).snapped(Vector2(2, 2))
			var side: float = p["size"]
			_art.draw_rect(Rect2(at, Vector2(side, side)), Color(_tint.lightened(0.35), 1.0 - local / life))
