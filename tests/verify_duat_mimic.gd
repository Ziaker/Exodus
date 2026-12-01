extends SceneTree
## Item 4 (criador 2026-11-30): Anpu pode usar DUAT (MUT) em mímicas abaixo de 1/4 HP,
## guardando a alma RARE sem liberar Guardiões, tesouro ou anjos.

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
	var st := UnitStats.new()
	st.max_hp = 40
	var mimic := BattleUnit.new(&"foe_0", "MIMIC", st, false)
	mimic.kind = &"pixie"
	mimic.sprite_path = SurvivalData.MIMIC_PICTURE
	mimic.set_meta("mimic", true)
	mimic.current_hp = 10
	check(not SurvivalDuat.mut_eligible(mimic), "Mimic at exactly 1/4 HP is not eligible")
	mimic.current_hp = 9
	check(SurvivalDuat.mut_eligible(mimic), "Mimic below 1/4 HP is eligible for MUT")
	var soul := SurvivalDuat.soul_of(mimic)
	check(SurvivalDuat.valid_soul(soul), "soul_of(mimic) produces a valid soul")
	check(String(soul.get("rarity", "")) == "RARE", "Mimic soul has RARE rarity for D-218")
	check(String(soul.get("picture", "")) == SurvivalData.MIMIC_PICTURE, "Mimic soul keeps the mimic picture")

	# Guardiões, tesouro e anjos seguem proibidos.
	var guardian := BattleUnit.new(&"g", "WARDEN", st, false)
	guardian.boss_class = true
	guardian.current_hp = 1
	check(not SurvivalDuat.mut_eligible(guardian), "Guardians remain ineligible")
	var treasure := BattleUnit.new(&"t", "TREASURE", st, false)
	treasure.race = &"treasure"
	treasure.current_hp = 1
	check(not SurvivalDuat.mut_eligible(treasure), "Treasure demons remain ineligible")
	var angel := BattleUnit.new(&"a", "ANGEL", st, false)
	angel.race = PrayerBook.ANGEL
	angel.current_hp = 1
	check(not SurvivalDuat.mut_eligible(angel), "Angels remain ineligible")

	print("VERIFY_DUAT_MIMIC: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
