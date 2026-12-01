extends SceneTree
## Item 6 (criador 2026-11-30): ataques com efeito efetuam o efeito ANTES do impacto/resultado do ataque,
## para melhor leitura no log e no campo.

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

	# 1) Skill com efeito de status + ataque: MARK OF SUN (no_damage: true, efeito antes do hit log).
	b.log_history.clear()
	b._skill_hit_fx(hero, foe, &"mark_of_sun", 0, false, BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.MISS, true)
	var effect_at := -1
	var attack_at := -1
	for i in b.log_history.size():
		var l := String(b.log_history[i])
		if effect_at < 0 and l.contains("marked by the sun"):
			effect_at = i
		if attack_at < 0 and l.contains(" -> "):
			attack_at = i
	check(effect_at >= 0 and attack_at >= 0 and effect_at < attack_at,
			"MARK OF SUN: effect line (%d) precedes attack result (%d)" % [effect_at, attack_at])

	# 2) Skill com efeito + dano real: FANG STING (bleed em POINT antes do resultado de dano).
	b.log_history.clear()
	b._skill_hit_fx(hero, foe, &"fang_sting", 0, false, BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.MISS, false)
	effect_at = -1
	attack_at = -1
	for i in b.log_history.size():
		var l := String(b.log_history[i])
		if effect_at < 0 and l.contains("bleeds"):
			effect_at = i
		if attack_at < 0 and l.contains(" -> "):
			attack_at = i
	check(effect_at >= 0 and attack_at >= 0 and effect_at < attack_at,
			"FANG STING: bleed effect (%d) precedes attack result (%d)" % [effect_at, attack_at])

	# 3) Sem contato (defesa POINT = DODGE): efeito NÃO aplica.
	foe.bleeds.clear()
	b.log_history.clear()
	var res: int = b._skill_hit_fx(hero, foe, &"fang_sting", 0, false, BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.POINT, false)
	check(res < 0 and foe.bleeds.is_empty(), "Dodged FANG STING does not apply bleed")

	b.queue_free()
	await process_frame
	print("VERIFY_EFFECT_THEN_ATTACK: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
