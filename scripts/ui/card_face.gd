class_name CardFace
extends Control
## Draws a combat card with the frame of a CardLook: art under the frame, the frame, then the
## icons in the sockets, the title and the rules text. It only draws: no clicks, no game data.
## Layout is in units of a 174x261 card, scaled to the asked width.
##
## `info` keys: "title" String, "element" CardData.Element, "combo_type" CardData.ComboType
## (-1 none), "picture" Texture2D, "pixel" bool (nearest filter), "text" String (RulesText),
## "cost" String ("" none), "portrait" Texture2D or null (the casting hero, replaces the cost),
## "rarity" int (-1 none), "chip" String ("" none), "range" int (0 none; replaces the chip),
## "level" int, "text_size" int (optional: the smallest rules text, for a big card),
## "live" and "live_base" int (optional: the damage a growing card does now, see LiveNumber).

const BASE := Vector2(174, 261)
## From this width on the rarity gem comes with its name.
const WIDE := 180.0
const SMALLEST_ICON := 64.0 ## Side in card units.
## A grown text plate stops this far below the top of the art, so the picture stays in view.
const PICTURE_ROOM := 5.0 + SMALLEST_ICON + 2.0
const ICON_SIDE := 36.0 ## The combo icon, card units; the bomb of a Detonate is larger.
const DETONATE_ICON_SIDE := 50.0
const PLATE := Color(0.063, 0.047, 0.071, 0.95) ## The dark of the frame windows.
const COST_COLOR := Color("8fd0ff")
const ROOT := "res://art/cards/"
const COMBO_ICON := "res://art/ui/combo_%s.png"
const GLOW_SHADER := "shader_type canvas_item;
uniform vec4 tint : source_color;
void fragment() { COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a); }"
const ROUND_SHADER := "shader_type canvas_item;
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR.a *= 1.0 - smoothstep(0.48, 0.5, d);
}"

static var _smooth: Dictionary = {}
static var _shaders: Dictionary = {}

var info: Dictionary
var look: CardLook
## Card units to pixels.
var _k: float = 1.0
var _frame: Texture2D
var _glow: Control
var _glow_color := Color.WHITE
var _glow_strength: float = 0.0
var _glow_spread: float = 1.0
var _strip: PanelContainer
## Card units: where the chip and the live number stand on.
var _art_floor: float = 0.0


static func make(p_info: Dictionary, width: float, p_look: CardLook = null) -> CardFace:
	var face := CardFace.new()
	face.info = p_info
	face.look = p_look if p_look != null else CardLook.current()
	face._k = width / BASE.x
	face.custom_minimum_size = Vector2(width, width * 1.5)
	face.size = face.custom_minimum_size
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face._build()
	return face


## The picture of a combo type; hovering it says the word and what it does.
static func combo_icon(type: CardData.ComboType, side: float) -> TextureRect:
	var rect := _picture(smooth(load(COMBO_ICON % CardData.combo_type_name(type).to_lower())),
		Rect2(Vector2.ZERO, Vector2(side, side)), false)
	rect.name = "ComboIcon"
	rect.custom_minimum_size = Vector2(side, side)
	rect.tooltip_text = "%s\n%s" % [CardData.combo_type_name(type), CardData.combo_type_text(type)]
	rect.mouse_filter = Control.MOUSE_FILTER_PASS
	return rect


## The texture with mipmaps, so painted art and frames stay smooth when drawn small.
static func smooth(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var key: Variant = texture.resource_path if texture.resource_path != "" else texture.get_instance_id()
	if not _smooth.has(key):
		var image := texture.get_image()
		if image == null:
			return texture
		if image.is_compressed():
			image.decompress()
		image.generate_mipmaps()
		_smooth[key] = ImageTexture.create_from_image(image)
	return _smooth[key]


## A strip over the top of the art ("Breaks chain" / "Magma Eruption"); two empty texts hide it.
func set_strip(text_top: String, text_bottom: String, color: Color) -> void:
	if _strip != null:
		_strip.free()
		_strip = null
	if text_top == "" and text_bottom == "":
		return
	_strip = PanelContainer.new()
	_strip.name = "Strip"
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color, 0.95)
	style.border_color = Color("06090c")
	style.set_border_width_all(2)
	style.content_margin_left = 4
	style.content_margin_right = 3
	style.content_margin_top = 1
	style.content_margin_bottom = 2
	_strip.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -3)
	_strip.add_child(box)
	var width := 150.0 * _k
	for line: Array in [[text_top, UiKit.heading_font(), maxi(11, roundi(14 * _k)), Color("ffe3c4")],
			[text_bottom, UiKit.title_font(), maxi(15, roundi(21 * _k)), Color.WHITE]]:
		if line[0] == "":
			continue
		var font: Font = line[1]
		var font_size: int = line[2]
		while font_size > 9 and font.get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width - 9:
			font_size -= 1
		box.add_child(_text(line[0], font, font_size, line[3]))
	add_child(_strip)
	_strip.position = Vector2(12 * _k, (look.art_rect.position.y + 3) * _k)
	_strip.size.x = width


