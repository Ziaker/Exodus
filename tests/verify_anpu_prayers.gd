extends SceneTree
## D-237: rezas hieroglificas de Anpu (Seti/Sesher, Hema/Aton Hema, Talqa Kora): dados, custos, MAK no POINT,
## repeticao da Talqa e VFX (figuras e cartoes, conjurador aliado e inimigo) sem erro de script.
const SANDBOX := preload("res://tests/progress_sandbox.gd")
const R := BattleMath.RhythmResult

class AnpuBattle extends "res://scripts/battle/playable_controller.gd":
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _await_confirm(_k: String) -> void: return
	func _pause_result() -> void: return

var checks := 0
var failures := 0
var b: AnpuBattle
var hero: BattleUnit
var ally: BattleUnit
var foe0: BattleUnit
var foe1: BattleUnit


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _reset() -> void:
	for u in [hero, ally, foe0, foe1]:
		u.statuses.clear()
		u.mak_stages.clear()
		u.skill_last_round.clear()
		u.stats.max_hp = 900
		u.current_hp = 900
		u.stats.atk = 15
		u.stats.mak = 20
		u.stats.defense = 10
		u.stats.mef = 15
		u.stats.max_en = 60
		u.current_en = 60
		u.acts_available = 4
	b._hit_mods = {}
	b.egyptian_fx.clear_all()


func _run() -> void:
	b = AnpuBattle.new()
	root.add_child(b)
	for _i in 15:
		await process_frame
	hero = b._fallen
	ally = b._ally
	foe0 = b.hud.opponents[0]
	foe1 = b.hud.opponents[1]
	_reset()
	_test_data()
	_test_mak_point()
	_test_talqa_repeat()
	await _test_vfx()
	b.queue_free()
	await process_frame
	print("VERIFY_ANPU_PRAYERS: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _test_data() -> void:
	var exp := {
		&"seti": [1, 3, 10, 15, false, false], &"sesher": [2, 4, 17, 15, true, true],
		&"hema": [2, 2, 8, 15, false, false], &"aton_hema": [3, 4, 15, 25, false, true],
		&"talqa_kora": [2, 3, 12, 15, true, false]}
	for k in exp:
		var d := SkillBook.def(k)
		var e: Array = exp[k]
		check(not d.is_empty(), "%s exists" % k)
		check(int(d.acts) == e[0] and int(d.pp) == e[1] and int(d.en) == e[2] and int(d.power) == e[3],
			"%s costs/power (%s)" % [k, [d.get("acts"), d.get("pp"), d.get("en"), d.get("power")]])
		check(bool(d.get("immediate", false)) == e[4], "%s immediate=%s" % [k, e[4]])
		check(bool(d.get("zahav", false)) == e[5], "%s zahav=%s" % [k, e[5]])
		check(String(d.cat) == "MAGI" and String(d.targets) == "1T" and bool(d.egyptian) and bool(d.magic), "%s is MAGI/1T/egyptian" % k)
	check(SkillBook.def(&"sesher").zahav_of == &"seti" and SkillBook.def(&"aton_hema").zahav_of == &"hema", "ZAHAV links")
	check(bool(SkillBook.def(&"hema").flat_power) and bool(SkillBook.def(&"aton_hema").flat_power), "Hema is fixed power")
	check(int(SkillBook.def(&"aton_hema").fx.mak_point) == 2 and int(SkillBook.def(&"hema").fx.mak_point) == 1, "MAK stages 1/2")
	check(AnpuGlyphFX.hit_time(&"talqa_kora") < 0.7 and AnpuGlyphFX.hit_time(&"hema") <= 0.7, "direct impact times")


func _test_mak_point() -> void:
	_reset()
	b._skill_hit_fx(hero, foe0, &"hema", 0, false, R.POINT, R.MISS, true, -1)
	check(hero.mak_stages.size() == 1, "Hema POINT gives +1 MAK stage (%d)" % hero.mak_stages.size())
	_reset()
	b._skill_hit_fx(hero, foe0, &"hema", 0, false, R.BEAM, R.MISS, true, -1)
	check(hero.mak_stages.is_empty(), "Hema without POINT gives no MAK")
	_reset()
	b._skill_hit_fx(hero, foe0, &"aton_hema", 0, false, R.POINT, R.MISS, true, -1)
	check(hero.mak_stages.size() == 2, "Aton Hema POINT gives +2 MAK stages (%d)" % hero.mak_stages.size())


func _test_talqa_repeat() -> void:
	_reset()
	b.state.round_number = 5
	var hp0 := foe0.current_hp
	b._skill_hit_fx(hero, foe0, &"talqa_kora", 0, false, R.POINT, R.MISS, true, -1)
	var first := hp0 - foe0.current_hp
	check(hero.skill_last_round.get(&"talqa_kora", -1) == 5, "Talqa records its round")
	b.state.round_number = 6
	check(b._anpu_repeats(hero, &"talqa_kora"), "Talqa repeats on the next round")
	var hp1 := foe0.current_hp
	b._skill_hit_fx(hero, foe0, &"talqa_kora", 0, false, R.POINT, R.MISS, true, -1)
	var second := hp1 - foe0.current_hp
	check(second > first, "Talqa repeat adds PHYS damage (%d vs %d)" % [second, first])
	b.state.round_number = 8
	check(not b._anpu_repeats(hero, &"talqa_kora"), "Talqa does not repeat after a skipped round")
	check(not b._anpu_repeats(hero, &"seti"), "Seti has no repeat")


func _test_vfx() -> void:
	var fx: AnimalEgyptianFX = b.egyptian_fx
	# Criador 2026-12-04: o COMBATE (não só o motor) toca o VFX do Anpu; antes `_gfx_start` caía no Seger.
	for skill in [&"seti", &"sesher", &"hema", &"aton_hema", &"talqa_kora"]:
		for pair in [[hero, foe0], [foe0, hero]]:
			fx.clear_all()
			var started: float = b._gfx_start(pair[0], skill, [pair[1], pair[1]])
			check(started >= 0.0, "combat starts a VFX for %s (%s -> %s)" % [skill, pair[0].display_name, pair[1].display_name])
			var kinds: Array = fx._effects.map(func(e: Dictionary) -> String: return String(e.kind))
			check(kinds == ["anpu_prayer"], "%s plays the Anpu prayer VFX, not the Seger look (%s)" % [skill, kinds])
	fx.clear_all()
	for skill in [&"seti", &"sesher", &"hema", &"aton_hema", &"talqa_kora"]:
		for pair in [[hero, foe0], [ally, foe1], [foe0, hero], [foe1, ally]]:
			for rep in [false, true]:
				fx.clear_all()
				var at: float = fx.play_anpu_prayer(skill, pair[0], pair[1], {"point": true, "rep": rep})
				check(at >= 0.0, "%s plays (%s -> %s)" % [skill, pair[0].display_name, pair[1].display_name])
				var t := 0.0
				var dur: float = AnpuGlyphFX.duration(skill, rep) + 0.2
				while t < dur:
					fx.advance(0.05)
					await process_frame
					t += 0.05
				check(fx.hit_age(skill) > 0.0, "%s hit_age" % skill)
	fx.clear_all()
	check(not fx.is_busy() if fx.has_method("is_busy") else true, "FX clean")
