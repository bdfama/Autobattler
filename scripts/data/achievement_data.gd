class_name AchievementData
extends Resource
## One achievement, in data/achievements. Earned ids are in SaveManager.achievements.

@export var id: StringName
@export var title: String = ""
@export var text: String = ""
## Optional; null without a picture.
@export var icon: Texture2D
