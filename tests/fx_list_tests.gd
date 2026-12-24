extends RefCounted
## Every fight effect is on the list (data/effects.json) as dummy or final. Part of tests/run_tests.gd.

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var list = load("res://scripts/dev/fx_list.gd").new(t.root.get_node("CardDB").library)
	var hint := " (run scripts/dev/fx_list_cli.gd)"
	for problem: String in list.problems():
		t.check(false, problem + hint)
	t.check(list.entries.size() > 100, "the list of effects loads")
	t.check(FileAccess.get_file_as_string(list.OVERVIEW) == list.overview(), "docs/effects.md is up to date" + hint)
	var before: int = list.entries.size()
	list.entries.erase("skill/fire")
	t.check(not list.problems().is_empty(), "an effect that is not on the list is noticed")
	list.sync()
	t.check(list.entries.size() == before and list.entries["skill/fire"]["status"] == "dummy", "and starts as a dummy")
	list.entries["skill/fire"]["status"] = "final"
	t.check(not list.problems().is_empty(), "final needs real art")
	# A new effect script has to say which effects it draws.
	var known := FileAccess.get_file_as_string("res://scripts/ui/CLAUDE.md")
	for folder: String in ["res://scripts/ui/", "res://scripts/ui/fx/"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with("_fx.gd"):
				t.check(known.contains(file) or known.contains(file.get_basename().to_pascal_case()), "%s is described in scripts/ui/CLAUDE.md" % file)