func show_strip(on: bool) -> void:
	if _strip != null:
		_strip.visible = on


## A glow around the frame; strength 0 to 1, 0 = none. `spread` widens it.
func set_glow(color: Color, strength: float, spread: float = 1.0) -> void:
	_glow_spread = spread
	_glow_color = color
	_glow_strength = clampf(strength, 0.0, 1.0)
	var shaded := _glow.material as ShaderMaterial
	shaded.set_shader_parameter("tint", Color(color, 0.22 * _glow_strength))
	_glow.visible = _glow_strength > 0.0
	_glow.queue_redraw()


## Where the cost gem sits.
func cost_center() -> Vector2:
	return look.cost_rect.get_center() * _k


func set_dimmed(on: bool) -> void:
	modulate = Color(0.55, 0.55, 0.55) if on else Color.WHITE


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code
		_shaders[code] = shader
	return _shaders[code]


func _rect(units: Rect2) -> Rect2:
	return Rect2(units.position * _k, units.size * _k)


func _element() -> CardData.Element:
	return info.get("element", CardData.Element.NEUTRAL)


func _build() -> void:
	var combo: int = info.get("combo_type", -1)
	_frame = smooth(load(look.frame_path(_element(), combo)))

	_glow = Control.new()
	_glow.name = "Glow"
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shaded := ShaderMaterial.new()
	shaded.shader = _shader(GLOW_SHADER)
	_glow.material = shaded
	_glow.visible = false
	_glow.draw.connect(func() -> void:
		for spread: float in [2.5, 5.0, 8.0]:
			for i in 8:
				var at := Vector2.from_angle(TAU * i / 8.0) * spread * maxf(_k, 0.8)
				_glow.draw_texture_rect(_frame, Rect2(at * _glow_spread, size), false))
	add_child(_glow)

	var art := look.art_rect.grow(3)
	var text := look.text_rect
	# Dark behind everything the frame does not cover.
	var side := look.element_rect.position.x + 4
	_fill(_rect(Rect2(side, look.name_rect.position.y - 3, BASE.x - side * 2,
		text.end.y - look.name_rect.position.y)), PLATE, "Back")
	# The rules text, and how far up its plate has to grow.
	var box := _text_box(info.get("text", ""))
	var top: float = box["plate_top"]
	_build_art(_rect(art), top)
	add_child(_picture(_frame, Rect2(Vector2.ZERO, size), false))

	var rarity: int = info.get("rarity", -1)
	if rarity >= 0:
		_build_rarity(rarity as CardData.Rarity)
	if top >= 0.0:
		_fill(_rect(Rect2(text.position.x - 1, top, text.size.x + 2, text.end.y - top + 1)), PLATE, "TextPlate")
	_build_rules(box)
	if combo >= 0:
		var icon := combo_icon(combo as CardData.ComboType, _icon_side() * _k)
		var center := look.type_rect.get_center()
		if top >= 0.0:
			center.y = top # It rides on the grown plate, clear of the text.
		icon.position = center * _k - icon.size / 2.0
		var shade := _picture(icon.texture, Rect2(icon.position + Vector2(0, 2), icon.size), false)
		shade.modulate = Color(0, 0, 0, 0.75)
		add_child(shade)
		add_child(icon)
	_build_title()
	_build_cost()
	var element_side := (look.element_rect.size.x + 3) * _k
	var element_icon := _picture(load(ROOT + "icon_%s.png" % CardData.element_name(_element()).to_lower()),
		Rect2(look.element_rect.get_center() * _k - Vector2.ONE * element_side / 2.0, Vector2.ONE * element_side), true)
	element_icon.name = "ElementIcon"
	add_child(element_icon)
	_art_floor = minf(look.art_rect.end.y, top if top >= 0.0 else BASE.y) - 2.0
	_build_chip(_art_floor)
	if int(info.get("live", -1)) >= 0:
		var live := new_live_number()
		live.show_value(info["live"], info.get("live_base", info["live"]))
		add_live(live)


