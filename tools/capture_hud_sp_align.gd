extends SceneTree
## Captura o cabecalho (SP) do cenario jogavel para conferir o alinhamento dos nomes.

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://captures")
	ProgressStore.save_path_override = "user://hud_sp_capture_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _run() -> void:
	var battle: Control = load("res://scenes/battle/BattlePlayable.tscn").instantiate()
	root.add_child(battle)
	for _i in 40:
		await process_frame
	var image: Image = root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://captures/hud_sp_align.png"))
	print("CAPTURED size=", image.get_size())
	quit(0)
