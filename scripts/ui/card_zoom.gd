class_name CardZoom
extends CanvasLayer
## Right click on a card: the card large in the middle over a dimmed screen, beside it what the
## card does not say. Heroes, items and skills have no frame: their big picture, for a hero all
## combat stats beside it. A click, right click or Esc closes it and reaches nothing else. A
## running fight stands still meanwhile. Open it with `open_face` (CardFace info, e.g. from
## FightCards) or `open_view` (a CardView).

## Above card readouts, below the pause menu.
const LAYER := 92
const CARD_WIDTH := 380.0
## Smallest rules text on the card.
const CARD_TEXT := 20
const PANEL_WIDTH := 340.0
const PICTURE := 340.0
const STATS_WIDTH := 250.0
const HERO_TEXT_WIDTH := 440.0
const BIGGEST_TEXT := 20
const SMALLEST_TEXT := 17
const PANEL_HEIGHT := 640.0
const PADDING := 18
const WHEEL_STEP := 40

static var _current: CardZoom

var _anchor: Node
var _root: Control
var _row: HBoxContainer
var _scroll: ScrollContainer
## A press was seen, so the next release closes. The release that opened it does not.
var _pressed: bool = false
var _froze: bool = false


static func is_open() -> bool:
	return is_instance_valid(_current)


static func current() -> CardZoom:
	return _current if is_open() else null


## The right press that opens it: not while something is dragged with the left button.
static func wants(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT \
		and click.button_mask & MOUSE_BUTTON_MASK_LEFT == 0


## A card with a frame. `info` is what CardFace takes; optional keys for the panel: "card"
## (CardInstance), "kind", "turns", "caster", "shape" (CardData.AimShape).
## `anchor` is a node that lives as long as the card is on screen.
static func open_face(anchor: Node, info: Dictionary) -> CardZoom:
	if is_open() or anchor.get_viewport().gui_is_dragging():
		return null
	var zoom := CardZoom.new()
	zoom._open(anchor)
	var card: CardInstance = info.get("card")
	if card != null and card.data.is_merged_spell(): # Its front only says that it casts both.
		info = info.duplicate()
		info["text"] = card.data.build_description(card.effect_level())
	zoom._build_card(info)
	return zoom


## A hero, item or skill as a big picture with its numbers.
static func open_piece(anchor: Node, card: CardInstance) -> CardZoom:
	if is_open() or anchor.get_viewport().gui_is_dragging():
		return null
	var zoom := CardZoom.new()
	zoom._open(anchor)
	zoom._build_piece(card)
	return zoom


static func open_view(view: CardView) -> CardZoom:
	var card := view.instance
	if card == null:
		card = CardInstance.new(view.card_data, view.level)
	if view.card_data.is_combat_card():
		var info := view._face_info()
		info["card"] = card
		return open_face(view, info)
	if is_open() or view.get_viewport().gui_is_dragging():
		return null
	var zoom := CardZoom.new()
	zoom._open(view)
	zoom._build_piece(card)
	return zoom


func _open(anchor: Node) -> void:
	_current = self
	_anchor = anchor
	name = "CardZoom"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(CardReadout._instance):
		CardReadout._instance._panel.visible = false
		CardReadout._instance.owner_control = null
	var node := anchor
	while node != null:
		var sim: Variant = node.get("sim")
		if sim is BattleSim and not sim.planning and not anchor.get_tree().paused:
			_froze = true
			anchor.get_tree().paused = true
		node = node.get_parent()
	anchor.get_tree().root.add_child(self)
	anchor.tree_exiting.connect(close)

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.04, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 24)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_row)


func close() -> void:
	if _current != self:
		return
	_current = null
	if _anchor.tree_exiting.is_connected(close):
		_anchor.tree_exiting.disconnect(close)
	_unfreeze()
	_root.visible = false
	queue_free()


func _unfreeze() -> void:
	if _froze and is_inside_tree():
		get_tree().paused = false
	_froze = false


