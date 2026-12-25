class_name OfferPopup
extends Control
## Full-screen close-up of one thing: its picture on a tilted card with a glow in the element
## color, beside it the card with everything it does, and Buy and Close below. Esc, right click
## or a click beside it closes it. Fill it with `card_info`, `relic_info`, `charm_info`,
## `buff_tile_info` or an own dictionary:
## title, kind, picture, zoom (size of the picture), element, rarity (-1 = none), level,
## origin, strip ([icon, text, tooltip] entries), blocks ([heading, text, muted]), price
## (< 0 = nothing to buy), maxed, take (a free reward: "Take" instead of "Buy").

signal bought

const PICTURE_CARD := Rect2(262, 36, 372, 564)
const INFO_CARD := Rect2(628, 36, 390, 564)
const TEXT_X := 36.0
const TEXT_WIDTH := 318.0
const TITLE_WIDTH := 218.0 ## Between the corner ornaments.
const TEXT_TOP := 172.0
const TEXT_BOTTOM := 524.0
const BIGGEST_TEXT := 21
const SMALLEST_TEXT := 15
const DIR := "res://art/ui/shop/"

var _info: Dictionary
var _scroll: ScrollContainer
var _blocks: VBoxContainer
var _panels: Array[Control] = []


func setup(info: Dictionary) -> OfferPopup:
	_info = info
	name = "OfferPopup"
	return self


## The close-up of a free reward on `host`: "Take" calls `take`.
static func open_reward(host: Control, info: Dictionary, take: Callable) -> OfferPopup:
	info["take"] = true
	var popup := OfferPopup.new().setup(info)
	popup.bought.connect(take)
	host.add_child(popup)
	return popup


## The word for what a card is, the same on every screen.
static func kind_word(card: CardData) -> String:
	if card.is_totem():
		return "Totem"
	if card.kind == CardData.Kind.SKILL:
		return "Item"
	if card.is_castable():
		return "Deck card"
	return CardData.kind_name(card.kind)


## A hero, skill, item or card at the level it would have.
static func card_info(card: CardData, level: int, origin: CardInstance.Origin = CardInstance.Origin.NONE) -> Dictionary:
	var rules := CardDB.rules
	var kit := RunState.has_kit(card)
	var top := RunState.max_level_of(card)
	var shown := mini(level, top)
	var info := {
		"title": card.display_name, "picture": CardInstance.new(card, shown), "element": card.element,
		"rarity": card.rarity if UiKit.has_rarity(card) else -1, "level": shown if level > 1 else 0,
		"origin": origin, "price": card.get_shop_price(), "maxed": level > top and not kit,
		"extra": level > top and kit,
		"strip": [], "blocks": [],
	}
	var picture := PieceIcon.picture_texture(card)
	var merged := MergedHalves.merged_hero(RunState.deck, card)
	if merged != null:
		info["origin"] = merged.origin
		info["merged"] = UnitSprite.merged_look(merged)
	if card.kind == CardData.Kind.HERO:
		var unit := card.unit
		info["portrait"] = unit # Drawn large before its background, if it has one.
		info["zoom"] = Vector2(256, 256)
		info["kind"] = "%s · %s" % [UnitData.class_name_of(unit.unit_class), UnitData.zone_name(unit.preferred_zone)]
		var block := unit.block
		info["stats"] = HeroStats.of(CardInstance.new(card, shown), rules)
		info["strip"] = [["block", str(block), "Block at the start"]] if block > 0 else []
		if kit:
			for row in CardInstance.new(card, shown).kit_rows(true):
				var head := "%s (%s)" % [row["title"], row["short"]]
				if SkillInfo.is_legendary(row):
					info["blocks"].append(["LEGENDARY · " + head, row["text"], false, SkillInfo.legendary_color()])
				else:
					info["blocks"].append([head, row["text"], false])
		elif unit.hero_class != null:
			for index in HeroSkill.default_picks(shown):
				info["blocks"].append([unit.skill_names[index],
					HeroSkill.describe(unit, index, shown, unit.skill_power_at(shown)), false])
		elif unit.has_ability():
			info["blocks"].append([unit.ability_name, unit.ability_text(shown), false])
		for effect in unit.on_hit_effects:
			if effect != null:
				info["blocks"].append(["Passive", "On hit, %s." % effect.describe(shown - 1).to_lower(), false])
	else:
		info["kind"] = kind_word(card)
		info["blocks"].append(["", card.build_description(shown), false])
		if card.is_castable():
			if picture == null:
				var view := CardView.new().setup(card, shown, false)
				picture = view._art_texture()
				view.free()
			info["strip"] = [["mana", str(card.cost), "Energy to play it"]]
		elif card.kind == CardData.Kind.SKILL:
			info["strip"] = [["slot", "Item" if card.is_passive() else "Item with a SKILL", "Takes an item slot of a hero"]]
			if not card.is_passive():
				info["strip"].append(["mana", str(SkillInfo.card_turns(card)), "Turns until it is ready"])
				var fusions: PackedStringArray = []
				for combo in BattleSim.combos if BattleSim.hero_pairs else []:
					if combo.element_a == card.element or combo.element_b == card.element:
						var other := combo.element_b if combo.element_a == card.element else combo.element_a
						fusions.append("+ %s = %s" % [CardData.element_name(other), combo.display_name])
				if not fusions.is_empty():
					info["blocks"].append(["Fuses with another skill", "\n".join(fusions), true])
		else:
			info["strip"] = [["slot", "Item", "Takes a slot of a hero"]]
		if card.flavor_text != "":
			info["blocks"].append(["", card.flavor_text, true])
		info["zoom"] = Vector2(288, 288)
	info["picture"] = picture
	info["card"] = card # For the placeholder when there is no picture.
	return info