## A LiveNumber in the size for this card.
func new_live_number() -> LiveNumber:
	var live := LiveNumber.new()
	live.setup(maxi(24, roundi(34 * _k)))
	return live


## Bottom left of the picture: a full hand covers the right side.
func add_live(live: LiveNumber) -> void:
	add_child(live)
	live.position = Vector2((look.art_rect.position.x + 3) * _k, _art_floor * _k - live.plate_height())


func _icon_side() -> float:
	return DETONATE_ICON_SIDE if info.get("combo_type", -1) == CardData.ComboType.DETONATE else ICON_SIDE


## The glow behind an icon, in the color of its element.
static func back_of(element: CardData.Element) -> Texture2D:
	return load(ROOT + "art_bg_%s.png" % CardData.element_name(element).to_lower())


## The icon stays whole above a grown text plate, down to a smallest size.
func _build_art(rect: Rect2, plate_top: float) -> void:
	var picture: Texture2D = info.get("picture")
	var pixel: bool = info.get("pixel", false)
	var back := _picture(back_of(_element()), rect, true)
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.name = "ArtBack"
	add_child(back)
	if picture == null:
		var initials := _text(CardView._initials(info.get("title", "")), UiKit.heading_font(), maxi(12, roundi(34 * _k)), UiKit.INK)
		_put(initials, rect)
		return
	var room := rect.grow(-5.0 * _k)
	if plate_top >= 0.0:
		room.size.y = clampf(plate_top * _k - 2.0 * _k - room.position.y, minf(room.size.y, SMALLEST_ICON * _k), room.size.y)
	var art := _picture(picture if pixel else smooth(picture), room, pixel)
	art.name = "Art"
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(art)


## A thin rim in the rarity color around the art, and the gem (with its name on a wide card)
## on a tag in the top left corner of the art.
func _build_rarity(rarity: CardData.Rarity) -> void:
	var rim := Panel.new()
	rim.name = "Rarity"
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = UiKit.rarity_color(rarity)
	style.set_border_width_all(maxi(1, roundi(1.5 * _k)))
	style.set_corner_radius_all(2)
	rim.add_theme_stylebox_override("panel", style)
	var around := _rect(look.art_rect)
	rim.position = around.position
	rim.size = around.size
	add_child(rim)

	var wide := size.x >= WIDE
	var plate := PanelContainer.new()
	plate.name = "RarityPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(PLATE, 0.9)
	back.border_color = UiKit.rarity_color(rarity)
	back.border_width_right = 1
	back.border_width_bottom = 1
	back.corner_radius_bottom_right = 6
	back.content_margin_left = 2
	back.content_margin_right = 6 if wide else 3
	back.content_margin_top = 1
	back.content_margin_bottom = 2
	plate.add_theme_stylebox_override("panel", back)
	var big := info.has("text_size")
	var gem_side := 22 if big else (16 if size.x >= 130.0 else 11)
	plate.add_child(UiKit.rarity_tag(rarity, gem_side, 18 if big else 13) if wide else UiKit.rarity_gem(rarity, gem_side))
	add_child(plate)
	plate.position = around.position


