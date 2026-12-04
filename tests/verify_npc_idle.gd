extends SceneTree
## Parado (sem andar nem virar), nenhum NPC pode mudar de tamanho nem de posição na tela. Mede o topo/base projetados do sprite
## 3D de cada NPC de vários estratos/sementes durante 180 quadros, com o jogador parado a 2-4 tiles dele.
var failed := false


func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _rect(w, sp: Sprite3D) -> Array:
	var cam: Camera3D = w.camera
	var up := cam.global_transform.basis.y
	var h: float = (sp.region_rect.size.y if sp.region_enabled else float(sp.texture.get_height())) * sp.pixel_size * sp.scale.y * 0.5
	var mid: Vector3 = sp.global_position + up * (sp.offset.y * sp.pixel_size * sp.scale.y) + cam.global_transform.basis.x * (sp.offset.x * sp.pixel_size * sp.scale.x)
	return [cam.unproject_position(mid + up * h), cam.unproject_position(mid - up * h)]


func _run() -> void:
	var worst := 0.0
	for pair in [[1, 1], [1, 2], [1, 3], [1, 5], [2, 1], [4, 1], [5, 1]]:
		SurvivalState.reset(true)
		SurvivalState.patch({"seed": pair[1], "stratum": pair[0], "enemies": []})
		var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
		w.battle_scene = ""
		root.add_child(w)
		await process_frame
		w.enemies_enabled = false
		for npc in w.npcs:
			var key: String = w._npc_key(npc)
			if not w.npc_sprites.has(key):
				continue
			var found := false
			for d in 4:
				for dist in [3, 2]:
					var ok := true
					for k in range(1, dist + 1):
						if w.is_wall(npc.cell - w.DIRS[d] * k) or not w._can_step(npc.cell - w.DIRS[d] * (k + 1), npc.cell - w.DIRS[d] * k):
							ok = false
					if ok and not found:
						found = true
						w.cell = npc.cell - w.DIRS[d] * dist
						w.facing = d
			if not found:
				continue
			w._snap_to_state()
			w.refresh_front_picture()
			for _i in 20:
				await process_frame
			var sp: Sprite3D = w.npc_sprites[key]
			var first: Array = _rect(w, sp)
			var drift := 0.0
			for _i in 180:
				await process_frame
				var r: Array = _rect(w, sp)
				drift = maxf(drift, maxf((r[0] as Vector2).distance_to(first[0]), (r[1] as Vector2).distance_to(first[1])))
			worst = maxf(worst, drift)
			if drift > 0.5:
				failed = true
				print("FAIL stratum %d seed %d %s drift %.2f px" % [pair[0], pair[1], key, drift])
		w.queue_free()
		await process_frame
	print("worst idle drift: %.3f px" % worst)
	print("verify_npc_idle: ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)
