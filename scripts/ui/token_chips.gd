class_name TokenChips
extends RefCounted
## The status chips over a unit (an icon with its number), their rows over a UnitToken and
## the wrapping hover text. YouBar draws its statuses with the same chips.

## Status chips: a small icon with the stacks in the status color, at most three rows of three.
const CHIP_ICON := 16
const CHIP_HEIGHT := 18.0
const CHIPS_PER_ROW := 3
const CHIP_ROWS := 3
const TOOLTIP_WIDTH := 280.0


## The chips of the token's Shield, Block and statuses, and their names in its tooltip.
static func rebuild(token: UnitToken) -> void:
	for child in token._chips.get_children():
		token._chips.remove_child(child)
		child.queue_free()
	var names: PackedStringArray = []
	var entries: Array = []
	if token._shield > 0:
		names.append(ShieldLook.tip(token._shield))
		entries.append([ShieldLook.BADGE, token._shield])
	if token._block > 0:
		names.append(BlockShields.tip(token._block))
		if not BlockShields.block_is_hits:
			entries.append([-1, token._block])
	for status in token._statuses:
		names.append(UnitToken.status_label(status, token._statuses[status]))
		entries.append([status, token._statuses[status]])
	token.tooltip_text = token._base_tooltip if names.is_empty() else token._base_tooltip + "\n" + ", ".join(names)
	TokenHud.place(token)
	var shown := mini(entries.size(), CHIPS_PER_ROW * CHIP_ROWS)
	for row in ceili(shown / float(CHIPS_PER_ROW)):
		var chips: Array[Control] = []
		var width := 0.0
		for i in range(row * CHIPS_PER_ROW, mini((row + 1) * CHIPS_PER_ROW, shown)):
			# More than fit: the last chip says so.
			var more := i == shown - 1 and entries.size() > shown
			var chip := more_chip() if more else status_chip(entries[i][0], entries[i][1])
			if not more:
				chip.set_meta(&"status", entries[i][0])
			chips.append(chip)
			width += chip.size.x
		var left := -width / 2.0
		for chip in chips:
			chip.position = Vector2(left, TokenHud.chips_bottom(token) - (row + 1) * CHIP_HEIGHT).floor()
			left += chip.size.x
			token._chips.add_child(chip)


## The hover text wraps, so it never covers half the field.
static func tooltip(for_text: String) -> Object:
	var label := UiKit.label(for_text, 15, UiKit.INK)
	var font := UiKit.text_font()
	var widest := 0.0
	for line in for_text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = minf(ceilf(widest) + 2.0, TOOLTIP_WIDTH)
	return label


## `status` -1 is Block, ShieldLook.BADGE is Shield.
static func status_chip(status: int, stacks: int) -> Control:
	if status == ShieldLook.BADGE:
		var shield_chip := number_chip(str(stacks), ShieldLook.COLOR, CHIP_ICON - 2.0)
		var badge := ShieldLook.icon(CHIP_ICON - 2.0)
		badge.position = Vector2(0, 1)
		shield_chip.add_child(badge)
		shield_chip.move_child(badge, 0)
		return shield_chip
	var texture: Texture2D
	var base := RulesText.BLOCK
	if status < 0:
		texture = BlockShields.amount_icon(CHIP_ICON)
	else:
		base = UnitToken.STATUS_COLORS[status]
		match status:
			BattleUnit.Status.REGEN:
				texture = UiKit.icon_texture("heal", CHIP_ICON)
			BattleUnit.Status.STRENGTH:
				texture = UiKit.icon_texture("up", CHIP_ICON)
			_:
				texture = UiKit.icon_texture("status/" + UnitToken.STATUS_ICONS[status])
	var bright := Color.from_hsv(base.h, minf(base.s, 0.7), 1.0)
	var chip := number_chip(str(stacks if status < 0 else UnitToken.status_amount(status, stacks)), bright, CHIP_ICON - 2.0)
	chip.add_child(status_icon(texture))
	chip.move_child(chip.get_child(-1), 0) # The number lies over the edge of the icon.
	return chip


static func more_chip() -> Control:
	return number_chip("+", UiKit.INK, 2.0)


static func number_chip(text: String, color: Color, left: float) -> Control:
	var chip := Control.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := TokenNumbers.outlined(text, 14, color)
	number.add_theme_constant_override("outline_size", 5)
	number.size = number.get_minimum_size()
	number.position = Vector2(left, roundf((CHIP_HEIGHT - number.size.y) / 2.0))
	chip.add_child(number)
	chip.size = Vector2(left + number.size.x + 2.0, CHIP_HEIGHT)
	return chip


static func status_icon(texture: Texture2D = null) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.size = Vector2(CHIP_ICON, CHIP_ICON)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
