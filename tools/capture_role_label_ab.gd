extends SceneTree
## Itens 2 e 3 da auditoria visual: (2) cada reza de aliado humano pelo caminho real prayer.execute,
## fotografando cartoes + inimigo; (3) papel do heroi no cartao (hero_role_cue) nos cartoes alargados.
## Slot 3 do Survival, nunca o slot 1.
const OUT := "res://captures/fx_cards/role_label_ab"
var b: Control
var done := false


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_role_label_ab.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(tag + ".png")))


func _cast(unit: BattleUnit, detail: Dictionary) -> void:
	done = false
	await b.prayer.execute(unit, detail, false)
	done = true


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var hid := "human_s1_cantor"
	var h := SurvivalAllies.new_member("h1", hid, SurvivalAllies.stats_like_battle(hid, 120), 3)
	h["spells"] = PrayerBook.human_pool_ids()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	SurvivalState.patch({"seed": 7, "stratum": 1, "encounter_id": "pixie", "party": [h, q],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 10, "mak": 15, "defense": 5, "mef": 5, "agi": 40}})
	var variant := "B_texto_nos_3" if OS.get_cmdline_user_args().has("B") else "A_atual"
	if variant.begins_with("B"):
		var sc: GDScript = load("res://scripts/battle/playable_hud.gd")
		sc.source_code = sc.source_code.replace("(not narrow) and avail", "avail")
		print("PATCHED reload=", sc.reload())
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(30)
	var heroes: Array = b.hud.players
	var foes: Array = b.hud.opponents
	var human: BattleUnit = heroes[1]
	print("HUMAN ", human.display_name, " prays=", human.prays, " card=", b.hud.status_rect(1))
	if true:
		for ci in [0, 1]:
			var combo: Array = [["ATTACK", "DEFEND", "COUNTER"], ["TARGET", "REACT", "ATTACK"]][ci]
			b._clear_roles()
			for k in 3:
				b._set_role(heroes[k], combo[k])
			await _frames(30)
			await _shot("%s_%d" % [variant, ci])
			for k in 3:
				print("CUE ", variant, " ", combo[k], " ", b.hud.hero_role_cue(k).get("show_label"))
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
