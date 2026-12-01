extends SceneTree
## D-184: a lua "Órbita" dentro do jogo (script real do overworld). Saída em captures/d147/.
## Rodar com APPDATA separado: o capturador inicia uma run nova.

const OUT := "res://captures/d147"


func _initialize() -> void:
	call_deferred("_run")


func _frame(w: Control) -> Image:
	w._redraw()
	for _i in 8:
		await process_frame
	return root.get_texture().get_image()


func _run() -> void:
	var backup := FileAccess.get_file_as_string(SurvivalState.SAVE_PATH) if FileAccess.file_exists(SurvivalState.SAVE_PATH) else ""
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "macca": 40})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	w._meta_cache = SurvivalMeta.data()
	w._meta_cache["keeper_intro"] = true
	root.add_child(w)
	for _i in 10:
		await process_frame
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var step: int = SurvivalFortune.MOON_STEPS
	var crop := Rect2i(6, 6, 170, 180)
	var sheet := Image.create(crop.size.x * 4 + 12, crop.size.y * 2 + 4, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.45, 0.45, 0.45))
	for i in 8:
		w._moon_steps = i * step + 30
		var img: Image = await _frame(w)
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, crop, Vector2i((i % 4) * (crop.size.x + 4), (i / 4) * (crop.size.y + 4)))
		if i == 3:
			img.save_png(dir.path_join("tela_half.png"))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	print("SHEET ", sheet.save_png(dir.path_join("8_fases.png")))
	w._moon_steps = 7 * step
	w.show_notice("YOCH IS SOMEWHERE IN THIS STRATUM")
	(await _frame(w)).save_png(dir.path_join("tela_full_aviso.png"))
	w.show_notice("")
	# Trilho no começo, no meio e no fim de uma fase.
	var strip := Image.create(170 * 3 + 8, 180, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0.45, 0.45, 0.45))
	var at := [0, 24, 47]
	for k in 3:
		w._moon_steps = 2 * step + int(at[k])
		var img: Image = await _frame(w)
		img.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(img, crop, Vector2i(k * 174, 0))
	strip.resize(strip.get_width() * 2, strip.get_height() * 2, Image.INTERPOLATE_NEAREST)
	strip.save_png(dir.path_join("trilho_inicio_meio_fim.png"))
	# Por cima de um painel de serviço e do mapa completo: a lua não pode invadir.
	w.toggle_map()
	(await _frame(w)).save_png(dir.path_join("mapa_aberto.png"))
	w.toggle_map()
	w.cell = SurvivalStrata.entrance(1) + Vector2i.UP
	w.talk()
	(await _frame(w)).save_png(dir.path_join("curandeiro.png"))
	w.service_index = w.service_index_of("hire")
	w.confirm_service_option()
	(await _frame(w)).save_png(dir.path_join("hire.png"))
	SurvivalState.clear()
	if not backup.is_empty():
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	print("CAPTURES DONE")
	quit(0)
