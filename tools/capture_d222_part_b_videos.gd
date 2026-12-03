extends SceneTree
## D-222 Phase 4 (Batch 6B): 60 FPS dual video capture for UMBRAL SYPHON, VENOM BITE and Peseh Metut
## on both Enemies and Survival Ally Cards (256x52 design px).
## Usage: Godot --resolution 1088x832 --path . -s res://tools/capture_d222_part_b_videos.gd -- <out_dir>

const FPS := 60.0

var battle: Control
var folder := ""
var cap_w := 0
var cap_h := 0


func _initialize() -> void:
	ProgressStore.save_path_override = "user://d222b_video_progress.json"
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
			u.atk_stages.clear()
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
	folder = args[0] if not args.is_empty() else "captures/d222b_raw"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	var gr: Node2D = battle.grotesque_fx
	var eg: Node2D = battle.egyptian_fx
	var foes: Array = battle.hud.opponents
	var heroes: Array = battle.hud.players
	var foe_mid: BattleUnit = foes[1] if foes.size() > 1 else foes[0]
	var hero_cast: BattleUnit = heroes[0]
	var ally_mid: BattleUnit = heroes[1] if heroes.size() > 1 else heroes[0]
	var fired := {}
	for u: BattleUnit in heroes + foes:
		u.current_hp = u.stats.max_hp
		u.current_en = u.effective_max_en()

	# 1) UMBRAL SYPHON - inimigo central (2.85 s = 171 quadros): golpe em 1.24 s, 25% HP + 10 EN do conjurador.
	_clear_all()
	var cast_hp := hero_cast.current_hp
	var cast_en := hero_cast.current_en
	await _record_clip("01_umbral_foe", 171, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_umbral_syphon(hero_cast, foe_mid)
		if not fired.has("u_cost") and t >= 0.12:
			fired["u_cost"] = true
			hero_cast.current_hp = maxi(1, cast_hp - int(ceil(float(hero_cast.stats.max_hp) * 0.25)))
			hero_cast.current_en = maxi(0, cast_en - 10)
		if not fired.has("u_hit") and t >= 1.24:
			fired["u_hit"] = true
			foe_mid.take_damage(25 + int(ceil(float(foe_mid.effective_def()) / 2.0)))
	)
	hero_cast.current_hp = cast_hp
	hero_cast.current_en = cast_en

	# 2) UMBRAL SYPHON - cartao aliado central (171 quadros).
	_clear_all()
	var ally_hp := ally_mid.current_hp
	await _record_clip("02_umbral_card", 171, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_umbral_syphon(foe_mid, ally_mid)
		if not fired.has("u_hit_a") and t >= 1.24:
			fired["u_hit_a"] = true
			ally_mid.take_damage(25 + int(ceil(float(ally_mid.effective_def()) / 2.0)))
	)
	ally_mid.current_hp = ally_hp

	# 3) VENOM BITE - inimigo central com 3 VENOM (2.55 s = 153 quadros).
	_clear_all()
	foe_mid.venom_stacks = 3
	cast_hp = hero_cast.current_hp
	hero_cast.current_hp = maxi(1, hero_cast.stats.max_hp - 40)
	var base_hp := hero_cast.current_hp
	await _record_clip("03_venom_bite_foe", 153, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_venom_bite(hero_cast, foe_mid)
		if not fired.has("v_bite") and t >= 0.36:
			fired["v_bite"] = true
			foe_mid.take_damage(15)
			foe_mid.venom_stacks = 0
		if not fired.has("v_absorb") and t >= 1.12:
			fired["v_absorb"] = true
			hero_cast.heal(30)
			hero_cast.venom_stacks += 2
	)
	foe_mid.current_hp = foe_mid.stats.max_hp
	hero_cast.current_hp = cast_hp
	hero_cast.venom_stacks = 0

	# 4) VENOM BITE - cartao aliado central com 3 VENOM, conjurado pelo inimigo (153 quadros).
	_clear_all()
	ally_mid.venom_stacks = 3
	foe_mid.current_hp = maxi(1, foe_mid.stats.max_hp - 30)
	await _record_clip("04_venom_bite_card", 153, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_venom_bite(foe_mid, ally_mid)
		if not fired.has("v_bite_a") and t >= 0.36:
			fired["v_bite_a"] = true
			ally_mid.take_damage(15)
			ally_mid.venom_stacks = 0
		if not fired.has("v_absorb_a") and t >= 1.12:
			fired["v_absorb_a"] = true
			foe_mid.heal(30)
			foe_mid.venom_stacks += 2
	)
	ally_mid.current_hp = ally_hp
	foe_mid.current_hp = foe_mid.stats.max_hp
	foe_mid.venom_stacks = 0

	# 5) Peseh Metut - inimigo central (1.60 s; gravado 1.85 s = 111 quadros).
	_clear_all()
	foe_mid.venom_stacks = 3
	hero_cast.current_hp = maxi(1, hero_cast.stats.max_hp - 40)
	await _record_clip("05_peseh_metut_foe", 111, func(i: int, t: float) -> void:
		if i == 0:
			eg.play_peseh_metut(hero_cast, foe_mid)
		if not fired.has("p_bite") and t >= 0.44:
			fired["p_bite"] = true
			foe_mid.take_damage(15)
			foe_mid.venom_stacks = 0
		if not fired.has("p_absorb") and t >= 1.02:
			fired["p_absorb"] = true
			hero_cast.heal(30)
			hero_cast.venom_stacks += 2
	)
	foe_mid.current_hp = foe_mid.stats.max_hp
	hero_cast.current_hp = cast_hp
	hero_cast.venom_stacks = 0

	# 6) Peseh Metut - cartao aliado central, conjurado pelo inimigo (111 quadros).
	_clear_all()
	ally_mid.venom_stacks = 3
	foe_mid.current_hp = maxi(1, foe_mid.stats.max_hp - 30)
	await _record_clip("06_peseh_metut_card", 111, func(i: int, t: float) -> void:
		if i == 0:
			eg.play_peseh_metut(foe_mid, ally_mid)
		if not fired.has("p_bite_a") and t >= 0.44:
			fired["p_bite_a"] = true
			ally_mid.take_damage(15)
			ally_mid.venom_stacks = 0
		if not fired.has("p_absorb_a") and t >= 1.02:
			fired["p_absorb_a"] = true
			foe_mid.heal(30)
			foe_mid.venom_stacks += 2
	)

	print("ALL_CLIPS_DONE")
	quit(0)
