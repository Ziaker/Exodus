extends SceneTree
## Item 9 (criador 2026-12-01, Opção B): faixas Pré-MUT aparecem nos 4 cantos do inimigo
## elegível ao DUAT (MUT) quando Anpu está vivo no grupo — inclusive em mímicas (item 4).

const HUD := preload("res://scripts/battle/playable_hud.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)


func _run() -> void:
	var hud: Control = HUD.new()
	var st := UnitStats.new()
	st.max_hp = 40

	var fallen := BattleUnit.new(&"fallen", "FALLEN", st, true)
	var anpu := BattleUnit.new(&"anpu", "ANPU", st, true)
	anpu.set_meta("ally_kind", "anubis")

	var foe := BattleUnit.new(&"foe_0", "PIXIE", st, false)
	foe.current_hp = 9

	hud.players.assign([fallen])
	hud.opponents.assign([foe])
	check(not hud.duat_band_visible(foe), "Bands hide when Anpu is not in the party")

	hud.players.assign([fallen, anpu])
	check(hud.duat_band_visible(foe), "Bands show on a Duat-eligible foe when Anpu is present")

	foe.current_hp = 10
	check(not hud.duat_band_visible(foe), "Bands hide when foe is at or above 1/4 HP")

	foe.current_hp = 5
	foe.set_meta("mimic", true)
	check(hud.duat_band_visible(foe), "Bands show on a Duat-eligible mimic when Anpu is present")

	foe.remove_meta("mimic")
	foe.boss_class = true
	check(not hud.duat_band_visible(foe), "Bands hide on Guardians")

	foe.boss_class = false
	anpu.current_hp = 0
	check(not hud.duat_band_visible(foe), "Bands hide when Anpu is down")

	var fx := DuatFX.new()
	check(fx.has_method("draw_mut_bands"), "DuatFX exposes draw_mut_bands (Option B)")
	fx.free()
	hud.free()
	print("VERIFY_DUAT_BANDS: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
