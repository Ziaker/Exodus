extends SceneTree
## D-220: gravação em 60 FPS dos 4 VFX (Kha Heka, Thunder Call, Soul Leech e Ember Ignoma [ZAHAV])
## em modo DUAL (Inimigos e Cartões Aliados) salvando quadros RGB24 contínuos para codificação via ffmpeg.
## Uso: Godot --resolution 1088x832 --path . -s res://tools/capture_d220_videos.gd -- <pasta>

const FPS := 60.0

var battle: Control
var folder := ""
var cap_w := 0
var cap_h := 0


func _initialize() -> void:
	ProgressStore.save_path_override = "user://d220_video_progress.json"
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
		"gains": {"max_hp": 100, "max_en": 30, "atk": 12, "mak": 16, "defense": 5, "mef": 5, "agi": 40}})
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


func _clear_all() -> void:
	battle.egyptian_fx.clear_all()
	battle.grotesque_fx.clear_all()
	for u: BattleUnit in battle.hud.players + battle.hud.opponents:
		if u != null:
			u.statuses.clear()
			u.burns.clear()
			u.bleeds.clear()
			u.venom_stacks = 0
			u.venom_clouds.clear()


func _advance_both(dt: float) -> void:
	battle.egyptian_fx.advance(dt)
	battle.grotesque_fx._process(dt)


func _record_clip(clip_name: String, total_frames: int, on_frame: Callable) -> void:
	var out_path := folder.path_join(clip_name + ".rgb")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	assert(f != null, "Failed to open raw output: " + out_path)
	var dt := 1.0 / FPS
	for i in total_frames:
		var t := float(i) * dt
		if i > 0:
			_advance_both(dt)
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
	folder = args[0] if not args.is_empty() else "captures/d220_raw"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	var eg: Node2D = battle.egyptian_fx
	var gr: Node2D = battle.grotesque_fx
	var foes: Array = battle.hud.opponents
	var heroes: Array = battle.hud.players
	var foe_mid: BattleUnit = foes[1] if foes.size() > 1 else foes[0]
	var fired := {}

	# 1) Kha Heka — Inimigo central (1.7 s = 102 frames)
	_clear_all()
	await _record_clip("01_kha_heka_foe", 102, func(i: int, _t: float) -> void:
		if i == 0:
			eg.play_kha_heka(heroes[0], foe_mid)
	)

	# 2) Kha Heka — Cartão Aliado central (1.7 s = 102 frames)
	_clear_all()
	await _record_clip("02_kha_heka_card", 102, func(i: int, _t: float) -> void:
		if i == 0:
			eg.play_kha_heka(foe_mid, heroes[1])
	)

	# 3) Thunder Call — Inimigos 3T com STORM ×1 e ×2 (2.2 s = 132 frames)
	_clear_all()
	var th_foe_counts := {foes[0].id: 1, foes[1].id: 2, foes[2].id: 1} if foes.size() >= 3 else {foe_mid.id: 2}
	await _record_clip("03_thunder_foes", 132, func(i: int, _t: float) -> void:
		if i == 0:
			gr.play_thunder_call(heroes[0], foes, th_foe_counts)
	)

	# 4) Thunder Call — 3 Cartões Aliados com STORM ×1 e ×2 (2.2 s = 132 frames)
	_clear_all()
	var th_ally_counts := {heroes[0].id: 1, heroes[1].id: 2, heroes[2].id: 1} if heroes.size() >= 3 else {heroes[0].id: 2}
	await _record_clip("04_thunder_cards", 132, func(i: int, _t: float) -> void:
		if i == 0:
			gr.play_thunder_call(foe_mid, heroes, th_ally_counts)
	)

	# 5) Soul Leech — Inimigo central (1.7 s = 102 frames)
	_clear_all()
	await _record_clip("05_soul_leech_foe", 102, func(i: int, _t: float) -> void:
		if i == 0:
			gr.play_soul_leech(heroes[0], foe_mid)
	)

	# 6) Soul Leech — Cartão Aliado central (1.7 s = 102 frames)
	_clear_all()
	await _record_clip("06_soul_leech_card", 102, func(i: int, _t: float) -> void:
		if i == 0:
			gr.play_soul_leech(foe_mid, heroes[1])
	)

	# 7) Ember Ignoma [ZAHAV] — Inimigos 3T com BURN prévio no alvo central -> DETONATE (2.3 s = 138 frames)
	_clear_all()
	foe_mid.burns.assign([3])
	await _record_clip("07_ember_ignoma_foes", 138, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_ember_ignoma(heroes[0], foes, [foe_mid.id])
		if not fired.has("ei_foe_burn") and t >= 0.76:
			fired["ei_foe_burn"] = true
			for u in foes:
				(u as BattleUnit).burns.assign([3])
	)

	# 8) Ember Ignoma [ZAHAV] — 3 Cartões Aliados com BURN prévio no cartão central -> DETONATE (2.3 s = 138 frames)
	_clear_all()
	(heroes[1] as BattleUnit).burns.assign([3])
	await _record_clip("08_ember_ignoma_cards", 138, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_ember_ignoma(foe_mid, heroes, [heroes[1].id])
		if not fired.has("ei_ally_burn") and t >= 0.76:
			fired["ei_ally_burn"] = true
			for u in heroes:
				(u as BattleUnit).burns.assign([3])
	)

	var mf := FileAccess.open(folder.path_join("meta.txt"), FileAccess.WRITE)
	mf.store_string("%d %d\n" % [cap_w, cap_h])
	mf.close()
	SurvivalState.clear()
	ProgressStore.clear()
	print("CAPTURE_D220_VIDEOS_OK: %dx%d in %s" % [cap_w, cap_h, folder])
	quit(0)
