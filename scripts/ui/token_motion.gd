class_name TokenMotion
extends RefCounted
## How the body of a UnitToken moves and what it shows: the lunge and hop of a unit without
## sheets, an animated sprite (UnitData.sprite_frames) and the pictures copies are drawn from.

## Body movement of units without an animation sheet, in pixels.
const LUNGE := 14.0 * BoardView.CAMERA
const HOP := 10.0 * BoardView.CAMERA


## The attack of a unit without a sheet: a short lunge the way it looks.
static func lunge(token: UnitToken, speed: float) -> void:
	var index := UnitSprite.DIRECTIONS.find(token.facing)
	# Rows turn clockwise from south; squash to the iso view.
	var way := Vector2.DOWN.rotated(-index * PI / 4.0) * Vector2(1.0, 0.5)
	move_body(token, way.normalized() * LUNGE, speed)


static func hop(token: UnitToken, speed: float) -> void:
	move_body(token, Vector2(0, -HOP), speed)


## Moves only the body and back; the token's position belongs to the move tween.
static func move_body(token: UnitToken, offset: Vector2, speed: float) -> void:
	var body: Variant = token._anim if token._anim != null else token._body
	if token._body_tween != null and token._body_tween.is_valid():
		token._body_tween.kill()
		body.position = token._body_home
	if not token.is_inside_tree():
		return
	token._body_home = body.position
	var time := 0.08 / maxf(speed, 0.01)
	token._body_tween = token.create_tween()
	token._body_tween.tween_property(body, "position", token._body_home + offset, time)
	token._body_tween.tween_property(body, "position", token._body_home, time)


## What the body shows now and where, for a drawn copy: {"texture", "rect"}, {} without art.
static func body_picture(token: UnitToken) -> Dictionary:
	if token._sprite != null:
		var shown := token._sprite.shown_texture()
		var at := token._sprite.shown_rect()
		if token._sprite.is_mirrored():
			shown = token._sprite.mirrored_picture()
		return {"texture": shown, "rect": Rect2(token._sprite.position + at.position, at.size)}
	var rect := token._body as TextureRect
	return {} if rect == null else {"texture": rect.texture, "rect": Rect2(rect.position, rect.size)}


## body_picture(), also for an animated unit and for one without art (its whole box).
static func outline_picture(token: UnitToken) -> Dictionary:
	if token._anim != null:
		var frame := token._anim.sprite_frames.get_frame_texture(token._anim.animation, token._anim.frame)
		return {"texture": frame, "rect": Rect2(token._anim.position, frame.get_size() * token._anim.scale)}
	var picture := body_picture(token)
	return picture if not picture.is_empty() else {"texture": null, "rect": Rect2(token._body.position, token._body.size)}


## Animated unit sprite (UnitData.sprite_frames): loops "idle", plays "hit" when damaged.
## Call before the token is put on the board, it changes the body size.
static func add_animation(token: UnitToken, frames: SpriteFrames) -> void:
	if frames == null or not frames.has_animation(&"idle"):
		return
	token._body.visible = false
	var first := frames.get_frame_texture(&"idle", 0)
	var factor := TokenBody.sprite_scale(first) * token.body_scale
	token._anim = AnimatedSprite2D.new()
	token._anim.sprite_frames = frames
	token._anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	token._anim.centered = false
	token._anim.scale = Vector2.ONE * factor
	token._anim.position = token._place_body(TokenBody.used_rect(first), factor)
	TokenHud.place(token)
	token.add_child(token._anim)
	token.move_child(token._anim, 0)
	token._anim.play(&"idle")
	token._anim.animation_finished.connect(func() -> void: token._anim.play(&"idle"))
