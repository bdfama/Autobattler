class_name InboxChatBackend
extends ChatBackend
## Writes each message as one JSON line to feedback/inbox.jsonl, with a screenshot.
## Claude reads this inbox and turns the messages into changes.

const INBOX_FILE := "inbox.jsonl"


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
	return "Saved to inbox. Tell Claude in the project thread: \"check the inbox\"."
