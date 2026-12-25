class_name DeedProgress
extends VBoxContainer
## Under a locked deed card: what to do for it, and how far you are over all runs.


func setup(card: CardData, width: float) -> DeedProgress:
	name = "Deed"
	custom_minimum_size.x = width
	add_theme_constant_override("separation", 2)
	var goal := SaveManager.goal_of(card.id)
	var words := UiKit.label(goal.text, 15, Color("ffd9a0"))
	words.name = "Goal"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.custom_minimum_size.x = width
	add_child(words)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 10
	bar.show_percentage = false
	bar.max_value = goal.need
	bar.value = SaveManager.progress_of(card.id)
	add_child(bar)
	var count := UiKit.label(count_text(card), 15, UiKit.MUTED)
	count.name = "Progress"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(count)
	return self


static func count_text(card: CardData) -> String:
	return "%s / %s" % [UiKit.number(SaveManager.progress_of(card.id)), UiKit.number(SaveManager.goal_of(card.id).need)]
