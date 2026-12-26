class_name TokenNumbers
extends RefCounted
## What pops up over a UnitToken: damage numbers, mega hits, blocked damage and words, and
## the outlined label they and the bars are written with.

## Seconds a damage number stays at 1x.
const NUMBER_TIME := 1.2
## The number of a mega hit (pop_mega): font size, depth and how much longer it stays.
const MEGA_FONT := 60
const MEGA_Z := 45
const MEGA_EXTRA := 0.5
## Burn numbers start this low on the unit and lie under every hit number, so they never hide one.
const BURN_DROP := 0.7
const BURN_Z := 19
const MEGA_SHADER := "shader_type canvas_item;
uniform float height = 60.0;
uniform vec3 above : source_color = vec3(1.0, 0.91, 0.36);
uniform vec3 below : source_color = vec3(1.0, 0.45, 0.08);
varying float down;
void vertex() { down = VERTEX.y / height; }
void fragment() { COLOR.rgb = mix(above, below, smoothstep(0.3, 0.8, down)); }"
static var _mega_shader: Shader


## Damage that block took: a number with a shield, above the damage number.
static func pop_blocked(token: UnitToken, text: String) -> void:
	var note := UiKit.blocked_note(text)
	note.position = Vector2(randf_range(-58.0, -30.0), -58)
	token._hud.add_child(note)
	UiKit.float_away(note)


## `shift` keeps numbers that come in quick succession apart; `burn` puts it low, under the hits.
static func pop_number(token: UnitToken, text: String, color: Color, font_size: int, seconds: float, shift: Vector2,
		burn: bool) -> void:
	var number := outlined(text, font_size, color)
	number.add_theme_constant_override("outline_size", 5)
	number.z_index = BURN_Z if burn else 20
	if burn:
		number.name = "Burn"
	# Not faded or moved with the token: the number of the last hit stays readable.
	number.top_level = true
	token.add_child(number)
	var from := token.get_global_transform() * Vector2(token.size.x / 2.0 - 16 + randf_range(-8.0, 8.0), token.size.y * BURN_DROP if burn else token._pop_top() + 4.0) + shift
	number.position = from
	var tween := number.create_tween()
	tween.tween_property(number, "position:y", from.y - (8.0 if burn else 36.0), seconds * 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_interval(seconds * 0.4)
	tween.tween_property(number, "modulate:a", 0.0, seconds * 0.25)
	tween.tween_callback(number.queue_free)


## A mega hit: large pixel digits from gold to orange that punch in, above every other
## number, kept under the header and inside the screen. A mega Burn (`burn`) is a fire ramp,
## low on the unit and under the hit numbers.
static func pop_mega(token: UnitToken, text: String, seconds: float, burn: bool = false) -> void:
	var number := Control.new()
	number.name = "BurnMega" if burn else "Mega"
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.top_level = true
	number.z_as_relative = burn
	number.z_index = BURN_Z if burn else MEGA_Z
	var font := UiKit.title_font()
	var area := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, MEGA_FONT)
	number.size = area
	number.pivot_offset = area / 2.0
	# The dark outline below, the colored digits (no outline, so the shader keeps it dark) on top.
	for top: bool in [false, true]:
		var label := Label.new()
		label.name = "Digits" if top else "Outline"
		label.text = text
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", MEGA_FONT)
		label.add_theme_color_override("font_color", Color.WHITE if top else UiKit.OUTLINE)
		label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
		label.add_theme_constant_override("outline_size", 0 if top else 14)
		if top:
			if _mega_shader == null:
				_mega_shader = Shader.new()
				_mega_shader.code = MEGA_SHADER
			var shaded := ShaderMaterial.new()
			shaded.shader = _mega_shader
			shaded.set_shader_parameter("height", area.y)
			if burn:
				var fire := UiKit.element_color(CardData.Element.FIRE)
				shaded.set_shader_parameter("above", fire.lightened(0.45))
				shaded.set_shader_parameter("below", fire.darkened(0.1))
			label.material = shaded
		number.add_child(label)
	token.add_child(number)
	var from := token.get_global_transform() * Vector2(token.size.x / 2.0, token.size.y * BURN_DROP if burn else token._pop_top())
	from = mega_place(from - Vector2(area.x / 2.0, 0.0 if burn else area.y * 0.6), area)
	number.position = from
	number.scale = Vector2.ONE * 2.0
	var tween := number.create_tween()
	tween.tween_property(number, "scale", Vector2.ONE * 0.9, 0.12).set_ease(Tween.EASE_IN)
	tween.tween_property(number, "scale", Vector2.ONE, 0.1)
	tween.tween_property(number, "position:y", mega_place(from - Vector2(0, 8 if burn else 24), area).y, seconds * 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_interval(seconds * 0.4)
	tween.tween_property(number, "modulate:a", 0.0, seconds * 0.25)
	tween.tween_callback(number.queue_free)


## `at` moved so a mega number of this size, also while it punches in, stays on the screen
## and clear of the header.
static func mega_place(at: Vector2, area: Vector2) -> Vector2:
	var margin := Vector2(area.x * 0.2 + 8.0, area.y * 0.2 + 4.0)
	return at.clamp(Vector2(margin.x, UiKit.HEADER_HEIGHT + margin.y), Vector2(1280, 720) - area - margin)


## A buff or other word over the head, one after the other.
static func pop_note(token: UnitToken, text: String, color: Color) -> void:
	var note := outlined(text, 13, color)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.z_index = 21
	note.modulate.a = 0.0
	token.add_child(note)
	note.size = note.get_minimum_size()
	note.position = Vector2(token.size.x / 2.0 - note.size.x / 2.0, token._pop_top() - 28.0 - note.size.y)
	var wait := token._notes * 0.8
	token._notes += 1
	var tween := token.create_tween()
	tween.tween_interval(wait)
	tween.tween_property(note, "modulate:a", 1.0, 0.08)
	tween.tween_property(note, "position:y", note.position.y - 20.0, 0.9)
	tween.parallel().tween_property(note, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(func() -> void:
		token._notes -= 1
		note.queue_free())


## The "buff" event's text, short enough to float over a unit: at most two lines.
static func short_note(text: String) -> String:
	for pair: Array in [["immune to Stun", "unstoppable"],
			["can't drop below 1 HP", "undying"], ["Burn that does not wear off", "endless Burn"],
			["Burn on whoever hits", "Burn thorns"], ["heals ", "+"], [" at the end of each turn", "/turn"],
			[" with every hit", "/hit"], [" damage on every hit", "/hit"], [" damage from every hit", " taken"], [" from every heal", "/heal"], ["takes ", ""], ["miss chance", "miss"],
			["damage taken", "taken"], ["reaction damage", "reaction"],
			[" per turn", "/turn"]]:
		text = text.replace(pair[0], pair[1])
	var parts := text.split(", ", false)
	if parts.size() <= 2:
		return "\n".join(parts)
	return "%s\n%s +%d" % [parts[0], parts[1], parts.size() - 2]


static func outlined(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
