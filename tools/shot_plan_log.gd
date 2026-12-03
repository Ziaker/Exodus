extends SceneTree
## Captura do log com uma ação já definida e o cursor na próxima (criador 2026-12-03).
## Uso: Godot --resolution 1088x832 --path . -s res://tools/shot_plan_log.gd -- <png>

var battle: Control


func _initialize() -> void:
	ProgressStore.save_path_override = "user://shot_plan_log_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "captures/plan_log.png"
	SurvivalState.reset()
	var anpu := SurvivalAllies.anubis_member("cap_a")
	SurvivalState.patch({"seed": 42, "stratum": 1, "encounter_id": "humans_s1", "party": [anpu],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 12, "mak": 16, "defense": 5, "mef": 5, "agi": 40}})
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	for _i in 1500:
		if battle.hud != null and battle.hud.mode == "plan":
			break
		if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
			battle.proceed()
		await process_frame
	await _frames(30)
	battle.submit_plan(0)
	for _i in 120:
		if battle.hud.mode in ["target", "skill"]:
			break
		await process_frame
	if battle.hud.mode == "skill":
		battle.submit_skill(0)
		await _frames(30)
	if battle.hud.mode == "target":
		battle.submit_target(0)
	for _i in 120:
		if battle.hud.mode == "plan" and not battle._planned.is_empty():
			break
		await process_frame
	for row in ["REST", "ITEM", "FIGHT"]:
		battle.hud.plan_index = maxi(0, battle._plan_options.find(row))
		battle.hud.queue_redraw()
		await _frames(25)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(out.replace(".png", "_%s.png" % row.to_lower()))
		print("SHOT_OK ", row, " lines=", battle.hud.visible_log_lines())
	quit(0)
