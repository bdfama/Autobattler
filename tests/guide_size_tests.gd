extends RefCounted
## Area guides are read on every job: they stay short (TEAMS.md).

const GUIDES: Array[String] = ["res://CLAUDE.md", "res://data/CLAUDE.md", "res://scripts/autoload/CLAUDE.md",
	"res://scripts/battle/CLAUDE.md", "res://scripts/ui/CLAUDE.md"]
const LIMIT := 8000


func run(t: SceneTree) -> void:
	for path in GUIDES:
		var size := FileAccess.get_file_as_bytes(path).size()
		t.check(size > 0 and size < LIMIT, "%s stays under %d bytes (%d)" % [path, LIMIT, size])
