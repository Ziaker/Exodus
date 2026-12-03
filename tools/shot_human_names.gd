extends SceneTree
## Captura dos nomes de classe dos humanos genéricos (criador 2026-12-03).
## Uso: Godot --resolution 1088x832 --path . -s res://tools/shot_human_names.gd -- <png> <seed>


func _initialize() -> void:
	ProgressStore.save_path_override = "user://shot_human_names_progress.json"
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "captures/human_names.png"
	var sd: int = int(args[1]) if args.size() > 1 else 9001
	SurvivalState.reset()
	SurvivalState.patch({"seed": sd, "stratum": 1, "encounter_id": "humans_s1",
		"party": [SurvivalAllies.anubis_member("cap_a")],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 12, "mak": 16, "defense": 5, "mef": 5, "agi": 40}})
	var battle: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	for _i in 1500:
		if battle.hud != null and battle.hud.mode == "plan":
			break
		if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
			battle.proceed()
		await process_frame
	for _i in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("SHOT_OK ", out)
	quit(0)
