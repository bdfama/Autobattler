class_name TeamScreen
extends Control
## Everything you own, on the map: the tabs Heroes (HeroesTab), Deck, Relics and Elements
## (ElementsView). Q and E or a click switch tabs, Esc closes. A tab is built when shown.

enum Tab { HEROES, DECK, RELICS, ELEMENTS }

const DIR := "res://art/ui/team/"
const NAMES: Array[String] = ["Heroes", "Deck", "Relics", "Elements"]
const CURSE_TINT := Color("d060d0") ## Frame of curses.
const CLOSE_AT := Vector2(1120, 652)
const CONTENT := Rect2(40, 84, 1200, 556) ## Deck and relics scroll in here.

var tab: Tab = Tab.HEROES
## The Heroes tab while it is shown.
var heroes_tab: HeroesTab
var _body: Control
var _tabs: Array[Button] = []
var _base_children := 0 ## More children than this: a popup is open.


static func open(parent: Control, p_tab: Tab = Tab.HEROES) -> TeamScreen:
	var screen := TeamScreen.new()
	screen.name = "TeamScreen"
	screen.tab = p_tab
	parent.add_child(screen)
	return screen


## Opens your deck over `host`, for screens where you choose something.
static func deck_button(host: Control) -> Button:
	var button := UiKit.button("View deck", func() -> void: open(host, Tab.DECK), 140)
	button.name = "ViewDeck"
	button.tooltip_text = "Look at your cards, heroes and relics before you choose"
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button


## A nine-patch from art/ui/team or the shop, drawn at `factor` times its pixels.
static func frame(file: String, area: Vector2, margin: int, factor: int) -> NinePatchRect:
	var rect := NinePatchRect.new()
	rect.name = "Frame"
	rect.texture = load(DIR + file + ".png")
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		rect.set_patch_margin(side, margin)
	rect.scale = Vector2.ONE * factor
	rect.size = area / factor
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A tab named "Tab_<name>" in the title font; place and color it with style_tab(). Shared with
## VictoryPanel.
static func tab_button(text: String) -> Button:
	var b := Button.new()
	b.name = "Tab_%s" % text
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiKit.title_font())
	b.add_theme_font_size_override("font_size", 28)
	return b


## Puts a tab at `x`, standing on the rule or window edge at `rule_y`; the chosen one is taller.
static func style_tab(b: Button, x: float, rule_y: float, on: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2f2418") if on else Color("171412")
	style.border_color = Color("f0cf8e") if on else Color("5d4a31")
	style.set_border_width_all(3)
	style.border_width_bottom = 0
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, style)
	for state: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color("fff0cc") if on else Color("b6a27c"))
	b.add_theme_color_override("font_hover_color", Color("fff0cc"))
	b.position = Vector2(x, rule_y - (60.0 if on else 50.0))
	b.size = Vector2(220, 63 if on else 50)


## The player's own figure in `rect`, in whole pixels: all of it, or only the upper part.
## Null when the class has none.
static func player_picture(rect: Rect2, bust: bool) -> TextureRect:
	var figure: Texture2D = RunState.player_class.figure if RunState.player_class != null else null
	if figure == null:
		return null
	var part := AtlasTexture.new()
	part.atlas = figure
	part.region = figure.get_image().get_used_rect()
	if bust:
		part.region.size.y = minf(part.region.size.x, part.region.size.y)
		var upper := figure.get_image().get_region(part.region).get_used_rect() # Without the air beside it.
		part.region = Rect2(part.region.position + Vector2(upper.position), upper.size)
	var factor := maxf(floorf(minf(rect.size.x / part.region.size.x, rect.size.y / part.region.size.y)), 1.0)
	var drawn := part.region.size * factor
	return picture(part, Rect2((rect.position + (rect.size - drawn) / 2.0).round(), drawn), false)


## `cover` fills the rect (portraits, smooth), else the whole picture shows (pixel icons).
static func picture(texture: Texture2D, rect: Rect2, cover: bool) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if cover else CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = rect.position
	art.size = rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


