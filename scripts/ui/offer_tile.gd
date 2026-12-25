class_name OfferTile
extends Button
## One thing for sale, or a reward, as a square picture in an ornate frame. Hover or keyboard focus lifts it
## a little. The frame is brass, or has the color of the rarity.

const SIDE := 132.0
const DIR := "res://art/ui/shop/"
## The frames are 44 px nine-patches with a 20 px margin, drawn at 2x.
const FRAME_SCALE := 2
const WINDOW := 106.0 ## The opening of the frame.
const FRAME_MARGIN := 20
const PLATE_FILL := Color("13191b")
const SLOT_WIDTH := 164.0
const DETONATE_SIDE := 34.0

var _picture: TextureRect
var _frame: NinePatchRect


## `rarity` < 0 gives the brass frame. `cover` fills the window (portraits and paintings),
## otherwise the picture is an icon with room around it.
func setup(texture: Texture2D, cover: bool, rarity: int = -1) -> OfferTile:
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	pivot_offset = size / 2.0
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_frame = NinePatchRect.new()
	_frame.name = "Frame"
	var grade: String = "brass" if rarity < 0 else String(CardData.Rarity.keys()[rarity]).to_lower()
	_frame.texture = load(DIR + "frame_%s.png" % grade)
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_frame.set_patch_margin(side, FRAME_MARGIN)
	_frame.scale = Vector2.ONE * FRAME_SCALE
	_frame.size = size / FRAME_SCALE
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_picture = TextureRect.new()
	_picture.name = "Picture"
	_picture.texture = texture
	# Paintings and portraits are shrunk, so smooth; pixel icons stay sharp.
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if cover else CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var side := WINDOW if cover else 96.0
	_picture.position = Vector2.ONE * (SIDE - side) / 2.0
	_picture.size = Vector2.ONE * side
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	mouse_entered.connect(_lift.bind(true))
	mouse_exited.connect(_lift.bind(false))
	focus_entered.connect(func() -> void: _lift(has_focus(true))) # Not for a mouse click.
	focus_exited.connect(_lift.bind(false))
	return self


## A hero, skill, item or card with its gem or origin badge, and "Lv n" above level 1.
static func for_card(card: CardData, level: int, origin: CardInstance.Origin = CardInstance.Origin.NONE) -> OfferTile:
	var picture := PieceIcon.picture_texture(card)
	if card.kind != CardData.Kind.HERO and card.art == null and card.is_castable():
		picture = OfferPopup.card_info(card, level)["picture"]
	var merged := MergedHalves.merged_hero(RunState.deck, card) # Offered as it looks now.
	if merged != null:
		origin = merged.origin
	var portrait := PortraitView.create(card.unit, Vector2.ONE * WINDOW, origin, UnitSprite.merged_look(merged)) \
			if card.kind == CardData.Kind.HERO else null
	var graded := UiKit.has_rarity(card)
	var tile := OfferTile.new().setup(null if portrait != null else picture, false, card.rarity if graded else -1)
	if card.art != null and card.kind != CardData.Kind.HERO:
		tile._picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # Larger than the tile.
	if portrait != null:
		tile.stand_in(portrait)
	elif picture == null:
		tile.stand_in(PieceIcon.make_picture(card, 92))
	tile.tooltip_text = card.display_name
	if graded:
		tile._add_gem(card.rarity)
	tile._add_origin(origin)
	if card.is_castable() and card.has_combo_type() and card.combo_type == CardData.ComboType.DETONATE:
		tile._add_detonate()
	if level > 1 and RunState.can_acquire(card):
		# A hero at its last level gets one more choice instead of a level.
		tile._add_level("Extra choice" if level > RunState.max_level_of(card) else "Lv %d" % level)
	if FreeChoice.is_find(card):
		tile._add_locked()
	return tile


## A dead hero as it was: its portrait (merged ones too), level and origin, tagged "Fallen".
static func for_fallen(hero: CardInstance) -> OfferTile:
	var portrait := PortraitView.create(hero.data.unit, Vector2.ONE * WINDOW, hero.origin, UnitSprite.merged_look(hero))
	var tile := OfferTile.new().setup(null, false)
	tile.stand_in(portrait if portrait != null \
			else PieceIcon.make_picture(hero.data, 92, UnitSprite.merged_look(hero), hero.level))
	tile.tooltip_text = "%s fell in battle" % hero.get_display_name()
	tile._add_origin(hero.origin)
	if hero.level > 1:
		tile._add_level("Lv %d" % hero.level)
	var tag := plate(PLATE_FILL, UiKit.WORSE, 5)
	tag.name = "Fallen"
	tag.add_child(UiKit.heading("Fallen", 15, UiKit.WORSE))
	tag.position = Vector2(4, 4)
	tile.add_child(tag)
	return tile


func _add_origin(origin: CardInstance.Origin) -> void:
	if origin == CardInstance.Origin.NONE:
		return
	var badge := UiKit.origin_badge(origin)
	badge.name = "Origin"
	badge.scale = Vector2(2, 2)
	badge.position = Vector2(SIDE - 10, SIDE - 10) - badge.size * 2.0
	add_child(badge)


const LOCKED_TIP := "Locked. Survive this world to unlock"
## After the world's last boss a find needs no survived world any more.
const LOCKED_TIP_WON := "Locked. Take it to unlock"


