extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _snap(n: String) -> void:
	await create_timer(0.7).timeout
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/codex_%s.png" % n))
func _run() -> void:
	SurvivalState.reset(true)
	var yoch := SurvivalAllies.yoch_member("y")
	var all_sp: Array = []
	for id in PrayerBook.SPELLS: all_sp.append(String(id))
	yoch["spells"] = all_sp
	var sk: Array = []
	for id in SkillBook.DEFS: sk.append(String(id))
	SurvivalState.patch({"seed": 5, "skills": sk, "party": [yoch]})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	for _i in 6: await process_frame
	w.show_notice("")
	w.toggle_menu()
	w.menu_tab = 2
	w.confirm_menu()
	await _snap("rezas_all")
	w.cycle_spell_function()
	await _snap("rezas_attack")
	w.cycle_spell_origin(1)
	w.spell_function = &"all"
	await _snap("animal_all")
	w.cycle_spell_function()
	w.cycle_spell_function()
	await _snap("animal_support")
	w.cycle_spell_origin(1)
	w.spell_function = &"utility"
	await _snap("mazik_utility")
	quit()
