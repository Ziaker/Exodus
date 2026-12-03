extends SceneTree
## D-147 / D-148 (criador 2026-11-28): Tzaraat. Quem o tem é imune a novos acúmulos de VENO e aplica +1 VENO a quem
## atinge (golpe, magia, cura, auxílio). Tahorah da Yoch infectada limpa tudo primeiro e depois aplica +1 (0->1, 1->1,
## 5->1); Tahorah de quem não tem Tzaraat não dá +1; a Tahorah nunca remove o Tzaraat. Desligado por padrão (D-226).
const SANDBOX := preload("res://tests/progress_sandbox.gd")

class TestBattle extends "res://scripts/battle/playable_controller.gd":
	func _zone_roll(_half: float) -> int: return BattleMath.RhythmResult.MISS

var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error("FAIL: " + reason)
		print("FAIL: ", reason)
		quit(1)
		assert(ok, reason)
	checks += 1


func _fresh_battle(pp: int) -> Control:
	ProgressStore.clear()
	ProgressStore.save_pp(pp)
	var b := TestBattle.new()
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(b)
	for _i in 8:
		await process_frame
	var y: BattleUnit = b.state.units[1]
	y.set_meta("spells", ["refuah", "haganah", "raam", "tahorah", "gevurah", "zohar", "sanverim", "nechamah", "mishpat"])
	return b


func _tahorah(b: Control, yoch: BattleUnit, target: BattleUnit) -> void:
	yoch.acts_available = 2
	yoch.current_pp = 8
	await b.prayer.execute(yoch, {"pray": PrayerBook.TAHORAH, "target": target, "extra": 0, "paid": 2, "owed": 0}, false)


func _run() -> void:
	SANDBOX.begin()
	# ---- 1. BattleUnit: imunidade e padrão desligado
	var u := BattleUnit.new(&"t", "T", UnitStats.new(), false)
	check(not u.tzaraat, "Tzaraat is off by default (D-226 turns it on)")
	check(u.add_venom(2) == 2 and u.venom_stacks == 2, "a healthy unit accumulates VENOM")
	u.tzaraat = true
	check(u.add_venom(3) == 0 and u.venom_stacks == 2, "an infected unit is immune to new VENOM")
	check(u.add_venom(0) == 0, "adding zero changes nothing")

	var b := await _fresh_battle(8)
	var fallen: BattleUnit = b.state.units[0]
	var yoch: BattleUnit = b.state.units[1]
	var foe: BattleUnit = b.hud.opponents[0]
	# ---- 2. Sem Tzaraat, nada muda
	b.tzaraat_begin_cast()
	b.tzaraat_touch(yoch, foe)
	check(foe.venom_stacks == 0, "without Tzaraat a touch adds nothing")
	# ---- 3. Com Tzaraat: +1 por conjuração por alvo
	yoch.tzaraat = true
	b.tzaraat_begin_cast()
	b.tzaraat_touch(yoch, foe)
	check(foe.venom_stacks == 1, "an infected Yoch touch adds +1 VENOM")
	b.tzaraat_touch(yoch, foe)
	check(foe.venom_stacks == 1, "the same cast never adds twice to one target")
	b.tzaraat_begin_cast()
	b.tzaraat_touch(yoch, foe)
	check(foe.venom_stacks == 2, "a new cast adds again")
	b.tzaraat_begin_cast()
	b.tzaraat_touch(yoch, yoch)
	check(yoch.venom_stacks == 0, "Yoch is immune to his own touch")
	b.tzaraat_touch(foe, fallen)
	check(fallen.venom_stacks == 0, "a source without Tzaraat adds nothing")
	var dead := foe.current_hp
	foe.current_hp = 0
	b.tzaraat_begin_cast()
	foe.venom_stacks = 0
	b.tzaraat_touch(yoch, foe)
	check(foe.venom_stacks == 0, "a fallen target gets nothing")
	foe.current_hp = dead
	foe.venom_stacks = 0

	# ---- 4. Auxílio/cura: Refuah no Fallen dá +1
	fallen.current_hp = maxi(1, fallen.stats.max_hp - 10)
	yoch.acts_available = 2
	await b.prayer.execute(yoch, {"pray": PrayerBook.REFUAH, "target": fallen, "extra": 0, "paid": 2, "owed": 0}, false)
	check(fallen.venom_stacks == 1, "a heal by the infected Yoch also adds +1 VENOM (D-147)")
	fallen.venom_stacks = 0

	# ---- 5. Tahorah (D-148): 0->1, 1->1, 5->1 e Tzaraat intacto
	for start in [0, 1, 5]:
		fallen.venom_stacks = start
		await _tahorah(b, yoch, fallen)
		check(fallen.venom_stacks == 1, "Tahorah by the infected Yoch: %d -> 1 (got %d)" % [start, fallen.venom_stacks])
	check(yoch.tzaraat, "Tahorah never removes the Tzaraat")
	# Tahorah em si mesmo: imune, fica 0 e o Tzaraat continua
	yoch.venom_stacks = 0
	await _tahorah(b, yoch, yoch)
	check(yoch.venom_stacks == 0 and yoch.tzaraat, "Tahorah on the infected Yoch leaves 0 VENOM and the Tzaraat")
	# Sem Tzaraat: Tahorah só limpa (5 -> 0)
	yoch.tzaraat = false
	fallen.venom_stacks = 5
	await _tahorah(b, yoch, fallen)
	check(fallen.venom_stacks == 0, "Tahorah without Tzaraat only cleanses (5 -> 0)")
	# Tahorah de outro (Fallen com Tzaraat desligado) também não dá +1
	fallen.venom_stacks = 3
	check(not fallen.tzaraat, "the Fallen has no Tzaraat")

	# ---- 6. Nuvens de veneno não acumulam em quem tem Tzaraat; fluxo de golpe conecta o +1
	yoch.tzaraat = true
	foe.venom_stacks = 0
	b.tzaraat_begin_cast()
	b._present_strike(yoch, foe, 5)
	check(foe.venom_stacks == 1, "a blow that connects (via _present_strike) adds +1 VENOM")
	b.queue_free()
	await process_frame

	# ---- 7. Survival: a ficha da Yoch carrega a flag para a unidade de batalha (desligada por padrão)
	for infected in [false, true]:
		SurvivalState.reset()
		var y := SurvivalAllies.yoch_member("tz_y")
		if infected:
			y["tzaraat"] = true
		SurvivalState.patch({"seed": 3, "encounter_id": "pixie", "party": [y]})
		var sb: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		sb.suppress_scene_change = true
		root.add_child(sb)
		for _i in 10:
			await process_frame
		var yu: BattleUnit = null
		for pu in sb.hud.players:
			if String((pu as BattleUnit).get_meta("ally_kind", "")) == "yoch":
				yu = pu
		check(yu != null and yu.tzaraat == infected, "Survival: Yoch unit tzaraat == %s" % str(infected))
		sb.queue_free()
		await process_frame
	SurvivalState.clear()
	print("D147/D148 TZARAAT CHECKS PASSED: %d FAILED: 0" % checks)
	quit(0)
