extends SceneTree
## Quadros do aliado morrendo (cartao afunda). Saida: captures/ally_down_video/f%04d.png a 30 fps.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const OUT := "res://captures/ally_down_video/"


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
	for f in 120:
		if f == 45:
			b._ally.current_hp = 0
			b._refresh_all()
		await process_frame
		root.get_viewport().get_texture().get_image().save_png("%sf%04d.png" % [dir, f])
	print("ALLY DOWN VIDEO frames=120")
	ProgressStore.clear()
	quit(0)
