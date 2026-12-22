extends CanvasLayer
## In-game chat to give Claude feedback while playing. Press F1 to open or close.
##
## Turn it off: Project Settings > Autobattler > Dev > Dev Chat Enabled.
## It is always off in release (non-debug) exports.

const TOGGLE_KEY := KEY_F1
const SETTING := "autobattler/dev/dev_chat_enabled"

var backend: ChatBackend = InboxChatBackend.new()
var _panel: PanelContainer
var _history: RichTextLabel
var _line_edit: LineEdit
var _screenshot: Image
var _paused_before: bool = false
var _notes_sync := NotesSync.new()


static func is_enabled() -> bool:
	return OS.is_debug_build() and bool(ProjectSettings.get_setting(SETTING, true))


func _ready() -> void:
	if not is_enabled():
		queue_free()
		return
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_panel.visible = false
	if OS.has_feature("editor") and DisplayServer.get_name() != "headless":
		InboxChatBackend.mark_fixed()
		_notes_sync.finished.connect(_on_notes_synced)
		if FileAccess.file_exists(InboxChatBackend.feedback_dir().path_join(InboxChatBackend.INBOX_FILE)):
			_notes_sync.start() # Notes that could not be sent last time go along now.


func _exit_tree() -> void:
	_notes_sync.stop()


func _on_notes_synced(ok: bool) -> void:
	_history.append_text("[color=#aab6d6]%s[/color]\n" % (
		"Your notes are on GitHub." if ok else "Not on GitHub yet: your notes are saved here and go along next time."))


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(0.04, 0.07, 0.16, 0.96), UiKit.GOLD, 2))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -420
	_panel.offset_top = 10
	_panel.offset_right = -10
	_panel.offset_bottom = -10
	add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	column.add_child(UiKit.label("Talk to Claude", 22, UiKit.GOLD))
	var hint := UiKit.label("Say what should change. A screenshot and the game state are attached. F1 or Esc closes.", 13, UiKit.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)

	_history = RichTextLabel.new()
	_history.bbcode_enabled = true
	_history.scroll_following = true
	_history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_history.add_theme_font_size_override("normal_font_size", 15)
	column.add_child(_history)

	var row := HBoxContainer.new()
	column.add_child(row)
	_line_edit = LineEdit.new()
	_line_edit.placeholder_text = "e.g. the slime hits too hard"
	_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line_edit.text_submitted.connect(func(_text: String) -> void: _send())
	row.add_child(_line_edit)
	row.add_child(UiKit.button("Send", _send, 80))


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == TOGGLE_KEY or (event.keycode == KEY_ESCAPE and _panel.visible):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if not _panel.visible:
		# Grab the screen before the panel covers it.
		_screenshot = get_viewport().get_texture().get_image()
		_paused_before = get_tree().paused
		get_tree().paused = true
		_panel.visible = true
		_line_edit.grab_focus()
	else:
		_panel.visible = false
		get_tree().paused = _paused_before


func _send() -> void:
	var message := _line_edit.text.strip_edges()
	if message.is_empty():
		return
	_line_edit.clear()
	_history.append_text("[b]You:[/b] %s\n" % message)
	var status := backend.send(message, _context(), _screenshot)
	_history.append_text("[color=#aab6d6]%s[/color]\n" % status)
	if OS.has_feature("editor"):
		_notes_sync.start()


func _context() -> Dictionary:
	return {
		"screen": EventBus.current_screen,
		"run": RunState.summary(),
		"game_version": ProjectSettings.get_setting("application/config/version", "dev"),
	}
