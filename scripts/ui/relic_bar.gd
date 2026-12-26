class_name RelicBar
extends Control
## The relics (and well blessings) in the run header as plain icons, named "Relic_<id>" so a
## fight can flash them. Takes the width the header has left: icons shrink to fit, and what
## still doesn't fit is behind "+N" ("MoreRelics"). Click opens RelicList
## (or calls `on_open`, the map shows its Relics tab). Follows RunState.changed.

const SIDES: Array[int] = [34, 30, 26]
const GAP := 3
const MORE_WIDTH := 54
## Eternal: a relic or item switched off for good is greyed and says so.
const OFF_WORDS := "Switched off for good"
const OFF_DIM := Color(0.4, 0.4, 0.46)

## Replaces the RelicList popup.
var on_open: Callable
var _host: Control
var _shown: Array = []


## `host` gets the popup, so a refresh of this bar leaves it alone.
func setup(host: Control) -> RelicBar:
	_host = host
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 100.0 # Buttons after it only get what they need.
	custom_minimum_size = Vector2(0, 34)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	RunState.changed.connect(refresh)
	resized.connect(refresh)
	refresh()
	return self


func refresh() -> void:
	var state := [RunState.relics.duplicate(), RunState.blessings.map(func(b: Dictionary) -> int: return b["fights"]),
		RunState.relic_stacks.duplicate(), size.x, RunState.relics_off.duplicate()]
	if state == _shown:
		return
	_shown = state
	for child in get_children():
		remove_child(child) # So the new icons get the plain "Relic_<id>" names.
		child.queue_free()
	var working := RunState.relics.size() + RunState.blessings.size()
	var total := working + RunState.relics_off.size()
	var fit := fitting(total, size.x)
	var side: int = fit["side"]
	for i in fit["count"]:
		var blessing: Dictionary = RunState.blessings[i - RunState.relics.size()] \
				if i >= RunState.relics.size() and i < working else {}
		var icon: Button
		if i >= working:
			icon = _icon(RunState.relics_off[i - working], side, 0)
			icon.modulate = OFF_DIM
			icon.tooltip_text += "\n" + OFF_WORDS
		else:
			icon = _icon(blessing["relic"] if not blessing.is_empty() else RunState.relics[i], side, blessing.get("fights", 0))
		icon.position = Vector2(i * (side + GAP), (34 - side) / 2)
		add_child(icon)
	if fit["count"] < total:
		var more := Button.new()
		more.name = "MoreRelics"
		more.flat = true
		more.text = "+%d" % (total - int(fit["count"]))
		more.tooltip_text = "All relics"
		more.focus_mode = Control.FOCUS_NONE
		more.add_theme_color_override("font_color", UiKit.GOLD)
		for state_name: String in ["normal", "hover", "pressed"]:
			more.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
		more.position = Vector2(int(fit["count"]) * (side + GAP), 0)
		more.size = Vector2(MORE_WIDTH, 34)
		more.pressed.connect(_open)
		add_child(more)


## How many of `total` icons fit in `width`, and how large: {"side", "count"}.
static func fitting(total: int, width: float) -> Dictionary:
	for side in SIDES:
		if total * (side + GAP) - GAP <= width:
			return {"side": side, "count": total}
	var smallest: int = SIDES[-1]
	return {"side": smallest, "count": clampi(floori((width - MORE_WIDTH) / (smallest + GAP)), 0, total)}


## `fights` > 0: a blessing, with the fights it has left.
func _icon(relic: RelicData, side: int, fights: int) -> Button:
	var b := Button.new()
	b.name = "Relic_%s" % relic.id
	b.size = Vector2(side, side)
	b.focus_mode = Control.FOCUS_NONE
	var style := UiKit.panel_style(UiKit.BLUE_DARK, UiKit.rarity_color(relic.rarity) if fights <= 0 else UiKit.TRIM, 1)
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.tooltip_text = "%s%s\n%s" % [relic.display_name, " · " + CardData.rarity_name(relic.rarity) if fights <= 0 else "", relic.build_description()]
	if fights > 0:
		b.tooltip_text += "\n%d fights left" % fights
	var icon := UiKit.relic_icon(relic, side - 2)
	icon.position = Vector2.ONE
	icon.size = Vector2(side - 2, side - 2)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	if fights <= 0:
		var gem := UiKit.rarity_gem(relic.rarity, 11)
		gem.position = Vector2(-1, -1)
		b.add_child(gem)
	var badge := UiKit.stack_badge(relic, 11) if fights <= 0 else UiKit.count_badge(str(fights), 11)
	if badge != null:
		badge.offset_top += 4
		badge.offset_bottom += 4
		b.add_child(badge)
	b.pressed.connect(_open)
	return b


func _open() -> void:
	if on_open.is_valid():
		on_open.call()
	else:
		RelicList.open(_host)
