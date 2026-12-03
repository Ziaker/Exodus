extends SceneTree
## Captura das cores do log por tipo de ação: simula uma ação já definida de cada tipo (criador 2026-12-03).
## Uso: Godot --resolution 1088x832 --path . -s res://tools/shot_plan_log_kinds.gd -- captures/plan_kinds

var battle: Control


func _initialize() -> void:
	ProgressStore.save_path_override = "user://shot_plan_kinds_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(path: String) -> void:
	battle.hud.queue_redraw()
	await _frames(60)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _run() -> void:
	var base := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "captures/plan_kinds"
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
	var foe: BattleUnit = battle.hud.opponents[0]
	var opts: Array = battle._plan_options.duplicate()
	for extra in ["PRAY", "ABSORB"]:
		if not opts.has(extra):
			opts.append(extra)
	battle._plan_options.assign(opts)
	battle.hud.plan_options = battle._plan_options
	# [nome, comando, skill, cursor]
	var cases := [
		["magic", "FIGHT", &"umbral_syphon", "FIGHT"],
		["support", "FIGHT", &"weaken", "PASS"],
		["pray", "PRAY", &"", "ABSORB"],
		["other", "ABSORB", &"", "ITEM"],
	]
	for c in cases:
		battle._planned.assign([battle._plan_options.find(String(c[1]))])
		battle._planned_skills.assign([{"skill": c[2]} if c[2] != &"" else {}])
		battle._planned_targets.assign([foe if c[1] != "PRAY" else null])
		battle.hud.mode = "plan"
		battle.hud.plan_index = maxi(0, battle._plan_options.find(String(c[3])))
		await _shot("%s_%s.png" % [base, c[0]])
		print("SHOT_OK ", c[0], " lines=", battle.hud.visible_log_lines())
	quit(0)