static func add_book(parent: Control) -> void:
	var book := picture(load(DIR + "book.png"), Rect2(0, 0, 1280, 720), true)
	book.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(book)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_book(self)
	var rule := ColorRect.new()
	rule.color = UiKit.TRIM
	rule.position = Vector2(40, 64)
	rule.size = Vector2(1200, 3)
	add_child(rule)
	for i in NAMES.size():
		var b := tab_button(NAMES[i])
		b.pressed.connect(show_tab.bind(i))
		add_child(b)
		_tabs.append(b)
	for key: Array in [["Q", -1, 130.0, "PrevTab"], ["E", 1, 1114.0, "NextTab"]]:
		var b := UiKit.button(key[0], turn.bind(key[1]), 36)
		b.name = key[3]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(36, 36)
		b.position = Vector2(key[2], 18)
		add_child(b)
	_body = Control.new()
	_body.name = "Body"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var close := UiKit.button("Close", queue_free, 120)
	close.name = "Close"
	close.position = CLOSE_AT
	add_child(close)
	var recipes := RecipeBookButton.new()
	recipes.host = self
	recipes.position = Vector2(40, CLOSE_AT.y)
	recipes.custom_minimum_size = Vector2(120, 44)
	add_child(recipes)
	_base_children = get_child_count()
	show_tab(tab)


func turn(way: int) -> void:
	show_tab(wrapi(tab + way, 0, NAMES.size()) as Tab)


func show_tab(which: Tab) -> void:
	tab = which
	heroes_tab = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for i in _tabs.size():
		style_tab(_tabs[i], 190.0 + i * 228.0, 64.0, i == tab)
	match tab:
		Tab.HEROES:
			heroes_tab = HeroesTab.new()
			heroes_tab.placing = false
			heroes_tab.popup_host = self
			_body.add_child(heroes_tab)
		Tab.DECK:
			_build_deck()
		Tab.RELICS:
			_build_relics()
		Tab.ELEMENTS:
			var view := ElementsView.new()
			view.name = "Elements"
			_body.add_child(view)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if get_child_count() > _base_children:
		return # A popup is open; it has the keys.
	if event.is_action_pressed("ui_cancel"):
		queue_free()
	elif get_viewport().gui_get_focus_owner() is LineEdit:
		return # Typing in the search field.
	elif key != null and key.pressed and not key.echo and key.keycode in [KEY_Q, KEY_E]:
		if heroes_tab != null:
			heroes_tab.put_down()
		turn(-1 if key.keycode == KEY_Q else 1)
	else:
		return
	get_viewport().set_input_as_handled()


## The scrolling column of the Deck and Relics tabs.
func _scroll_column() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.position = CONTENT.position
	scroll.size = CONTENT.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)
	return column


## A heading and a centered grid under it.
func _section(column: Control, title_text: String, columns: int, spacing: Vector2) -> GridContainer:
	if title_text != "":
		var heading := UiKit.title(title_text)
		heading.add_theme_font_size_override("font_size", 32)
		column.add_child(heading)
	var margin := MarginContainer.new() # Room for the lift and the badges.
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(margin)
	var grid := GridContainer.new()
	grid.name = "Grid%s" % title_text
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", int(spacing.x))
	grid.add_theme_constant_override("v_separation", int(spacing.y))
	margin.add_child(grid)
	return grid


## A plain white frame in a color of its own, so it can't be read as a rarity.
func _tint(tile: OfferTile, color: Color) -> void:
	var rim := tile.get_node("Frame") as NinePatchRect
	rim.texture = load(OfferTile.DIR + "frame_common.png")
	rim.modulate = color


