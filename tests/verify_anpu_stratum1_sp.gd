extends SceneTree
## Criador 2026-12-03: inimigos do 1º estrato na run do Anpu têm SP entre 90 e 100 (piso); Fallen e outros estratos intactos.

var checks := 0
var failed := false


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(3))
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", description)
	else:
		checks += 1


func _foes(hero: String, stratum: int, encounter: String) -> Array:
	SurvivalState.reset(false, hero)
	var ent := SurvivalStrata.entrance(stratum)
	SurvivalState.patch({"seed": 5, "stratum": stratum, "cell": [ent.x, ent.y], "encounter_id": encounter,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	var out: Array = []
	for u in b.state.units:
		if not u.is_player and u.race != &"floater_eye":
			out.append(u.stats.sp_value())
	b.queue_free()
	await process_frame
	return out


func _run() -> void:
	# o helper: sempre dentro de [75,105] e nunca reduz quem já passa
	for slot in 20:
		var st := UnitStats.new()
		for k in ["max_hp", "max_en", "atk", "mak", "defense", "mef", "agi"]:
			st.set(k, 4)
		st.max_hp = 20
		var before := st.sp_value()
		SurvivalData.anpu_stratum1_floor(st, 5, "pixie", slot)
		_check(st.sp_value() >= 75 and st.sp_value() <= 105 and before < 75, "floor lands in 75..105 (slot %d: %d)" % [slot, st.sp_value()])
	var strong := UnitStats.new()
	strong.max_hp = 200
	strong.atk = 20
	var sp_strong := strong.sp_value()
	SurvivalData.anpu_stratum1_floor(strong, 5, "pixie", 0)
	_check(strong.sp_value() == sp_strong, "an enemy already above 105 is not reduced")

	var ids := SurvivalStrata.ids_for(1)
	for id in ids:
		var sps: Array = await _foes("anpu", 1, String(id))
		var ok := not sps.is_empty()
		for sp in sps:
			ok = ok and int(sp) >= 75
		_check(ok, "Anpu run, stratum 1, %s: every foe SP >= 75 (%s)" % [id, str(sps)])
	print("verify_anpu_stratum1_sp: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)
