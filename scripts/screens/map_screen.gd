extends Control
## The run map. Pick one of the glowing nodes. Fights show the color of their main element.


func _ready() -> void:
	UiKit.run_header(self)
	var map := MapView.new()
	map.position = Vector2(40, 48)
	add_child(map)
	map.build()
	map.node_chosen.connect(_enter)

	var side := VBoxContainer.new()
	side.position = Vector2(830, 60)
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	side.add_child(UiKit.label("Choose your path", 26, UiKit.GOLD))
	var help := UiKit.label("Fights are colored by their main element:\nblue Water, green Nature, orange Fire, purple Shadow.\nHover a node to see the enemies.", 14, UiKit.MUTED)
	side.add_child(help)
	side.add_child(UiKit.label("Heroes on board: %d" % RunState.board.size(), 16))
	side.add_child(UiKit.button("View deck", func() -> void:
		add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck")), 200))
	side.add_child(UiKit.button("Give up run", func() -> void:
		RunState.end_run(false)
		EventBus.go_to("result"), 200))


func _enter(index: int) -> void:
	EventBus.go_to(RunState.enter_node(index))