## A badge in a corner of a tile.
func _badge(tile: Control, text: String, at: Vector2, color: Color) -> void:
	var back := PanelContainer.new()
	back.name = "Badge"
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = UiKit.TRIM_LIGHT
	style.set_border_width_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	back.add_theme_stylebox_override("panel", style)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiKit.heading(text, 16, UiKit.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(label)
	back.position = at
	tile.add_child(back)


func _tile(info: Dictionary) -> OfferTile:
	var tile := OfferTile.new().setup(info["picture"], false, info["rarity"])
	if info["picture"] == null and info.has("card"):
		tile.stand_in(PieceIcon.make_picture(info["card"], 88))
	if info["rarity"] >= 0:
		var gem := UiKit.rarity_gem(info["rarity"], 16)
		gem.position = Vector2(2, 2)
		tile.add_child(gem)
	tile.tooltip_text = info["title"]
	tile.pressed.connect(func() -> void: add_child(OfferPopup.new().setup(info)))
	return tile


## Cards that are really equal share a tile.
static func _stack_key(card: CardInstance) -> Array:
	return [card.data.id, card.level, card.perks.map(func(p: PerkData) -> StringName: return p.id),
		card.part.id if card.part != null else &"", card.part_level, card.locked, RunState.holder_of(card)]


static func stacks(cards: Array) -> Array:
	var groups: Array = []
	var at: Dictionary = {}
	for card: CardInstance in cards:
		var key := _stack_key(card)
		if at.has(key):
			groups[at[key]].append(card)
		else:
			at[key] = groups.size()
			groups.append([card])
	return groups


func _build_deck() -> void:
	var column := _scroll_column()
	var full := not RunState.has_spell_merge_room()
	if RunState.player_class != null and RunState.player_class.merges_spells:
		var room := UiKit.label(SpellMergePicker.room_text() + (". " + RunState.NO_SPELL_ROOM if full else ""), 16,
			UiKit.WORSE if full else UiKit.GOLD)
		room.name = "MergeRoom"
		room.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(room)
	if SpellMergePicker.possible():
		var left := RunState.merges_left
		var merge := UiKit.primary_button("Merge spells (%d left)" % left, func() -> void:
			SpellMergePicker.open(self, func(_kept: CardInstance, _gone: CardInstance) -> void: show_tab(Tab.DECK)), 240)
		merge.disabled = left == 0 or full
		merge.name = "MergeSpells"
		merge.tooltip_text = "Two spells become one much stronger spell that does the work of both.\nYour own cards can't merge. You get one merge after each fight." if left > 0 \
			else "You can merge again after the next fight."
		if full:
			merge.tooltip_text = RunState.NO_SPELL_ROOM
		merge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(merge)
	var search := DeckShare.search_field("", 320, func(text: String) -> void: _search(column, text))
	search.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(search)
	var cards: Array = RunState.draw_pile()
	var gear: Array = RunState.deck.filter(func(c: CardInstance) -> bool: return c.data.is_gear())
	for section: Array in [["", cards], ["Extra cards from your skills", RunState.granted_cards(false)], ["Skills", gear]]:
		if section[1].is_empty():
			continue
		var grid := _section(column, section[0], 6, Vector2(56, 14))
		for group: Array in stacks(section[1]):
			var entry := _card_entry(group)
			entry.set_meta("card", group[0])
			grid.add_child(entry)
	if not RunState.items_off.is_empty(): # Eternal.
		var grid := _section(column, RelicBar.OFF_WORDS, 6, Vector2(56, 14))
		for item: CardInstance in RunState.items_off:
			var entry := _card_entry([item])
			entry.set_meta("card", item)
			entry.modulate = RelicBar.OFF_DIM
			(entry.get_child(0) as Control).tooltip_text += "\n" + RelicBar.OFF_WORDS
			grid.add_child(entry)


## Hides the cards without the words; a section without any left loses its heading too.
func _search(column: Control, text: String) -> void:
	var heading: Control = null
	for child: Control in column.get_children():
		if not child is MarginContainer:
			heading = child
			continue
		var left := 0
		for entry: Control in child.get_child(0).get_children():
			var card: CardInstance = entry.get_meta("card")
			entry.visible = DeckShare.matches(card.data, text, card.level)
			left += int(entry.visible)
		if heading is Label:
			heading.visible = left > 0


func _card_entry(group: Array) -> Control:
	var card: CardInstance = group[0]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var tile := _tile(OfferPopup.instance_info(card))
	tile.name = "Card_%d" % card.uid
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if card.data.kind == CardData.Kind.CURSE:
		_tint(tile, CURSE_TINT)
	if group.size() > 1:
		_badge(tile, "×%d" % group.size(), Vector2(4, 100), UiKit.DEEP_TEAL)
	if RunState.found_cards.has(card.data):
		var lock := UiKit.lock_mark()
		lock.name = "Lock"
		lock.position = Vector2(OfferTile.SIDE - 20, 6)
		tile.add_child(lock)
		tile.tooltip_text += "\nSurvive this world to unlock it for your deck."
	box.add_child(tile)
	var name_label := UiKit.label(card.get_display_name(), 17, UiKit.INK)
	UiKit.fit_label(name_label, 150, 13)
	name_label.custom_minimum_size = Vector2(150, 0)
	name_label.clip_text = true
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	return box


## Relics, then blessings and curses.
func _build_relics() -> void:
	var column := _scroll_column()
	if RunState.relics.is_empty() and RunState.relics_off.is_empty() and RunState.blessings.is_empty() \
			and RunState.afflictions.is_empty():
		var empty := UiKit.label("No relics yet", 20, UiKit.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(empty)
		return
	if not RunState.relics.is_empty():
		var grid := _section(column, "Relics", 7, Vector2(30, 18))
		for relic in RunState.relics:
			var info := OfferPopup.relic_info(relic)
			info["price"] = -1
			var max_stacks := UiKit.max_stacks(relic)
			if max_stacks > 0:
				var count := int(RunState.relic_stacks.get(relic.id, 0))
				info["strip"] = [["", "%d/%d" % [count, max_stacks], "Stacks"]]
			var tile := _relic_tile(grid, relic, info)
			if max_stacks > 0:
				_badge(tile, str(int(RunState.relic_stacks.get(relic.id, 0))), Vector2(98, 100), UiKit.DEEP_TEAL)
	if not RunState.relics_off.is_empty(): # Eternal.
		var grid := _section(column, RelicBar.OFF_WORDS, 7, Vector2(30, 18))
		for relic in RunState.relics_off:
			var info := OfferPopup.relic_info(relic)
			info.merge({"price": -1, "strip": [["", "Off", RelicBar.OFF_WORDS]]}, true)
			var tile := _relic_tile(grid, relic, info)
			tile.modulate = RelicBar.OFF_DIM
			tile.tooltip_text += "\n" + RelicBar.OFF_WORDS
	var row := HBoxContainer.new() # Blessings and curses side by side, in their own colors.
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 72)
	column.add_child(row)
	if not RunState.blessings.is_empty():
		var part := VBoxContainer.new()
		row.add_child(part)
		var grid := _section(part, "Blessings", 3, Vector2(30, 18))
		for blessing in RunState.blessings:
			var info := OfferPopup.relic_info(blessing["relic"])
			info.merge({"price": -1, "rarity": -1, "kind": "Blessing",
				"strip": [["", "%d fights left" % blessing["fights"], "Then it ends"]]}, true)
			var tile := _relic_tile(grid, blessing["relic"], info)
			_tint(tile, Color("7dffc8"))
			_badge(tile, str(blessing["fights"]), Vector2(98, 100), Color("2f7a5c"))
			tile.tooltip_text += "\n%d fights left" % blessing["fights"]
	if not RunState.afflictions.is_empty():
		var part := VBoxContainer.new()
		row.add_child(part)
		var grid := _section(part, "Curses", 3, Vector2(30, 18))
		(part.get_child(0) as Label).add_theme_color_override("font_color", UiKit.CURSE_TEXT)
		for affliction in RunState.afflictions:
			var info := OfferPopup.relic_info(affliction)
			info.merge({"price": -1, "rarity": -1, "kind": "Curse",
				"strip": [["curse", "Curse", "Cleanse it in the shop"]]}, true)
			_tint(_relic_tile(grid, affliction, info), CURSE_TINT)


func _relic_tile(grid: GridContainer, relic: RelicData, info: Dictionary) -> OfferTile:
	var tile := OfferTile.new().setup(relic.art, false, info["rarity"])
	tile.name = "Tile_%s" % relic.id
	if relic.art == null and info["kind"] != "Curse":
		var letter := UiKit.relic_icon(relic, 72)
		letter.size = Vector2(72, 72)
		tile.stand_in(letter)
	elif relic.art == null:
		var mark := UiKit.icon("curse", 44)
		mark.size = Vector2(44, 44)
		tile.stand_in(mark)
	if info["rarity"] >= 0:
		var gem := UiKit.rarity_gem(info["rarity"], 16)
		gem.position = Vector2(2, 2)
		tile.add_child(gem)
	tile.tooltip_text = relic.display_name
	tile.pressed.connect(func() -> void: add_child(OfferPopup.new().setup(info)))
	grid.add_child(tile)
	return tile
