extends Control
## Spend gems (earned in runs) to add locked cards to the reward pool.

var _root: Control
var _content: VBoxContainer


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_build()


func _build() -> void:
	if _content != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_content = UiKit.screen_panel(_root, 14)
	_content.add_child(UiKit.title("Unlock cards"))
	var gems := UiKit.stat("gem", str(SaveManager.gems), 22, UiKit.GLOW, "Gems, earned in runs")
	gems.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(gems)
	var found := UiKit.label("Or find them after a fight and survive that world.", 16, UiKit.MUTED)
	found.name = "FindHint"
	found.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(found)
	var locked := CardDB.all_cards().filter(func(c: CardData) -> bool: return not SaveManager.is_card_unlocked(c))
	var row := GridContainer.new()
	row.columns = clampi(locked.size(), 1, 5)
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 10)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(ceilf(locked.size() / float(row.columns)) * 346.0, 440.0)
	scroll.add_child(row)
	_content.add_child(scroll)
	for card: CardData in locked:
		var slot := VBoxContainer.new()
		slot.add_child(CardView.new().setup(card, 1, false))
		var unlock := UiKit.icon_button("Unlock", "gem", str(card.unlock_cost_gems), UiKit.GLOW, _unlock.bind(card), 192, "",
			SaveManager.gems >= card.unlock_cost_gems)
		slot.add_child(unlock)
		row.add_child(slot)
	if locked.is_empty():
		scroll.hide()
		_content.add_child(UiKit.label("Everything is unlocked.", 18, UiKit.MUTED))
	var back := UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(back)


func _unlock(card: CardData) -> void:
	if SaveManager.try_unlock(card):
		_build()
