extends SceneTree
## Captura a tela de CONFIGURAÇÕES com a linha "Velocidade do jogo" (normal, foco nela, e após dois cliques em +).
## Uso: Godot --path . -s tools/capture_settings_speed.gd   (com janela). Salva em captures/settings_speed_*.png.
## Usa um arquivo de configurações temporário: nunca toca o do jogador.


func _initialize() -> void:
	GameSettings.save_path_override = "user://capture_settings_speed.json"
	GameSettings.clear_file()
	call_deferred("_run")


func _snap(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	img.save_png(ProjectSettings.globalize_path("res://captures/settings_speed_%s.png" % name))


func _run() -> void:
	var ov := SettingsOverlay.new()
	root.add_child(ov)
	await _snap("padrao")
	ov._focus_index = SettingsOverlay.SPEED_FOCUS
	ov.queue_redraw()
	await _snap("foco")
	ov.step_game_speed(1)
	ov.step_game_speed(1)
	await _snap("mais_dois")
	print("speed now %s, engine scale %s" % [GameSettings.game_speed(), Engine.time_scale])
	GameSettings.clear_file()
	GameSettings.save_path_override = ""
	quit()
