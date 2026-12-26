extends RefCounted
## The big PERFECT! of the `perfect` event (PerfectWord). Part of tests/run_tests.gd.

var t ## The test run: check().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Blow limit UI")
	var words = load("res://scripts/ui/perfect_word.gd") # It needs the autoloads.
	var field := Control.new()
	t.root.add_child(field)
	var first: Label = words.show_on(field)
	t.check(first.text == "PERFECT!" and first.mouse_filter == Control.MOUSE_FILTER_IGNORE, "PERFECT shows and takes no clicks")
	var second: Label = words.show_on(field, 3.0)
	t.check(field.get_child_count() == 1 and field.get_child(0) == second and second.name == &"PerfectWord", "never two PERFECT at once")
	t.root.remove_child(field)
	field.free()
