class_name PlaceChoice
extends Button
## A big upright icon tile for a choice at a place on the map (campfire, well), with static
## helpers for those scenes: the painted background, your heroes around it and coin prices.

const SIZE := Vector2(232, 236)
## Where the tile row starts; it stays above the roof of the well.
const ROW_TOP := 114.0
const PLACE_DIR := "res://art/places/"
const ICON_DIR := "res://art/icons/"
## Too little gold.
const SHORT_COLOR := Color("ff9a8c")
const MAX_HEROES := 4
## Trim and inner line of the portrait frame.
const FRAME_EDGE := 8.0
## The row of portraits with their HP, at the bottom of a place.
const HP_PORTRAIT := 72.0
const HP_ROW_Y := 606.0
const MAX_PORTRAITS := 7
const MAX_HEAL_ROWS := 3

var _column: VBoxContainer


static func picture(icon_name: String, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(ICON_DIR + icon_name + ".png")
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func setup(icon_name: String, title: String, primary: bool = false, icon_side: int = 96) -> PlaceChoice:
	TealTheme.install()
	custom_minimum_size = SIZE
	var fill := UiKit.BUTTON if primary else UiKit.PANEL
	var trim := UiKit.GOLD if primary else UiKit.TRIM
	add_theme_stylebox_override("normal", PixelFrame.create(fill, trim, 2, true))
	add_theme_stylebox_override("hover", PixelFrame.create(fill.lightened(0.1), Color("fff6dc") if primary else UiKit.GOLD, 3, true))
	add_theme_stylebox_override("pressed", PixelFrame.create(fill.darkened(0.25), UiKit.GOLD, 3, true))
	add_theme_stylebox_override("disabled", PixelFrame.create(UiKit.DISABLED_FILL, UiKit.DISABLED_TRIM, 2, true))
	_column = VBoxContainer.new()
	_column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", 6)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	_column.add_child(picture(icon_name, icon_side))
	var name_label := UiKit.heading(title, 26, Color("fff0cc"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.fit_label(name_label, SIZE.x - 24, 17)
	_column.add_child(name_label)
	return self


## A short line under the name, optionally behind a small icon (UiKit.icon).
func add_line(text: String, icon_name: String = "", color: Color = UiKit.INK) -> PlaceChoice:
	var label := UiKit.label(text, 17, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if icon_name == "":
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = SIZE.x - 28
		_column.add_child(label)
		return self
	var row := _row()
	row.add_child(UiKit.icon(icon_name))
	row.add_child(label)
	return self


## A longer description, with the element colors of rules text.
func add_rules(text: String) -> PlaceChoice:
	var rules := RulesText.create(text, CardData.Element.NEUTRAL, SIZE.x - 28, 15, UiKit.INK, true)
	rules.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_column.add_child(rules)
	return self


func add_price(price: int) -> PlaceChoice:
	var row := _row()
	row.name = "Price"
	row.add_child(UiKit.icon("coin"))
	row.add_child(UiKit.heading(str(price), 20, UiKit.GOLD if RunState.gold >= price else SHORT_COLOR))
	return self


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(row)
	return row


## The centered row that holds the tiles.
static func tile_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = ROW_TOP
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


## The painted place (art/places/<place>.png, 640x360 shown at 2x) behind a screen.
static func add_place(parent: Control, place: String) -> void:
	var back := TextureRect.new()
	back.name = "Place"
	back.texture = load(PLACE_DIR + place + ".png")
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Up to four of your heroes with unit art, feet on the ground, facing the middle.
## `spots` are [x, direction] pairs, filled in order (`heroes` empty = all of yours).
## Returns hero -> its TextureRect.
static func add_heroes(parent: Control, spots: Array, feet_y: float = 602.0, heroes: Array[CardInstance] = []) -> Dictionary:
	var placed := 0
	var seated := {}
	for hero in heroes if not heroes.is_empty() else RunState.heroes():
		var art: Texture2D = hero.data.unit.art if hero.data.unit != null else null
		if placed >= mini(MAX_HEROES, spots.size()) or not UnitSprite.has_directions(art):
			continue
		art = UnitSprite.look_art(art, hero.level, PieceIcon.is_hybrid(hero))
		var path := art.resource_path.get_base_dir().path_join("%s.png" % spots[placed][1])
		var texture: Texture2D = load(path) if ResourceLoader.exists(path) else art
		var image := texture.get_image()
		var used := image.get_used_rect() if image != null else Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
		var rect := TextureRect.new()
		rect.name = "Hero%d" % placed
		rect.texture = texture
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.size = texture.get_size() * 2.0
		rect.position = Vector2(spots[placed][0] - (used.position.x + used.size.x / 2.0) * 2.0,
			feet_y - used.end.y * 2.0).snapped(Vector2(2, 2))
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(rect)
		seated[hero] = rect
		placed += 1
	return seated


## The portrait of a hero in the frame of the tiles: brass trim with a diamond on each corner.
## Without a portrait the usual disc lies in the frame.
static func framed_portrait(hero: CardInstance, side: float) -> Panel:
	var frame := Panel.new()
	frame.name = "Portrait"
	frame.custom_minimum_size = Vector2(side, side)
	frame.size = frame.custom_minimum_size
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.tooltip_text = "%s, level %d" % [hero.base_name(), hero.level]
	frame.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2, true))
	var inside := side - 2.0 * FRAME_EDGE
	var portrait := UnitSprite.portrait_of(hero.data.unit.art)
	if portrait == null:
		var disc := PieceIcon.make_picture(hero.data, inside - 8.0, PieceIcon.is_hybrid(hero), hero.level)
		disc.position = ((frame.size - disc.size) / 2.0).round()
		frame.add_child(disc)
		return frame
	var picture := TextureRect.new()
	picture.texture = portrait
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.position = Vector2(FRAME_EDGE, FRAME_EDGE)
	picture.size = Vector2(inside, inside)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	return frame


## HP and max HP the hero would fight with now, after healing `healed` (part of max HP).
static func health(hero: CardInstance, healed: float = 0.0) -> Vector2i:
	var wound := hero.wound
	hero.wound = maxf(wound - healed, 0.0)
	var unit := RunState.preview_unit(hero)
	hero.wound = wound
	return Vector2i(unit.hp, unit.max_hp)


## A portrait per hero with its HP bar and number below; wounded ones in red.
static func add_health_row(parent: Control) -> HBoxContainer:
	var heroes := RunState.heroes()
	var hurt := heroes.filter(func(h: CardInstance) -> bool: return h.wound > 0.0)
	var ordered: Array = hurt + heroes.filter(func(h: CardInstance) -> bool: return h.wound <= 0.0)
	var row := HBoxContainer.new()
	row.name = "Portraits"
	row.position = Vector2(0, HP_ROW_Y)
	row.size = Vector2(1280, HP_PORTRAIT + 32)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	for hero: CardInstance in ordered.slice(0, MAX_PORTRAITS):
		row.add_child(_health_portrait(hero))
	return row


static func _health_portrait(hero: CardInstance) -> VBoxContainer:
	var hp := health(hero)
	var portrait := framed_portrait(hero, HP_PORTRAIT)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.tooltip_text += "\n%d/%d HP" % [hp.x, hp.y]
	var column := hp_meter(hp, HP_PORTRAIT + 14)
	column.add_child(portrait)
	column.move_child(portrait, 0)
	return column


## An HP bar with "hp/max" on a plate below it (`hp` as from health()); red when wounded.
static func hp_meter(hp: Vector2i, width: float) -> VBoxContainer:
	var hurt := hp.x < hp.y
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := ProgressBar.new()
	bar.name = "HpBar"
	bar.show_percentage = false
	bar.max_value = hp.y
	bar.value = hp.x
	bar.custom_minimum_size = Vector2(width, 12)
	bar.add_theme_stylebox_override("fill", TealTheme.bar_fill(UiKit.RUST.lightened(0.15) if hurt else Color("5fae6c")))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar)
	var plate := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiKit.BACKGROUND, 0.85)
	style.set_corner_radius_all(4)
	plate.add_theme_stylebox_override("panel", style)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var value := UiKit.stat("heart", "%d/%d" % [hp.x, hp.y], 15, UiKit.WORSE if hurt else UiKit.INK)
	value.name = "Hp"
	value.alignment = BoxContainer.ALIGNMENT_CENTER
	plate.add_child(value)
	column.add_child(plate)
	return column


