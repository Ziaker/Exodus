extends SceneTree
## D-230: painel HIRE do santuário com cada Animal oferecido (janela, não headless).
const SANDBOX := preload("res://tests/progress_sandbox.gd")


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _run() -> void:
	var done := {}
	var seed := 1
	while done.size() < 8 and seed < 3000:
		var st := 1 + seed % 5
		var id := SurvivalAllies.hire_animal(seed, st)
		if id.is_empty() or done.has(id):
			seed += 1
			continue
		done[id] = true
		SurvivalState.reset(true, "fallen")
		SurvivalState.patch({"seed": seed, "stratum": st, "macca": 3000})
		var w: Node = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		root.add_child(w)
		for _i in 14:
			await process_frame
		w.open_hire()
		w.hire_index = 2
		w._redraw()
		for _i in 6:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://captures/d230/hire_%s.png" % id))
		print("CAPTURED hire_%s seed=%d st=%d price=%d" % [id, seed, st, int(w.hire_rows()[2].price)])
		w.queue_free()
		for _i in 4:
			await process_frame
		seed += 1
	quit(0)
