class_name CardView
extends Control
## A card drawn with the Aseprite card template (art/cards): a frame per card kind,
## an art window with an element background, and text placed on the template slices.
## Full size is 2x the 96x144 template; compact (hand, deck lists) is 1.5x.
## Only combat cards get a frame. Heroes, items and skills use the same size and clicks,
## but are drawn as a loose picture with text (_build_piece).

signal pressed

const ART_DIR := "res://art/cards/"
const TEMPLATE_SIZE := Vector2(96, 144)
const FULL_SCALE := 2.0
const COMPACT_SCALE := 1.5
const FULL_SIZE := TEMPLATE_SIZE * FULL_SCALE
const COMPACT_SIZE := TEMPLATE_SIZE * COMPACT_SCALE
## Slice rects in template pixels (from art/cards/slices.json).
const SLICES := {
	"name": Rect2(8, 7, 59, 9),
	"energy": Rect2(76, 6, 12, 11),
	"tier": Rect2(39, 22, 18, 7),
	"art": Rect2(11, 34, 74, 51),
	"description": Rect2(10, 94, 76, 29),
	"element": Rect2(37, 123, 22, 21),
}
const ROMAN := ["I", "II", "III", "IV", "V"]
## The description never gets smaller than this; long texts grow up over the art instead.
const MIN_TEXT := 13
const MIN_TEXT_COMPACT := 10
## Card names never get smaller than this; longer ones take two lines.
const MIN_NAME := 11
## Highest the text may reach, in template px (the art starts at 34).
const TEXT_TOP_LIMIT := 46.0
## Hover this long (mouse) before the big text shows.
const HOVER_DELAY := 0.25
## Hold this long (touch or mouse) to show the big text instead of clicking.
const HOLD_DELAY := 0.4

static var _textures: Dictionary = {}

var card_data: CardData
var instance: CardInstance
var level: int = 1
var uses_left: int = -1
var interactive: bool = true
var compact: bool = false
## Hero cards can be flipped (right click) to show their combat stats on the back.
var flipped: bool = false
## When set, the card can be dragged onto the board.
var draggable: bool = false
## Grayed out (e.g. not enough energy). Hover keeps it gray.
var _hovered: bool = false
var _holding: bool = false
var _hold_shown: bool = false
var _touch_input: bool = false
var dimmed: bool = false:
	set(value):
		dimmed = value
		_apply_tint(false)


func setup(p_card: CardData, p_level: int = 1, p_interactive: bool = true, p_compact: bool = false) -> CardView:
	card_data = p_card
	level = p_level
	interactive = p_interactive
	compact = p_compact
	uses_left = p_card.max_uses if p_card.is_castable() and p_card.max_uses > 0 else -1
	_build()
	return self


func setup_instance(p_instance: CardInstance, p_interactive: bool = true, p_compact: bool = false) -> CardView:
	instance = p_instance
	setup(p_instance.data, p_instance.level, p_interactive, p_compact)
	uses_left = p_instance.uses_left
	_build()
	return self


static func _texture(file: String) -> Texture2D:
	if not _textures.has(file):
		var path := ART_DIR + file
		_textures[file] = load(path) if ResourceLoader.exists(path) else null
	return _textures[file]


static func _kind_file(kind: CardData.Kind) -> String:
	if kind == CardData.Kind.SKILL and not ResourceLoader.exists(ART_DIR + "frame_skill.png"):
		return "relic" # Until the art thread draws a skill frame.
	return String(CardData.Kind.keys()[kind]).to_lower()


static func _element_file(element: CardData.Element) -> String:
	return String(CardData.Element.keys()[element]).to_lower()


