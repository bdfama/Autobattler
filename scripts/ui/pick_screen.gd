class_name PickScreen
extends Control
## The picks of a run (RunState.next_pick()): your first hero and skill, and recruits. A full
## choice over the map until none is left. A click on a tile ("Pick_<i>") shows it up close with
## "Take"; a recruit or a spell can also be skipped ("SkipPick").
## The shop opens it `closable`: one pick, or "ClosePick" (Esc) to choose later.

## Only when closable: the pick was taken or skipped.
signal finished(message: String)

const TITLES := {&"deck_hero": "Select hero", &"deck_skill": "Select skill", &"deck_spell": "Select spell", &"recruit": "Recruit hero"}
const COLUMN_WIDTH := 372.0
const COLUMN_GAP := 24.0
const TOP := 102.0
const HEIGHT := 530.0
const TILE_ZOOM := 1.5

var closable: bool = false

var _body: Control


## The screen on `host`, null without a pick to make.
static func open_pick(host: Control, p_closable: bool = false) -> PickScreen:
	if RunState.next_pick().is_empty():
		return null
	var screen := PickScreen.new()
	screen.name = "PickScreen"
	screen.closable = p_closable
	host.add_child(screen)
	return screen


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.06, 0.99)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_show()


func take(index: int) -> void:
	var message := RunState.take_pick(index)
	Sfx.play("card")
	if closable:
		_done(message)
	elif LevelUpPicker.open_if_pending(self, _show) == null:
		_show()


func skip() -> void:
	if not RunState.skip_pick():
		return
	if closable:
		_done("")
	else:
		_show()


func _done(message: String) -> void:
	queue_free()
	finished.emit(message)


func _unhandled_input(event: InputEvent) -> void:
	if closable and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _show() -> void:
	if _body != null:
		remove_child(_body)
		_body.queue_free()
		_body = null
	var pick := RunState.next_pick()
	if pick.is_empty():
		queue_free()
		return
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var title := UiKit.title(TITLES[pick["kind"]])
	title.name = "Title"
	title.position = Vector2(0, 16)
	title.size = Vector2(1280, 46)
	_body.add_child(title)
	_add_why(pick)
	var options: Array = pick["options"]
	var x := (1280.0 - options.size() * COLUMN_WIDTH - (options.size() - 1) * COLUMN_GAP) / 2.0
	var first: OfferTile
	for i in options.size():
		var tile := _add_column(i, options[i], Vector2(x + i * (COLUMN_WIDTH + COLUMN_GAP), TOP))
		if i == 0:
			first = tile
	var foot := HBoxContainer.new()
	foot.position = Vector2(0, 648)
	foot.size = Vector2(1280, 50)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(foot)
	foot.add_child(TeamScreen.deck_button(self))
	if pick["kind"] in [&"recruit", &"deck_spell"]:
		var skip_button := UiKit.button("Skip", skip, 140)
		skip_button.name = "SkipPick"
		foot.add_child(skip_button)
	if closable:
		var shut := UiKit.button("Close", queue_free, 140)
		shut.name = "ClosePick"
		shut.tooltip_text = "Back to the shop. The pick stays."
		foot.add_child(shut)
	_focus.call_deferred(first) # So Enter does not press a button of the map.


## Why you get to choose, under the title, and how many choices wait.
func _add_why(pick: Dictionary) -> void:
	var waiting := RunState.pending_picks.size()
	if waiting > 1:
		var count := UiKit.label("Choice 1 of %d" % waiting, 17, UiKit.MUTED)
		count.name = "Count"
		count.position = Vector2(860, 30)
		count.size = Vector2(380, 24)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_body.add_child(count)
	var reason := why_text(pick)
	if reason == "":
		return
	var line := HBoxContainer.new()
	line.position = Vector2(0, 66)
	line.size = Vector2(1280, 28)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 18)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(line)
	var words := UiKit.label(reason, 20, UiKit.GOLD)
	words.name = "Why"
	line.add_child(words)
	if pick.get("why") == &"fallen" and RunState.places_heroes():
		var back := UiKit.label("You can buy %s back in the shop after a fight." % pick.get("fallen", "them"), 17, UiKit.MUTED)
		back.name = "BuyBack"
		line.add_child(back)


