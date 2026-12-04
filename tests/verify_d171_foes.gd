extends SceneTree
## D-208 (criador 2026-11-30): na run do Anpu o inimigo comum soma só o que o principal cresceu desde
## o início; o guardião usa essa regra mais o bônus; recrutas e contratados seguem o comum; a run do
## Fallen continua como na D-101. Nas duas runs o elite (mímico e sarcófago inclusos) entra com o
## exato SP do principal.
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
		print("FAIL: " + reason)


func _base_sp(id: String) -> int:
	return SurvivalAllies.to_stats(SurvivalData.demon_by_id(id).stats).sp_value()


func _expected_common(id: String, growth: int) -> int:
	var base := _base_sp(id)
	return maxi(base / 2, base + growth)


func _gains(agi: int) -> Dictionary:
	return {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": agi}


func _battle(who: String, patch: Dictionary) -> Control:
	SurvivalState.reset(true, who)
	var full := {"seed": 7}
	full.merge(patch, true)
	SurvivalState.patch(full)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 600:
		if b.hud != null and b.hud.opponents.size() > 0:
			break
		await process_frame
	return b


func _close(b: Control) -> void:
	b.queue_free()
	for _i in 3:
		await process_frame


## Um encontro cujos inimigos são todos comuns (sem elite) nesta semente.
func _plain_instance(stratum: int, seed: int) -> String:
	for id: String in SurvivalStrata.ids_for(stratum):
		if SurvivalStrata.is_warden(id):
			continue
		for n in 80:
			var instance := "%s#%d" % [id, n]
			var group: Array = SurvivalData.encounter_for(instance, [], seed)
			var clean := not SurvivalData.is_elite(seed, instance) and not SurvivalFortune.is_treasure(seed, instance)
			for i in group.size():
				if i > 0 and (SurvivalData.is_elite(seed, String(group[i])) or SurvivalData.is_floater_eye_id(String(group[i]))):
					clean = false
			if clean:
				return instance
	return ""


func _run() -> void:
	_rules()
	await _anpu_run()
	await _fallen_run()
	_recruits()
	SurvivalState.clear()
	print("VERIFY_D171_FOES: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _rules() -> void:
	SurvivalState.reset(true, "anpu")
	check(SurvivalState.hero_start_sp() == 150, "Anpu starts at 150 (got %d)" % SurvivalState.hero_start_sp())
	check(SurvivalData.foe_reference_sp(150, 72) == 72 and SurvivalData.foe_reference_sp(158, 96) == 104, "Anpu run: only the growth counts")
	check(SurvivalData.foe_reference_sp(140, 72) == 62, "A lost point also counts")
	SurvivalState.reset(true)
	check(SurvivalState.hero_start_sp() == 73, "Fallen starts at 73")
	check(SurvivalData.foe_reference_sp(90, 72) == 90, "Fallen run: his SP, as before")
	var s := SurvivalAllies.to_stats(SurvivalData.demon_by_id("pixie").stats)
	SurvivalData.match_sp(s, 158)
	check(s.sp_value() == 158, "match_sp hits the exact SP (%d)" % s.sp_value())
	var human := SurvivalAllies.to_stats(SurvivalData.demon_by_id("human_s1_a").stats)
	SurvivalData.match_sp(human, 131)
	check(human.sp_value() == 131 and human.max_en == 0, "EN stays 0")


func _anpu_run() -> void:
	var par := SurvivalStrata.par_sp(1)
	for growth: int in [0, 8]:
		var instance := _plain_instance(1, 7)
		check(not instance.is_empty(), "A plain encounter")
		var b := await _battle("anpu", {"encounter_id": SurvivalData.species_of(instance), "encounter_instance": instance, "gains": _gains(growth)})
		var hero: int = b._fallen.stats.sp_value()
		check(hero == 150 + growth, "Anpu SP %d" % hero)
		var moon := SurvivalFortune.foe_stat_mult(SurvivalFortune.moon_now(SurvivalState.data()))
		for f: BattleUnit in b.hud.opponents:
			var want := _expected_common(String(f.kind), growth)
			var got := f.stats.sp_value()
			# a lua mexe só em ATK/MAK (±10%)
			var slack := 0 if moon == 1.0 else int(ceil(0.1 * float(f.stats.atk + f.stats.mak))) + 2
			# criador 2026-12-03: no 1º estrato do Anpu o SP comum sobe a um piso sorteado entre 75 e 105
			var floored := want < SurvivalData.ANPU_S1_SP_MIN
			if floored:
				check(got >= SurvivalData.ANPU_S1_SP_MIN - slack and got <= SurvivalData.ANPU_S1_SP_MAX + slack, "common %s: %d inside the stratum-1 floor 75..105 (+/-%d)" % [f.kind, got, slack])
			else:
				check(absi(got - want) <= slack, "common %s: %d, expected %d (+/-%d)" % [f.kind, got, want, slack])
			check(got < hero - 40, "common stays far below Anpu (%d vs %d)" % [got, hero])
		await _close(b)
	# elite, mímico e sarcófago: SP base dos 7 atributos do principal (sem ES — refinamento criador 2026-12-01)
	var species := SurvivalFortune.stratum_foe(7, 1, "t")
	for tag: String in [SurvivalFortune.ELITE_TAG, SurvivalFortune.MIMIC_TAG]:
		var b := await _battle("anpu", {"encounter_id": species, "encounter_instance": species + tag, "gains": _gains(8)})
		var first: BattleUnit = b.hud.opponents[0]
		var want_sp: int = b._fallen.stats.sp_value() - b._fallen.stats.max_es()
		check(first.stats.sp_value() == want_sp and first.current_sp == want_sp,
				"%s elite matches Anpu's 7-stat SP without ES (%d vs %d)" % [tag, first.stats.sp_value(), want_sp])
		await _close(b)
	# guardião: regra do comum + bônus de guardião + ES
	var warden := SurvivalStrata.warden_of(1)
	var b := await _battle("anpu", {"encounter_id": warden, "encounter_instance": warden, "gains": _gains(8)})
	var boss: BattleUnit = b.hud.opponents[0]
	var sheet := SurvivalAllies.to_stats(SurvivalData.demon_by_id(SurvivalData.NECROPOLE_WARDEN_ID).stats)  # D-114: stratum 1 fights the Archangel
	SurvivalData.follow_hero(sheet, par + 8, par)
	SurvivalData.empower(sheet, SurvivalData.NECROPOLE_WARDEN_ID, 7, 0)
	var moon := SurvivalFortune.foe_stat_mult(SurvivalFortune.moon_now(SurvivalState.data()))
	if moon != 1.0:
		sheet.atk = maxi(1, int(round(float(sheet.atk) * moon)))
		sheet.mak = maxi(1, int(round(float(sheet.mak) * moon)))
	sheet.es_bearer = true
	check(boss.stats.sp_value() == sheet.sp_value(), "warden: common rule plus bonus and ES (%d vs %d)" % [boss.stats.sp_value(), sheet.sp_value()])
	check(boss.stats.sp_value() < 200, "warden far below the old 263 (%d)" % boss.stats.sp_value())
	await _close(b)
	# ghoul
	var ghoul := SurvivalData.ghoul_battle_stats(158, 0)
	SurvivalState.reset(true)
	var old := SurvivalData.ghoul_battle_stats(81, 0)
	check(ghoul.sp_value() == old.sp_value(), "ghoul in the Anpu run counts only the growth (%d vs %d)" % [ghoul.sp_value(), old.sp_value()])


func _fallen_run() -> void:
	var instance := _plain_instance(1, 7)
	var b := await _battle("fallen", {"encounter_id": SurvivalData.species_of(instance), "encounter_instance": instance, "gains": _gains(20)})
	var par := SurvivalStrata.par_sp(1)
	var moon := SurvivalFortune.foe_stat_mult(SurvivalFortune.moon_now(SurvivalState.data()))
	for f: BattleUnit in b.hud.opponents:
		var sheet := SurvivalAllies.to_stats(SurvivalData.demon_by_id(String(f.kind)).stats)
		SurvivalData.follow_hero(sheet, 93, par)
		if moon != 1.0:
			sheet.atk = maxi(1, int(round(float(sheet.atk) * moon)))
			sheet.mak = maxi(1, int(round(float(sheet.mak) * moon)))
		check(f.stats.sp_value() == sheet.sp_value(), "Fallen run common as before (%s %d vs %d)" % [f.kind, f.stats.sp_value(), sheet.sp_value()])
	await _close(b)
	var species := SurvivalFortune.stratum_foe(7, 1, "t")
	b = await _battle("fallen", {"encounter_id": species, "encounter_instance": species + SurvivalFortune.ELITE_TAG, "gains": _gains(20)})
	check(b.hud.opponents[0].stats.sp_value() == 93, "Fallen run elite has his exact SP (%d)" % b.hud.opponents[0].stats.sp_value())
	await _close(b)


func _recruits() -> void:
	SurvivalState.reset(true, "anpu")
	var got := SurvivalAllies.sp_of(SurvivalAllies.stats_like_battle("pixie", 158))
	check(got == _expected_common("pixie", 8), "Anpu run recruit like a common foe (%d)" % got)
	SurvivalState.reset(true)
	var old := SurvivalAllies.sp_of(SurvivalAllies.stats_like_battle("pixie", 93))
	var sheet := SurvivalAllies.to_stats(SurvivalData.demon_by_id("pixie").stats)
	SurvivalData.follow_hero(sheet, 93, SurvivalStrata.par_sp(1))
	check(old == sheet.sp_value(), "Fallen run recruit as before")
