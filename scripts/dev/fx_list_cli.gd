extends SceneTree
## Brings the list of fight effects up to date. Run from the project folder:
##   godot --headless --path . -s scripts/dev/fx_list_cli.gd
## New effects are added to data/effects.json as a dummy, removed ones are dropped and
## docs/effects.md is written again. Exit code 1 = something on the list is wrong.


func _initialize() -> void:
	await process_frame # The autoloads are ready from here.
	var list: RefCounted = load("res://scripts/dev/fx_list.gd").new(root.get_node("CardDB").library)
	for line: String in list.sync():
		print(line)
	var problems: Array[String] = list.problems()
	for problem in problems:
		printerr(problem)
	list.save()
	FileAccess.open(list.OVERVIEW, FileAccess.WRITE).store_string(list.overview())
	print("%d effects, %d dummies" % [list.entries.size(), list.dummies().size()])
	quit(0 if problems.is_empty() else 1)
