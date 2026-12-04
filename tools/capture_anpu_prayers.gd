extends SceneTree
## D-237: quadros reais das rezas de Anpu (Seti, Sesher, Hema, Aton Hema, Talqa Kora)
## em modo Inimigos (conjurador = cartao aliado) e Cartao (conjurador = inimigo).
## Uso: Godot --resolution 1632x1248 --path . -s res://tools/capture_anpu_prayers.gd -- <pasta>

var battle: Control
var folder := ""


func _initialize() -> void:
	ProgressStore.save_path_override = "user://anpu_capture_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))


func _setup_battle() -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	var anpu := SurvivalAllies.anubis_member("cap_a")
	anpu.stats.agi = 99
	SurvivalState.patch({"seed": 7, "stratum": 1, "encounter_id": "pixie",
		"party": [anpu, SurvivalAllies.yoch_member("cap_y")],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 10, "mak": 15, "defense": 5, "mef": 5, "agi": 40}})
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	for _i in 1500:
		if battle.hud != null and battle.hud.mode == "plan":
			break
		if battle.hud != null and battle.hud.mode == "react":
			battle.handle_back()
		if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
			battle.proceed()
		await process_frame
	await _frames(60)
	battle.process_mode = Node.PROCESS_MODE_DISABLED


func _clear_statuses() -> void:
	battle.egyptian_fx.clear_all()
	for u: BattleUnit in battle.hud.players + battle.hud.opponents:
		if u != null:
			u.statuses.clear()
			u.seshen_magi_penalty = 0
			u.venom_stacks = 0
			u.venom_clouds.clear()


func _advance_fx(fx: Node2D, target_age: float, already: float) -> float:
	var step := maxf(0.0, target_age - already)
	if step > 0.0:
		fx.advance(step)
	battle.hud.queue_redraw()
	await _frames(2)
	return target_age


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else "captures/anpu_prayers"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	var fx: Node2D = battle.egyptian_fx
	var foes: Array = battle.hud.opponents
	var heroes: Array = battle.hud.players
	var n := 0
	var only := OS.get_environment("ANPU_SKILL")
	for skill in [&"seti", &"sesher", &"hema", &"aton_hema", &"talqa_kora"]:
		if only != "" and String(skill) != only:
			continue
		var hit: float = AnpuGlyphFX.hit_time(skill)
		var dur: float = AnpuGlyphFX.duration(skill, false)
		var times: Array = [0.25, hit - 0.06, hit + 0.1, hit + 0.35, dur - 0.1]
		var env := OS.get_environment("ANPU_TIMES")
		if env != "":
			times = []
			for part in env.split(","):
				times.append(float(part))
		for mode in ["foes", "card"]:
			var caster: BattleUnit = heroes[1] if mode == "foes" else foes[0]
			var target: BattleUnit = foes[0] if mode == "foes" else heroes[1]
			_clear_statuses()
			fx.play_anpu_prayer(skill, caster, target, {"point": true, "rep": false})
			var age := 0.0
			for t in times:
				age = await _advance_fx(fx, t, age)
				n += 1
				await _shot("%02d_%s_%s_%03d" % [n, skill, mode, int(round(t * 100.0))])
	quit(0)
