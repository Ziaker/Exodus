extends SceneTree
## D-195: cada figura de NPC no corredor (de longe e o retrato de perto), em captures/d158/.
## Rodar com janela e APPDATA separado: o capturador inicia uma run nova.

var dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _grab() -> Image:
	for _i in 8:
		await process_frame
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


func _run() -> void:
	dir = ProjectSettings.globalize_path("res://captures/d158")
	DirAccess.make_dir_recursive_absolute(dir)
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 7})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 20:
		await process_frame
	w.show_notice("")
	var spot := SurvivalStrata.NECROPOLE.center("III-G") + Vector2i(0, 3)
	while w.is_wall(spot):
		spot += Vector2i.UP
	var files: Array = SurvivalData.CULTIST_FILES.duplicate()
	var pictures: Array = files.map(func(f: String) -> String: return SurvivalData.REF_PICTURES + f)
	pictures.append(String(SurvivalData.EVENT_DEFS.merchant.picture))
	var far: Array[Image] = []
	var near: Array[Image] = []
	var originals: Array = w.npcs.duplicate()
	for i in pictures.size():
		var npc := {"id": "demo%d" % i, "role": "event", "kind": "oracle", "picture": pictures[i],
				"cell": spot + Vector2i.UP * 2, "name": "STRANGER", "pages": [""]}
		for other in w.npc_sprites.values():
			(other as Node).queue_free()
		w.npcs.assign([npc])
		for list in [far, near]:
			w.cell = spot + Vector2i.UP if list == far else spot + Vector2i.UP * 2
			w.facing = 0
			w.npc_sprites.clear()
			for child in w._enemy_world.get_children():
				if String(child.name).begins_with("Npc"):
					child.free()
			w._build_enemy_sprites(w._enemy_world)
			w._snap_to_state()
			w.refresh_front_picture()
			w._redraw()
			list.append(await _grab())
	for pair in [["corredor.png", far], ["retrato.png", near]]:
		var list: Array[Image] = pair[1]
		var crop := Rect2i(208, 40, 400, 420)
		var cols := 7
		var sheet := Image.create(crop.size.x * cols, crop.size.y * ((list.size() + cols - 1) / cols), false, Image.FORMAT_RGB8)
		for i in list.size():
			sheet.blit_rect(list[i], crop, Vector2i((i % cols) * crop.size.x, (i / cols) * crop.size.y))
		sheet.resize(sheet.get_width() * 2 / 5, sheet.get_height() * 2 / 5, Image.INTERPOLATE_BILINEAR)
		print(pair[0], " ", sheet.save_png(dir.path_join(pair[0])))
	SurvivalState.clear()
	quit(0)