## Where the rules text goes, its largest size and, when it does not fit the dark window at a
## readable size, the top (card units) of a plate growing up over the art.
func _text_box(text: String) -> Dictionary:
	var window := look.text_rect.grow(2)
	# Below the combo icon in the middle socket; `under` = what a larger icon takes on top of that.
	var under := (_icon_side() - ICON_SIDE) / 2.0
	var top := maxf(window.position.y, look.type_rect.get_center().y + 14.0 + under)
	window = Rect2(window.position.x, top, window.size.x, window.end.y - top)
	var largest := clampi(roundi(14 * _k), 9, 17)
	var smallest := clampi(roundi(12 * _k), 8, 13)
	var big: int = info.get("text_size", 0)
	if big > 0:
		largest = big + 2
		smallest = big
	var plate_top := -1.0
	# Icons take more room than measured; a big card never shrinks its text for that.
	var slack := 0.9 if big > 0 else 1.0
	if not _fits(text, Rect2(_rect(window).position, _rect(window).size * Vector2(slack, 1)), smallest):
		# A grown plate eats the picture, so its text gets smaller first.
		if big == 0:
			smallest = maxi(8, smallest - 2)
		plate_top = window.position.y - 16.0
		var limit := look.art_rect.position.y + (20.0 if big > 0 else PICTURE_ROOM)
		window = Rect2(window.position.x, plate_top + 17.0 + under, window.size.x, window.end.y - plate_top - 17.0 - under)
		while plate_top > limit and not _fits(text, Rect2(_rect(window).position, _rect(window).size * Vector2(slack, 1)), smallest):
			plate_top -= 2.0
			window = window.grow_individual(0, 2, 0, 0)
		# Very long text on a tiny card: rather a smaller picture than text past its box.
		while big == 0 and plate_top > look.art_rect.position.y + 40.0 and not _fits(text, _rect(window), 8):
			plate_top -= 2.0
			window = window.grow_individual(0, 2, 0, 0)
	return {"text": text, "rect": _rect(window), "size": largest, "plate_top": plate_top}


static func _fits(text: String, rect: Rect2, font_size: int) -> bool:
	# Icons and bold numbers are wider than the plain words, so measure with SemiBold.
	var font: Font = UiKit.heading_font()
	var measured := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size)
	# A wrapped line is measured with the space at its end.
	return measured.x <= rect.size.x + font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x and measured.y <= rect.size.y + 2


func _build_rules(box: Dictionary) -> void:
	var rect: Rect2 = box["rect"]
	var text: String = box["text"]
	var font_size: int = box["size"]
	while font_size > 7 and not _fits(text, rect, font_size):
		font_size -= 1
	var rules := RulesText.create(text, _element(), rect.size.x, font_size, UiKit.INK, true, true)
	rules.name = "Rules"
	rules.fit_content = false
	rules.add_theme_constant_override("line_separation", 0)
	rules.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	add_child(rules)
	rules.position = rect.position
	rules.size = rect.size
	# The real layout is only known in the tree: shrink until it fits, then center.
	rules.ready.connect(_fit_rules.bind(rules, text, rect, font_size), CONNECT_ONE_SHOT)


func _fit_rules(rules: RichTextLabel, text: String, rect: Rect2, font_size: int) -> void:
	while font_size > 7 and rules.get_content_height() > rect.size.y + 2:
		font_size -= 1
		RulesText.set_size(rules, font_size)
		RulesText.set_text(rules, text, _element(), true, true)
	var height := minf(rules.get_content_height(), rect.size.y + 2)
	rules.position.y = rect.get_center().y - height / 2.0
	rules.size.y = height


## The name on one line, or on two lines on its own plate when one would get unreadably small.
func _build_title() -> void:
	var title: String = info.get("title", "")
	var level: int = info.get("level", 1)
	if level > 1:
		title += " Lv%d" % level
	var rect := _rect(look.name_rect)
	var font: Font = UiKit.heading_font()
	var font_size := clampi(roundi(14.5 * _k), 10, 24 if info.has("text_size") else 17)
	var smallest := clampi(roundi(11 * _k), 9, 12)
	while font_size > smallest and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > rect.size.x:
		font_size -= 1
	if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= rect.size.x:
		var line := _text(title, font, font_size, UiKit.INK)
		line.name = "Title"
		_put(line, rect)
		_center_on(line, rect.get_center().y, font.get_height(font_size))
		return
	font_size = maxi(smallest, 10)
	while font_size > 8 and _lines(font, title, rect.size.x, font_size) > 2:
		font_size -= 1
	# Still too long, or one word wider than the line: tighter letters.
	var wide := _lines(font, title, rect.size.x, font_size) > 2
	for word in title.split(" "):
		wide = wide or font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > rect.size.x
	if wide:
		var tight := FontVariation.new()
		tight.base_font = font
		tight.spacing_glyph = -1
		font = tight
	var label := _text(title, font, font_size, UiKit.INK)
	label.name = "Title"
	label.clip_text = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.add_theme_constant_override("line_spacing", -3)
	var height := font_size * 2.0 + 5.0
	var top := maxf(1.0, rect.get_center().y - height / 2.0)
	_fill(Rect2(rect.position.x - 2, top, rect.size.x + 4, height), PLATE, "NamePlate")
	add_child(label) # Before the size: outside the tree the minimum height uses another font.
	label.position.x = rect.position.x - 1
	label.size.x = rect.size.x + 2
	_center_on(label, top + height / 2.0, height + 4)


