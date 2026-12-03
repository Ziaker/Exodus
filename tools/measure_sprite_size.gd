extends SceneTree
## Mede a altura projetada (px) de um sprite 3D à frente, com e sem parede atrás da câmera.
## Rodar sem --headless: Godot --resolution 816x624 --path . -s res://tools/measure_sprite_size.gd

func _initialize() -> void:
	call_deferred("_run")


func _height_px(w: Control, sprite: Sprite3D) -> float:
	var base: Vector3 = sprite.get_meta("base_scale", sprite.scale)
	var half: float = w.ENEMY_HEIGHT * 0.5 * sprite.scale.y / base.y
	var top: Vector2 = w.camera.unproject_position(sprite.global_position + Vector3(0, half, 0))
	var bot: Vector2 = w.camera.unproject_position(sprite.global_position - Vector3(0, half, 0))
	return absf(bot.y - top.y)


func _run() -> void:
	ProgressStore.save_path_override = "user://sprite_size_progress.json"
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 42})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	for _i in 8:
		await process_frame
	var wall_c := Vector2i(-1, -1)
	var open_c := Vector2i(-1, -1)
	var wall_d := 0
	var open_d := 0
	for y in range(2, w.grid.size() - 2):
		for x in range(2, w.grid[y].length() - 2):
			var c := Vector2i(x, y)
			if w.is_wall(c):
				continue
			for d in 4:
				var a: Vector2i = c + w.DIRS[d]
				var b: Vector2i = c - w.DIRS[d]
				if w.is_wall(a) or not w._can_step(c, a):
					continue
				if w.is_wall(b) and wall_c.x < 0:
					wall_c = c
					wall_d = d
				if not w.is_wall(b) and w._can_step(b, c) and open_c.x < 0:
					open_c = c
					open_d = d
	print("wall-behind cell=", wall_c, " open-behind cell=", open_c)
	var enemy := {"id": "probe", "cell": Vector2i.ZERO, "picture": SurvivalData.BATTLERS_DIR + "Fairy Jack Frost.png"}
	for case in [["wall", wall_c, wall_d], ["open", open_c, open_d]]:
		var c: Vector2i = case[1]
		var d: int = case[2]
		w.cell = c
		w.facing = d
		w._snap_to_state()
		enemy.cell = c + w.DIRS[d]
		if w.enemy_sprites.has("probe"):
			w.enemy_sprites["probe"].queue_free()
			w.enemy_sprites.erase("probe")
		w._add_enemy_sprite(w.pivot.get_parent(), enemy)
		for _i in 90:
			await process_frame
		var sp: Sprite3D = w.enemy_sprites["probe"]
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/sprite_size/%s.png" % case[0]))
		print("  cam=", w.camera.global_position, " sprite=", sp.global_position, " scale=", sp.scale, " base=", sp.get_meta("base_scale", null), " cell=", w.cell, " facing=", w.facing, " parent=", w.camera.get_parent().name)
		print("%s: camera.z=%.2f  sprite height on screen=%.1f px" % [case[0], w.camera.position.z, _height_px(w, sp)])
	quit(0)
