extends SceneTree
## Regressão: um save com o guardião da Necrópole em "defeated" tem de continuar válido
## (o fuzzer achou _valid_state recusando "archangel" depois da vitória).

var failed := false


func _initialize() -> void:
	SurvivalState.reset(true)
	SurvivalState.record_victory(SurvivalData.NECROPOLE_WARDEN_ID, 45)
	var s := SurvivalState.data()
	var ok := (s.defeated as Array).has(SurvivalData.NECROPOLE_WARDEN_ID)
	ok = ok and SurvivalState._valid_state(s.duplicate(true))
	SurvivalState.save_to_file()
	var back := SurvivalState.read_slot(SurvivalState.slot())
	ok = ok and not back.is_empty() and (back.defeated as Array).has(SurvivalData.NECROPOLE_WARDEN_ID)
	if not ok:
		failed = true
		print("FAIL: warden defeated save is not valid or does not survive save/load")
	SurvivalState.reset(true)
	print("SAVE WARDEN CHECKS PASSED: %d FAILED: %d" % [0 if failed else 3, 1 if failed else 0])
	quit(1 if failed else 0)