func _build() -> void:
	for child in get_children():
		child.queue_free()
	var s := COMPACT_SCALE if compact else FULL_SCALE
	custom_minimum_size = TEMPLATE_SIZE * s
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive or draggable else Control.MOUSE_FILTER_PASS
	tooltip_text = ""

	var element := _element_file(card_data.element)
	if not mouse_entered.is_connected(_hover_on):
		mouse_entered.connect(_hover_on)
		mouse_exited.connect(_hover_off)
	if not card_data.is_combat_card():
		if flipped and _is_hero():
			_build_back(s)
		else:
			_build_piece(s)
		return
	_add_texture(_texture("frame_%s.png" % _kind_file(card_data.kind)), Rect2(Vector2.ZERO, TEMPLATE_SIZE * s))
	_add_texture(_texture("art_bg_%s.png" % element), _slice("art", s))
	var art_texture := _art_texture()
	if art_texture != null:
		# Castable cards' own pictures fill the whole window. They are larger than it, so smooth scaling.
		var cover := card_data.is_castable() and card_data.art != null
		_add_texture(art_texture, _slice("art", s),
			TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
			CanvasItem.TEXTURE_FILTER_LINEAR if cover else CanvasItem.TEXTURE_FILTER_NEAREST)
	else:
		var initials := _label(_initials(card_data.display_name), int(14 * s), UiKit.INK)
		_place(initials, _slice("art", s), HORIZONTAL_ALIGNMENT_CENTER)
	_add_texture(_texture("icon_%s.png" % element), _slice("element", s))
	if UiKit.has_rarity(card_data):
		_add_rarity_rim(s)
		_add_rarity_tag(s)
	if card_data.has_combo_type():
		_add_type_tag(s)

	var name_text := card_data.display_name + (" Lv%d" % level if level > 1 else "")
	_place_name(name_text, _slice("name", s).grow_individual(-1.5 * s, 0, -s, 0), s)
	_place_fitted(str(_cost()), _slice("energy", s), int(8 * s), UiKit.SAND, HORIZONTAL_ALIGNMENT_CENTER, false)
	_place_fitted(_tier_text(), _slice("tier", s).grow(s), int(6 * s), UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	_place_description(s)


## The name on one line, or on two lines at MIN_NAME (on its own plate, a bit taller than the
## slice) when one line would get unreadably small.
func _place_name(text: String, rect: Rect2, s: float) -> void:
	var font := UiKit.text_font()
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MIN_NAME).x <= rect.size.x:
		_place_fitted(text, rect, int(8 * s), UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, false)
		return
	var label := _label(text, MIN_NAME, UiKit.INK)
	label.add_theme_font_size_override("font_size", MIN_NAME)
	# A word wider than the line gets tighter letters.
	for word in text.split(" "):
		if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, MIN_NAME).x > rect.size.x:
			var tight := FontVariation.new()
			tight.base_font = font
			tight.spacing_glyph = -1
			label.add_theme_font_override("font", tight)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.add_theme_constant_override("line_spacing", -4)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_shadow(label)
	var plate := ColorRect.new()
	plate.name = "NamePlate"
	plate.color = Color(0.07, 0.09, 0.1, 0.92)
	plate.position = Vector2(rect.position.x - 2, rect.get_center().y - 13)
	plate.size = Vector2(rect.size.x + 3, 26)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	add_child(label) # Before the size, see _place_fitted.
	label.position = Vector2(rect.position.x, plate.position.y - 3)
	label.size = Vector2(rect.size.x, 32)


## A thin line in the rarity color around the art window.
func _add_rarity_rim(s: float) -> void:
	var rim := Panel.new()
	rim.name = "Rarity"
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = Color(UiKit.rarity_color(card_data.rarity), 0.85)
	style.set_border_width_all(roundi(s))
	rim.add_theme_stylebox_override("panel", style)
	var rect := _slice("art", s).grow(s)
	rim.position = rect.position
	rim.size = rect.size
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rim)


## The gem, with the word on a full-size card, on a dark tag in the corner of the art window.
## Stays above TEXT_TOP_LIMIT, so a long text never covers it.
func _add_rarity_tag(s: float) -> void:
	var plate := PanelContainer.new()
	plate.name = "RarityPlate"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.1, 0.88)
	style.corner_radius_bottom_right = 5
	style.content_margin_left = 2
	style.content_margin_right = 2 if compact else 7
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	plate.add_theme_stylebox_override("panel", style)
	plate.position = _slice("art", s).position
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(UiKit.rarity_gem(card_data.rarity, 16) if compact else UiKit.rarity_tag(card_data.rarity, 16, 13))
	add_child(plate)


## Chain, Bridge or Detonate, under the rarity.
func _add_type_tag(s: float) -> void:
	var plate := PanelContainer.new()
	plate.name = "TypePlate"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.1, 0.88)
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_right = 5
	style.content_margin_left = 4
	style.content_margin_right = 6
	plate.add_theme_stylebox_override("panel", style)
	plate.position = _slice("art", s).position + Vector2(0, 22)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiKit.small_label(CardData.combo_type_name(card_data.combo_type), 12 if compact else 13,
		UiKit.combo_type_color(card_data.combo_type))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(label)
	add_child(plate)


