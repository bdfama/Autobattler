extends Control
## The run map. Pick one of the glowing nodes; the bar below shows your team and what
## waits at the node under the pointer.


const ICONS := "res://art/icons/"
const BAR := Rect2(8, 618, 1264, 96)
const SLOT := 68.0
const SLOT_STEP := 74.0
const MIN_SLOTS := 4
const MAX_SLOTS := 6
const INFO_WIDTH := 500.0
const DEFAULT_INFO := "Choose your next stop"

var _map: MapView
var _portraits: Control
var _info_gem: TextureRect
var _info_title: Label
var _info_note: Label
var _info_text: Label


func _ready() -> void:
	var sky := TextureRect.new()
	sky.texture = load(MapView.ART + "sky_%s.png" % MapView.world_of(RunState.act))
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.size = Vector2(1280, 720)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	_map = MapView.new()
	add_child(_map)
	_map.build()
	_map.node_chosen.connect(_enter)
	_map.node_hovered.connect(_show_info)
	_add_header()
	_add_bar()
	RunState.changed.connect(_update_team)


func _add_header() -> void:
	var header := UiKit.run_header(self)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	tools.add_child(MusicButton.new())
	var give_up := _icon_button("flag", "Give up run", _confirm_give_up, Vector2(48, 44), 2.0)
	give_up.name = "GiveUp"
	tools.add_child(give_up)
	tools.position = Vector2(1280 - 16 - 186, 1)
	# Keeps the header's own content clear of the two buttons.
	var room := Control.new()
	room.custom_minimum_size = Vector2(186, 0)
	room.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(room)
	add_child(tools)


func _add_bar() -> void:
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", PixelFrame.create(Color("1a353b"), UiKit.TRIM, 2, true))
	back.position = BAR.position
	back.size = BAR.size
	add_child(back)
	_portraits = Control.new()
	_portraits.position = Vector2(28, 632)
	add_child(_portraits)
	_update_team()
	_add_info()
	var buttons: Array = [
		["team", "Team and skills", func() -> void: add_child(TeamScreen.new())],
		["deck", "View deck", func() -> void: add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck"))],
		["elements", "Elements", func() -> void: ElementsHelp.open(self)],
	]
	for i in buttons.size():
		var b := _icon_button(buttons[i][0], buttons[i][1], buttons[i][2], Vector2(SLOT, SLOT), 3.0)
		b.name = String(buttons[i][0]).capitalize()
		b.position = Vector2(1034 + i * 76, 632)
		add_child(b)


func _add_info() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(488, 628)
	row.size = Vector2(INFO_WIDTH + 44, 76)
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_info_gem = TextureRect.new()
	_info_gem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_info_gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_info_gem.custom_minimum_size = Vector2(33, 33)
	_info_gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_info_gem)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	_info_title = UiKit.heading("", 22)
	top.add_child(_info_title)
	_info_note = UiKit.label("", 15, UiKit.SAND)
	_info_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_info_note)
	_info_text = UiKit.label("", 15, UiKit.MUTED)
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.custom_minimum_size = Vector2(INFO_WIDTH, 0)
	_info_text.add_theme_constant_override("line_spacing", 0)
	column.add_child(_info_text)
	_show_info(-1)


## Fills the middle of the bar with the node `index`, or the default line for -1.
func _show_info(index: int) -> void:
	_info_gem.visible = false
	_info_note.text = ""
	_info_text.text = ""
	if index < 0:
		_info_title.text = DEFAULT_INFO
	else:
		var node: MapNode = RunState.map[index]
		if node.encounter != null:
			var element := String(CardData.Element.keys()[node.encounter.main_element()]).to_lower()
			_info_gem.texture = load(MapView.ART + "element_%s.png" % element)
			_info_gem.visible = true
			_info_title.text = node.encounter.display_name
			if node.type == MapNode.Type.ELITE:
				_info_note.text = "Elite: relic and 2 rewards, but you get cursed"
			elif node.type == MapNode.Type.BOSS:
				_info_note.text = "Boss"
			_info_text.text = node.encounter.describe()
		else:
			var text := MapView.tooltip(node)
			_info_title.text = node.label()
			_info_text.text = text.trim_prefix(node.label() + ": ")
	_info_text.visible = _info_text.text != ""


