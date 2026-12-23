class_name SourceIcon
## The picture of a damage source (BattleSim.source_stats() kinds): the card, skill or relic art,
## else an icon. Shared by VictoryPanel and the run end screen.


## `element` is the hero's element (hero skills, fusion), `part_element` and `ability_element`
## belong to a merged hero. Art is `art_side` big, plain icons `icon_side`. Never null.
static func create(kind: StringName, id: StringName, library: ContentLibrary, element: int = CardData.Element.NEUTRAL,
		part_element: int = CardData.Element.NEUTRAL, ability_element: int = -1, art_side: int = 36, icon_side: int = 22) -> Control:
	var picture := find(kind, id, library, element, part_element, ability_element, art_side, icon_side)
	return picture if picture != null else _picture(UiKit.icon_texture("skill"), icon_side)


## Like create, but null when the source has no picture of its own.
static func find(kind: StringName, id: StringName, library: ContentLibrary, element: int = CardData.Element.NEUTRAL,
		part_element: int = CardData.Element.NEUTRAL, ability_element: int = -1, art_side: int = 36, icon_side: int = 22) -> Control:
	match kind:
		&"attack":
			return _picture(UiKit.icon_texture("sword"), icon_side)
		&"bond":
			return BondHearts.create(2, 2, 1)
		&"fusion": # Both elements it hits with.
			var pair := _pair()
			for each: int in [element, part_element]:
				if each != CardData.Element.NEUTRAL:
					pair.add_child(element_icon(each, icon_side))
			if pair.get_child_count() > 0:
				return pair
			pair.free()
		&"perk":
			return _picture(UiKit.icon_texture("level"), icon_side)
		&"spell", &"skill":
			var piece: CardData = library.card_or_player_skill(id)
			if piece != null:
				var art := PieceIcon.picture_texture(piece)
				return _picture(art, art_side) if art != null else element_icon(piece.element, icon_side)
			if library.combos.has(id):
				return _combo_icon(library.combos[id], icon_side)
		&"reaction":
			var combo: SkillComboData = library.combos.get(id, library.bridges.get(id))
			if combo != null:
				return _combo_icon(combo, icon_side)
		&"recipe":
			var recipe: RecipeData = library.recipes.get(id)
			if recipe != null and not recipe.order.is_empty(): # Its first elements; four do not fit.
				var row := _pair()
				for each: int in recipe.order.slice(0, 2):
					row.add_child(element_icon(each, icon_side))
				return row
		&"tile":
			var tile: BuffTileData = library.buff_tiles.get(id)
			if tile != null:
				return _picture(tile.icon, art_side)
		&"relic":
			var relic := relic_of(id, library)
			if relic != null:
				return UiKit.relic_icon(relic, art_side)
		&"hero_skill":
			var of := element
			if id == &"part_ability":
				of = ability_element if ability_element >= 0 else of
			elif id != &"ability":
				var hero: UnitData = library.units.get(StringName(String(id).left(String(id).rfind("_"))))
				if hero != null:
					of = hero.element
			if of != CardData.Element.NEUTRAL:
				return element_icon(of, icon_side)
	return null


static func relic_of(id: StringName, library: ContentLibrary) -> RelicData:
	for pool: Dictionary in [library.relics, library.blessings, library.afflictions]:
		if pool.has(id):
			return pool[id]
	return null


static func element_icon(element: int, side: int) -> TextureRect:
	return _picture(load(FightStatsPanel.CARD_ICON % CardData.element_name(element as CardData.Element).to_lower()), side)


static func _combo_icon(combo: SkillComboData, side: int) -> Control:
	var pair := _pair()
	pair.add_child(element_icon(combo.element_a, side))
	pair.add_child(element_icon(combo.element_b, side))
	return pair


static func _pair() -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", -4)
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pair


static func _picture(texture: Texture2D, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