## The rules text in its box. A text that would get too small there gets a taller box on a
## dark plate over the lower part of the art.
func _place_description(s: float) -> void:
	var text := _body_text()
	var rect := _slice("description", s).grow(-1.5 * s)
	var smallest := MIN_TEXT_COMPACT if compact else MIN_TEXT
	if not _wrap_fits(text, rect, smallest):
		rect = _slice("description", s).grow_individual(0, 0, 0, -1.5 * s)
		while rect.position.y > TEXT_TOP_LIMIT * s and not _wrap_fits(text, rect, smallest):
			rect = rect.grow_individual(0, s, 0, 0)
		var plate := ColorRect.new()
		plate.name = "TextPlate"
		plate.color = Color(0.07, 0.09, 0.1, 0.92)
		var back := rect.grow_individual(s, s, s, s)
		plate.position = back.position
		plate.size = back.size
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(plate)
	_place_fitted(text, rect, int(8 * s), UiKit.INK, HORIZONTAL_ALIGNMENT_CENTER, true)


static func _wrap_fits(text: String, rect: Rect2, font_size: int) -> bool:
	var measured := _measure(UiKit.heading_font(), text, rect.size.x, font_size, HORIZONTAL_ALIGNMENT_CENTER, true)
	return measured.x <= rect.size.x and measured.y <= rect.size.y + 2


## A hero, item or skill: no frame, just its picture, name, level and what it does.
func _build_piece(s: float) -> void:
	var side := (64.0 if _is_hero() else 48.0) * s
	var picture := PieceIcon.make_hero_picture(card_data, 63.0 * s, side, PieceIcon.is_hybrid(instance), level)
	side = picture.size.x
	picture.position = Vector2((TEMPLATE_SIZE.x * s - side) / 2.0, (33.5 if _is_hero() else 36.0) * s - side / 2.0)
	add_child(picture)
	var title := card_data.display_name
	if instance != null and _is_hero() and instance.origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(instance.origin)
		badge.position = picture.position + Vector2(side - badge.size.x, side - badge.size.y)
		badge.tooltip_text = instance.origin_name()
		add_child(badge)
	if instance != null and instance.part != null and card_data.kind == CardData.Kind.SKILL:
		var second := PieceIcon.make_picture(instance.part, side * 0.55)
		second.position = picture.position + Vector2(side * 0.7, side * 0.55)
		add_child(second)
		title = instance.base_name()
	_place_fitted(title, Rect2(Vector2(2, 66) * s, Vector2(92, 11) * s), int(9 * s), UiKit.INK,
		HORIZONTAL_ALIGNMENT_CENTER, false)
	# Without a grade the lines below move up and the text gets its room.
	var up := 0.0 if UiKit.has_rarity(card_data) else 9.0
	if UiKit.has_rarity(card_data):
		var line := CenterContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(UiKit.rarity_tag(card_data.rarity, 16, 12 if compact else 14))
		add_child(line)
		line.position = Vector2(0, 77 * s)
		line.size = Vector2(TEMPLATE_SIZE.x * s, 9 * s)
	var kind := "Passive" if card_data.is_passive() else CardData.kind_name(card_data.kind)
	if _is_hero():
		kind = "%d energy · %s%s" % [card_data.cost, "" if card_data.unit.hero_type == UnitData.HeroType.NONE else card_data.unit.type_name() + " ", UnitData.class_name_of(card_data.unit.unit_class)]
	_place_fitted("%s · Level %d" % [kind, level], Rect2(Vector2(2, 86 - up) * s, Vector2(92, 8) * s), int(6.5 * s),
		UiKit.kind_color(card_data.kind).lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER, false)
	_place_fitted(_body_text(), Rect2(Vector2(1, 96 - up) * s, Vector2(94, 47 + up) * s), int(8 * s), UiKit.INK,
		HORIZONTAL_ALIGNMENT_CENTER, true)


func _cost() -> int:
	return instance.get_cost() if instance != null else card_data.cost


## Level used for the effect text (spell perks can raise it).
func _effect_level() -> int:
	return instance.effect_level() if instance != null else level


func _is_hero() -> bool:
	return card_data.kind == CardData.Kind.HERO and card_data.unit != null


