extends SceneTree
## Headless checks for Rhythm Revamp math, BLAST/PTR sizing, and the 5 Counter-Attack levers (D-222).

var checks := 0
var failures := 0
var _settings_path := ""


func _initialize() -> void:
	_settings_path = "user://exodus_settings_rhythm_verify_%d.json" % OS.get_process_id()
	GameSettings.save_path_override = _settings_path
	GameSettings.reset_defaults()
	call_deferred("_run")


func _finalize() -> void:
	GameSettings.clear_file()
	GameSettings.save_path_override = ""


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + msg)


func _make_unit(id_name: String, sp_val: int, agi_val: int) -> BattleUnit:
	var s := UnitStats.new()
	s.max_hp = 40
	s.max_en = 20
	s.atk = 10
	s.mak = 8
	s.defense = 8
	s.mef = 8
	s.agi = agi_val
	var u := BattleUnit.new(StringName(id_name), id_name.capitalize(), s, id_name == "hero")
	u.current_sp = sp_val
	return u


func _run() -> void:
	var R := BattleMath.RhythmResult
	var W := BattleMath.CounterWinner

	# 1. Pointer width affects hit classification via ptr_half
	check(BattleMath.rhythm_zone_at(0.56, 0.5, 0.05, 0.15, 0.0) == R.BEAM,
		"Without ptr_half, 0.56 is BEAM")
	check(BattleMath.rhythm_zone_at(0.56, 0.5, 0.05, 0.15, 0.015) == R.POINT,
		"With ptr_half=0.015, 0.56 expands into POINT")
	check(BattleMath.rhythm_zone_at(0.66, 0.5, 0.05, 0.15, 0.015) == R.BEAM,
		"With ptr_half=0.015, 0.66 expands into BLAST")

	# 2. Clamp BLAST for 2x Lunge marks (0.35 and 0.65, gap = 0.30 -> max blast_half = 0.135)
	var lunge_marks := [0.35, 0.65]
	var clamped := BattleMath.clamp_blast_for_marks(0.22, lunge_marks, 0.05)
	check(clamped <= 0.136, "2x Lunge BLAST clamped so 0.35+b < 0.65-b (got %.3f)" % clamped)
	check(is_equal_approx(BattleMath.clamp_blast_for_marks(0.18, [0.5], 0.05), 0.18),
		"Single mark keeps full blast_half=0.18")

	# 3. Dynamic unit_blast_half & unit_pointer_px with ZOHAR / BLIND / SP / DEF
	var hero := _make_unit("hero", 30, 8)
	var foe := _make_unit("foe", 15, 6)
	var base_b := BattleMath.unit_blast_half(hero, foe, false)
	var base_px := BattleMath.unit_pointer_px(hero, foe)
	hero.statuses[&"zohar"] = 2
	var zohar_b := BattleMath.unit_blast_half(hero, foe, false)
	var zohar_px := BattleMath.unit_pointer_px(hero, foe)
	check(zohar_b > base_b and zohar_px > base_px, "ZOHAR widens both BLAST and PTR")
	hero.statuses.erase(&"zohar")
	hero.statuses[&"blind"] = 2
	var blind_b := BattleMath.unit_blast_half(hero, foe, false)
	var blind_px := BattleMath.unit_pointer_px(hero, foe)
	check(blind_b < base_b and blind_px < base_px, "BLIND narrows both BLAST and PTR")
	check(is_equal_approx(SkillBook.blast_mult(&""), 1.0) and SkillBook.pointer_px_bonus(&"") == 0,
		"SkillBook sizing hooks default to 1.0x and +0px")

	# 4. Counter crossing fraction & time
	check(is_equal_approx(BattleMath.counter_crossing_fraction(1.0, 1.0), 0.5), "Equal AGI crosses at 0.50")
	check(is_equal_approx(BattleMath.counter_crossing_fraction(1.0, 0.5), 1.0 / 3.0), "2x faster red crosses at 0.333")
	check(is_equal_approx(BattleMath.counter_crossing_time(1.0, 1.0), 0.5), "Equal AGI crosses at 0.50s")

	# 5. Wide Clash vs Legacy Clash
	var wide_gap := BattleMath.counter_clash_gap(0.02, 0.02, true)
	var legacy_gap := BattleMath.counter_clash_gap(0.02, 0.02, false)
	check(wide_gap >= 0.06 and is_equal_approx(legacy_gap, 0.02),
		"Wide clash gap >= 0.06 when ON, 0.02 legacy when OFF")
	check(BattleMath.pointers_aligned(0.50, 0.55, wide_gap), "Wide clash allows 5% alignment")
	check(not BattleMath.pointers_aligned(0.50, 0.55, legacy_gap), "Legacy clash rejects 5% alignment")

	# 6. SP / AGI Tiebreak in resolve_counter
	var tie_w := BattleMath.counter_sp_tiebreak_winner(hero, foe)
	check(tie_w == W.PLAYER, "Higher SP hero wins tiebreak")
	var tb := BattleMath.resolve_counter(R.POINT, R.POINT, false, false, tie_w)
	check(int(tb.winner) == W.PLAYER and int(tb.steal) == 4 and bool(tb.get("tiebreak", false)),
		"POINT vs POINT resolves with SP tiebreak when enabled")
	var no_tb := BattleMath.resolve_counter(R.POINT, R.POINT, false, false, W.TIE)
	check(int(no_tb.winner) == W.TIE and int(no_tb.steal) == 0,
		"POINT vs POINT ties when tiebreak disabled")

	# 7. CounterRhythmBar slow-mo when near crossing
	var cbar := preload("res://scripts/battle/counter_rhythm_bar.gd").new()
	root.add_child(cbar)
	await process_frame
	cbar.start("enemy", Rect2(100, 100, 200, 14), Rect2(100, 120, 200, 14), 1.0, 1.0, 0.05, 0.05, 0.9, {
		"slow_mo": true, "wide_clash": true, "white_ptr_px": 10, "red_ptr_px": 10,
	})
	cbar.elapsed = 0.46 # white=0.46, red=0.54 -> diff=0.08 <= 0.11 -> slow_mo active
	check(cbar.in_slow_mo(), "Counter bar activates slow-mo near crossing")
	cbar._process(0.1)
	check(cbar.elapsed < 0.46 + 0.07, "Slow-mo slows elapsed progression by ~0.55x (got %.3f)" % cbar.elapsed)
	cbar.queue_free()

	# 8. IA estrategica: ora tenta a interrupcao (encontro), ora joga a marca; chance sobe com a habilidade
	var ctrl: Control = load("res://scripts/battle/playable_controller.gd").new()
	ctrl.rng.seed = 2026
	GameSettings.set_counter_option("counter_ai_waits", true)
	var go_rate := func(skill: float) -> int:
		ctrl._counter_ai_skill = skill
		ctrl._counter_white_seconds = 1.0
		var n := 0
		for _i in 600:
			ctrl._counter_ai_time(1.0)
			if ctrl._counter_ai_perfect_ok:
				n += 1
		return n
	var weak: int = go_rate.call(0.0)
	var strong: int = go_rate.call(1.0)
	check(weak > 600 * 0.12 and weak < 600 * 0.3 and strong > 600 * 0.5 and strong < 600 * 0.7,
			"AI goes for the interrupt 20%%..60%% by skill (weak %d/600, strong %d/600)" % [weak, strong])
	ctrl._counter_ai_skill = 0.5
	var plan_b := 0
	for _i in 200:
		ctrl._counter_ai_time(1.0)
		if ctrl._counter_ai_perfect_ok and ctrl._counter_ai_mark_time >= 0.0:
			plan_b += 1
		check(ctrl._counter_ai_perfect_ok or ctrl._counter_ai_mark_time < 0.0, "Plan B only exists when going for the crossing")
	check(plan_b > 0, "Going for the crossing carries a plan B at the mark")
	# a barra: IA sem permissao de perfeita adia o aperto ate sair do alinhamento
	var rbar: Control = load("res://scripts/battle/counter_rhythm_bar.gd").new()
	root.add_child(rbar)
	await process_frame
	rbar.start("enemy", Rect2(100, 100, 200, 14), Rect2(100, 120, 200, 14), 1.0, 1.0, 0.05, 0.05, 0.5, {"ai_perfect_ok": false})
	rbar.elapsed = 0.49
	rbar._process(0.0)
	check(rbar.running and rbar.red_stop < 0.0, "AI without perfect permission waits while pointers are aligned")
	for _i in 30:
		rbar._process(0.01)
	check(rbar.red_stop >= 0.0 and not rbar.red_perfect, "AI then presses without a perfect interruption")
	# plano B: heroi aperta antes do encontro, a IA mira a marca
	rbar.start("enemy", Rect2(100, 100, 200, 14), Rect2(100, 120, 200, 14), 1.0, 1.0, 0.05, 0.05, 0.3, {"ai_perfect_ok": true, "ai_mark_time": 0.5})
	rbar.elapsed = 0.1
	rbar.press_player()
	check(rbar.running and absf(rbar.ai_press_time - 0.5) < 0.001, "Hero pressed first: AI retargets its mark (%.3f)" % rbar.ai_press_time)
	rbar.queue_free()
	GameSettings.set_counter_option("counter_ai_waits", false)
	var early_count := 0
	for _i in 200:
		if ctrl._counter_ai_time(1.0) < 0.50:
			early_count += 1
	check(early_count > 70, "Legacy random AI when counter_ai_waits OFF (early %d/200)" % early_count)
	ctrl.free()

	print("VERIFY_RHYTHM_REVAMP: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