## Says in the close-up that a reward is a card to unlock. `survived`: the world is already won.
static func add_find_note(info: Dictionary, survived: bool) -> void:
	info["blocks"].push_front(["New card!", "Not unlocked yet. %s to unlock it for your deck."
			% ("Take it" if survived else "Survive this world"), false])


## A card you own, with its level, perks and fusion. Nothing to buy.
static func instance_info(card: CardInstance) -> Dictionary:
	var info := card_info(card.data, card.level, card.origin)
	info["merged"] = UnitSprite.merged_look(card)
	info["title"] = card.get_display_name()
	info["level"] = 0
	info["maxed"] = false
	info["price"] = -1
	if card.data.is_castable():
		info["strip"] = [["mana", str(card.get_cost()), "Energy to play it"]]
	if card.part != null or not card.perks.is_empty() or card.data.is_castable():
		var flavor: Array = info["blocks"].filter(func(b: Array) -> bool: return b[2] and b[0] == "")
		info["blocks"] = [["", card.get_description(), false]] + flavor
	var holder := RunState.holder_of(card) if card.data.is_gear() else null
	if holder != null:
		info["blocks"].append(["", "Held by %s" % (PlayerClassData.you_name() if holder.is_you and PlayerClassData.you_name() != "You" else "you" if holder.is_you else holder.base_name()), true])
	return info


## A fallen hero, as it was, for the price of buying it back.
static func fallen_info(hero: CardInstance) -> Dictionary:
	var info := instance_info(hero)
	info["kind"] = "Level %d · %s" % [hero.level, info["kind"]]
	info["price"] = RunState.buy_back_price(hero)
	info["buy"] = "Buy back"
	if not RunState.can_buy_back(hero):
		info["refused"] = "Roster full (%d heroes)" % RunState.roster_limit()
	return info


static func relic_info(relic: RelicData) -> Dictionary:
	return {
		"title": relic.display_name, "kind": "Relic", "picture": relic.art, "zoom": Vector2(256, 256),
		"element": CardData.Element.NEUTRAL, "rarity": relic.rarity if UiKit.has_rarity(relic) else -1,
		"level": 0, "origin": CardInstance.Origin.NONE, "price": RunState.relic_price(relic), "maxed": false,
		"strip": [["", "Relic", "Always active once you have it"]], "blocks": [["", relic.build_description(), false]],
	}


static func charm_info(charm: CharmData) -> Dictionary:
	return {
		"title": charm.display_name, "kind": "Charm", "picture": charm.art, "zoom": Vector2(256, 256),
		"element": CardData.Element.NEUTRAL, "rarity": charm.rarity, "level": 0,
		"origin": CardInstance.Origin.NONE, "price": -1, "maxed": false,
		"strip": [["speed", CharmBar.time_text(charm), "Time to fill"], ["", CharmBar.pace_of(charm), CharmBar.ORDER_TEXT]],
		"blocks": [["", charm.build_description(), false], ["", CharmBar.ORDER_TEXT, true]],
	}


