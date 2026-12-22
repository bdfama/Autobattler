extends Control
## Main menu over Davy's painted forest background, standing still, with
## floating fireflies and a dark panel behind the buttons.

const BACKGROUND: Texture2D = preload("res://art/backgrounds/main_menu.png")
const MUSIC: AudioStreamOggVorbis = preload("res://audio/menu_theme.ogg")
const MUSIC_VOLUME_DB := -9.0

var _music: AudioStreamPlayer
var _music_button: Button


func _ready() -> void:
	_build_background()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := UiKit.panel_style(Color(0.07, 0.12, 0.14, 0.78), UiKit.GOLD, 3)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(column)
	var title := UiKit.title("AUTOBATTLER")
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	column.add_child(title)
	var stats := UiKit.label("Gems %d   ·   Runs %d   ·   Wins %d   ·   Best floor %d" % [
		SaveManager.gems, SaveManager.runs_played, SaveManager.runs_won, SaveManager.best_floor], 16, UiKit.MUTED)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(stats)
	column.add_child(UiKit.button("New game", func() -> void: EventBus.go_to("class_select"), 320))
	column.add_child(UiKit.button("Build deck", func() -> void: EventBus.go_to("deck_builder"), 320))
	column.add_child(UiKit.button("Unlock cards", func() -> void: EventBus.go_to("unlocks"), 320))
	column.add_child(UiKit.button("Eternal leaderboard", func() -> void: EventBus.go_to("leaderboard"), 320))
	column.add_child(UiKit.button("Quit", func() -> void: get_tree().quit(), 320))
	var hint := UiKit.label("F1: talk to Claude (dev builds only)", 14, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	_build_music() # Last, so the panel does not cover the button.


func _build_music() -> void:
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC # Loops: set in menu_theme.ogg.import.
	_music.volume_db = MUSIC_VOLUME_DB
	add_child(_music)
	_music_button = UiKit.button("", _toggle_music, 130)
	_music_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	_music_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_music_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_music_button)
	_apply_music()


func _toggle_music() -> void:
	SaveManager.music_on = not SaveManager.music_on
	SaveManager.save_game()
	_apply_music()


func _apply_music() -> void:
	_music_button.text = "Music: on" if SaveManager.music_on else "Music: off"
	_music.playing = SaveManager.music_on


func _build_background() -> void:
	var picture := TextureRect.new()
	picture.texture = BACKGROUND
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	add_child(_fireflies())


func _fireflies() -> CPUParticles2D:
	var screen := get_viewport_rect().size
	var p := CPUParticles2D.new()
	p.position = screen / 2.0
	p.amount = 46
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = screen / 2.0
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 18.0
	p.orbit_velocity_min = -0.02
	p.orbit_velocity_max = 0.02
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	p.texture = ImageTexture.create_from_image(image)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 1.0, 0.9, 0.0))
	ramp.set_color(1, Color(1.0, 0.8, 0.4, 0.0))
	ramp.add_point(0.3, Color(0.75, 1.0, 0.85, 0.9))
	ramp.add_point(0.7, Color(1.0, 0.85, 0.5, 0.8))
	p.color_ramp = ramp
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = material
	return p
