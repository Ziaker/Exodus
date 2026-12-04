extends SceneTree
## A figura 2D que aparece ao chegar ao tile ao lado do NPC tem de ter o MESMO tamanho (e pés/centro no mesmo lugar) que o sprite 3D
## tinha um instante antes: compara o retângulo projetado do sprite 3D com o retângulo da figura 2D (npc_picture).
var failed := false


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _sprite_rect(w, sp: Sprite3D) -> Rect2:
	var cam: Camera3D = w.camera
	var up := cam.global_transform.basis.y
	var right := cam.global_transform.basis.x
	var hh: float = (sp.region_rect.size.y if sp.region_enabled else float(sp.texture.get_height())) * sp.pixel_size * sp.scale.y * 0.5
	var hw: float = (sp.region_rect.size.x if sp.region_enabled else float(sp.texture.get_width())) * sp.pixel_size * sp.scale.x * 0.5
	var mid: Vector3 = sp.global_position + up * (sp.offset.y * sp.pixel_size * sp.scale.y) + right * (sp.offset.x * sp.pixel_size * sp.scale.x)
	var tl := cam.unproject_position(mid + up * hh - right * hw)
	var br := cam.unproject_position(mid - up * hh + right * hw)
	return Rect2(tl, br - tl)


func _run() -> void:
	for pair in [[1, 1], [1, 2], [1, 3], [2, 1], [4, 1]]:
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
			var done := false
			for d in 4:
				if done:
					break
				var c: Vector2i = npc.cell - w.DIRS[d]
				if w.is_wall(c) or not w._can_step(c, npc.cell):
					continue
				done = true
				w.cell = c
				w.facing = d
				w._snap_to_state()
				w.npc_picture.visible = false
				for _i in 20:
					await process_frame
				var sp: Sprite3D = w.npc_sprites[key]
				sp.visible = true
				var r3: Rect2 = _sprite_rect(w, sp)
				w.refresh_front_picture()
				await process_frame
				var r2 := Rect2(w.npc_picture.position, w.npc_picture.size)
				var ok: bool = absf(r2.size.y - r3.size.y) < 2.0 and absf(r2.get_center().x - r3.get_center().x) < 2.0 and absf(r2.end.y - r3.end.y) < 2.0
				print("%s s%d/%d: 3D alt %.0f px, base %.0f, cx %.0f | 2D alt %.0f px, base %.0f, cx %.0f %s" % [key, pair[0], pair[1], r3.size.y, r3.end.y, r3.get_center().x, r2.size.y, r2.end.y, r2.get_center().x, "OK" if ok else "DIFERE"])
				failed = failed or not ok
				break
		w.queue_free()
		await process_frame
	print("verify_npc_swap_size: ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)
