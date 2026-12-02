extends SceneTree
## D-142: gravação em 60 FPS fluidos dos 3 VFX (Seshen, Shesasa e Metut iguep) em modo DUAL
## (Inimigos e Cartões Aliados) salvando quadros RGB24 contínuos para codificação via ffmpeg.
## Uso: Godot --resolution 1088x832 --path . -s res://tools/capture_d142_videos.gd -- <pasta>

const FPS := 60.0

var battle: Control
var folder := ""
var cap_w := 0
var cap_h := 0


func _initialize() -> void:
	ProgressStore.save_path_override = "user://d142_video_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _setup_battle() -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	var anpu := SurvivalAllies.anubis_member("cap_a")
	anpu.stats.agi = 99
	SurvivalState.patch({"seed": 42, "stratum": 1, "encounter_id": "humans_s1",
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


func _record_clip(clip_name: String, total_frames: int, on_frame: Callable) -> void:
	var fx: Node2D = battle.egyptian_fx
	var out_path := folder.path_join(clip_name + ".rgb")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	assert(f != null, "Failed to open raw output: " + out_path)
	var dt := 1.0 / FPS
	for i in total_frames:
		var t := float(i) * dt
		if i > 0:
			fx.advance(dt)
		on_frame.call(i, t)
		battle.hud.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img.get_format() != Image.FORMAT_RGB8:
			img.convert(Image.FORMAT_RGB8)
		cap_w = img.get_width()
		cap_h = img.get_height()
		f.store_buffer(img.get_data())
	f.close()
	print("CLIP_OK: %s %dx%d %d" % [clip_name, cap_w, cap_h, total_frames])


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else "captures/d142_raw"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	var fx: Node2D = battle.egyptian_fx
	var foes: Array = battle.hud.opponents
	var heroes: Array = battle.hud.players

	var fired := {}

	# 1) Seshen — Inimigo central (3.4 s = 204 frames)
	_clear_statuses()
	var seshen_foe: BattleUnit = foes[1] if foes.size() > 1 else foes[0]
	await _record_clip("01_seshen_foe", 204, func(i: int, t: float) -> void:
		if i == 0:
			fx.play_seshen(seshen_foe)
		if not fired.has("s1_hit") and t >= 0.95:
			fired["s1_hit"] = true
			seshen_foe.add_status(&"drowsy", 1, {})
			seshen_foe.seshen_magi_penalty = 10
	)

	# 2) Seshen — Cartão Aliado (3.4 s = 204 frames)
	_clear_statuses()
	await _record_clip("02_seshen_card", 204, func(i: int, t: float) -> void:
		if i == 0:
			fx.play_seshen(heroes[1])
		if not fired.has("s2_hit") and t >= 0.95:
			fired["s2_hit"] = true
			(heroes[1] as BattleUnit).add_status(&"drowsy", 1, {})
			(heroes[1] as BattleUnit).seshen_magi_penalty = 10
	)

	# 3) Shesasa — Inimigos (4.2 s = 252 frames: invocação -> persistente + flare)
	_clear_statuses()
	await _record_clip("03_shesasa_foes", 252, func(i: int, t: float) -> void:
		if i == 0:
			fx.play_shesasa(foes)
		if not fired.has("sh1_bind") and t >= 0.95:
			fired["sh1_bind"] = true
			for u in foes:
				(u as BattleUnit).add_status(&"shesasa_bound", 1, {})
		if not fired.has("sh1_flare") and t >= 2.65:
			fired["sh1_flare"] = true
			fx.trigger_shesasa_flare()
	)

	# 4) Shesasa — 3 Cartões Aliados (4.2 s = 252 frames)
	_clear_statuses()
	await _record_clip("04_shesasa_cards", 252, func(i: int, t: float) -> void:
		if i == 0:
			fx.play_shesasa(heroes)
		if not fired.has("sh2_bind") and t >= 0.95:
			fired["sh2_bind"] = true
			for u in heroes:
				(u as BattleUnit).add_status(&"shesasa_bound", 1, {})
		if not fired.has("sh2_flare") and t >= 2.65:
			fired["sh2_flare"] = true
			fx.trigger_shesasa_flare()
	)

	# 5) Metut iguep — Inimigos (4.2 s = 252 frames: invocação -> persistente + chuva)
	_clear_statuses()
	await _record_clip("05_metut_foes", 252, func(i: int, t: float) -> void:
		if i == 0:
			fx.play_metut_iguep(foes)
		if not fired.has("m1_cloud") and t >= 0.65:
			fired["m1_cloud"] = true
			for u in foes:
				var bu := u as BattleUnit
				bu.venom_clouds.assign([3])
				bu.venom_stacks = 1
		if not fired.has("m1_rain") and t >= 2.55:
			fired["m1_rain"] = true
			for u in foes:
				fx.trigger_metut_rain(u as BattleUnit)
	)

	# 6) Metut iguep — 3 Cartões Aliados (4.2 s = 252 frames)
	_clear_statuses()
	await _record_clip("06_metut_cards", 252, func(i: int, t: float) -> void:
		if i == 0:
			fx.play_metut_iguep(heroes)
		if not fired.has("m2_cloud") and t >= 0.65:
			fired["m2_cloud"] = true
			for u in heroes:
				var bu := u as BattleUnit
				bu.venom_clouds.assign([3])
				bu.venom_stacks = 1
		if not fired.has("m2_rain") and t >= 2.55:
			fired["m2_rain"] = true
			for u in heroes:
				fx.trigger_metut_rain(u as BattleUnit)
	)

	var mf := FileAccess.open(folder.path_join("meta.txt"), FileAccess.WRITE)
	mf.store_string("%d %d\n" % [cap_w, cap_h])
	mf.close()
	SurvivalState.clear()
	ProgressStore.clear()
	print("CAPTURE_D142_VIDEOS_OK: %dx%d in %s" % [cap_w, cap_h, folder])
	quit(0)
