class_name AchievementList
extends VBoxContainer
## Every achievement (CardDB), gold once earned, grey before; a part of the Settings popup.

const EARNED := Color("ffd23f")


func _init() -> void:
	name = "Achievements"
	add_theme_constant_override("separation", 0)
	add_child(UiKit.heading("Achievements", 17, UiKit.INK))
	for data: AchievementData in CardDB.all_achievements():
		var earned := SaveManager.achievements.has(String(data.id))
		var row := UiKit.label(data.title, 18, EARNED if earned else UiKit.MUTED)
		row.name = "Achievement_%s" % data.id
		row.tooltip_text = "%s\n%s" % [data.text, "Earned" if earned else "Not earned yet"]
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(row)
