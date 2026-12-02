extends SceneTree
## PROTOTIPO: grava as 3 opcoes de feedback de fim de round sobre o combate REAL.
## Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 30 -s tools/record_round_end_options.gd
## Quadros PNG em captures/round_end_options/<A|B|C>/ ; o .mp4 sai por ffmpeg (ver tools/ comentario no fim).
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const FX := preload("res://prototypes/round_end/round_end_fx.gd")
const OUT := "res://captures/round_end_options/"


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _run() -> void:
	ProgressStore.save_path_override = "user://record_round_end_guard.json"
	ProgressStore.clear()
	var args := OS.get_cmdline_user_args()
	var which: Array = ["A1", "A2"] if args.is_empty() else [args[0]]
	for opt in which:
		var b = load("res://scripts/battle/playable_controller.gd").new()
		root.add_child(b)
		await _frames(20)
		b.hud.mode = "busy"
		var fx = FX.new()
		b.hud.add_child(fx)
		fx.hud = b.hud
		var dir := ProjectSettings.globalize_path(OUT + opt)
		DirAccess.make_dir_recursive_absolute(dir)
		var n := 0
		for f in 110:  # ~3,7 s a 30 fps: 0,3 s parado, efeito, resto parado
			if f == 9:
				fx.play(opt, 1)
			await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [dir, n])
			n += 1
		b.queue_free()
		await _frames(5)
	ProgressStore.clear()
	quit(0)
