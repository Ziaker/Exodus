extends SceneTree
## Captura o cabeçalho (barra de SP + nomes) da batalha Survival com nomes curtos e longos.

const OUT := "res://captures/"


func _initialize() -> void:
	call_deferred("_run")


func _wait_plan(b: Control) -> void:
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			return
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in ["jack_frost", "shuten_douji", "pixie", "girimekhala"]:
		SurvivalState.reset(false, "fallen")
		SurvivalState.patch({"seed": 3, "encounter_id": id})
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		await _wait_plan(b)
		for _i in 20:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(OUT + "sp_header_%s.png" % id))
		print("CAPTURED ", id)
		b.queue_free()
		for _i in 3:
			await process_frame
	quit(0)
