class_name PerfectWord
extends RefCounted
## The big "PERFECT!" over the field (sim event `perfect`), looking and sounding like the word of a
## recipe brewed in the right order (RecipeBrew). A dummy effect (other/perfect): replace the look here.

const NODE := "PerfectWord"
const SECONDS := 1.0
const FADE := 0.25


## One at a time: a new one replaces the one still on screen. Never takes clicks.
static func show_on(parent: Control, speed: float = 1.0) -> Label:
	var old := parent.get_node_or_null(NODE)
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var word := RecipeKit.big_label("PERFECT!", 120, UiKit.GOLD)
	word.name = NODE
	word.z_index = 90
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.position = Vector2(0, 200)
	word.size = Vector2(1280, 130)
	word.pivot_offset = word.size / 2.0
	word.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	word.add_theme_constant_override("outline_size", 16)
	parent.add_child(word)
	Sfx.play("recipe_perfect")
	var pop := word.create_tween().set_parallel()
	pop.set_speed_scale(maxf(1.0, speed * 0.75))
	pop.tween_property(word, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * 2.0).set_ease(Tween.EASE_OUT)
	pop.tween_property(word, "modulate", Color.WHITE, 0.26).from(Color(2, 2, 2))
	pop.tween_property(word, "modulate:a", 0.0, FADE).set_delay(SECONDS - FADE)
	pop.chain().tween_callback(word.queue_free)
	return word
