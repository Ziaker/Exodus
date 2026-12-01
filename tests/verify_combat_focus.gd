extends SceneTree
## Quem age agora (criador 2026-11-30, D + A): quem age avança e cresce, quem não participa apaga,
## o alvo fica aceso. Rodar com APPDATA separado. Com janela e `-- --shots` salva telas em
## captures/combat_focus/.

var checks := 0
var failed := false
var shots := false


func _initialize() -> void:
	shots = OS.get_cmdline_user_args().has("--shots")
	ProgressStore.save_path_override = "user://verify_combat_focus_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	if not shots:
		return
	await _frames(3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/combat_focus"))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/combat_focus/%s.png" % name))
	print("SHOT ", name)


func _settle(hud: Control) -> void:
	for _i in 6:
		hud.tick_focus(0.05)
	hud.queue_redraw()


func _run() -> void:
	SurvivalState.reset()
	var cerberus := SurvivalAllies.new_member("c", "cerberus", SurvivalAllies.stats_like_battle("cerberus", 73), 3)
	cerberus.stats.agi = 99
	SurvivalState.patch({"seed": 7, "encounter_id": "oni", "party": [cerberus, SurvivalAllies.yoch_member("y")],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 900:
		if b.hud != null and b.hud.mode == "plan" and b.turn_owner != null:
			break
		await process_frame
	var hud: Control = b.hud
	await _frames(30)
	var owner: BattleUnit = b.turn_owner
	_check(owner != null and owner.is_player and hud.focus_actor() == owner, "a hero owns the turn")
	b.set_process(false)
	hud.set_process(false)
	_settle(hud)
	var me: int = hud.players.find(owner)
	_check(hud.focus_lift(owner) == 1.0 and hud.focus_fade(owner) == 0.0, "the actor advances")
	var base: Rect2 = hud._status_base_rect(me)
	var card: Rect2 = hud.status_rect(me)
	_check(card.size.x > base.size.x and card.position.y < base.position.y, "the actor card grows and rises")
	_check(card.position.y >= hud.BATTLE_LOG_RECT.end.y, "0 px over the log (%s)" % card)
	_check(card.position.x >= 0.0 and card.end.x <= hud.SCREEN.x and card.end.y <= hud.SCREEN.y, "card on screen")
	for i in hud.players.size():
		if i != me:
			_check(hud.focus_fade(hud.players[i]) == 1.0 and hud.status_rect(i) == hud._status_base_rect(i),
					"other hero %d fades without moving" % i)
	for i in hud.opponents.size():
		_check(hud.focus_fade(hud.opponents[i]) == 1.0 or hud._selected_enemy() < 0 or hud.mode == "target",
				"foe %d faded in the plan" % i)
	await _shot("01_turno_aliado")

	# Escolhendo alvo: o alvo acende sem avançar.
	var saved_mode: String = hud.mode
	hud.mode = "target"
	b.target_side = "enemy"
	hud.target = 0
	_settle(hud)
	var foe: BattleUnit = hud.opponents[0]
	_check(hud.focus_fade(foe) == 0.0 and hud.focus_lift(foe) == 0.0, "chosen foe is lit, not lifted")
	_check(hud.enemy_sprite_rect(0) == hud._enemy_base_rect(0), "chosen foe keeps its place")
	await _shot("02_escolhendo_inimigo")
	b.target_side = "player"
	var own: Array[BattleUnit] = b.target_units()
	var ally := (own.find(owner) + 1) % own.size()
	hud.target = ally
	_settle(hud)
	_check(hud.focus_fade(own[ally]) == 0.0, "chosen ally is lit")
	_check(hud.focus_fade(foe) == 1.0, "foes fade while an ally is chosen")
	await _shot("03_escolhendo_aliado")

	# Turno do inimigo atacando.
	b.target_side = "enemy"
	b.turn_owner = foe
	hud.mode = "busy"
	b.action_attacker = foe
	b.action_defender = hud.players[me]
	_settle(hud)
	var art: Rect2 = hud.enemy_sprite_rect(0)
	var still: Rect2 = hud._enemy_base_rect(0)
	_check(art.size.is_equal_approx(still.size * 1.18) and art.end.y > still.end.y - 0.01, "acting foe grows %s %s" % [art, still])
	_check(art.position.y >= minf(still.position.y, hud.TURN_STRIP_TOP + hud.TURN_STRIP_HEIGHT + 1.0) - 0.01, "below the turn strip")
	_check(hud.focus_fade(hud.players[me]) == 0.0 and hud.focus_lift(hud.players[me]) == 0.0, "hero target lit, not lifted")
	for i in hud.players.size():
		if i != me:
			_check(hud.focus_fade(hud.players[i]) == 1.0, "bystander hero %d fades" % i)
	await _shot("04_turno_inimigo")

	# Reação: quem escolhe fica aceso junto com o defensor.
	var other: BattleUnit = hud.players[(me + 1) % hud.players.size()]
	b.in_reaction = true
	b.reaction_actor = other
	b.reaction_defender = hud.players[me]
	hud.mode = "react"
	_settle(hud)
	_check(hud.focus_fade(other) == 0.0 and hud.focus_fade(hud.players[me]) == 0.0, "reactor and defender lit")
	await _shot("05_reacao")
	b.in_reaction = false

	# Meio da transição e fim do turno.
	hud.mode = saved_mode
	b.turn_owner = null
	hud.tick_focus(0.1)
	_check(absf(hud.focus_lift(foe) - 0.5) < 0.01, "0.2 s transition (%f)" % hud.focus_lift(foe))
	_settle(hud)
	for unit: BattleUnit in hud.players + hud.opponents:
		_check(hud.focus_lift(unit) == 0.0 and hud.focus_fade(unit) == 0.0, "no turn, nothing faded")
	await _shot("06_sem_turno")
	b.queue_free()
	await _frames(4)
	SurvivalState.clear()
	ProgressStore.clear()
	print("COMBAT FOCUS CHECKS PASSED: %d FAILED: %d" % [checks, int(failed)])
	quit(1 if failed else 0)
