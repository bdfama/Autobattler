extends Control
## The run map. Pick one of the glowing nodes. Fights show the color of their main element.


const BACKGROUND: SpriteFrames = preload("res://art/map/runmap_earth_bg.tres")

var _slot_notice: Button


func _ready() -> void:
	var background := AnimatedSprite2D.new()
	background.sprite_frames = BACKGROUND
	background.centered = false
	background.scale = Vector2.ONE * MapView.PIXEL
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.play(&"default")
	add_child(background)
	var header_back := ColorRect.new()
	header_back.color = Color(0.05, 0.09, 0.1, 0.75)
	header_back.size = Vector2(1280, 44)
	add_child(header_back)
	var music := MusicButton.new()
	music.custom_minimum_size = Vector2(130, 32)
	music.add_theme_font_size_override("font_size", 16)
	music.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	music.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiKit.run_header(self).add_child(music)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(180, 44)
	scroll.size = Vector2(676, 676)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var map := MapView.new()
	scroll.add_child(map)
	map.build()
	map.node_chosen.connect(_enter)
	_scroll_to_current.call_deferred(scroll, map)

	var panel := PanelContainer.new()
	panel.position = Vector2(860, 60)
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0.06, 0.1, 0.11, 0.85), UiKit.GOLD, 2))
	add_child(panel)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	panel.add_child(side)
	side.add_child(UiKit.label("Choose your path", 26, UiKit.GOLD))
	var help := UiKit.label("The gem on a fight shows its main element:\nblue Water, green Nature, orange Fire, purple Shadow.\nGlowing nodes can be picked. Hover for details.\nScroll to look ahead.", 14, UiKit.MUTED)
	side.add_child(help)
	# Only before the first node of a new act, so it is said once.
	if RunState.act > 1 and RunState.current_node < 0 and UiKit.can_equip_from_bag():
		_slot_notice = UiKit.relic_button("A relic slot is free: equip", func() -> void: RelicList.open(self), 200)
		_slot_notice.name = "SlotNotice"
		side.add_child(_slot_notice)
		RunState.changed.connect(_update_slot_notice)
	side.add_child(UiKit.label("Heroes on board: %d" % RunState.board.size(), 16))
	side.add_child(UiKit.button("Team and skills", func() -> void: add_child(TeamScreen.new()), 200))
	side.add_child(UiKit.button("View deck", func() -> void:
		add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck")), 200))
	side.add_child(UiKit.button("Elements", func() -> void: ElementsHelp.open(self), 200))
	side.add_child(UiKit.button("Give up run", func() -> void:
		RunState.end_run(false)
		EventBus.go_to("result"), 200))


func _update_slot_notice() -> void:
	_slot_notice.visible = UiKit.can_equip_from_bag()


## Puts the current node two thirds down, so the floors ahead show above it.
func _scroll_to_current(scroll: ScrollContainer, map: MapView) -> void:
	# The scroll range is only known after the container has laid out its child.
	await get_tree().process_frame
	scroll.scroll_vertical = roundi(map.focus_y() - scroll.size.y * 2.0 / 3.0)


func _enter(index: int) -> void:
	EventBus.go_to(RunState.enter_node(index))
