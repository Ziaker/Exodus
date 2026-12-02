extends SceneTree
## D-142: quadros reais de Seshen, Shesasa (invocação + campo compacto + flare) e Metut iguep
## (invocação + campo compacto + chuva +1 VENO) em modo DUAL (Inimigos e 3 Cartões Aliados).
## Uso: Godot --resolution 1632x1248 --path . -s res://tools/capture_d142_vfx.gd -- <pasta>

var battle: Control
var folder := ""


func _initialize() -> void:
	ProgressStore.save_path_override = "user://d142_capture_progress.json"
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
	folder = args[0] if not args.is_empty() else "captures/d142"
	DirAccess.make_dir_recursive_absolute(folder)
	await _setup_battle()
	var fx: Node2D = battle.egyptian_fx
	var foes: Array = battle.hud.opponents
	var heroes: Array = battle.hud.players

	# 1) SESHEN — Inimigo e Cartão
	_clear_statuses()
	fx.play_seshen(foes[0])
	await _advance_fx(fx, 1.05, 0.0)
	await _shot("01_seshen_foe")

	_clear_statuses()
	heroes[1].add_status(&"drowsy", 1, {})
	heroes[1].seshen_magi_penalty = 10
	fx.play_seshen(heroes[1])
	await _advance_fx(fx, 1.05, 0.0)
	await _shot("02_seshen_card")

	# 2) SHESASA — Invocação Inimigos -> Persistente Compacto + Flare -> Invocação 3 Cartões -> Persistente 3 Cartões
	_clear_statuses()
	fx.play_shesasa(foes)
	await _advance_fx(fx, 0.95, 0.0)
	await _shot("03_shesasa_foes_inv")
	await _advance_fx(fx, 2.10, 0.95)
	for f in foes:
		f.add_status(&"shesasa_bound", 1, {})
	fx.trigger_shesasa_flare()
	await _advance_fx(fx, 0.12, 0.0)
	await _shot("04_shesasa_foes_persist")

	_clear_statuses()
	fx.play_shesasa(heroes)
	await _advance_fx(fx, 0.95, 0.0)
	await _shot("05_shesasa_cards_inv")
	await _advance_fx(fx, 2.10, 0.95)
	for h in heroes:
		h.add_status(&"shesasa_bound", 1, {})
	fx.trigger_shesasa_flare()
	await _advance_fx(fx, 0.12, 0.0)
	await _shot("06_shesasa_cards_persist")

	# 3) METUT IGUEP — Invocação Inimigos -> Persistente + Chuva -> Invocação 3 Cartões -> Persistente + Chuva
	_clear_statuses()
	fx.play_metut_iguep(foes)
	await _advance_fx(fx, 0.85, 0.0)
	await _shot("07_metut_foes_inv")
	await _advance_fx(fx, 2.00, 0.85)
	for f in foes:
		f.venom_clouds.assign([3])
		f.venom_stacks = 1
		fx.trigger_metut_rain(f)
	await _advance_fx(fx, 0.28, 0.0)
	await _shot("08_metut_foes_persist")

	_clear_statuses()
	fx.play_metut_iguep(heroes)
	await _advance_fx(fx, 0.85, 0.0)
	await _shot("09_metut_cards_inv")
	await _advance_fx(fx, 2.00, 0.85)
	for h in heroes:
		h.venom_clouds.assign([3])
		h.venom_stacks = 1
		fx.trigger_metut_rain(h)
	await _advance_fx(fx, 0.28, 0.0)
	await _shot("10_metut_cards_persist")

	SurvivalState.clear()
	ProgressStore.clear()
	print("CAPTURE_D142_VFX_OK: 10 frames saved to %s" % folder)
	quit(0)
