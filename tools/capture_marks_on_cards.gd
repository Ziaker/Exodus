extends SceneTree
## Todas as marcas ligadas nos 3 cartoes alargados + inimigos; um aliado caido; papel do heroi.
const OUT := "res://captures/fx_cards/marks"


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_marks_cards.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(name + ".png")))
	print("CAPTURED ", name)


func _marks(u: BattleUnit, full: bool) -> void:
	SkillFx.apply_status(u, &"silence", 1)
	SkillFx.apply_status(u, &"slow", 1)
	u.slow_ends_round = true
	u.venom_stacks = 3
	SkillFx.apply_status(u, &"mekhat", 1)
	if not full:
		return
	for id: StringName in [&"mark", &"gods_message", &"sleep", &"blind", &"chaki", &"weaken", &"chill", &"snare", &"break", &"taunt", &"zohar", &"sturdy"]:
		u.add_status(id, 2, {})
	u.bleeds.append(1)
	u.burns.append(1)
	u.trapped_actions = 1
	u.paralyzed_acts = 1
	u.weaken_mef_penalty = 12
	u.weaken_mak_penalty = 12
	for list: Array in [u.atk_stages, u.mak_stages, u.mef_stages]:
		list.append({"round": 1})
	u.def_stages.append(1)
	u.agi_buffs.append({"round": 1})
	u.sp_buffs.append({"round": 1})
	u.haganah = {"round": 1}
	u.gevurah_bonus = 0.5
	u.regen_rounds = 2


func _run() -> void:
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	var s := SurvivalAllies.new_member("c2", "shuten_douji", SurvivalAllies.stats_like_battle("shuten_douji", 120), 3)
	SurvivalState.patch({"seed": 7, "stratum": 1, "encounter_id": "shuten_douji", "party": [q, s],
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 99}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(30)
	await _shot("00_clean")
	for u: BattleUnit in b.hud.players + b.hud.opponents:
		_marks(u, false)
	b.hud.queue_redraw()
	await _shot("01_basic_marks")
	for u: BattleUnit in b.hud.players + b.hud.opponents:
		_marks(u, true)
	b.hud.queue_redraw()
	await _shot("02_every_mark")
	var role_note := ""
	for id in b.roles.keys():
		role_note += "%s=%s " % [str(id), str(b.roles[id])]
	print("ROLES ", role_note)
	var ally: BattleUnit = b.hud.players[1]
	ally.current_hp = 0
	await _frames(40)
	await _shot("03_ally_down_with_marks")
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
