class_name PlaceChoice
extends RefCounted
## Static helpers for places and heroes: the painted background, a framed portrait, an HP meter and
## the colour of a price you can't pay.

const PLACE_DIR := "res://art/places/"
## Too little gold.
const SHORT_COLOR := Color("ff9a8c")
## Trim and inner line of the portrait frame.
const FRAME_EDGE := 8.0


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
	var picture := PortraitView.create(hero.data.unit, Vector2(inside, inside), hero.origin, UnitSprite.merged_look(hero))
	if picture == null:
		var disc := PieceIcon.make_picture(hero.data, inside - 8.0, UnitSprite.merged_look(hero), hero.level)
		disc.position = ((frame.size - disc.size) / 2.0).round()
		frame.add_child(disc)
		return frame
	picture.position = Vector2(FRAME_EDGE, FRAME_EDGE)
	frame.add_child(picture)
	return frame


## HP and max HP the hero would fight with now, after healing `healed` (part of max HP).
static func health(hero: CardInstance, healed: float = 0.0) -> Vector2i:
	var wound := hero.wound
	hero.wound = maxf(wound - healed, 0.0)
	var unit := RunState.preview_unit(hero)
	hero.wound = wound
	return Vector2i(unit.hp, unit.max_hp)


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
