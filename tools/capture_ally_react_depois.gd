extends SceneTree
## Itens 2 e 3 da auditoria visual: (2) cada reza de aliado humano pelo caminho real prayer.execute,
## fotografando cartoes + inimigo; (3) papel do heroi no cartao (hero_role_cue) nos cartoes alargados.
## Slot 3 do Survival, nunca o slot 1.
const OUT := "res://captures/ally_react/depois"
var b: Control
var done := false


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_ally_react.json"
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
	var last := ""
	var shots := 0
	for i in 1800:
		await process_frame
		var m: String = b.hud.mode
		if m == "plan" and i % 10 == 0:
			if b._planned.is_empty():
				b.submit_plan(b._plan_options.find("REST"))
			else:
				b.exec_plan()
		elif m in ["continue", "announce", "result"] and i % 30 == 0 and shots < 40:
			b.handle_confirm()
		if m != last:
			print("MODE ", i, " ", last, " -> ", m, " | ", b.hud.message, " | react_idx=", b.hud.get("react_index"), " actor=", b.reaction_actor.display_name if b.reaction_actor else "-", " def=", b.reaction_defender.display_name if b.reaction_defender else "-")
			last = m
		if m == "react" and shots < 40:
			if i % 20 == 0:
				shots += 1
				await _shot("react_%02d" % shots)
			if shots == 3:
				b.select_reactor(2)
			if shots == 6:
				b.answer_reaction(true)
		if m == "command" and b.in_reaction and shots < 40 and i % 20 == 0:
			shots += 1
			await _shot("cmd_%02d" % shots)
			if shots > 9:
				b.cancel_reaction_command()
				b.answer_reaction(false)
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