## The portraits of your heroes; a click opens the team screen.
func _update_team() -> void:
	for child in _portraits.get_children():
		_portraits.remove_child(child)
		child.queue_free()
	var heroes := RunState.heroes()
	for i in clampi(heroes.size(), MIN_SLOTS, MAX_SLOTS):
		var slot: Control
		if i < heroes.size():
			slot = _portrait(heroes[i])
		else:
			slot = Panel.new()
			slot.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.DISABLED_TRIM, 1).sunken())
		slot.position = Vector2(i * SLOT_STEP, 0)
		slot.size = Vector2(SLOT, SLOT)
		_portraits.add_child(slot)
	if heroes.size() > MAX_SLOTS:
		var more := UiKit.label("+%d" % (heroes.size() - MAX_SLOTS), 15)
		more.add_theme_color_override("font_outline_color", Color.BLACK)
		more.add_theme_constant_override("outline_size", 4)
		more.position = Vector2(MAX_SLOTS * SLOT_STEP - 36, 44)
		_portraits.add_child(more)
	_map.update_hero()


func _portrait(hero: CardInstance) -> Button:
	var b := UiKit.button("", func() -> void: add_child(TeamScreen.new()), int(SLOT))
	b.add_theme_stylebox_override("normal", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2))
	b.add_theme_stylebox_override("hover", PixelFrame.create(UiKit.PANEL, UiKit.GOLD, 2))
	b.tooltip_text = "%s, level %d" % [hero.base_name(), hero.level]
	var art := PieceIcon.picture_texture(hero.data)
	if art != null and UnitSprite.has_directions(art):
		if PieceIcon.is_hybrid(hero):
			art = UnitSprite.hybrid_art(art)
		# Head and shoulders out of the full body.
		var used := art.get_image().get_used_rect()
		var crop := AtlasTexture.new()
		crop.atlas = art
		crop.region = Rect2(used.get_center().x - 15, used.position.y, 30, 30)
		_center_picture(b, crop, Vector2(SLOT, SLOT), 2.0)
	else:
		var picture := PieceIcon.make_picture(hero.data, 56, PieceIcon.is_hybrid(hero))
		picture.position = Vector2(6, 6)
		b.add_child(picture)
	return b


func _icon_button(icon: String, tip: String, on_pressed: Callable, side: Vector2, scale_by: float) -> Button:
	var b := UiKit.button("", on_pressed, int(side.x))
	b.tooltip_text = tip
	b.size = side
	_center_picture(b, load(ICONS + icon + ".png"), side, scale_by)
	return b


func _center_picture(parent: Control, texture: Texture2D, box: Vector2, scale_by: float) -> void:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = texture.get_size() * scale_by
	rect.position = ((box - rect.size) / 2.0).snappedf(2.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)


func _confirm_give_up() -> void:
	var overlay := Control.new()
	overlay.name = "ConfirmGiveUp"
	add_child(overlay)
	var column := UiKit.popup_column(overlay, 16)
	var heading := UiKit.heading("Give up this run?", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var yes := UiKit.button("Give up", func() -> void:
		RunState.end_run(false)
		EventBus.go_to("result"))
	yes.name = "Confirm"
	row.add_child(yes)
	var no := UiKit.primary_button("Keep playing", overlay.queue_free)
	no.name = "Cancel"
	row.add_child(no)
	no.grab_focus()
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			overlay.queue_free())
	no.gui_input.connect(overlay.gui_input.emit)
	yes.gui_input.connect(overlay.gui_input.emit)


func _enter(index: int) -> void:
	RunState.changed.disconnect(_update_team)
	EventBus.go_to(RunState.enter_node(index))
