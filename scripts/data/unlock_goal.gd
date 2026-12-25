class_name UnlockGoal
extends Resource
## What has to happen before a player skill, card look or deed card opens (data/unlock_goals).

## The skill, card look or card that opens.
@export var id: StringName
@export var text: String = ""
## Counted by SaveManager.add_goal_event().
@export var event: StringName
@export var need: int = 1
