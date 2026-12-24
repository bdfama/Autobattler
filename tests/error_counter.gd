extends Logger
## Collects engine errors whose text holds `needle`, so a test can fail on them (OS.add_logger).

var needle: String
var found: PackedStringArray = []


func _init(p_needle: String) -> void:
	needle = p_needle


func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
		_error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if needle in rationale or needle in code:
		found.append(rationale if rationale != "" else code)
