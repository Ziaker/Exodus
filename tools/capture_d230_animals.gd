extends SceneTree
## D-230: captura da luta real do Survival contra cada um dos 8 Animais elite (janela, não headless).
const SANDBOX := preload("res://tests/progress_sandbox.gd")


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _run() -> void:
	var ids := SurvivalData.animal_ids()
	for k in ids.size():
		var id: String = ids[k]
		SurvivalState.reset(true, "fallen")
		SurvivalState.patch({"seed": 7, "stratum": 1 + k % 5, "encounter_id": id, "encounter_instance": "%s#%d" % [id, k + 2]})
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		for _i in 600:
			if b.hud != null and b.hud.mode == "plan":
				break
			await process_frame
		for _i in 40:
			await process_frame
		var f: BattleUnit = b.hud.opponents[0]
		print("%s st=%d SP=%d skills=%s" % [id, 1 + k % 5, f.stats.sp_value(), str(f.skills)])
		var image: Image = root.get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path("res://captures/d230/battle_%s.png" % id))
		b.queue_free()
		for _i in 5:
			await process_frame
	quit(0)