## Outside the tree a Label's smallest height is that of the default font, so the asked height
## is refused and the text sinks: set it again once inside, and center on the height it got.
static func _center_on(label: Label, middle: float, height: float) -> void:
	var place := func() -> void:
		label.size.y = height
		label.position.y = middle - label.size.y / 2.0
	place.call()
	label.ready.connect(place, CONNECT_ONE_SHOT)


static func _lines(font: Font, text: String, width: float, font_size: int) -> int:
	# A little narrow: a Label breaks earlier than the font measures.
	var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width - 3.0, font_size).y
	return roundi(height / font.get_height(font_size))


func _build_cost() -> void:
	var center := look.cost_rect.get_center() * _k
	var portrait: Texture2D = info.get("portrait")
	if portrait != null:
		var side := 34.0 * _k
		var ring := Panel.new()
		ring.name = "PortraitRing"
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color("0c1418")
		style.border_color = Color("f0cf8e")
		style.set_border_width_all(maxi(1, roundi(2 * _k)))
		style.set_corner_radius_all(ceili(side))
		ring.add_theme_stylebox_override("panel", style)
		ring.position = center - Vector2.ONE * side / 2.0
		ring.size = Vector2.ONE * side
		add_child(ring)
		var face := _picture(smooth(portrait), Rect2(ring.position, ring.size).grow(-maxf(1.0, 2 * _k)), false)
		face.name = "Portrait"
		var shaded := ShaderMaterial.new()
		shaded.shader = _shader(ROUND_SHADER)
		face.material = shaded
		add_child(face)
		return
	var cost: String = info.get("cost", "")
	if cost == "":
		return
	var label := _text(cost, UiKit.title_font(), maxi(16, roundi(28 * _k)), COST_COLOR)
	label.name = "Cost"
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	var box := Vector2.ONE * 36.0 * _k
	_put(label, Rect2(center - box / 2.0, box))


## Uses ("3x") or the range of a hero skill, bottom left of the art. `bottom` in card units.
func _build_chip(bottom: float) -> void:
	var reach: int = info.get("range", 0)
	var text: String = str(reach) if reach > 0 else info.get("chip", "")
	if text == "":
		return
	var chip := PanelContainer.new()
	chip.name = "Chip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(PLATE, 0.88)
	style.content_margin_left = 4
	style.content_margin_right = 4
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	chip.add_child(row)
	if reach > 0:
		var arrow := UiKit.icon("range", 16)
		arrow.tooltip_text = "Range"
		row.add_child(arrow)
	row.add_child(_text(text, UiKit.title_font(), maxi(14, roundi(21 * _k)), UiKit.INK))
	add_child(chip)
	var height := chip.get_combined_minimum_size().y
	# Over a grown plate the left side is the rarity tag's, so the chip moves right.
	var left := (look.art_rect.position.x + 3) * _k
	if bottom < look.art_rect.end.y - 3.0:
		left = (look.art_rect.end.x - 3) * _k - chip.get_combined_minimum_size().x
	chip.position = Vector2(left, bottom * _k - height)


func _fill(rect: Rect2, color: Color, node_name: String) -> void:
	var fill := ColorRect.new()
	fill.name = node_name
	fill.color = color
	fill.position = rect.position
	fill.size = rect.size
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)


static func _picture(texture: Texture2D, rect: Rect2, pixel: bool) -> TextureRect:
	var out := TextureRect.new()
	out.texture = texture
	out.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.position = rect.position
	out.size = rect.size
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


func _text(text: String, font: Font, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, UiKit.MIN_TEXT_SIZE, color)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size) # May be below the usual minimum.
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## A one-line label centered on `rect` (it may be taller than the rect).
func _put(label: Label, rect: Rect2) -> void:
	label.clip_text = true
	add_child(label) # Before the size, see _build_title.
	var height := label.get_theme_font("font").get_height(label.get_theme_font_size("font_size"))
	label.position = Vector2(rect.position.x, rect.get_center().y - height / 2.0)
	label.size = Vector2(rect.size.x, height)
