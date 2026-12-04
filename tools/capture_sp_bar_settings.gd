extends SceneTree
## Captura do menu de configuracoes com a nova linha "Visual da barra de SP" (arquivo de configuracoes temporario).
const OUT := "res://captures/sp_bar"


func _initialize() -> void:
	GameSettings.save_path_override = "user://capture_sp_bar_menu_settings.json"
	GameSettings.clear_file()
	call_deferred("_run")


func _run() -> void:
	var ov := SettingsOverlay.new()
	root.add_child(ov)
	for _i in 10:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ov._focus_index = SettingsOverlay.SP_STYLE_FOCUS
	for st in 4:
		ov.queue_redraw()
		for _i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join("menu_%d.png" % st)))
		ov.step_sp_style(1)
	GameSettings.clear_file()
	quit(0)
