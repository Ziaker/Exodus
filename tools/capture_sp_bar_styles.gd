extends SceneTree
## Captura dos 4 visuais da barra de SP (atual, A, B, C) pelo HUD real. Configuracoes em arquivo temporario (nunca o do jogador).
## Captura do estado ATUAL da barra de SP (estados: base, igual, heroi atras, inimigo atras, ganho, perda).
## Slot 3 do Survival, nunca o slot 1. Saida: captures/sp_bar/now_*.png
const OUT := "res://captures/sp_bar"
var b: Control


func _initialize() -> void:
	ProgressStore.save_path_override = "user://capture_sp_bar.json"
	GameSettings.save_path_override = "user://capture_sp_bar_settings.json"
	GameSettings.clear_cache()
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
	SurvivalState.set_slot(3)  # nunca o slot 1 (save do criador)
	SurvivalState.reset()
	var h := SurvivalAllies.new_member("h1", "human_s1_cantor", SurvivalAllies.stats_like_battle("human_s1_cantor", 120), 3)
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
	await _frames(60)
	var hero: BattleUnit = b.hud.players[b.hud.actor]
	var foe: BattleUnit = b.hud.opponents[0]
	for f in b.hud.opponents:
		if f.is_alive():
			foe = f
			break
	print("HERO ", hero.display_name, " sp=", hero.current_sp, " FOE ", foe.display_name, " sp=", foe.current_sp)
	await _shot("now_00_base")
	for st in ["current", "a", "b", "c"]:
		GameSettings.set_sp_bar_style(StringName(st))
		b.hud.queue_redraw()
		await _frames(5)
		var hero0 := hero.current_sp
		var foe0 := foe.current_sp
		var hs := hero.current_sp
		var fs := foe.current_sp
		var tot := hs + fs
		# igual
		hero.current_sp = tot / 2
		foe.current_sp = tot - tot / 2
		b.hud.track_sp()
		await _frames(60)
		await _shot("impl_" + st + "_01_igual")
		# heroi muito atras (~12%)
		hero.current_sp = int(tot * 0.12)
		foe.current_sp = tot - hero.current_sp
		b.hud.track_sp()
		await _frames(60)
		await _shot("impl_" + st + "_02_heroi_atras")
		# inimigo muito atras (~12%)
		foe.current_sp = int(tot * 0.12)
		hero.current_sp = tot - foe.current_sp
		b.hud.track_sp()
		await _frames(60)
		await _shot("impl_" + st + "_03_inimigo_atras")
		# ganho momentaneo (letras voando do inimigo ao rotulo do heroi)
		hero.current_sp = tot / 2
		foe.current_sp = tot - tot / 2
		b.hud.track_sp()
		await _frames(60)
		hero.current_sp += 16
		foe.current_sp -= 16
		b.hud.track_sp()
		await _frames(9)
		await _shot("impl_" + st + "_04_ganho")
		await _frames(60)
		# perda momentanea
		hero.current_sp -= 16
		foe.current_sp += 16
		b.hud.track_sp()
		await _frames(9)
		await _shot("impl_" + st + "_05_perda")

		hero.current_sp = hero0
		foe.current_sp = foe0
		b.hud.track_sp()
		await _frames(60)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_sp_bar_settings.json"))
	DirAccess.remove_absolute(SurvivalState.slot_path(3))
	quit(0)
