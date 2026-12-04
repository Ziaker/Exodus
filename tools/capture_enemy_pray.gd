extends SceneTree
## Captura do PRAY de inimigo: letras hebraicas sobem do pe da figura (pray_fx._cast_foe).
## Slot 3 do Survival, nunca o slot 1.
const OUT := "res://captures/enemy_pray"
var b: Control


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_enemy_pray.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(k: int) -> void:
	for _i in k:
		await process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(tag + ".png")))


func _run() -> void:
	SurvivalState.set_slot(3)
	SurvivalState.reset()
	var hid := "human_s1_cantor"
	var h := SurvivalAllies.new_member("h1", hid, SurvivalAllies.stats_like_battle(hid, 120), 3)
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
	var foes: Array = b.hud.opponents
	print("FOES ", foes.size())
	var idx := 0
	for f in foes:
		print("foe ", f.display_name, " rect=", b.hud.enemy_sprite_rect(idx))
		idx += 1
	b._enemy_prayer(foes[0], &"pray")
	for step in 8:
		await _frames(6)
		await _shot("pray_%d" % step)
	print("letters left ", b.prayer.fx.letters.size())
	quit()
