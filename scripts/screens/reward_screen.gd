extends Control
## After a won fight: gold is added, pick one of three cards or skip.


func _ready() -> void:
	UiKit.run_header(self)
	var column := UiKit.centered_column(self, 16)
	column.add_child(UiKit.title("Victory!"))
	var gold := UiKit.label("+%d gold" % RunState.last_gold_reward, 22, Color("f0c75a"))
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(gold)
	column.add_child(UiKit.label("Add a card to your deck:", 18))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	for card in RunState.random_cards(3):
		var view := CardView.new().setup(card)
		view.pressed.connect(_pick.bind(card))
		row.add_child(view)
	var skip := UiKit.button("Skip", _done)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(skip)


func _pick(card: CardData) -> void:
	RunState.add_card(card)
	_done()


func _done() -> void:
	RunState.advance_floor()
	EventBus.go_to("map")
