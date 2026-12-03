extends SceneTree
## Captura do submenu AI / INSPECT do menu C.
## Godot --resolution 816x624 --path . -s res://tools/capture_ai_inspect.gd

const OUT_DIR := "res://captures/ai_inspect"


func _initialize() -> void:
	call_deferred("_run")


func _snap(filename: String) -> void:
	for _i in 8:
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	print("CAPTURE %s -> %s" % [filename, "OK" if img.save_png(abs_dir.path_join(filename)) == OK else "ERR"])


func _run() -> void:
	ProgressStore.save_path_override = "user://ai_inspect_progress.json"
	SurvivalState.reset(true)
	var pix := SurvivalAllies.new_member("ai_p", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 5)
	SurvivalState.patch({"seed": 5, "skills": ["lunge", "energy_eat", "heat_wave", "bleedbuff"],
			"party": [SurvivalAllies.yoch_member("ai_y"), pix]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	for _i in 8:
		await process_frame
	w.show_notice("")
	w.toggle_menu()
	await _snap("01_list.png")
	w.menu_index = 1
	w.confirm_menu()
	await _snap("02_choice.png")
	w.move_menu(1)
	w.confirm_menu()
	await _snap("03_inspect_yoch.png")
	w.back_menu_sub()
	w.back_menu_sub()
	w.menu_index = 2
	w.confirm_menu()
	w.move_menu(1)
	w.confirm_menu()
	w.move_menu(1)
	w.move_menu(1)
	await _snap("04_inspect_demon.png")
	w.back_menu_sub()
	w.back_menu_sub()
	w.menu_index = 0
	w.confirm_menu()
	await _snap("05_inspect_hero.png")
	quit(0)