## A line per wounded hero: "Name 40 → 90" when `healed` of its max HP comes back.
func add_heal_lines(healed: float) -> PlaceChoice:
	var hurt := RunState.heroes().filter(func(h: CardInstance) -> bool: return h.wound > 0.0)
	for hero: CardInstance in hurt.slice(0, MAX_HEAL_ROWS):
		var now := health(hero)
		var row := _row()
		row.name = "Heal_%d" % hero.uid
		var name_label := UiKit.label(hero.base_name(), 15, UiKit.INK)
		UiKit.fit_label(name_label, 108, 11)
		row.add_child(name_label)
		row.add_child(UiKit.heading("%d → %d" % [now.x, health(hero, healed).x], 16, UiKit.BETTER))
	if hurt.size() > MAX_HEAL_ROWS:
		add_line("+%d more" % (hurt.size() - MAX_HEAL_ROWS), "", UiKit.INK)
	return self


## A soft light at `center` that flickers.
static func add_flicker(parent: Control, center: Vector2, color: Color) -> void:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([color, Color(color, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var light := TextureRect.new()
	light.texture = texture
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.size = Vector2(440, 260)
	light.position = center - light.size / 2.0
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = material
	parent.add_child(light)
	var tween := light.create_tween().set_loops()
	for step: Array in [[1.0, 0.18], [0.6, 0.12], [0.85, 0.22], [0.5, 0.16], [0.9, 0.2]]:
		tween.tween_property(light, "modulate:a", step[0], step[1])