## The back of a hero card: name, then one row per combat stat.
func _build_back(s: float) -> void:
	var inner := Rect2(Vector2(9, 21) * s, Vector2(78, 102) * s)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.1, 0.12, 0.88)
	shade.position = inner.position
	shade.size = inner.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_place_fitted(card_data.display_name + (" Lv%d" % level if level > 1 else ""), _slice("name", s).grow_individual(-1.5 * s, 0, -s, 0),
		int(8 * s), UiKit.INK, HORIZONTAL_ALIGNMENT_LEFT, false)
	var rows := stat_rows()
	var row_height := inner.size.y / rows.size()
	for i in rows.size():
		var rect := Rect2(inner.position + Vector2(3 * s, i * row_height), Vector2(inner.size.x - 6 * s, row_height))
		var color: Color = rows[i][2]
		if rows[i].size() > 3:
			var side := row_height - 2.0
			_add_texture(_texture("icon_%s.png" % _element_file(rows[i][3])), Rect2(rect.position + Vector2(0, 1), Vector2(side, side)))
			_place_fitted("resist", rect.grow_individual(-side - 2, 0, 0, 0), int(6 * s), UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
		else:
			_place_fitted(rows[i][0], rect, int(6 * s), UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
		_place_fitted(rows[i][1], rect, int(6 * s), color, HORIZONTAL_ALIGNMENT_RIGHT, false)
	_add_texture(_texture("icon_%s.png" % _element_file(card_data.element)), _slice("element", s))


## Combat stats of this hero at its level, with items: [label, value, color] rows.
func stat_rows() -> Array:
	var u := card_data.unit
	var mult := CardDB.rules.level_multiplier(level) if CardDB.rules != null else 1.0
	var own := CardDB.rules.own_element_resist if CardDB.rules != null else 0
	var hp := int(round(u.hp_at(level, mult)))
	var attack := int(round(u.attack_at(level, mult)))
	var interval := u.attack_interval * UnitData.attack_tempo
	if instance != null:
		for item in instance.items:
			hp += item.data.bonus_hp * item.level
			attack += item.data.bonus_attack * item.level
			if item.data.bonus_attack_speed != 0:
				interval *= maxf(1.0 - item.data.bonus_attack_speed * item.level / 100.0, 0.2)
	var growth := u.hero_class if u.hero_class != null else HeroClassData.new()
	var up := level - 1 if u.hero_class != null else 0
	var rows: Array = [
		["HP", str(hp), UiKit.INK],
		["Attack", str(attack), UiKit.INK],
		["Attack speed", "%.1fs" % interval, UiKit.INK],
		["Range", str(u.attack_range), UiKit.INK],
		["Crit chance", "%d%%" % (u.crit_chance + growth.crit_growth * up), UiKit.INK],
		["Magic damage", "+%d%%" % (u.magic_power + growth.magic_growth * up), UiKit.INK],
		["Damage resist", "%d%%" % (u.armor + growth.armor_growth * up), UiKit.INK],
		["Magic resist", "%d%%" % (u.magic_resist + growth.magic_resist_growth * up), UiKit.INK],
	]
	for element: CardData.Element in CardData.ELEMENTS:
		var value := u.resist_for(element, own) + growth.resist_growth * up
		var color := Color("7fd69c") if value > 0 else (Color("ff6b6b") if value < 0 else UiKit.INK)
		rows.append(["%s resist" % CardData.element_name(element), "%d%%" % value, color, element])
	return rows


func _slice(slice_name: String, s: float) -> Rect2:
	var r: Rect2 = SLICES[slice_name]
	return Rect2(r.position * s, r.size * s)


func _add_texture(texture: Texture2D, rect: Rect2,
		stretch: TextureRect.StretchMode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		filter: CanvasItem.TextureFilter = CanvasItem.TEXTURE_FILTER_NEAREST) -> void:
	if texture == null:
		return
	var tex := TextureRect.new()
	tex.texture = texture
	tex.texture_filter = filter
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = stretch
	tex.position = rect.position
	tex.size = rect.size
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex)


func _place(label: Label, rect: Rect2, align: HorizontalAlignment) -> void:
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	_add_shadow(label)
	add_child(label)


func _add_shadow(label: Label) -> void:
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)


