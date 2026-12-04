extends SceneTree
## Foto da batalha contra um Warden (fila de turnos longa, HP dos inimigos) para auditar texto cortado/sobreposto.
## Rodar (janela): Godot_v4.7.2-stable_win64_console.exe --path . -s tools/capture_warden_battle.gd -- <encounter> <estrato>
const SANDBOX := preload("res://tests/progress_sandbox.gd")


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _run() -> void:
	ProgressStore.save_path_override = "user://capture_warden.json"
	var args := OS.get_cmdline_user_args()
	var enc := String(args[0]) if args.size() > 0 else "succubus"
	var stratum := int(args[1]) if args.size() > 1 else 3
	SurvivalState.reset(false, "fallen")
	SurvivalState.patch({"seed": 5, "stratum": stratum, "encounter_id": enc})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	for _i in 40:
		await process_frame
	if args.size() > 2 and String(args[2]) == "long":
		# fila longa como a do criador: só para auditar o encaixe do texto na tela
		for nm in ["Human C", "Cerberus", "Cerberus", "Warden Succubus"]:
			var st := UnitStats.new()
			st.max_hp = 20
			b.state.turn_order.append(BattleUnit.new(StringName("x_" + nm + str(b.state.turn_order.size())), nm, st, false))
		for _i in 5:
			await process_frame
		var bad := 0
		for r: Rect2 in b.hud.turn_strip_rects():
			if r.position.x < 0.0 or r.end.x > 544.0 and false:
				bad += 1
		var rects: Array[Rect2] = b.hud.turn_strip_rects()
		print("STRIP first.x=%.1f last.end=%.1f screen=%.1f px=%d" % [rects[0].position.x, rects[-1].end.x, b.hud.SCREEN.x, b.hud._strip_px])
	var names: Array = []
	for u in b.state.turn_order:
		names.append(u.display_name)
	print("TURN ORDER: ", names)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/warden_battle_%s.png" % enc))
	ProgressStore.clear()
	quit(0)
