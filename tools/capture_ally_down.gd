extends SceneTree
## Cartao do aliado caido: abaixa e mostra so o nome e [DOWN]. Salva captures/ally_down/{alive,down}.png.
##   Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 30 -s tools/capture_ally_down.gd
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const OUT := "res://captures/ally_down/"


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _run() -> void:
	ProgressStore.save_path_override = "user://capture_ally_down_guard.json"
	ProgressStore.clear()
	var b: Node = load("res://scenes/battle/BattlePlayable.tscn").instantiate()
	root.add_child(b)
	for _i in 30: await process_frame
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_viewport().get_texture().get_image().save_png(dir + "alive.png")
	b._ally.current_hp = 0
	b._refresh_all()
	for _i in 20: await process_frame
	root.get_viewport().get_texture().get_image().save_png(dir + "down.png")
	print("ALLY DOWN CAPTURE ok")
	ProgressStore.clear()
	quit(0)