## Places text in a slice, centered vertically on the real text height so it sits nicely
## inside the template box, at the largest size (<= max_size + 1) that fits. Wrapped text is
## rules text: it gets colors and element icons (RulesText).
func _place_fitted(text: String, rect: Rect2, max_size: int, color: Color, align: HorizontalAlignment, wrap: bool) -> void:
	var font: Font = UiKit.text_font()
	# Icons and bold numbers are wider than the plain words, so measure with SemiBold.
	var measure_font: Font = UiKit.heading_font() if wrap else font
	var font_size := max_size + 1
	var text_size := _measure(measure_font, text, rect.size.x, font_size, align, wrap)
	while font_size > 8:
		# Single lines may use the font's empty ascent/descent space beyond the box.
		var max_height := rect.size.y + 2 if wrap else rect.size.y * 1.6
		if text_size.x <= rect.size.x and text_size.y <= max_height:
			break
		font_size -= 1
		text_size = _measure(measure_font, text, rect.size.x, font_size, align, wrap)
	if wrap:
		var rules := RulesText.create(text, card_data.element, rect.size.x, font_size, color,
			align == HORIZONTAL_ALIGNMENT_CENTER, true)
		rules.fit_content = false
		rules.add_theme_constant_override("line_separation", 0)
		rules.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		add_child(rules)
		rules.position = rect.position
		rules.size = rect.size
		# The real layout is only known in the tree: shrink until it fits, then center.
		rules.ready.connect(_fit_rules.bind(rules, text, rect, font_size, align), CONNECT_ONE_SHOT)
		return
	var label := _label(text, font_size, color)
	label.add_theme_font_size_override("font_size", font_size) # May be below the usual minimum.
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true # Else the unscaled text can widen the label and shift it.
	_add_shadow(label)
	add_child(label) # Before the size: outside the tree the minimum height uses another font.
	var height := font.get_height(font_size)
	label.position = Vector2(rect.position.x, rect.get_center().y - height / 2.0)
	label.size = Vector2(rect.size.x, height)


func _fit_rules(rules: RichTextLabel, text: String, rect: Rect2, font_size: int, align: HorizontalAlignment) -> void:
	while font_size > 7 and rules.get_content_height() > rect.size.y + 2:
		font_size -= 1
		RulesText.set_size(rules, font_size)
		RulesText.set_text(rules, text, card_data.element, align == HORIZONTAL_ALIGNMENT_CENTER, true)
	var height := minf(rules.get_content_height(), rect.size.y + 2)
	rules.position.y = rect.get_center().y - height / 2.0
	rules.size.y = height


static func _measure(font: Font, text: String, width: float, font_size: int, align: HorizontalAlignment,
		wrap: bool) -> Vector2:
	if not wrap:
		return font.get_string_size(text, align, -1, font_size)
	return font.get_multiline_string_size(text, align, width, font_size)


## Card art, the hero's unit sprite, or a flask for spells without art.
func _art_texture() -> Texture2D:
	if card_data.art != null:
		return card_data.art
	if card_data.kind == CardData.Kind.HERO and card_data.unit != null and card_data.unit.art != null:
		return card_data.unit.art
	if card_data.kind == CardData.Kind.SKILL:
		var icon := "skill_icon_%s.png" % _element_file(card_data.element)
		if ResourceLoader.exists(ART_DIR + icon):
			return _texture(icon)
	if card_data.is_castable():
		return _texture("flask_%s.png" % _element_file(card_data.element))
	return null


## Tier box: level for heroes and items, uses left for spells, "!" for curses.
func _tier_text() -> String:
	if card_data.kind == CardData.Kind.CURSE:
		return "!"
	if card_data.is_castable():
		return "%dx" % uses_left if uses_left >= 0 else "∞"
	return ROMAN[clampi(level - 1, 0, ROMAN.size() - 1)]


## The big readout for a hero, item or skill that is not drawn as a CardView (PieceIcon).
static func show_piece_readout(control: Control, piece: CardInstance) -> void:
	var view := CardView.new()
	view.instance = piece
	view.card_data = piece.data
	view.level = piece.level
	view.interactive = false
	view._show_readout_at(control)
	view.free()


