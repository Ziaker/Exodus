extends SceneTree
## Sequencia real do aperto do ABSORB (10 apertos em 2 s) para os videos do overhaul. 15 quadros/s em captures/absorb_vfx/seq/ (30 quadros/s + chapa sem o inimigo)
## Slot 3 do Survival, nunca o slot 1. Saida: captures/absorb_fb/now_*.png
const OUT := "res://captures/absorb_vfx"
var b: Control


func _initialize() -> void:
	GameSettings.save_path_override = "user://capture_absorb_vfx_settings.json"
	GameSettings.clear_file()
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
	var hero: BattleUnit = b.hud.players[b.hud.actor]
	var foe: BattleUnit = b.hud.opponents[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.path_join("seq")))
	# chapa: o mesmo quadro sem o inimigo (broken_units = nao desenhado)
	b.hud.mode = "absorb"
	b._mash_actor = hero
	b._mash_target = foe
	b._mash_count = 0
	b._mash_shown = 0
	b._mash_active = true
	b.hud.broken_units.append(foe)
	await _frames(20)
	await _shot("seq/plate")
	b.hud.broken_units.erase(foe)
	await _frames(20)
	var log := PackedStringArray()
	for f in 156:
		if f >= 6 and (f - 6) % 12 == 0 and f < 126:
			b.register_mash_press()
		if f % 2 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join("seq/f%03d.png" % (f / 2))))
			log.append("%d %d" % [f / 2, b._mash_count])
		await process_frame
	var fa := FileAccess.open(ProjectSettings.globalize_path(OUT.path_join("seq/presses.txt")), FileAccess.WRITE)
	fa.store_string("
".join(log))
	fa.close()
	GameSettings.clear_file()
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
