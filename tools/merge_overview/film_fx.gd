extends SceneTree
## Films the effect of every element pair as the fight draws it: <folder>/<fx>_<frame>.png.
##   xvfb-run godot --path . -s tools/merge_overview/film_fx.gd -- <folder>
## Needs a display; run it with --fixed-fps so a frame is always the same moment.

const FRAMES := 12
const STEP := 5 ## Drawn frames between two pictures.
const CUT := Rect2i(500, 190, 280, 300)


func _initialize() -> void:
	_film.call_deferred()


func _film() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var back := ColorRect.new()
	back.color = Color("16292e")
	back.size = Vector2(1280, 720)
	root.add_child(back)
	for fx: String in SkillComboData.Fx.keys():
		var stage := BattleFx.new()
		root.add_child(stage)
		await process_frame
		var at: Array[Vector2] = [Vector2(640, 400)]
		stage.skill(fx.to_lower(), Vector2(520, 460), at, false)
		for n in FRAMES:
			for i in STEP:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().get_region(CUT).save_png(folder.path_join("%s_%02d.png" % [fx.to_lower(), n]))
		stage.queue_free()
		await process_frame
	quit(0)
