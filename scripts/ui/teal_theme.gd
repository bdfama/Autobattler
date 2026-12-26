class_name TealTheme
extends RefCounted
## The shared "Teal Grove" theme. install() merges it into the engine's default theme, so
## it also reaches popups, tooltips, CanvasLayers and scenes opened without main.gd.

const DISABLED_TINT := Color(0.62, 0.58, 0.58)

static var _theme: Theme


## Safe to call often; UiKit calls it before it makes a control or a style.
static func install() -> Theme:
	if _theme == null:
		_theme = build()
		ThemeDB.get_default_theme().merge_with(_theme)
	return _theme


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = UiKit.text_font()
	theme.default_font_size = UiKit.TEXT_SIZE
	_buttons(theme, "Button", UiKit.INSET)
	theme.set_type_variation("PrimaryButton", "Button")
	_buttons(theme, "PrimaryButton", UiKit.BUTTON)

	theme.set_color("font_color", "Label", UiKit.INK)
	theme.set_constant("line_spacing", "Label", 0)
	theme.set_constant("paragraph_spacing", "Label", 0)
	for type: String in ["Panel", "PanelContainer"]:
		theme.set_stylebox("panel", type, PixelFrame.create(UiKit.PANEL, UiKit.TRIM))

	theme.set_stylebox("background", "ProgressBar", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 1, false, false))
	theme.set_stylebox("fill", "ProgressBar", bar_fill(UiKit.GLOW))
	theme.set_color("font_color", "ProgressBar", UiKit.INK)

	for type: String in ["LineEdit", "TextEdit"]:
		theme.set_stylebox("normal", type, _field(UiKit.TRIM))
		theme.set_stylebox("read_only", type, _field(UiKit.TRIM_DARK))
		theme.set_stylebox("focus", type, _focus())
		theme.set_color("font_color", type, UiKit.INK)
		theme.set_color("font_placeholder_color", type, UiKit.MUTED.darkened(0.15))
		theme.set_color("caret_color", type, UiKit.TRIM_LIGHT)

	theme.set_color("default_color", "RichTextLabel", UiKit.INK)
	for font: String in ["normal_font_size", "bold_font_size"]:
		theme.set_font_size(font, "RichTextLabel", UiKit.TEXT_SIZE)
	theme.set_font("bold_font", "RichTextLabel", UiKit.heading_font())

	for type: String in ["VScrollBar", "HScrollBar"]:
		var track := _flat(UiKit.INSET, UiKit.OUTLINE, 2)
		track.set_content_margin_all(5)
		theme.set_stylebox("scroll", type, track)
		theme.set_stylebox("scroll_focus", type, track)
		for state: Array in [["grabber", UiKit.TRIM], ["grabber_highlight", UiKit.TRIM_LIGHT], ["grabber_pressed", UiKit.TRIM_DARK]]:
			theme.set_stylebox(state[0], type, _flat(state[1], UiKit.OUTLINE, 2))

	theme.set_stylebox("panel", "TooltipPanel", PixelFrame.create(UiKit.PANEL, UiKit.TRIM, 1))
	theme.set_color("font_color", "TooltipLabel", UiKit.INK)
	theme.set_font_size("font_size", "TooltipLabel", 16)
	theme.set_font("font", "TooltipLabel", UiKit.medium_font())

	for type: String in ["HSeparator", "VSeparator"]:
		var line := StyleBoxLine.new()
		line.color = UiKit.TRIM_DARK
		line.thickness = 2
		line.vertical = type == "VSeparator"
		theme.set_stylebox("separator", type, line)
	return theme


## Fill of a progress bar, with a lighter top row. It stays inside the bar's frame.
static func bar_fill(color: Color) -> StyleBoxFlat:
	var style := _flat(color, color.lightened(0.35), 0)
	style.border_width_top = 2
	style.set_expand_margin_all(-4)
	return style


static func _buttons(theme: Theme, type: String, fill: Color) -> void:
	var main := type == "PrimaryButton"
	var states := {
		"normal": PixelFrame.create(fill, UiKit.TRIM).picture("primary" if main else "button"),
		"hover": PixelFrame.create(fill.lightened(0.12), UiKit.GOLD).picture(
			"primary" if main else "button_on", Color(1.15, 1.15, 1.1) if main else Color.WHITE),
		"pressed": PixelFrame.create(fill.darkened(0.3), UiKit.GOLD).picture("primary_down" if main else "button_on"),
		"disabled": PixelFrame.create(UiKit.DISABLED_FILL, UiKit.DISABLED_TRIM).picture("button", DISABLED_TINT),
	}
	for state: String in states:
		var style: PixelFrame = states[state]
		style.content_margin_left = 14
		style.content_margin_right = 14
		var shift := 2.0 if state == "pressed" else 0.0
		style.content_margin_top = 4 + shift
		style.content_margin_bottom = 4 - shift
		theme.set_stylebox(state, type, style)
	theme.set_stylebox("focus", type, _focus())
	theme.set_font("font", type, UiKit.medium_font())
	theme.set_color("font_color", type, UiKit.INK)
	theme.set_color("font_focus_color", type, UiKit.INK)
	theme.set_color("font_hover_color", type, Color.WHITE)
	theme.set_color("font_pressed_color", type, UiKit.GOLD)
	theme.set_color("font_hover_pressed_color", type, UiKit.GOLD)
	theme.set_color("font_disabled_color", type, UiKit.DISABLED_TEXT)


static func _field(trim: Color) -> PixelFrame:
	var style := PixelFrame.create(UiKit.INSET, trim, 1)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


static func _focus() -> StyleBoxFlat:
	var style := _flat(Color.TRANSPARENT, UiKit.GLOW, 2)
	style.draw_center = false
	style.set_expand_margin_all(-2)
	return style


static func _flat(color: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	return style
