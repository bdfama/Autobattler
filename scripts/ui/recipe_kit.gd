class_name RecipeKit
extends RefCounted
## What the recipe widgets share: element icons, the order known of a recipe, sounds, texts.


static func icon(element: int, side: int, alpha: float = 1.0) -> TextureRect:
	var rect := MultView.element_icon(element, side)
	rect.size = Vector2(side, side)
	rect.modulate.a = alpha
	rect.tooltip_text = CardData.element_name(element as CardData.Element)
	return rect


## The "?" in place of an element that is still secret.
static func unknown(side: int) -> Label:
	var mark := UiKit.small_label("?", roundi(side * 0.85), UiKit.MUTED)
	mark.name = "Unknown"
	mark.add_theme_font_override("font", UiKit.title_font())
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.custom_minimum_size = Vector2(side, side)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = UiKit.OUTLINE
	back.border_color = UiKit.DISABLED_TRIM
	back.set_border_width_all(2)
	back.set_corner_radius_all(side)
	mark.add_theme_stylebox_override("normal", back)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


## The four elements of a recipe: the order as far as `order` cards, the rest sorted and dimmed.
static func icon_row(recipe: RecipeData, order: int, side: int, gap: int = 3) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Elements"
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sequence: Array = recipe.order.slice(0, order)
	var rest: Array = recipe.missing(sequence)
	for element: int in sequence:
		row.add_child(icon(element, side))
	for element: int in rest:
		var dimmed := icon(element, side, 0.45)
		dimmed.name = "Dim"
		row.add_child(dimmed, true)
	return row


static func text_label(text: String, size: int, color: Color, font: Font = null) -> Label:
	var label := UiKit.small_label(text, size, color)
	label.add_theme_font_override("font", font if font != null else UiKit.text_font())
	return label


## A line in the pixel font with a hard shadow, for the big words.
static func big_label(text: String, size: int, color: Color) -> Label:
	var label := text_label(text, size, color, UiKit.title_font())
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_shadow_color", UiKit.OUTLINE)
	var shift := maxi(2, size / 18)
	label.add_theme_constant_override("shadow_offset_x", shift)
	label.add_theme_constant_override("shadow_offset_y", shift)
	return label


static func hits_text(recipe: RecipeData) -> String:
	return "All enemies." if recipe.hits_all else "One enemy."


## How much harder `recipe` hits by this run's upgrades, in percent (as RecipeRules.upgrade_factor).
static func upgrade_percent(recipe: RecipeData) -> int:
	var bonus := RunState.rules.recipe_level_bonus * (int(RunState.recipe_levels.get(recipe.id, 1)) - 1)
	var seen: Array[int] = []
	for element: int in recipe.order:
		if not seen.has(element):
			seen.append(element)
			bonus += RunState.rules.recipe_element_bonus * int(RunState.recipe_elements.get(element, 0))
	return roundi(bonus * 100.0)


## "x1.2" for 1.2, "x2" for 2.0.
static func factor_text(value: float) -> String:
	return "x%s" % String.num(value, 2)


static func wheel_range(wheel: PackedFloat32Array) -> String:
	var low := wheel[0]
	var high := wheel[0]
	for value in wheel:
		low = minf(low, value)
		high = maxf(high, value)
	return "%s to %s" % [factor_text(snappedf(low, 0.01)), factor_text(snappedf(high, 0.01))]


## The colors of a wheel, from its lowest to its highest value; a richer wheel is warmer.
static func wheel_colors(wheel: PackedFloat32Array) -> Array[Color]:
	var high := 0.0
	for value in wheel:
		high = maxf(high, value)
	if high >= 2.9:
		return [Color("7a2f1c"), Color("d4622c"), Color("ffd23c")]
	if high >= 1.9:
		return [Color("1f6a72"), Color("38a89d"), Color("ffd23c")]
	return [Color("4b5d68"), Color("7f97a3"), Color("c9d8de")]


static func class_id() -> StringName:
	return RunState.player_class.id if RunState.player_class != null else &""


## The book of the Player of this run.
static func book() -> RecipeBook:
	return SaveManager.recipe_book(class_id())
