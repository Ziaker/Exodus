extends SceneTree
## D-222 Phase 3 (Batch 6A): 60 FPS dual video capture for HOWL, PRIMAL ROAR [ZAHAV], and MEND
## on both Enemies and Survival Ally Cards (256x52 design px).
## Usage: Godot --resolution 1088x832 --path . -s res://tools/capture_d222_part_a_videos.gd -- <out_dir>

const FPS := 60.0

var battle: Control
var folder := ""
var cap_w := 0
var cap_h := 0


func _initialize() -> void:
	ProgressStore.save_path_override = "user://d222a_video_progress.json"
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
	folder = args[0] if not args.is_empty() else "captures/d222a_raw"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	var gr: Node2D = battle.grotesque_fx
	var foes: Array = battle.hud.opponents
	var heroes: Array = battle.hud.players
	var foe_mid: BattleUnit = foes[1] if foes.size() > 1 else foes[0]
	var ally_mid: BattleUnit = heroes[1] if heroes.size() > 1 else heroes[0]
	var fired := {}

	# 1) HOWL — Inimigo central (2.35s = 141 frames)
	_clear_all()
	await _record_clip("01_howl_foe", 141, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_howl(foe_mid)
		if not fired.has("howl_foe") and t >= 0.32:
			fired["howl_foe"] = true
			foe_mid.atk_stages.append({"round": 1, "owner": foe_mid.id})
			SkillFx.apply_status(foe_mid, &"taunt", 1)
	)

	# 2) HOWL — Cartão Aliado central (2.35s = 141 frames)
	_clear_all()
	await _record_clip("02_howl_card", 141, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_howl(ally_mid)
		if not fired.has("howl_ally") and t >= 0.32:
			fired["howl_ally"] = true
			ally_mid.atk_stages.append({"round": 1, "owner": ally_mid.id})
			SkillFx.apply_status(ally_mid, &"taunt", 1)
	)

	# 3) PRIMAL ROAR [ZAHAV] — Inimigos TEAM (2.75s = 165 frames)
	_clear_all()
	var foes_ordered: Array = [foe_mid]
	for fu in foes:
		if fu != foe_mid:
			foes_ordered.append(fu)
	await _record_clip("03_primal_roar_foes", 165, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_primal_roar(foe_mid, foes_ordered)
		if not fired.has("pr_foe_cast") and t >= 0.38:
			fired["pr_foe_cast"] = true
			foe_mid.atk_stages.append({"round": 1, "owner": foe_mid.id})
			foe_mid.atk_stages.append({"round": 1, "owner": foe_mid.id})
			SkillFx.apply_status(foe_mid, &"taunt", 1)
		if not fired.has("pr_foe_team") and t >= 0.80:
			fired["pr_foe_team"] = true
			for fu: BattleUnit in foes:
				if fu != foe_mid:
					fu.atk_stages.append({"round": 1, "owner": foe_mid.id})
					fu.atk_stages.append({"round": 1, "owner": foe_mid.id})
	)

	# 4) PRIMAL ROAR [ZAHAV] — Cartões Aliados TEAM (2.75s = 165 frames)
	_clear_all()
	var allies_ordered: Array = [ally_mid]
	for hu in heroes:
		if hu != ally_mid:
			allies_ordered.append(hu)
	await _record_clip("04_primal_roar_cards", 165, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_primal_roar(ally_mid, allies_ordered)
		if not fired.has("pr_ally_cast") and t >= 0.38:
			fired["pr_ally_cast"] = true
			ally_mid.atk_stages.append({"round": 1, "owner": ally_mid.id})
			ally_mid.atk_stages.append({"round": 1, "owner": ally_mid.id})
			SkillFx.apply_status(ally_mid, &"taunt", 1)
		if not fired.has("pr_ally_team") and t >= 0.80:
			fired["pr_ally_team"] = true
			for hu: BattleUnit in heroes:
				if hu != ally_mid:
					hu.atk_stages.append({"round": 1, "owner": ally_mid.id})
					hu.atk_stages.append({"round": 1, "owner": ally_mid.id})
	)

	# 5) MEND — Inimigo central (2.45s = 147 frames)
	_clear_all()
	foe_mid.burns.assign([2])
	foe_mid.bleeds.assign([2])
	await _record_clip("05_mend_foe", 147, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_mend(foe_mid)
		if not fired.has("mend_foe") and t >= 0.72:
			fired["mend_foe"] = true
			SkillFx.cleanse(foe_mid)
	)

	# 6) MEND — Cartão Aliado central full-card 256x52 (2.45s = 147 frames)
	_clear_all()
	ally_mid.burns.assign([2])
	ally_mid.bleeds.assign([2])
	await _record_clip("06_mend_card", 147, func(i: int, t: float) -> void:
		if i == 0:
			gr.play_mend(ally_mid)
		if not fired.has("mend_ally") and t >= 0.72:
			fired["mend_ally"] = true
			SkillFx.cleanse(ally_mid)
	)

	print("ALL_CLIPS_DONE")
	quit(0)
