extends SceneTree
## Captura o painel de recompensa com o texto do que cada opção faz (4 opções, upgrade e learn).

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SurvivalState.reset(false, "fallen")
	SurvivalState.patch({"seed": 3, "encounter_id": "pixie"})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	var sk: StringName = b._fallen.skills[0] if not b._fallen.skills.is_empty() else &"lunge"
	var options: Array[Dictionary] = [
		{"kind": "skill", "skill": sk, "rarity": "EPIC", "upgrade_rarity": "EPIC", "label": "UPGRADE: " + SkillBook.display_name(sk)},
		{"kind": "skill", "skill": &"heat_wave", "rarity": "SKILL", "label": "LEARN: " + SkillBook.display_name(&"heat_wave")},
		{"kind": "stat", "stat": &"agi", "amount": 2, "rarity": "COMMON", "label": "+2 AGI"},
		{"kind": "stat2", "stats": [&"atk", &"mef"], "amount": 3, "rarity": "EPIC", "label": "+3 ATK / +3 MEF"},
	]
	b._wait_absorb_choice(options, "HETEM SEK  ·  TEST", [sk])
	for _i in 10:
		await process_frame
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/absorb_detail.png"))
	print("CAPTURED")
	quit(0)
