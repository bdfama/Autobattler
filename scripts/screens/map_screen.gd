extends Control
## The run map. Pick one of the glowing nodes. Fights show the color of their main element.


const BACKGROUND: SpriteFrames = preload("res://art/map/runmap_earth_bg.tres")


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
	UiKit.run_header(self)
	var map := MapView.new()
	map.position = Vector2(180, 62)
	add_child(map)
	map.build()
	map.node_chosen.connect(_enter)

	var panel := PanelContainer.new()
	panel.position = Vector2(860, 60)
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0.06, 0.1, 0.11, 0.85), UiKit.GOLD, 2))
	add_child(panel)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	panel.add_child(side)
	side.add_child(UiKit.label("Choose your path", 26, UiKit.GOLD))
	var help := UiKit.label("The gem on a fight shows its main element:\nblue Water, green Nature, orange Fire, purple Shadow.\nGlowing nodes can be picked. Hover for details.", 14, UiKit.MUTED)
	side.add_child(help)
	side.add_child(UiKit.label("Heroes on board: %d" % RunState.board.size(), 16))
	side.add_child(UiKit.button("Team and gear", func() -> void: add_child(TeamScreen.new()), 200))
	side.add_child(UiKit.button("View deck", func() -> void:
		add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck")), 200))
	side.add_child(UiKit.button("Give up run", func() -> void:
		RunState.end_run(false)
		EventBus.go_to("result"), 200))


func _enter(index: int) -> void:
	EventBus.go_to(RunState.enter_node(index))