func _exit_tree() -> void:
	_unfreeze()


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null:
		get_viewport().set_input_as_handled()
		if click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if click.pressed and _scroll != null:
				_scroll.scroll_vertical += WHEEL_STEP * (1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		elif click.pressed:
			_pressed = true
		elif _pressed:
			close()
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_cancel"):
			close()


# ---------------------------------------------------------------- a framed card

func _build_card(info: Dictionary) -> void:
	var big := info.duplicate()
	big["text_size"] = CARD_TEXT
	var face := CardFace.make(big, CARD_WIDTH)
	face.name = "Face"
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(face)

	var card: CardInstance = info.get("card")
	var box := _panel(PANEL_WIDTH)
	_add_title(box, info.get("title", ""), PANEL_WIDTH)
	var element: CardData.Element = info.get("element", CardData.Element.NEUTRAL)
	var words: PackedStringArray = [info.get("kind", CardData.kind_name(card.data.kind) if card != null else "Card")]
	var rarity: int = info.get("rarity", -1)
	if rarity >= 0:
		words.append(CardData.rarity_name(rarity))
	words.append(CardData.element_name(element))
	_add_line(box, " · ".join(words), UiKit.MUTED, UiKit.rarity_gem(rarity, 16) if rarity >= 0 else null)

	var combo: int = info.get("combo_type", -1)
	if combo >= 0 and (card == null or card.data.has_combo_type()):
		var type := combo as CardData.ComboType
		_add_line(box, CardData.combo_type_name(type), UiKit.GOLD, CardFace.combo_icon(type, 26))
		_add_line(box, CardData.combo_type_text(type), UiKit.INK)
	if info.get("cost", "") != "":
		_add_line(box, "Energy to play: %s" % info["cost"], UiKit.INK, UiKit.icon("mana"))
	var turns: int = info.get("turns", 0)
	if turns > 0:
		_add_line(box, GameRules.ready_every_text(turns), UiKit.INK)
	if info.get("caster", "") != "":
		_add_line(box, "Cast by %s" % info["caster"], UiKit.INK)
	var reach: int = info.get("range", 0)
	if reach > 0:
		_add_line(box, "Cast range: %d" % reach, UiKit.INK, UiKit.icon("range", 16))
	var shape: int = info.get("shape", -1)
	if shape >= 0:
		var symbol := Control.new()
		symbol.custom_minimum_size = Vector2(26, 26)
		symbol.draw.connect(func() -> void:
			AimCircle.draw_symbol(symbol, Rect2(Vector2.ZERO, symbol.size), shape as CardData.AimShape, Color.WHITE))
		_add_line(box, "Shape: %s" % String(CardData.AimShape.keys()[shape]).capitalize(), UiKit.INK, symbol)
	for note: String in info.get("notes", []):
		var words_of := _add_rules(box, note, element, PANEL_WIDTH, 17, UiKit.MUTED if note.begins_with("Asleep") else UiKit.INK)
		RulesText.set_text(words_of, note, element, false, true)
	if card != null:
		if card.perk_text().strip_edges() != "":
			_add_rules(box, card.perk_text().strip_edges(), element, PANEL_WIDTH, BIGGEST_TEXT - 2)
		if card.data.flavor_text != "":
			_add_line(box, card.data.flavor_text, UiKit.MUTED)
	var texts: PackedStringArray = [info.get("text", ""), card.perk_text() if card != null else ""]
	if combo >= 0:
		texts.append(CardData.combo_type_text(combo as CardData.ComboType))
	var terms := TermList.found("\n".join(texts))
	if not terms.is_empty():
		box.add_child(HSeparator.new())
		TermList.append(box, terms, PANEL_WIDTH - PADDING * 2)


# ---------------------------------------------------------------- hero, item or skill

func _build_piece(card: CardInstance) -> void:
	var data := card.data
	var info := OfferPopup.instance_info(card)
	var hero := data.kind == CardData.Kind.HERO and data.unit != null
	_add_picture(card, info)
	var view := CardView.new()
	view.instance = card
	view.card_data = data
	view.level = card.level
	var kind := view._kind_line()
	var rows: Array = view.stat_rows() if hero else []
	view.free()
	var column: VBoxContainer = null
	if hero:
		column = _add_stats(rows)

	var width := HERO_TEXT_WIDTH if hero else PANEL_WIDTH + 80.0
	var box := _panel(width)
	_add_title(box, info["title"], width)
	var words: PackedStringArray = [kind]
	if card.level > 1 or hero:
		words.append("Level %d" % card.level)
	var rarity: int = info["rarity"]
	if rarity >= 0:
		words.append(CardData.rarity_name(rarity))
	if hero and card.part != null:
		words.append("Merged: neutral")
	else:
		words.append(CardData.element_name(data.element))
	_add_line(box, " · ".join(words), UiKit.MUTED, UiKit.rarity_gem(rarity, 16) if rarity >= 0 else null, width)

	var blocks: Array = info["blocks"]
	if hero:
		blocks = []
		var skills := SkillInfo.of_card(card)
		if card.part != null:
			skills.append_array(SkillInfo.of_card(card, true))
		for skill in skills:
			if SkillInfo.is_legendary(skill):
				blocks.append(["LEGENDARY · " + skill["title"], skill["text"], false, SkillInfo.legendary_color()])
			else:
				blocks.append([skill["title"], skill["text"], false])
		blocks.append_array(info["blocks"].filter(func(b: Array) -> bool: return b[0] == "Passive"))
		if card.perk_text().strip_edges() != "":
			blocks.append(["", card.perk_text().strip_edges(), false])
		if data.flavor_text != "":
			blocks.append(["", data.flavor_text, true])
	else:
		for entry: Array in info["strip"]:
			var tip: String = entry[2]
			_add_line(box, tip if entry[0] in ["skill", "slot"] else "%s: %s" % [tip, entry[1]], UiKit.INK,
				UiKit.icon(entry[0]) if entry[0] != "" else null, width)
	var terms := TermList.found("\n".join(blocks.map(func(b: Array) -> String: return b[1])))
	if not terms.is_empty():
		# A hero has room under its stats, anything else under its text.
		if column != null:
			column.add_child(HSeparator.new())
			TermList.append(column, terms, STATS_WIDTH - PADDING * 2, 14)
	_add_blocks(box, blocks, data.element, width)
	if not terms.is_empty() and column == null:
		box.add_child(HSeparator.new())
		TermList.append(box, terms, width - PADDING * 2)


func _add_picture(card: CardInstance, info: Dictionary) -> void:
	var frame := PanelContainer.new()
	frame.name = "Picture"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.element_color(card.data.element), 3))
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(frame)
	var area := Control.new()
	area.custom_minimum_size = Vector2(PICTURE, PICTURE) if card.data.kind == CardData.Kind.HERO else Vector2(300, 300)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.clip_contents = true
	frame.add_child(area)
	var size := area.custom_minimum_size
	area.add_child(TeamScreen.picture(CardFace.back_of(card.data.element), Rect2(Vector2.ZERO, size), true))
	var portrait := PortraitView.create(info.get("portrait"), size, info["origin"], info.get("merged", ""))
	var texture: Texture2D = info["picture"]
	if portrait != null:
		area.add_child(portrait)
	elif texture != null:
		# Whole steps keep pixel art sharp.
		var fit := maxf(1.0, floorf(minf(size.x / texture.get_width(), size.y / texture.get_height()) * 0.85))
		var drawn := texture.get_size() * fit
		if drawn.x > size.x or drawn.y > size.y:
			drawn = size * 0.85
		var picture := TeamScreen.picture(texture, Rect2(((size - drawn) / 2.0).round(), drawn), true)
		area.add_child(picture)
	else:
		var stand_in := PieceIcon.make_picture(card.data, 220)
		stand_in.position = (size - stand_in.size) / 2.0
		area.add_child(stand_in)