func _tooltip() -> String:
	var text := "%s (%s)\n%s\n%s" % [card_data.display_name, _kind_line(), card_data.build_description(_effect_level()),
		"" if card_data.is_castable() else "%s · %s" % [CardData.element_name(card_data.element), CardData.rarity_name(card_data.rarity)]]
	if card_data.kind == CardData.Kind.HERO and card_data.unit != null:
		var u := card_data.unit
		text = "%s (%s)" % [card_data.display_name, _kind_line()]
		if u.hero_class != null:
			text += "\n" + "\n".join(u.skill_lines(level, instance.active_skills(false) if instance != null else HeroSkill.default_picks(level)))
		elif u.has_ability():
			text += "\n" + u.ability_text(level)
		for effect in u.on_hit_effects:
			if effect != null:
				text += "\nPassive: on hit, " + effect.describe(level - 1).to_lower() + "."
		var stats: PackedStringArray = []
		for row in stat_rows():
			stats.append("%s %s" % [row[0], row[1]])
		text += "\n\n" + " · ".join(stats) + "\n%d gear slot%s for skills" % [level, "" if level == 1 else "s"]
	if card_data.kind == CardData.Kind.SKILL and not card_data.is_passive():
		text += "\nMana %d. Two active skills of different elements on one hero fuse:" % card_data.skill_mana
		for combo in BattleSim.combos:
			if combo.element_a == card_data.element or combo.element_b == card_data.element:
				var other := combo.element_b if combo.element_a == card_data.element else combo.element_a
				text += "\n+ %s = %s" % [CardData.element_name(other), combo.display_name]
	if instance != null and instance.part != null:
		var body := _base_body_text()
		if _is_hero() and card_data.unit.hero_class != null:
			body = "\n".join(instance.skill_lines()) # With the full text of each.
		return "%s (%s)\n%s" % [instance.get_display_name(), _kind_line(), body + instance.perk_text()]
	if instance != null:
		text += instance.perk_text()
	return text


static func _initials(text: String) -> String:
	var parts := text.split(" ", false)
	var out := ""
	for part in parts.slice(0, 2):
		out += part.left(1)
	return out.to_upper()


func _kind_line() -> String:
	match card_data.kind:
		CardData.Kind.HERO:
			if card_data.unit == null:
				return "Hero"
			return "Hero · %s%s · %s" % ["" if card_data.unit.hero_type == UnitData.HeroType.NONE else card_data.unit.type_name() + " ", UnitData.class_name_of(card_data.unit.unit_class), UnitData.zone_name(card_data.unit.preferred_zone)]
		CardData.Kind.ITEM:
			return "Item"
		CardData.Kind.SKILL:
			return "Passive skill" if card_data.is_passive() else "Active skill · " + CardData.combo_type_name(card_data.combo_type)
		CardData.Kind.CURSE:
			return "Curse · remove at shop or rest"
		_:
			return "%s · %s · %s" % [CardData.kind_name(card_data.kind), CardData.combo_type_name(card_data.combo_type), ("%d uses left" % uses_left) if uses_left >= 0 else "unlimited"]


func _body_text() -> String:
	return _base_body_text() + _perk_names()


func _perk_names() -> String:
	if instance == null or instance.perks.is_empty():
		return ""
	var names: PackedStringArray = []
	for perk in instance.perks:
		names.append(perk.display_name)
	return "\n+ " + ", ".join(names)


func _base_body_text() -> String:
	if instance != null and instance.part != null:
		if _is_hero():
			if card_data.unit.hero_class != null and instance.part.unit.hero_class != null:
				var lines: PackedStringArray = [_skill_names(false), _skill_names(true)]
				var fusion := CardDB.fusion_of(card_data.unit)
				if fusion != null:
					lines.insert(0, fusion.display_name)
				return "\n".join(lines)
			return "\n".join(HeroPanel.hero_lines(instance))
		return instance.get_description().trim_suffix(instance.perk_text())
	if card_data.kind == CardData.Kind.HERO and card_data.unit != null and card_data.description == "":
		return _hero_front_text()
	return card_data.build_description(_effect_level())


func _skill_names(of_part: bool) -> String:
	var unit := instance.part.unit if of_part else card_data.unit
	var names: PackedStringArray = []
	for index in instance.active_skills(of_part):
		names.append(unit.skill_names[index])
	return ", ".join(names)


