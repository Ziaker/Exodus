extends SceneTree
## Captura real do efeito 3D do posto/túmulo (D-194): janela real, de frente para o vão de um posto de verdade.
## Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 60 -s tools/capture_post_fx.gd -- [indice_do_posto]
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const POSTS := preload("res://scripts/survival/survival_posts.gd")
const OUT := "res://captures/post_fx/"
var w: Node


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := int(args[0]) if args.size() > 0 else 0
	ProgressStore.save_path_override = "user://capture_post_guard.json"
	SurvivalState.reset()
	change_scene_to_file(SurvivalData.WORLD_SCENE)
	await _frames(30)
	w = current_scene
	var post: Dictionary = POSTS.all()[idx]
	w.cell = post.cell + Vector2i.DOWN
	w.facing = 0
	w._snap_to_state()
	await _frames(60)
	print("POST ", post, " stand ", w.cell, " pivot ", w.pivot.position)
	await _shot("before")
	for kind in ["relic", "first", "empty"]:
		w._post_fx(post, kind)
		var t := 0.0
		for mark in [0.2, 0.6, 1.2]:
			while t < mark:
				await process_frame
				t += 1.0 / 60.0
			await _shot("%s_%03d" % [kind, int(mark * 100)])
		await _frames(150)
	ProgressStore.clear()
	quit(0)
