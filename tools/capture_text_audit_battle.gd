extends SceneTree
## Auditoria de texto no COMBATE: captura cada modo do HUD com nomes reais longos e todos os status.
## Godot --resolution 816x624 --path . -s res://tools/capture_text_audit_battle.gd  (sem --headless)
const OUT := "res://captures/text_audit/counter"
var n := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ProgressStore.save_path_override = "user://capture_text_audit_progress.json"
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


func _wait_mode(b: Control, wanted: Array, limit := 1500) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode in wanted:
			return true
		await process_frame
	return false


func _member(id: String, uid: String, nm := "") -> Dictionary:
	var m := SurvivalAllies.new_member(uid, id, SurvivalAllies.stats_like_battle(id, 120), 3)
	if nm != "":
		m["name"] = nm
	return m


func _battle(enc: String, party: Array) -> Control:
	SurvivalState.reset()
	SurvivalState.patch({"seed": 7, "encounter_id": enc, "party": party, "macca": 1234, "bead": 3,
		"skills": ["lunge", "energy_eat", "heat_wave", "bleedbuff", "ak"],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 99}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	return b


func _fresh() -> Control:
	var q := _member("quetzalcoatl", "a1")
	var s := _member("shuten_douji", "a2")
	var b := await _battle("shuten_douji", [q, s])
	await _wait_mode(b, ["plan"])
	await _frames(15)
	return b


func _turn(b: Control, label: String, shots := 14, every := 28) -> void:
	# planeja ATTACK no alvo padrao, executa e fotografa a resolucao inteira.
	b.submit_plan(0)
	await _frames(6)
	b.submit_skill(1 if label == "skill" else 0)
	await _frames(6)
	if b.hud.mode == "target":
		b.submit_target(b.hud.target)
		await _frames(6)
	b.exec_plan()
	for k in shots:
		await _frames(every)
		if b.hud.mode == "react":
			await _save("%s_react" % label)
			b.answer_reaction(true)
		elif b.hud.mode in ["timing", "counter"]:
			await _save("%s_%s" % [label, b.hud.mode])
			b.handle_confirm()
		else:
			await _save("%s_t%02d_%s" % [label, k, b.hud.mode])
		if b.hud.mode in ["result"]:
			break


func _run() -> void:
	var b := await _fresh()
	b.submit_plan(0)
	await _frames(6)
	b.submit_skill(1)
	await _frames(6)
	if b.hud.mode == "target":
		b.submit_target(b.hud.target)
		await _frames(6)
	b.exec_plan()
	var got := 0
	for _i in 900:
		await process_frame
		if b.hud.mode == "counter":
			got += 1
			if got in [8, 30, 55]:
				await _save("counter_%d" % got)
			if got > 60:
				break
	quit(0)
