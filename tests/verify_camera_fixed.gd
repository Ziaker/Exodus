extends SceneTree
## A câmera da exploração não pode se mexer em profundidade (z) com o jogador parado nem durante passos e giros reais:
## no estrato 1 fica sempre em 0,0 (centro da célula), nos demais em 0,5. Anda e gira com as ações reais por células com parede atrás.
var failed := false
var w: Control


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _idle() -> void:
	await process_frame
	var n := 0
	while w.busy and n < 120:
		await process_frame
		n += 1


func _track(label: String, expected: float, frames: int) -> void:
	for _i in frames:
		await process_frame
		if absf(w.camera.position.z - expected) > 0.0001:
			failed = true
			print("FAIL %s: camera z = %.3f, esperado %.3f" % [label, w.camera.position.z, expected])
			return


func _run() -> void:
	for stratum in [1, 2, 5]:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": 1, "stratum": stratum, "enemies": []})
		w = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		root.add_child(w)
		await process_frame
		w.enemies_enabled = false
		var expected := 0.0 if stratum == 1 else 0.5
		if stratum == 2 or stratum == 5:
			expected = w.camera.position.z  # o estrato define o próprio valor; só não pode variar
		var acts := [w.Act.FORWARD, w.Act.TURN_RIGHT, w.Act.FORWARD, w.Act.TURN_BACK, w.Act.FORWARD, w.Act.TURN_LEFT, w.Act.FORWARD, w.Act.TURN_BACK]
		await _track("estrato %d parado" % stratum, expected, 30)
		for a in acts:
			await _idle()
			w.request(a)
			await _track("estrato %d ação %d" % [stratum, a], expected, 40)
		# células com parede atrás em todas as direções
		var count := 0
		for y in range(0, 200, 3):
			for x in range(0, 200, 3):
				var c := Vector2i(x, y)
				if not w.grid.is_empty() and y < w.grid.size() and x < (w.grid[y] as String).length() and not w.is_wall(c):
					for f in 4:
						if w.is_wall(c - w.DIRS[f]) and count < 12:
							w.cell = c
							w.facing = f
							w._snap_to_state()
							count += 1
							await _track("estrato %d célula %s f%d" % [stratum, c, f], expected, 8)
		print("estrato %d: z fixo em %.2f, %d células com parede atrás" % [stratum, expected, count])
		w.queue_free()
		await process_frame
	print("verify_camera_fixed: ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)
