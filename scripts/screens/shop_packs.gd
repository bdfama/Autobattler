class_name ShopPacks
extends RefCounted
## The surprise packs of a shop: their tiles, the close-up and buying one.
## Part of ShopScreen, which keeps the state.

var screen: ShopScreen


func _init(owner_screen: ShopScreen) -> void:
	screen = owner_screen


func _fill_pack(slot: Control, index: int) -> void:
	if index >= screen._packs.size():
		slot.name = "NoPack"
		return
	slot.name = "Pack_%d" % index # Not "Offer_": a reroll leaves it.
	if screen._sold.has("pack%d" % index):
		slot.add_child(screen._sold_place())
		return
	var kind := screen._packs[index]
	var tile := _pack_tile(kind)
	tile.tooltip_text = "%s: %s" % [_pack_title(kind), RunState.pack_state.tip(kind, RunState.rules)]
	tile.pressed.connect(_open_pack_offer.bind(index))
	slot.add_child(tile)
	screen._mark_locked(tile)
	slot.add_child(screen._price_plate(PackRules.price(kind, RunState.rules)))


func _pack_picture(kind: StringName) -> Texture2D:
	return load(OfferTile.DIR + PackRules.picture(kind))


func _pack_title(kind: StringName) -> String:
	return RunState.pack_state.title(kind)


## A pack on sale. Those that borrow the spell pack's picture get a tint and a word on it
## (dummy until they have art); the Legendary one is gold all over.
func _pack_tile(kind: StringName) -> OfferTile:
	var legendary := kind == PackRules.LEGENDARY
	var tile := OfferTile.new().setup(_pack_picture(kind), false, CardData.Rarity.LEGENDARY if legendary else -1)
	var color := UiKit.GOLD
	var word := "Legendary"
	match kind:
		&"element":
			color = UiKit.element_color(RunState.pack_state.element).lightened(0.25)
			word = CardData.element_name(RunState.pack_state.element)
		&"combo":
			color = Color("e58cff")
			word = "Combo"
		&"gear":
			color = Color("9fe08a")
			word = "Gear"
		_:
			if not legendary:
				return tile
	(tile.get_node("Picture") as TextureRect).self_modulate = color
	var badge := OfferTile.plate(OfferTile.PLATE_FILL, color, 6)
	badge.name = "PackBadge"
	badge.add_child(UiKit.heading(word, 15, color))
	# Only in the tree the theme's font gives the real size.
	badge.ready.connect(func() -> void:
		badge.size = badge.get_combined_minimum_size()
		badge.position = Vector2(roundf((OfferTile.SIDE - badge.size.x) / 2.0), OfferTile.SIDE - badge.size.y - 4))
	tile.add_child(badge)
	return tile


func _open_pack_offer(index: int) -> void:
	var kind := screen._packs[index]
	var tip := RunState.pack_state.tip(kind, RunState.rules)
	screen._show_offer({
		"title": _pack_title(kind), "kind": "Surprise pack", "picture": _pack_picture(kind),
		"zoom": Vector2(256, 256), "element": RunState.pack_state.element if kind == &"element" else CardData.Element.NEUTRAL,
		"rarity": CardData.Rarity.LEGENDARY if kind == PackRules.LEGENDARY else -1, "level": 0,
		"origin": CardInstance.Origin.NONE, "price": PackRules.price(kind, RunState.rules), "maxed": false,
		"strip": [["", "1 of %d" % RunState.rules.pack_options, "You keep one"]],
		"blocks": [["", tip.left(1).to_upper() + tip.substr(1) + ".", false]],
	}, _buy_pack.bind(index), PackRules.price(kind, RunState.rules))


func _buy_pack(index: int) -> void:
	if index >= screen._packs.size() or screen._sold.has("pack%d" % index) or screen._refuse(PackRules.price(screen._packs[index], RunState.rules)):
		return
	var kind := screen._packs[index]
	if kind == &"recipes":
		_buy_recipe_pack(index)
		return
	var cards := RunState.open_pack(kind)
	if cards.is_empty():
		return
	screen._sold["pack%d" % index] = true
	Sfx.play("coin")
	Sfx.play("relic")
	screen._build()
	var picker := PackPicker.new().setup(kind, cards)
	picker.finished.connect(func(message: String) -> void:
		screen._message = message
		screen._build()
		LevelUpPicker.open_if_pending(screen, screen._build))
	screen.add_child(picker)


func _buy_recipe_pack(index: int) -> void:
	var pages := RunState.open_recipe_pack()
	if pages.is_empty():
		return
	screen._sold["pack%d" % index] = true
	Sfx.play("coin")
	Sfx.play("relic")
	screen._build()
	var picker := RecipePagePicker.new().setup(_pack_title(&"recipes"), pages,
		func(index: int) -> bool:
			RunState.apply_recipe_page(pages[index])
			return true)
	picker.finished.connect(func(message: String) -> void:
		screen._message = message
		screen._build())
	screen.add_child(picker)
