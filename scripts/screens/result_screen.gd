extends Control
## The end of a run: RunEndView with the fights of the run.


func _ready() -> void:
	add_child(RunEndView.new().setup(RunState.fights()))
