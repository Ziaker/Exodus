extends SceneTree
## D-193: grava o HUD do ES NO JOGO em quadros para vídeo. Os golpes passam pelo mesmo caminho da
## luta (`_present_strike`: efeito de impacto, figura piscando, número e tremor).
## Uso: Godot --resolution 1632x1248 --fixed-fps 30 --path . -s tools/capture_d156_es.gd -- <pasta>

const FPS := 30
## [segundos, ação, alvo ("foe" | "hero" | ""), legenda]
const STEPS := [
	[1.2, "full", "", "ES cheio"],
	[1.6, "hit", "foe", "Golpe no inimigo: figura e escudo piscam"],
	[1.6, "hit", "hero", "Golpe no Anúbis: cartão treme e escudo pisca"],
	[2.2, "break", "foe", "Quebra no inimigo"],
	[2.2, "break", "hero", "Quebra no Anúbis"],
	[1.6, "hit", "foe", "BROKEN: o golpe vai direto no HP"],
	[1.6, "hit", "hero", "BROKEN: o golpe vai direto no HP"],
	[2.0, "back", "", "Rodada com EN acima de 70%: o ES volta cheio"],
	[1.6, "hit", "foe", "Golpe no inimigo"],
	[1.6, "hit", "hero", "Golpe no Anúbis"],
	[0.6, "wait", "", ""],
]

var battle: Control


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_d156_es_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _start(heroes: int) -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	var anubis := SurvivalAllies.anubis_member("cap_a")
	if heroes == 2:
		anubis.stats.agi = 99  # abre a rodada: o cartão dele fica aceso
	var party: Array = [anubis]
	if heroes == 3:
		party.append(SurvivalAllies.yoch_member("cap_y"))
	SurvivalState.patch({"seed": 7, "stratum": 2, "encounter_id": SurvivalStrata.warden_of(2), "party": party,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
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
	for u: BattleUnit in battle.state.units:
		if u.is_player and u.stats.es_bearer and u.stats.agi == 99:
			u.stats.agi = int(SurvivalData.ANUBIS_BASE.agi)
			u.current_sp = u.sp_base()
	await _frames(100)


func _act(action: String, target: String) -> void:
	var foe: BattleUnit = battle.hud.opponents[0]
	var hero: BattleUnit = battle.hud.players[1]
	if action in ["hit", "break"]:
		var victim := foe if target == "foe" else hero
		# Dano fixo (o sorteio mataria alguém no meio do vídeo); a apresentação é a do jogo.
		var attacker: BattleUnit = battle._fallen if target == "foe" else foe
		var amount := victim.current_es + 10 if action == "break" else (8 if victim.es_broken else 14)
		battle.action_attacker = attacker
		battle.action_defender = victim
		battle.attack_result = BattleMath.RhythmResult.POINT
		battle.defense_result = BattleMath.RhythmResult.MISS
		var dealt := victim.take_damage(amount)
		battle._present_strike(attacker, victim, dealt)
	elif action == "back":
		for u: BattleUnit in [foe, hero]:
			u.current_en = u.effective_max_en()
			if u.es_round_start():
				battle._event("%s  ES BACK" % battle.short_name(u))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://captures/d156_es")
	var run_backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		run_backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	var meta := {"fps": FPS, "layouts": {}, "captions": []}
	for heroes in [2, 3]:
		await _start(heroes)
		var dir := folder.path_join("%dherois" % heroes)
		DirAccess.make_dir_recursive_absolute(dir)
		var card: Rect2 = battle.hud.status_rect(1)
		var foe_rect: Rect2 = battle.hud.enemy_sprite_rect(0)
		meta.layouts["%dherois" % heroes] = {
			"card": [card.position.x - 3, card.position.y - 8, card.size.x + 6, card.size.y + 14],
			"foe": [foe_rect.get_center().x - 80, foe_rect.position.y - 22, 160, foe_rect.size.y + 52]}
		var n := 0
		var captions: Array = []
		for step in STEPS:
			captions.append([n, int(round(float(step[0]) * FPS)), step[3], step[1]])
			_act(String(step[1]), String(step[2]))
			for _i in int(round(float(step[0]) * FPS)):
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(dir.path_join("%04d.png" % n))
				n += 1
		meta.captions = captions
		var foe: BattleUnit = battle.hud.opponents[0]
		var hero: BattleUnit = battle.hud.players[1]
		print("RECORDED %dherois %d frames | foe HP %d ES %d | anubis HP %d ES %d" % [
			heroes, n, foe.current_hp, foe.current_es, hero.current_hp, hero.current_es])
	var f := FileAccess.open(folder.path_join("meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	SurvivalState.clear()
	ProgressStore.clear()
	if not run_backup.is_empty():
		var save := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		save.store_string(run_backup)
		save.close()
	quit(0)