## A small padlock at the bottom of a card you have not unlocked yet, node "Locked".
func _add_locked() -> void:
	var back := plate(PLATE_FILL, UiKit.GOLD, 0)
	back.name = "Locked"
	back.position = Vector2((SIDE - 22) / 2.0, SIDE - 20)
	back.size = Vector2(22, 24)
	back.tooltip_text = LOCKED_TIP_WON if RunState.pending_next_act else LOCKED_TIP
	back.mouse_filter = Control.MOUSE_FILTER_PASS
	var mark := UiKit.lock_mark()
	mark.custom_minimum_size = mark.size
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_child(mark)
	add_child(back)


## The bomb in the free corner, bottom left.
func _add_detonate() -> void:
	var bomb := CardFace.combo_icon(CardData.ComboType.DETONATE, DETONATE_SIDE)
	bomb.name = "Detonate"
	bomb.position = Vector2(3, SIDE - DETONATE_SIDE - 3)
	add_child(bomb)


func _add_level(word: String) -> void:
	var up := plate(PLATE_FILL, UiKit.BETTER, 5)
	up.name = "Level"
	up.add_child(UiKit.heading(word, 15, UiKit.BETTER))
	# Only in the tree the theme's font gives the real size.
	up.ready.connect(func() -> void:
		up.size = up.get_combined_minimum_size()
		up.position = Vector2(SIDE - up.size.x - 4, 4))
	add_child(up)


static func for_relic(relic: RelicData) -> OfferTile:
	return for_icon(relic.art, relic.display_name, relic.rarity if UiKit.has_rarity(relic) else -1)


## Any pixel icon (relic, charm, buff tile); `rarity` < 0 = none.
static func for_icon(icon: Texture2D, title: String, rarity: int) -> OfferTile:
	var tile := OfferTile.new().setup(icon, false, rarity)
	tile.tooltip_text = title
	if rarity >= 0:
		tile._add_gem(rarity)
	return tile


## The tile (node "Tile") with its name, a word on a plate and rules text under it; `note`
## and `text` may be empty.
static func slot(tile: OfferTile, node_name: String, title: String, note: String = "", text: String = "",
		width: float = SLOT_WIDTH) -> Control:
	var place := Control.new() # The tile lifts itself, so no container may place it.
	place.name = node_name
	place.custom_minimum_size = Vector2(width, SIDE + (58 if note != "" else 28))
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := Control.new()
	center.position.x = (width - SIDE) / 2.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_child(center)
	tile.name = "Tile"
	center.add_child(tile)
	var label := UiKit.heading(title, 16, UiKit.INK)
	label.name = "Title"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.fit_label(label, width, 11)
	label.position = Vector2(0, SIDE + 4)
	label.size = Vector2(width, 22)
	place.add_child(label)
	if note != "":
		var word := plate(PLATE_FILL, UiKit.TRIM, 10)
		word.name = "Note"
		word.add_child(UiKit.label(note, 15, UiKit.SAND))
		# Only in the tree the theme's font gives the real size.
		word.ready.connect(func() -> void:
			word.size = word.get_combined_minimum_size()
			word.position = Vector2(roundf((width - word.size.x) / 2.0), SIDE + 30))
		place.add_child(word)
	if text != "":
		var top := place.custom_minimum_size.y + 4
		var rules := RulesText.create(text, CardData.Element.NEUTRAL, int(width), 16, UiKit.INK, true)
		rules.name = "Text"
		rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rules.position.y = top
		rules.size.x = width
		place.add_child(rules)
		var fit := func() -> void: place.custom_minimum_size.y = top + rules.get_combined_minimum_size().y
		rules.minimum_size_changed.connect(fit)
		fit.call()
	return place


## A card to unlock: the note of `place` (from slot) turns gold; the tile has the padlock.
static func mark_find(place: Control) -> void:
	var word := place.get_node("Note") as PanelContainer
	(word.get_child(0) as Label).add_theme_color_override("font_color", UiKit.COIN_COLOR)
	(word.get_theme_stylebox("panel") as StyleBoxFlat).border_color = UiKit.COIN_COLOR


const FITS_TEXT := "Fits your build"
const FITS_TIP := "Goes with the elements and heroes you have."


## The mark on an offer that goes with your build (RunState.fits_build), node "Fits".
static func fits_mark() -> PanelContainer:
	var mark := plate(PLATE_FILL, UiKit.GLOW, 7)
	mark.name = "Fits"
	mark.tooltip_text = FITS_TIP
	mark.mouse_filter = Control.MOUSE_FILTER_PASS
	var word := UiKit.small_label(FITS_TEXT, 13, UiKit.BETTER)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_child(word)
	return mark


## A small plate for a price or a word.
static func plate(fill: Color, trim: Color, margin: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = trim
	style.set_border_width_all(2)
	style.content_margin_left = margin
	style.content_margin_right = margin
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


func _add_gem(rarity: CardData.Rarity) -> void:
	var gem := UiKit.rarity_gem(rarity, 22)
	gem.position = Vector2(6, 6)
	add_child(gem)


## A drawn placeholder for something without a picture, in the middle of the window.
func stand_in(placeholder: Control) -> void:
	placeholder.position = ((size - placeholder.size) / 2.0).round()
	add_child(placeholder)
	move_child(placeholder, _picture.get_index() + 1)


## Greys the picture and frame: nothing to get here now.
func dim() -> void:
	_picture.modulate = Color(0.45, 0.45, 0.45)
	_frame.modulate = Color(0.6, 0.6, 0.6)


func _lift(up: bool) -> void:
	up = up and not disabled
	z_index = 1 if up else 0
	position.y = -6.0 if up else 0.0
	scale = Vector2.ONE * (1.05 if up else 1.0)
	modulate = Color(1.18, 1.18, 1.18) if up else Color.WHITE