## All combat stats of a hero, directly beside the picture.
func _add_stats(rows: Array) -> VBoxContainer:
	var outer := _panel(STATS_WIDTH)
	var box := VBoxContainer.new()
	box.name = "Stats"
	box.add_theme_constant_override("separation", 0)
	outer.add_child(box)
	for row: Array in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		var label: String = row[0]
		if row.size() > 3:
			line.add_child(MultView.element_icon(row[3], 20))
		var title := UiKit.label(label.trim_suffix(":"), 18, UiKit.MUTED)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(title)
		line.add_child(UiKit.label(row[1], 18, row[2]))
		box.add_child(line)
	var apt := UiKit.label("APT = attacks per turn", 15, UiKit.MUTED) # A hover view: no tooltips.
	apt.name = "AptNote"
	outer.add_child(apt)
	return outer


# ---------------------------------------------------------------- parts

func _panel(width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.panel_style(UiKit.BLUE_DARK, UiKit.TRIM, 3)
	style.set_content_margin_all(PADDING)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(panel)
	var box := VBoxContainer.new()
	box.name = "Info"
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


func _add_title(box: VBoxContainer, text: String, width: float) -> void:
	var title := UiKit.heading(text, 26, UiKit.GOLD)
	title.name = "Title"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = width - PADDING * 2
	box.add_child(title)


func _add_line(box: VBoxContainer, text: String, color: Color, icon: Control = null, width: float = PANEL_WIDTH) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var room := width - PADDING * 2
	if icon != null:
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(icon)
		room -= 34
	var label := UiKit.label(text, 18, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = room
	line.add_child(label)
	box.add_child(line)


func _add_rules(box: VBoxContainer, text: String, element: CardData.Element, width: float, size: int,
		color: Color = UiKit.INK) -> RichTextLabel:
	var rules := RulesText.create(text, element, width - PADDING * 2, size, color)
	box.add_child(rules)
	rules.size.x = width - PADDING * 2
	return rules


## [heading, text, muted] blocks at the biggest size that fits; else the smallest one scrolls.
func _add_blocks(box: VBoxContainer, blocks: Array, element: CardData.Element, width: float) -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_scroll.add_child(list)
	var room := PANEL_HEIGHT - PADDING * 2 - box.get_combined_minimum_size().y
	var height := 0.0
	for text_size in range(BIGGEST_TEXT, SMALLEST_TEXT - 1, -1):
		for child in list.get_children():
			list.remove_child(child)
			child.free()
		height = -10.0
		for block: Array in blocks:
			var part := VBoxContainer.new()
			part.add_theme_constant_override("separation", 0)
			list.add_child(part)
			if block[0] != "":
				var head := UiKit.heading(block[0], text_size, block[3] if block.size() > 3 else UiKit.GOLD)
				part.add_child(head)
				height += head.get_combined_minimum_size().y
			var rules := _add_rules(part, block[1], element, width - 8, text_size, UiKit.MUTED if block[2] else UiKit.INK)
			height += rules.get_content_height() + 10
		if height <= room:
			break
	_scroll.custom_minimum_size = Vector2(width - PADDING * 2, clampf(height + 4, 0, room))
