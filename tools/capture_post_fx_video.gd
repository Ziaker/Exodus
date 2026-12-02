extends SceneTree
## Vídeo real do efeito 3D do túmulo (D-194): quadros a 30 fps de cada resultado; ffmpeg monta os .mp4.
## Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 60 -s tools/capture_post_fx_video.gd -- [indice_do_posto]
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const POSTS := preload("res://scripts/survival/survival_posts.gd")
const OUT := "res://captures/post_fx_video/"
var w: Node


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := int(args[0]) if args.size() > 0 else 0
	ProgressStore.save_path_override = "user://capture_post_guard.json"
	SurvivalState.reset()
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	for _i in 30: await process_frame
	w = current_scene
	var post: Dictionary = POSTS.all()[idx]
	w.cell = post.cell + Vector2i.DOWN
	w.facing = 0
	w._snap_to_state()
	for _i in 60: await process_frame
	for kind in ["relic", "first", "wound"]:
		var dir := ProjectSettings.globalize_path(OUT + kind)
		DirAccess.make_dir_recursive_absolute(dir)
		for _i in 20: await process_frame
		var n := 0
		for f in 210:  # 3,5 s: 0,3 s parado, efeito, 0,3 s depois
			if f == 18:
				w._post_fx(post, kind)
			await process_frame
			if f % 2 == 0:
				root.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [dir, n], 0.92)
				n += 1
		for _i in 60: await process_frame
	ProgressStore.clear()
	quit(0)
