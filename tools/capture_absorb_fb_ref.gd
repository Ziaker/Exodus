extends SceneTree
## Referencia real: cursor do Duat (MUT) com o HP sobre o alvo. Saida: captures/absorb_fb/ref_duat_*.png
## Slot 3 do Survival, nunca o slot 1. Saida: captures/absorb_fb/now_*.png
const OUT := "res://captures/absorb_fb"
var b: Control


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_absorb_fb.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(tag + ".png")))


func _start(extra: Dictionary) -> void:
	if b != null:
		b.queue_free()
		await process_frame
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var h := SurvivalAllies.new_member("h1", "human_s1_cantor", SurvivalAllies.stats_like_battle("human_s1_cantor", 120), 3)
	h["spells"] = PrayerBook.human_pool_ids()
	var q := SurvivalAllies.new_member("c1", "quetzalcoatl", SurvivalAllies.stats_like_battle("quetzalcoatl", 120), 3)
	var patch := {"seed": 7, "stratum": 1, "encounter_id": "pixie", "party": [h, q],
		"gains": {"max_hp": 100, "max_en": 30, "atk": 10, "mak": 15, "defense": 5, "mef": 5, "agi": 40}}
	patch.merge(extra, true)
	SurvivalState.patch(patch)
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 1500:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	await _frames(60)


func _set_sp(hero: BattleUnit, foe: BattleUnit, hs: int, fs: int) -> void:
	hero.current_sp = hs
	foe.current_sp = fs
	b.hud.track_sp()


func _run() -> void:
	await _start({})
	var foe: BattleUnit = b.hud.opponents[0]
	b.mut_targeting = true
	b.hud.mode = "target"
	b.hud.target = 0
	await _frames(20)
	print("mut_can_take ", b.mut_can_take(foe), " egyptian=", b.hud.battle.get("egyptian_fx") != null)
	await _shot("ref_duat_pixie")
	await _start({"encounter_ghoul": "haunt_ghoul"})
	b.mut_targeting = true
	b.hud.mode = "target"
	for i in b.hud.opponents.size():
		b.hud.target = i
		await _frames(20)
		await _shot("ref_duat_duo%d" % i)
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
