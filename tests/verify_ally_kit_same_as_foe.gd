extends SceneTree
## Criador 2026-12-03: o demônio recrutado usa o MESMO kit que tinha como inimigo (sem re-sortear).

var failures := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + msg)


func _initialize() -> void:
	ProgressStore.save_path_override = "user://ally_kit_progress.json"
	var checked := 0
	for d in SurvivalData.DEMONS:
		var id := String(d.id)
		for sd in [1, 42, 977]:
			var foe_kit := SurvivalData.roll_enemy_skills(SurvivalData.demon_by_id(id), sd, id, 0)
			var want: Array = []
			for sk in foe_kit:
				want.append(String(sk))
			# Sem luta (recruta no mapa / HIRE): kit do inimigo dessa espécie.
			var m := SurvivalAllies.new_member("u", id, {}, sd)
			check((m.skills as Array) == want, "%s seed %d: ally kit == foe kit" % [id, sd])
			check(SurvivalAllies.demon_kit(id, sd) == want, "%s seed %d: HIRE kit == foe kit" % [id, sd])
			# Com o kit da luta: entra exatamente como lutou, mesmo que outro sorteio desse diferente.
			var fought: Array = ["weaken", "mend"]
			var m2 := SurvivalAllies.new_member("u", id, {}, sd, fought)
			check((m2.skills as Array) == fought, "%s seed %d: fought kit kept as is" % [id, sd])
			checked += 1
	print("ALLY KIT CHECKS: %d demons-seeds, failures=%d" % [checked, failures])
	quit(1 if failures > 0 else 0)