## With a full roster a hero pick levels up one of yours.
static func _hero_words(pick: Dictionary) -> String:
	var options: Array = pick["options"]
	var full: bool = not options.is_empty() and RunState.find_instance(options[0]) != null
	return "your team is full, so a hero levels up" if full else "a new hero joins"


## "" for a pick from an old save.
static func why_text(pick: Dictionary) -> String:
	match pick.get("why", &""):
		&"start":
			if pick["kind"] != &"deck_hero":
				return "Your first skill: it goes in a hero's slot"
			var left := RunState.pending_picks.filter(func(p: Dictionary) -> bool:
				return p["kind"] == &"deck_hero" and p.get("why") == &"start").size()
			return "Pick your second hero" if RunState.places_heroes() and left == 1 and not RunState.heroes().is_empty() else "Pick your first hero"
		&"places":
			if pick["kind"] == &"deck_spell":
				return "An extra spell for your deck"
			return "A new slot, and %s" % _hero_words(pick)
		&"boss":
			if pick["kind"] == &"deck_spell":
				return "World %d cleared: an extra spell, and room to merge one more" % pick.get("world", 1)
			return "World %d cleared: a new slot, and %s" % [pick.get("world", 1), _hero_words(pick)]
		&"fallen":
			return "%s fell: choose who takes the place" % pick.get("fallen", "A hero")
		&"elite":
			return "Epic defeated: a hero wants to join you"
		&"campfire":
			return "Around the campfire: a hero wants to join you"
	return ""


func _focus(tile: OfferTile) -> void:
	if is_instance_valid(tile) and tile.is_inside_tree():
		tile.grab_focus(true)


func _add_column(index: int, card: CardData, at: Vector2) -> OfferTile:
	var level := RunState.pick_level(card)
	var origin: CardInstance.Origin = RunState.offered_origin(card) if card.kind == CardData.Kind.HERO \
		else CardInstance.Origin.NONE
	var info := OfferPopup.card_info(card, level, origin)
	var column := Panel.new()
	column.name = "Pick_%d" % index
	column.position = at
	column.size = Vector2(COLUMN_WIDTH, HEIGHT)
	column.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL, UiKit.TRIM, 2))
	_body.add_child(column)
	var open := func() -> void: OfferPopup.open_reward(self, OfferPopup.card_info(card, level, origin), take.bind(index))

	var holder := Control.new() # The tile lifts itself; this makes it large.
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.scale = Vector2.ONE * TILE_ZOOM
	holder.position = Vector2((COLUMN_WIDTH - OfferTile.SIDE * TILE_ZOOM) / 2.0, 18)
	column.add_child(holder)
	var tile := OfferTile.for_card(card, level, origin)
	tile.name = "Tile"
	tile.pressed.connect(open)
	holder.add_child(tile)

	var title := UiKit.heading(card.display_name, 22, UiKit.INK)
	title.name = "Name"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	UiKit.fit_label(title, COLUMN_WIDTH - 24, 15)
	title.position = Vector2(12, 224)
	title.size = Vector2(COLUMN_WIDTH - 24, 28)
	var note: PackedStringArray = [info["kind"]]
	if level > 1:
		note.append(("Level up to %d" if RunState.find_instance(card) != null else "Level %d") % level)
	var kind := UiKit.label(" · ".join(note), 16, UiKit.BETTER if level > 1 else UiKit.MUTED)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kind.position = Vector2(12, 252)
	kind.size = Vector2(COLUMN_WIDTH - 24, 22)
	column.add_child(kind)

	var scroll := ScrollContainer.new()
	scroll.name = "Text"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.position = Vector2(16, 282)
	scroll.size = Vector2(COLUMN_WIDTH - 32, HEIGHT - 292)
	column.add_child(scroll)
	var blocks := VBoxContainer.new()
	blocks.add_theme_constant_override("separation", 8)
	scroll.add_child(blocks)
	var width := COLUMN_WIDTH - 44
	for block: Array in info["blocks"]:
		if block[2]: # Flavor and fusions are in the close-up.
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		blocks.add_child(box)
		if block[0] != "":
			box.add_child(UiKit.heading(block[0], 16, UiKit.GOLD))
		var words := RulesText.create(block[1], info["element"], int(width), 15, UiKit.INK)
		words.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(words)
		words.size.x = width
	return tile
