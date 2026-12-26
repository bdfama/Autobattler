class_name TokenPreview
extends RefCounted
## What the card or skill at hand would do to a unit: the number over its bars and the part
## of the HP bar it takes.


## Shows what a card or skill would do (a DamagePreview entry); {} takes it away.
static func show(token: UnitToken, entry: Dictionary, hp: int, max_hp: int) -> void:
	if token._preview != null:
		token._hud.remove_child(token._preview)
		token._preview.queue_free()
		token._preview = null
		token._preview_cut.visible = false
	if token._intent != null:
		token._intent.visible = entry.is_empty() and not token._intent.parts.is_empty()
	if entry.is_empty():
		return
	var effect: int = entry["effect"]
	var color := UiKit.BETTER if effect > 0 else (Color("a9b2b5") if effect < 0 else UiKit.INK)
	token._preview = VBoxContainer.new()
	token._preview.name = "Preview"
	token._preview.add_theme_constant_override("separation", -5)
	token._preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token._preview.z_index = 15
	if entry["kills"]:
		var kills := TokenNumbers.outlined("Kills", 17, Color("ff8a5c"))
		kills.name = "Kills"
		kills.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		token._preview.add_child(kills)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := TokenNumbers.outlined(UiKit.number(entry["damage"]), 22, color)
	number.name = "Damage"
	number.add_theme_constant_override("outline_size", 6)
	line.add_child(number)
	if effect != 0:
		var word := TokenNumbers.outlined("Strong" if effect > 0 else "Weak", 15, color)
		word.name = "Word"
		word.add_theme_constant_override("outline_size", 5)
		line.add_child(word)
	token._preview.add_child(line)
	token._hud.add_child(token._preview)
	token._preview.reset_size()
	var top := -18.0
	if token._chip_count() > 0:
		top = TokenHud.chips_top(token)
	token._preview.position = Vector2(-token._preview.size.x / 2.0, top - token._preview.size.y).round()
	if token._preview_cut == null:
		token._preview_cut = token._bar_rect(Color("ffe38a"), Rect2())
		token._preview_cut.name = "PreviewCut"
	var left := token._bar_width * clampf(float(hp - entry["lost"]) / maxf(max_hp, 1), 0.0, 1.0)
	token._preview_cut.position = Vector2(-token._bar_width / 2.0 + left, -14)
	token._preview_cut.size = Vector2(token._bar_width * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0) - left, 5)
	token._preview_cut.visible = true