## Front of a hero card: what its ability and passive do. Stats are on the back.
func _hero_front_text() -> String:
	var u := card_data.unit
	if u.hero_class != null:
		var lines: PackedStringArray = []
		for index in (instance.active_skills(false) if instance != null else HeroSkill.default_picks(level)):
			lines.append("%s: %s" % [u.skill_names[index], HeroSkill.describe_short(u, index, level, u.skill_power_at(level))])
		return "\n".join(lines)
	var parts: PackedStringArray = []
	if u.has_ability():
		var effects: PackedStringArray = []
		for effect in u.ability_effects:
			if effect != null:
				effects.append(effect.describe(level - 1))
		parts.append("%s: %s." % [u.ability_name, ". ".join(effects)])
	var passive: PackedStringArray = []
	for effect in u.on_hit_effects:
		if effect != null:
			passive.append(effect.describe(level - 1))
	if not passive.is_empty():
		parts.append("Passive: on hit, %s." % ", ".join(passive).to_lower())
	if parts.is_empty():
		return _hero_stats(false)
	return "\n".join(parts)


## Hero stats; `full` adds range, speed, item slots and on-hit effects (for tooltips).
func _hero_stats(full: bool) -> String:
	var u := card_data.unit
	var mult := CardDB.rules.level_multiplier(level) if CardDB.rules != null else 1.0
	var text := "HP %d  ATK %d" % [int(round(u.hp_at(level, mult))), int(round(u.attack_at(level, mult)))]
	if full:
		text += "\nRange %d · %.1fs · %s\n%d item slot%s" % [u.attack_range, u.attack_interval * UnitData.attack_tempo,
			UnitData.zone_name(u.preferred_zone), level, "" if level == 1 else "s"]
		for effect in u.on_hit_effects:
			if effect != null:
				text += "\nOn hit: " + effect.describe(level - 1)
	return text


func _label(text: String, size: int, color: Color) -> Label:
	var l := UiKit.label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _hover_on() -> void:
	_hovered = true
	z_index = 1 # On top of overlapping cards in the hand.
	_apply_tint(true)
	if _touch_input:
		return
	await get_tree().create_timer(HOVER_DELAY).timeout
	if is_instance_valid(self) and _hovered and not _touch_input:
		show_readout()


func _hover_off() -> void:
	_hovered = false
	z_index = 0
	_apply_tint(false)
	if not _hold_shown:
		hide_readout()


func _apply_tint(hovered: bool) -> void:
	var base := Color(0.55, 0.55, 0.55) if dimmed else Color.WHITE
	modulate = base * (Color(1.15, 1.15, 1.15) if hovered else Color.WHITE)


## Big readable text for this card (see CardReadout).
func show_readout() -> void:
	if is_inside_tree():
		_show_readout_at(self)


func _show_readout_at(control: Control) -> void:
	var lines := _tooltip().split("\n", true, 1)
	var title := card_data.display_name + (" Lv%d" % level if level > 1 else "")
	var subtitle := _kind_line()
	if not card_data.is_gear():
		subtitle += " · %d energy" % _cost()
	if card_data.is_castable():
		subtitle += "\n%s · %s" % [CardData.rarity_name(card_data.rarity), CardData.element_name(card_data.element)]
	elif UiKit.has_rarity(card_data):
		subtitle += " · " + CardData.rarity_name(card_data.rarity)
	if _is_hero() and interactive:
		subtitle += " · right click: flip"
	var body := lines[1] if lines.size() > 1 else ""
	CardReadout.show_for(control, title, subtitle, body.strip_edges(), UiKit.kind_color(card_data.kind),
		card_data.element, card_data.flavor_text)


func hide_readout() -> void:
	CardReadout.hide_for(self)


func _exit_tree() -> void:
	hide_readout()


## Clicks fire on release, so holding a card (touch) can show its text instead.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_touch_input = event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed and _is_hero():
		flipped = not flipped
		_build()
		accept_event()
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_holding = true
		_hold_shown = false
		await get_tree().create_timer(HOLD_DELAY).timeout
		if is_instance_valid(self) and _holding and _touch_input:
			_hold_shown = true
			show_readout()
	else:
		var was_click := _holding and not _hold_shown
		_holding = false
		if _hold_shown:
			_hold_shown = false
			hide_readout()
		if was_click and interactive and get_global_rect().has_point(event.global_position):
			accept_event()
			pressed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_holding = false
		hide_readout()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable or instance == null:
		return null
	var preview := CardView.new().setup_instance(instance, false, true)
	preview.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(preview)
	return {"card": instance}
