class_name NotesSync
extends RefCounted
## Pushes the DevChat inbox and screenshots to the `feedback-notes` branch on GitHub, so
## Claude can read new notes when this computer is off. It uses its own git directory
## (feedback/.notes_git), so the game's branch, index and files are never touched.
## Runs on a thread. Without git or internet the notes stay here and go along next time.

signal finished(ok: bool)

const BRANCH := "feedback-notes"
const GIT_DIR := ".notes_git"

var _thread: Thread
var _again: bool = false


## Starts a sync, or one more after the current one if a sync is running.
func start() -> void:
	if _thread != null:
		_again = true
		return
	_thread = Thread.new()
	_thread.start(_run.bind(ProjectSettings.globalize_path("res://"), InboxChatBackend.feedback_dir()))


## Call before quitting; waits for a running sync.
func stop() -> void:
	_again = false
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _run(project_dir: String, notes_dir: String) -> void:
	_done.call_deferred(sync_now(project_dir, notes_dir))


func _done(ok: bool) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	finished.emit(ok)
	if _again:
		_again = false
		start()


## Blocking. Returns true when GitHub has every note.
static func sync_now(project_dir: String, notes_dir: String) -> bool:
	var origin: Array = []
	if OS.execute("git", ["-C", project_dir, "remote", "get-url", "origin"], origin) != 0:
		return false
	var url := String(origin[0]).strip_edges()
	var git: Array[String] = ["-C", notes_dir, "--git-dir=" + notes_dir.path_join(GIT_DIR), "--work-tree=" + notes_dir,
		# A neutral author: the repository is public.
		"-c", "user.name=DevChat", "-c", "user.email=devchat@localhost", "-c", "commit.gpgsign=false", "-c", "core.autocrlf=false"]
	if not DirAccess.dir_exists_absolute(notes_dir.path_join(GIT_DIR)):
		if _git(git, ["init", "--quiet"]) != 0:
			return false
	if _git(git, ["rev-parse", "--verify", "--quiet", "HEAD"]) != 0:
		# First time here: continue after the notes that are already on GitHub.
		_git(git, ["symbolic-ref", "HEAD", "refs/heads/" + BRANCH])
		if _git(git, ["fetch", "--quiet", url, BRANCH]) == 0:
			_git(git, ["reset", "--quiet", "--soft", "FETCH_HEAD"])
	if _git(git, ["add", "--force", "--", InboxChatBackend.INBOX_FILE, "screenshots"]) != 0:
		return false
	if _git(git, ["diff", "--cached", "--quiet"]) != 0 and _git(git, ["commit", "--quiet", "-m", "DevChat notes"]) != 0:
		return false
	return _git(git, ["push", "--quiet", url, "HEAD:refs/heads/" + BRANCH]) == 0


static func _git(base: Array[String], args: Array) -> int:
	return OS.execute("git", PackedStringArray(base + args))
