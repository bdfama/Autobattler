extends Control
## Spend gems (earned in runs) to add locked cards to the reward pool.

var _content: VBoxContainer


func _ready() -> void:
	_build()


func _build() -> void:
	if _content != null:
		_content.get_parent().queue_free()
	_content = UiKit.centered_column(self, 14)
	_content.add_child(UiKit.title("Unlock cards"))
	var gems := UiKit.label("Gems: %d" % SaveManager.gems, 22, UiKit.GOLD)
	gems.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(gems)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(row)
	var any_locked := false
	for card in CardDB.all_cards():
		if SaveManager.is_card_unlocked(card):
			continue
		any_locked = true
		var slot := VBoxContainer.new()
		slot.add_child(CardView.new().setup(card, 1, false))
		var unlock := UiKit.button("Unlock (%d gems)" % card.unlock_cost_gems, _unlock.bind(card), 192)
		unlock.disabled = SaveManager.gems < card.unlock_cost_gems
		slot.add_child(unlock)
		row.add_child(slot)
	if not any_locked:
		_content.add_child(UiKit.label("Everything is unlocked.", 18, UiKit.MUTED))
	var back := UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(back)


func _unlock(card: CardData) -> void:
	if SaveManager.try_unlock(card):
		_build()
