extends SceneTree
## D-207: quadros da tela CONTINUE / NEW RUN e dos 3 saves no jogo real, pelo título.
## Uso: Godot --resolution 816x624 --path . -s res://tools/capture_d170_saves.gd -- <pasta>
## Use um APPDATA temporário: a captura cria e apaga saves de Survival.

var folder := ""


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


func _wait_scene(path: String) -> void:
	for _i in 600:
		if current_scene != null and current_scene.scene_file_path == path:
			return
		await process_frame


func _key(code: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := down.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


func _enter() -> void:
	change_scene_to_file("res://scenes/title/Title.tscn")
	await _wait_scene("res://scenes/title/Title.tscn")
	await _frames(4)
	current_scene.index = current_scene.COMMANDS.find("Survival")
	current_scene.confirm()
	await _wait_scene(SurvivalSaves.SCENE)


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	for n in 3:
		SurvivalState.set_slot(n + 1)
		SurvivalState.clear()
	# sem nenhum save
	await _enter()
	await _frames(12)
	await _shot("01_sem_save_entrando")
	await _frames(40)
	await _shot("02_sem_save_menu")
	await _key(KEY_Z)
	await _frames(15)
	await _shot("03_saindo_do_menu")
	await _frames(45)
	await _shot("04_new_run_vazio")
	# com saves
	SurvivalState.set_slot(1)
	SurvivalState.reset(true, "anpu")
	SurvivalState.patch({"macca": 140, "continues": 2})
	SurvivalState.set_slot(2)
	SurvivalState.reset(true, "fallen")
	SurvivalState.patch({"macca": 315, "continues": 1, "omen": 0})
	Engine.remove_meta(SurvivalState.META_KEY)
	await _enter()
	await _frames(50)
	await _shot("05_menu_com_save")
	await _key(KEY_Z)
	await _frames(60)
	await _shot("06_continue_save1")
	await _key(KEY_DOWN)
	await _frames(5)
	await _shot("07_continue_save2")
	await _key(KEY_DOWN)
	await _frames(5)
	await _shot("08_continue_vazio_apagado")
	await _key(KEY_X)
	await _frames(60)
	await _key(KEY_DOWN)
	await _key(KEY_Z)
	await _frames(60)
	await _shot("09_new_run_save1")
	await _key(KEY_Z)
	await _frames(5)
	await _shot("10_aviso_save1")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _frames(5)
	await _shot("11_new_run_vazio")
	await _key(KEY_UP)
	await _key(KEY_UP)
	await _key(KEY_Z)
	await _key(KEY_Z)
	await _wait_scene(SurvivalSelect.SCENE)
	await _frames(50)
	await _shot("12_escolha_de_personagem")
	await _key(KEY_X)
	await _wait_scene(SurvivalSaves.SCENE)
	await _frames(50)
	await _shot("13_x_voltou_aos_saves")
	await _key(KEY_X)
	await _frames(60)
	await _key(KEY_UP)
	await _key(KEY_Z)
	await _frames(60)
	await _key(KEY_Z)
	await _wait_scene(SurvivalData.WORLD_SCENE)
	await _frames(60)
	await _shot("14_continue_no_mapa")
	for n in 3:
		SurvivalState.set_slot(n + 1)
		SurvivalState.clear()
	print("SCENE done")
	quit(0)
