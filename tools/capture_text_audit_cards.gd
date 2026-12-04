extends SceneTree
## Auditoria de texto do combate: cartoes de aliados com nomes reais longos (sessao troca de aliado).
const OUT := "res://captures/text_audit/cards"
var n := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ProgressStore.save_path_override = "user://capture_text_audit_cards.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _save(name: String) -> void:
	await _frames(6)
	n += 1
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join("%02d_%s.png" % [n, name])))
	print("CAPTURED ", n, " ", name)


func _member(id: String, uid: String) -> Dictionary:
	return SurvivalAllies.new_member(uid, id, SurvivalAllies.stats_like_battle(id, 120), 3)


func _fresh(enc: String, party: Array) -> Control:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "encounter_id": enc, "party": party, "macca": 1234, "bead": 3,
		"skills": ["lunge", "energy_eat", "heat_wave", "bleedbuff", "ak"],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 99}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(15)
	return b


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	var b := await _fresh("shuten_douji", [_member("quetzalcoatl", "a1"), _member("shuten_douji", "a2")])
	await _save("plan_three_cards")
	b.submit_plan(0)
	await _frames(14)
	await _save("skill_menu")
	b.queue_free()
	await _frames(3)
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	SurvivalState.reset()
	SurvivalState.patch({"party": [_member("quetzalcoatl", "a1"), _member("shuten_douji", "a2")]})
	root.add_child(w)
	await _frames(10)
	w.show_notice("")
	await _save("world_three_cards")
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
