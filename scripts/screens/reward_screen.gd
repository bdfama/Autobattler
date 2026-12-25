extends Control
## A treasure node: a relic of your choice, then back to the map. What a fight gives away is in
## the shop after it (shop_screen.gd).

const FRAME: Texture2D = preload("res://art/ui/reward_frame.png")
const RIBBON: Texture2D = preload("res://art/ui/reward_ribbon.png")
## Corner and edge sizes of FRAME; the rest repeats.
const FRAME_SIDE := 54
const FRAME_TOP := 54
const RIBBON_RISE := 34.0 ## How far the ribbon sticks out above the frame.

var _relic_done: bool = false
var _root: Control
var _relics: Array[RelicData] = []
var _message: String = ""


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_relic_done = not RunState.pending_relic_choice
	if not _relic_done:
		_relics = RunState.random_relics(3)
		_relic_done = _relics.is_empty()
	_build()
	CharmPicker.open_offer(self)
	RecipePagePicker.open_offer(self)


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	var outer := UiKit.centered_column(_root, 4)
	UiKit.below_header(outer)
	var column := _add_frame(outer, "Treasure")
	if _message != "":
		var line := UiKit.label(_message, 18, Color("7fd69c"))
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(line)
	if not _relic_done:
		var heading := UiKit.heading("Choose a relic", 18)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(heading)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14)
		column.add_child(row)
		for relic in _relics:
			var tile := OfferTile.for_relic(relic)
			tile.pressed.connect(func() -> void:
				OfferPopup.open_reward(self, OfferPopup.relic_info(relic), _pick_relic.bind(relic)))
			row.add_child(OfferTile.slot(tile, "Relic_%s" % relic.id, relic.display_name))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	var done := UiKit.primary_button("Continue", _finish)
	if not _relic_done:
		done = UiKit.button("Skip", _finish)
		foot.add_child(TeamScreen.deck_button(self))
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(done)
	outer.add_child(foot)


## The carved window with the ribbon over its top edge; returns the column inside.
func _add_frame(parent: Control, title: String) -> VBoxContainer:
	var space := MarginContainer.new() # Room for the part of the ribbon above the frame.
	space.add_theme_constant_override("margin_top", int(RIBBON_RISE))
	space.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(space)
	var panel := PanelContainer.new()
	panel.name = "RewardFrame"
	panel.custom_minimum_size.x = 560
	var style := StyleBoxTexture.new()
	style.texture = FRAME
	style.texture_margin_left = FRAME_SIDE
	style.texture_margin_right = FRAME_SIDE
	style.texture_margin_top = FRAME_TOP
	style.texture_margin_bottom = FRAME_TOP
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.content_margin_left = FRAME_SIDE
	style.content_margin_right = FRAME_SIDE
	style.content_margin_top = RIBBON.get_height() - RIBBON_RISE + 6
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	space.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(column)

	var over := Control.new() # Takes no room itself, so the ribbon can hang over the edge.
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.add_child(over)
	var ribbon := TextureRect.new()
	ribbon.name = "Ribbon"
	ribbon.texture = RIBBON
	ribbon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ribbon.position = Vector2(-RIBBON.get_width() / 2.0, -RIBBON_RISE)
	over.add_child(ribbon)
	var words := UiKit.title(title)
	words.add_theme_color_override("font_color", Color("fff0cc"))
	words.position = Vector2(0, -4)
	words.size = Vector2(RIBBON.get_width(), 40)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(words)
	UiKit.fit_label(words, 196, 24)
	return column


func _pick_relic(relic: RelicData) -> void:
	RunState.add_relic(relic)
	Sfx.play("relic")
	_message = "+ %s" % relic.display_name
	_relic_done = true
	RunState.pending_relic_choice = false
	_build()


func _finish() -> void:
	RunState.pending_relic_choice = false
	EventBus.go_to("map")
