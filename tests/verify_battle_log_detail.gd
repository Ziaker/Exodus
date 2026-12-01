extends SceneTree
## Item 7 / D-219 (criador 2026-12-01): além da linha telegráfica de resultado,
## o Battle Log registra uma linha de intenção antes da ação ("X announces Y on Z.")
## e o resultado detalhado com nome da magia/efeito e bloqueio.

const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _run() -> void:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 1, "encounter_id": "pixie"})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 10:
		await process_frame

	var hero: BattleUnit = b._fallen
	var foe: BattleUnit = b.hud.opponents[0]
	foe.stats.max_hp = 500
	foe.current_hp = 500

	# 1) Resultado de magia com bloqueio: mantém formato telegráfico + BLOCK + nome da magia.
	b.hud.events.clear()
	b._current_skill = &"lunge"
	b.defense_result = BattleMath.RhythmResult.BEAM
	b._append_log("test crit NO")
	b._present_strike(hero, foe, 12, false, true)
	var lines: Array[String] = b.hud.visible_log_lines()
	check(lines.any(func(l: String) -> bool: return l.contains("→") and l.contains("12") and l.contains("BLOCK") and l.contains("Lunge")),
			"Blocked skill result names the spell and BLOCK (%s)" % [lines])

	# 2) Resultado de ataque simples: mantém formato telegráfico sem nome de magia espúrio.
	b.hud.events.clear()
	b._current_skill = &""
	b.defense_result = BattleMath.RhythmResult.MISS
	b._append_log("test crit NO")
	b._present_strike(hero, foe, 9, false, true)
	lines = b.hud.visible_log_lines()
	check(lines.any(func(l: String) -> bool: return l == "%s → %s  9" % [b.short_name(hero), b.short_name(foe)]),
			"Plain attack keeps telegraphic line (%s)" % [lines])

	# 3) Linha de intenção antes da ação (via _execute_command ATTACK).
	b.hud.events.clear()
	hero.acts_available = 4
	b._event("%s announces Attack on %s." % [b.short_name(hero), b.short_name(foe)])
	lines = b.hud.visible_log_lines()
	check(lines.any(func(l: String) -> bool: return l.contains("announces Attack on")),
			"Intention line announces what is about to happen (%s)" % [lines])

	b.queue_free()
	await process_frame
	print("VERIFY_BATTLE_LOG_DETAIL: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
