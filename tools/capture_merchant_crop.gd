extends SceneTree
## D-181: captura do NPC merchant no corredor 3D antes/depois do recorte da transparência.
## Rodar: Godot --resolution 816x624 --script res://tools/capture_merchant_crop.gd

const OUT_DIR := "res://captures/merchant_crop"


func _initialize() -> void:
	call_deferred("_run")


func _snap(filename: String) -> void:
	for _i in 8:
		await process_frame
	var img := root.get_texture().get_image()
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var err := img.save_png(abs_dir.path_join(filename))
	print("CAPTURE %s -> %s" % [filename, "OK" if err == OK else "ERR %d" % err])


func _run() -> void:
	var seed_found := -1
	for candidate in range(1, 400):
		var lay := SurvivalStrata.layout(candidate, 1)
		for ev in lay.events:
			if String(ev.kind) == "merchant":
				seed_found = candidate
				break
		if seed_found > 0:
			break
	print("SEED with frost merchant: ", seed_found)
	SurvivalState.reset()
	SurvivalState.patch({"seed": seed_found, "stratum": 1})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 12:
		await process_frame
	var target: Dictionary = {}
	for npc in w.npcs:
		if String(npc.get("kind", "")) == "merchant":
			target = npc
			break
	print("MERCHANT npc: ", target)
	if not target.is_empty():
		var cell: Vector2i = target.cell
		for d in 4:
			var prev: Vector2i = cell - w.DIRS[d] * 2
			if not w.is_wall(prev) and not w.is_wall(cell - w.DIRS[d]):
				w.cell = prev
				w.facing = d
				w._snap_to_state()
				w.refresh_front_picture()
				w._redraw()
				break
	var sprite: Sprite3D = w.npc_sprites.get(w._npc_key(target)) as Sprite3D
	if sprite != null:
		print("SPRITE region=", sprite.region_rect, " scale=", sprite.scale, " pos=", sprite.position)
	await _snap("merchant_cropped.png")
	w.queue_free()
	await process_frame
	quit(0)
