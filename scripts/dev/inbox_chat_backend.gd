class_name InboxChatBackend
extends ChatBackend
## Writes each message as one JSON line to feedback/inbox.jsonl, with a screenshot.
## Claude reads this inbox and turns the messages into changes.

const INBOX_FILE := "inbox.jsonl"
## Times of notes that are done, one per line. Comes in with every game update.
const FIXED_FILE := "res://feedback/fixed.txt"


## Inside the editor: the project's feedback/ folder. In a build: user://feedback.
static func feedback_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://feedback")
	return ProjectSettings.globalize_path("user://feedback")


func send(message: String, context: Dictionary, screenshot: Image) -> String:
	var dir := feedback_dir()
	DirAccess.make_dir_recursive_absolute(dir.path_join("screenshots"))
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var entry := {
		"time": Time.get_datetime_string_from_system(false, true),
		"message": message,
		"context": context,
		"status": "new",
	}
	if screenshot != null:
		var shot_name := "screenshots/%s.png" % stamp
		if screenshot.save_png(dir.path_join(shot_name)) == OK:
			entry["screenshot"] = shot_name
	var path := dir.path_join(INBOX_FILE)
	var file: FileAccess
	if FileAccess.file_exists(path):
		file = FileAccess.open(path, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
	else:
		file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "Could not write inbox: %s" % error_string(FileAccess.get_open_error())
	file.store_line(JSON.stringify(entry))
	return "Saved. Tell Claude in the project: \"check my notes\"."


## Sets notes listed in feedback/fixed.txt to "fixed" in the inbox. Other lines stay as they are.
static func mark_fixed() -> void:
	var path := feedback_dir().path_join(INBOX_FILE)
	if not FileAccess.file_exists(path) or not FileAccess.file_exists(FIXED_FILE):
		return
	var fixed := read_lines(FileAccess.get_file_as_string(FIXED_FILE))
	var before := FileAccess.get_file_as_string(path)
	var after := apply_fixed(before, fixed)
	if after == before:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(after)


## The lines without line ends: git on Windows writes CRLF.
static func read_lines(text: String) -> PackedStringArray:
	return text.replace("\r", "").split("\n", false)


static func apply_fixed(inbox: String, fixed: PackedStringArray) -> String:
	var lines := inbox.split("\n")
	for i in lines.size():
		if lines[i].strip_edges() == "":
			continue
		var entry: Variant = JSON.parse_string(lines[i])
		if entry is Dictionary and entry.get("status") == "new" and fixed.has(String(entry.get("time", ""))):
			entry["status"] = "fixed"
			lines[i] = JSON.stringify(entry)
	return "\n".join(lines)