static func buff_tile_info(tile: BuffTileData) -> Dictionary:
	return {
		"title": tile.display_name, "kind": "Buff tile", "picture": tile.icon, "zoom": Vector2(288, 288),
		"element": CardData.Element.NEUTRAL, "rarity": tile.rarity(), "level": 0,
		"origin": CardInstance.Origin.NONE, "price": -1, "maxed": false,
		"strip": [["", UnitData.zone_name(tile.zone), "Where the tile lies on your side of the battlefield"]],
		"blocks": [["", tile.describe(), false], ["", "The hero that starts there gets it, every fight.", true]],
	}


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.016, 0.016, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var info_card := _build_info()
	var picture_card := _build_picture() # Over the info card.
	_build_buttons()
	_fit_text()
	picture_card.scale = Vector2.ONE * 0.5
	picture_card.rotation = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(picture_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(picture_card, "rotation", deg_to_rad(-2.5), 0.22)
	tween.tween_property(info_card, "position:x", INFO_CARD.position.x, 0.25).from(INFO_CARD.position.x - 120) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(info_card, "modulate:a", 1.0, 0.2).from(0.0)


## True when the whole rules text shows without scrolling.
func fits() -> bool:
	return _blocks.get_combined_minimum_size().y <= _scroll.size.y


func close() -> void:
	queue_free()


func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if event.is_action_pressed("ui_cancel") \
			or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		close()


## A click beside the two cards; the cards themselves stop the mouse.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


func _art(file: String, rect: Rect2, parent: Control) -> TextureRect:
	var art := TextureRect.new()
	art.texture = load(DIR + file)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = rect.position
	art.size = rect.size
	parent.add_child(art)
	return art


func _card(rect: Rect2, node_name: String) -> Control:
	var card := Control.new()
	card.name = node_name
	card.position = rect.position
	card.size = rect.size
	card.pivot_offset = rect.size / 2.0
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	_art("popup_back.png", Rect2(Vector2.ZERO, rect.size), card)
	_panels.append(card)
	return card


func _build_picture() -> Control:
	var card := _card(PICTURE_CARD, "PictureCard")
	var inner := Rect2(Vector2(16, 16), PICTURE_CARD.size - Vector2(32, 32))
	var back := TeamScreen.picture(CardFace.back_of(_info["element"]), inner, true)
	back.name = "Back"
	card.add_child(back)
	var texture: Texture2D = _info["picture"]
	var portrait := PortraitView.create(_info.get("portrait"), inner.size, _info["origin"], _info.get("merged", ""))
	if portrait != null:
		portrait.position = inner.position
		card.add_child(portrait)
	elif texture != null:
		var zoom: Vector2 = _info["zoom"]
		var fit := minf(zoom.x / texture.get_width(), zoom.y / texture.get_height())
		var drawn := texture.get_size() * fit
		var at := ((PICTURE_CARD.size - drawn) / 2.0).round()
		for layer: Array in [[Vector2(0, 6), Color(0, 0, 0, 0.5)], [Vector2.ZERO, Color.WHITE]]:
			var picture := TextureRect.new()
			picture.texture = texture
			# Whole steps stay sharp pixels, anything else is smoothed.
			picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if is_equal_approx(fit, roundf(fit)) \
				else CanvasItem.TEXTURE_FILTER_LINEAR
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.position = at + layer[0]
			picture.size = drawn
			picture.modulate = layer[1]
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(picture)
	elif _info.has("card"):
		var placeholder := PieceIcon.make_picture(_info["card"], 220)
		placeholder.position = (PICTURE_CARD.size - placeholder.size) / 2.0
		card.add_child(placeholder)
	_art("popup_trim.png", Rect2(Vector2.ZERO, PICTURE_CARD.size), card)
	return card


func _line(parent: Control, y: float, height: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.position = Vector2(TEXT_X, y)
	row.size = Vector2(TEXT_WIDTH, height)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _build_info() -> Control:
	var card := _card(INFO_CARD, "InfoCard")
	var title := UiKit.title(_info["title"])
	title.name = "Title"
	title.add_theme_font_override("font", UiKit.title_font()) # So fit_label measures with it.
	title.add_theme_font_size_override("font_size", 38)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(title) # Before fitting, so the title font is known.
	UiKit.fit_label(title, TITLE_WIDTH, 22)
	title.position = Vector2((INFO_CARD.size.x - TITLE_WIDTH) / 2.0, 38)
	title.size = Vector2(TITLE_WIDTH, 40)
	var sub := _line(card, 77, 26)
	sub.name = "Kind"
	var words: PackedStringArray = [_info["kind"]]
	var rarity: int = _info["rarity"]
	if rarity >= 0:
		sub.add_child(UiKit.rarity_gem(rarity, 16))
		words.append(CardData.rarity_name(rarity))
	if _info["element"] != CardData.Element.NEUTRAL:
		words.append(CardData.element_name(_info["element"]))
	sub.add_child(UiKit.label(" · ".join(words), 17, UiKit.MUTED))
	var origin: CardInstance.Origin = _info["origin"]
	if origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(origin)
		badge.custom_minimum_size = badge.size
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.tooltip_text = "Nature" if origin == CardInstance.Origin.NATURE else "Mech"
		sub.add_child(badge)
	if _info["level"] > 0:
		var word := "Extra choice" if _info.get("extra", false) else "Lv %d" % _info["level"]
		var up := UiKit.heading("→ " + word, 17, UiKit.BETTER)
		up.name = "LevelUp"
		sub.add_child(up)

	var band := Panel.new()
	band.name = "Strip"
	var style := StyleBoxFlat.new()
	style.bg_color = UiKit.element_color(_info["element"]).darkened(0.15)
	style.border_color = Color("060d0e")
	style.border_width_top = 3
	style.border_width_bottom = 3
	band.add_theme_stylebox_override("panel", style)
	band.position = Vector2(20, 108)
	band.size = Vector2(INFO_CARD.size.x - 40, 48)
	card.add_child(band)
	var row := HBoxContainer.new()
	row.position = Vector2(20, 0)
	row.size = Vector2(band.size.x - 40, 48)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 46 if _info["strip"].size() < 4 else 20)
	band.add_child(row)
	if _info.has("stats"):
		var block := HeroStatBlock.grid(_info["stats"], 3, 15)
		block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(block)
	for entry: Array in _info["strip"]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 7)
		item.tooltip_text = entry[2]
		if entry[0] != "":
			item.add_child(UiKit.icon(entry[0]))
		var value := UiKit.heading(entry[1], 22, UiKit.INK)
		value.add_theme_color_override("font_outline_color", Color("060d0e"))
		value.add_theme_constant_override("outline_size", 4)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(value)
		row.add_child(item)

	_scroll = ScrollContainer.new()
	_scroll.name = "Text"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.position = Vector2(TEXT_X, TEXT_TOP)
	_scroll.size = Vector2(TEXT_WIDTH, TEXT_BOTTOM - TEXT_TOP)
	card.add_child(_scroll)
	_blocks = VBoxContainer.new()
	_blocks.add_theme_constant_override("separation", 10)
	_scroll.add_child(_blocks)
	return card


