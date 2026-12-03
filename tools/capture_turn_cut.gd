extends SceneTree
## Grava o CORTE DE FIM DE TURNO (e o que vem depois) na cena REAL (cena BattlePlayable, fluxo do controlador). O jogador descansa (REST)
## para o round fechar rapido; os inimigos agem pela IA normal. Quadros a partir de 0,5 s antes do efeito.
##   Godot_v4.7.2-stable_win64_console.exe --path . --fixed-fps 30 -s tools/capture_turn_cut.gd
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const OUT := "res://captures/turn_cut/"


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


var _rest_planned := false


func _drive(b: Node) -> void:
	var hud: Control = b.hud
	match String(hud.mode):
		"plan":
			var i: int = hud.plan_options.find("REST")
			if i >= 0 and not _rest_planned:
				_rest_planned = true
				b.submit_plan(i)
			else:
				_rest_planned = false
				b.exec_plan()
		"command":
			var i: int = hud.command_options.find("REST")
			if i >= 0: b.submit_command(i)
			else: b.handle_back()
		"react":
			b.handle_back()
		"counter", "timing", "absorb":
			pass
		"continue", "announce", "turn", "en_extra":
			b.handle_confirm()
		"death":
			if b.get("continue_prompt_open") == true: b.answer_continue(false)


func _run() -> void:
	ProgressStore.save_path_override = "user://capture_turn_cut_guard.json"
	ProgressStore.clear()
	var b: Node = load("res://scenes/battle/BattlePlayable.tscn").instantiate()
	root.add_child(b)
	for _i in 3: await process_frame
	for u in b.state.units:  # so para o round fechar sem a luta acabar antes
		u.stats.max_hp = 400
		u.current_hp = 400
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var ring: Array = []  # ultimos 15 quadros antes do efeito
	var n := 0
	var after := -1
	for f in 30 * 120:
		await process_frame
		if not b.is_inside_tree(): break
		if f % 3 == 0: _drive(b)
		var img: Image = root.get_viewport().get_texture().get_image()
		if after < 0:
			ring.append(img)
			if ring.size() > 15: ring.pop_front()
			if b.round_end_fx.playing:
				for r in ring:
					r.save_png("%s/f%04d.png" % [dir, n]); n += 1
				after = 0
		else:
			img.save_png("%s/f%04d.png" % [dir, n]); n += 1
			after += 1
			if after >= 100: break
	print("ROUND END CAPTURE frames=%d round=%d" % [n, b.state.round_number])
	ProgressStore.clear()
	quit(0 if n > 0 else 1)
