extends SceneTree
## ABSORB (efeito sobre o cartao do Fallen e o recibo/recompensa) com os 3 cartoes alargados.
const OUT := "res://captures/fx_cards/absorb_ok2"
var n := 0


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_absorb_ok_cards.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	n += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join("%02d_%s.png" % [n, tag])))
	print("CAPTURED ", n, " ", tag)


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	var s := SurvivalAllies.new_member("c2", "shuten_douji", SurvivalAllies.stats_like_battle("shuten_douji", 120), 3)
	SurvivalState.patch({"seed": 7, "stratum": 1, "encounter_id": "oni", "party": [q, s],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 99}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(20)
	for f in b.hud.opponents:
		f.current_hp = 1
		f.current_sp = 2
	b.submit_plan(4)
	await _frames(10)
	if b.hud.mode == "target":
		b.submit_target(b.hud.target)
		await _frames(6)
	b.exec_plan()
	var shots := 0
	var held := 0
	for i in 900:
		await process_frame
		if b.hud.mode == "absorb":
			b.register_mash_press()
		if b.hud.mode == "absorb_choice":
			if held < 3:
				held += 1
				await _frames(12 if held > 1 else 4)
				await _shot("choice_%d" % held)
				continue
			b.submit_absorb_choice(0)
			held = 99
			for k in 10:
				await _frames(8)
				await _shot("after_%02d" % k)
			break
		elif i % 8 == 0 and i > 60 and shots < 30 and b.hud.mode == "absorb":
			shots += 1
			await _shot("mash_%03d" % i)
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