## The biggest size at which everything fits; the smallest one scrolls if it must.
func _fit_text() -> void:
	for text_size in range(BIGGEST_TEXT, SMALLEST_TEXT - 1, -1):
		for child in _blocks.get_children():
			_blocks.remove_child(child)
			child.free()
		var height := 0.0
		for block: Array in _info["blocks"]:
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 0)
			_blocks.add_child(box)
			if block[0] != "":
				var head := UiKit.heading(block[0], text_size, block[3] if block.size() > 3 else UiKit.GOLD)
				box.add_child(head)
				height += head.get_combined_minimum_size().y
			var element: CardData.Element = _info["element"]
			var text := RulesText.create(block[1], element, TEXT_WIDTH - 8, text_size,
				UiKit.MUTED if block[2] else UiKit.INK)
			box.add_child(text)
			text.size.x = TEXT_WIDTH - 8
			height += text.get_content_height() + 10
		var terms := TermList.found("\n".join(_info["blocks"].map(func(b: Array) -> String: return b[1])))
		if not terms.is_empty():
			height += TermList.append(_blocks, terms, TEXT_WIDTH - 8, text_size - 2) + 10
		if height - 10 <= TEXT_BOTTOM - TEXT_TOP:
			return


func _build_buttons() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(370, 632)
	row.size = Vector2(540, 50)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var price: int = _info["price"]
	var focus: Button
	if _info.get("take", false): # A reward: free.
		var take := UiKit.primary_button("Take", func() -> void:
			close()
			bought.emit(), 180)
		take.name = "Take"
		take.custom_minimum_size.y = 50
		row.add_child(take)
		focus = take
	elif price >= 0:
		var short := RunState.gold < price
		var can: bool = not short and not _info["maxed"]
		var buy: Button
		var press := func() -> void:
			close()
			bought.emit()
		var refused: String = _info.get("refused", "Max level" if _info["maxed"] else "")
		if refused != "":
			can = false
			buy = UiKit.button(refused, press, 180)
			buy.disabled = true
		else:
			buy = UiKit.price_button(_info.get("buy", "Buy"), price, press, 180, "", can, true)
			if short:
				(buy.find_child("Value", true, false) as Label).add_theme_color_override("font_color", PlaceChoice.SHORT_COLOR)
		buy.name = "Buy"
		buy.custom_minimum_size.y = 50
		row.add_child(buy)
		if can:
			focus = buy
	var shut := UiKit.button("Close", close, 120)
	shut.name = "Close"
	shut.custom_minimum_size.y = 50
	row.add_child(shut)
	(focus if focus != null else shut).grab_focus.call_deferred(true) # Without the focus ring.
