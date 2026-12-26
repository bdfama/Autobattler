class_name PickScreen
extends Control
## The picks of a run (RunState.next_pick()): the start relic, your first hero and skill, and
## recruits. A full choice over the map until none is left. A click on a tile ("Pick_<i>") shows
## it up close with "Take"; a recruit or a spell can also be skipped ("SkipPick").

const TITLES := {&"relic": "Choose your starting relic", &"deck_hero": "Select hero", &"deck_skill": "Select skill", &"deck_spell": "Select spell", &"recruit": "Recruit hero"}
const COLUMN_WIDTH := 372.0
const COLUMN_GAP := 24.0
const TOP := 102.0
const HEIGHT := 530.0
const TILE_ZOOM := 1.5
## The start relic is the first thing of a run: taller tiles, with room for its two cards.
const RELIC_TOP := 98.0
const RELIC_HEIGHT := 562.0
const RELIC_TEXT_AT := 216.0
const RELIC_CARDS_AT := 310.0 ## "Comes with:" and below it the cards.
const RELIC_LINE := "You keep it for this whole run."

var _body: Control


## The screen on `host`, null without a pick to make.
static func open_pick(host: Control) -> PickScreen:
	if RunState.next_pick().is_empty():
		return null
	var screen := PickScreen.new()
	screen.name = "PickScreen"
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
	RunState.take_pick(index)
	Sfx.play("card")
	if LevelUpPicker.open_if_pending(self, _show) == null:
		_show()


## Three other start relics. Not while a close-up is up: it belongs to a relic of now.
func reroll() -> void:
	if get_children().any(func(c: Node) -> bool: return c is OfferPopup and not c.is_queued_for_deletion()):
		return
	if RunState.reroll_start_relics():
		Sfx.play("card")
		_show()


func _reroll_button() -> Button:
	var left := RunState.start_relic_rerolls_left()
	var button := UiKit.button("Reroll (%d left)" % left if left > 0 else "No rerolls left", reroll, 200)
	button.name = "RerollRelics"
	button.disabled = left <= 0
	button.tooltip_text = "Free: three other relics"
	return button


func skip() -> void:
	if RunState.skip_pick():
		_show()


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
		var at_x := x + i * (COLUMN_WIDTH + COLUMN_GAP)
		var tile := _add_relic_column(i, options[i], Vector2(at_x, RELIC_TOP)) if pick["kind"] == &"relic" \
			else _add_column(i, options[i], Vector2(at_x, TOP))
		if i == 0:
			first = tile
	var foot := HBoxContainer.new()
	foot.position = Vector2(0, 664 if pick["kind"] == &"relic" else 648)
	foot.size = Vector2(1280, 50)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(foot)
	foot.add_child(TeamScreen.deck_button(self))
	if pick["kind"] == &"relic" and not RunState.tutorial.on:
		foot.add_child(_reroll_button())
	if pick["kind"] in [&"recruit", &"deck_spell"]:
		var skip_button := UiKit.button("Skip", skip, 140)
		skip_button.name = "SkipPick"
		foot.add_child(skip_button)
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
	if pick["kind"] == &"relic":
		return RELIC_LINE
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
		&"fallen":
			return "%s fell: choose who takes the place" % pick.get("fallen", "A hero")
		&"elite":
			return "Epic defeated: a hero wants to join you"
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


## A start relic: its picture, name, rarity, element and full text, and the cards an element relic
## brings. The whole tile opens the close-up.
func _add_relic_column(index: int, relic: RelicData, at: Vector2) -> OfferTile:
	var rarity := UiKit.rarity_color(relic.rarity)
	var column := Button.new()
	column.name = "Pick_%d" % index
	column.position = at
	column.size = Vector2(COLUMN_WIDTH, RELIC_HEIGHT)
	column.focus_mode = Control.FOCUS_NONE
	var fill := UiKit.RELIC_COLOR.darkened(0.72)
	for state: String in ["normal", "pressed", "disabled"]:
		column.add_theme_stylebox_override(state, UiKit.panel_style(fill, rarity, 3))
	column.add_theme_stylebox_override("hover", UiKit.panel_style(fill.lightened(0.07), rarity.lightened(0.25), 4))
	_body.add_child(column)
	var open := func() -> void: OfferPopup.open_reward(self, OfferPopup.relic_info(relic), take.bind(index))
	column.pressed.connect(open)

	var tile := OfferTile.for_relic(relic)
	tile.name = "Tile"
	tile.pressed.connect(open)
	tile.position = Vector2((COLUMN_WIDTH - OfferTile.SIDE) / 2.0, 14)
	column.add_child(tile)

	var title := UiKit.heading(relic.display_name, 26, UiKit.INK)
	title.name = "Name"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)
	UiKit.fit_label(title, COLUMN_WIDTH - 24, 18)
	title.position = Vector2(12, 150)
	title.size = Vector2(COLUMN_WIDTH - 24, 32)

	var tags := HBoxContainer.new()
	tags.name = "Tags"
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", 18)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.position = Vector2(0, 184)
	tags.size = Vector2(COLUMN_WIDTH, 24)
	column.add_child(tags)
	tags.add_child(UiKit.rarity_tag(relic.rarity, 16, 16))
	var cards := RunState.start_relic_cards(relic)
	if relic.element != CardData.Element.NEUTRAL:
		var chip := HBoxContainer.new()
		chip.name = "Element"
		chip.add_theme_constant_override("separation", 5)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(MultView.element_icon(relic.element, 20))
		var word := UiKit.heading(CardData.element_name(relic.element), 16, UiKit.element_color(relic.element).lightened(0.35))
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(word)
		tags.add_child(chip)

	var scroll := ScrollContainer.new()
	scroll.name = "Text"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.position = Vector2(18, RELIC_TEXT_AT)
	var bottom := RELIC_CARDS_AT - 4.0 if not cards.is_empty() else RELIC_HEIGHT - 14.0
	scroll.size = Vector2(COLUMN_WIDTH - 36, bottom - RELIC_TEXT_AT)
	column.add_child(scroll)
	var width := int(COLUMN_WIDTH - 48)
	var words := RulesText.create(relic.build_description(), relic.element, width, 17, UiKit.INK, true)
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	words.custom_minimum_size.x = width
	scroll.add_child(words)

	if cards.is_empty():
		return tile
	var head := UiKit.heading("Comes with:", 16, UiKit.GOLD)
	head.name = "ComesWith"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(0, RELIC_CARDS_AT)
	head.size = Vector2(COLUMN_WIDTH, 22)
	column.add_child(head)
	var gap := 12.0
	var left := (COLUMN_WIDTH - cards.size() * CardView.COMPACT_SIZE.x - (cards.size() - 1) * gap) / 2.0
	for i in cards.size():
		var view := CardView.new().setup(cards[i], 1, true, true)
		view.name = "Card_%d" % i
		view.position = Vector2(left + i * (CardView.COMPACT_SIZE.x + gap), RELIC_CARDS_AT + 23)
		view.size = CardView.COMPACT_SIZE
		view.pressed.connect(open)
		column.add_child(view)
	return tile
