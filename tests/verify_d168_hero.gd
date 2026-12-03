extends SceneTree
## D-205 (criador 2026-11-29): o personagem principal do Survival é escolhido (Fallen ou Anpu).
## Run do Anpu: SP 150 com ES, só DUAT, cresce a cada 2 lutas, cai como o Fallen; o Fallen é
## recrutável no mapa, com ABSORB, SP 88, AUTO BRUTE sem absorver. FIRST STRIKE e AMBUSH saíram.
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)
		print("FAIL: " + reason)


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _wait_scene(path: String, limit := 240) -> bool:
	for _i in limit:
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


func _drive(b: Control, ready: Callable, limit := 2400) -> bool:
	for _i in limit:
		if ready.call():
			return true
		match String(b.hud.mode):
			"react": b.handle_back()
			"continue", "announce", "result", "turn": b.proceed()
			"timing", "counter": b.handle_confirm()
		await process_frame
	return false


func _battle(patch: Dictionary, who := "anpu") -> Control:
	SurvivalState.reset(true, who)
	var full := {"seed": 7, "encounter_id": "pixie", "encounter_instance": "pixie#1"}
	full.merge(patch, true)
	SurvivalState.patch(full)
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	return b


func _tame(b: Control, hp: int) -> void:
	for f: BattleUnit in b.state.units:
		if not f.is_player:
			f.stats.max_hp = hp
			f.current_hp = hp
			f.stats.atk = 1
			f.stats.mak = 1
			f.skills.clear()
	b._fallen.stats.max_hp = 9999
	b._fallen.current_hp = 9999


func _soul() -> Dictionary:
	var s := UnitStats.new()
	s.max_hp = 30
	s.max_en = 10
	s.atk = 8
	s.mak = 8
	s.defense = 5
	s.mef = 5
	s.agi = 8
	var u := BattleUnit.new(&"s", "Gone", s, false)
	u.kind = &"pixie"
	u.sprite_path = String(SurvivalData.demon_by_id("pixie").picture)
	return SurvivalDuat.soul_of(u)


func _world() -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await process_frame
	return w


func _seed_with_partner() -> int:
	for seed in 4000:
		if SurvivalAllies.anubis_in_stratum(seed, 1) and SurvivalAllies.anubis_cell(seed, 1, true).x >= 0:
			return seed
	return -1


## Várias figuras recortadas juntas: cada uma com o próprio tamanho.
func _cutouts() -> void:
	SurvivalState.reset(true, "anpu")
	var w := await _world()
	var seen: Array[Rect2] = []
	for path: String in [SurvivalData.FALLEN_PICTURE, SurvivalAllies.ANUBIS_PICTURE, SurvivalAllies.YOCH_PICTURE,
			String(SurvivalData.demon_by_id("pixie").picture)]:
		var tex: Texture2D = w.cutout(path)
		var region: Rect2 = w._npc_alpha_region(tex)
		check(region == Rect2(tex.get_image().get_used_rect()), "Own region for %s (%s)" % [path.get_file(), str(region)])
		seen.append(region)
	check(seen[0] != seen[3], "Different figures, different regions")
	w.queue_free()
	await process_frame


func _run() -> void:
	var backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	_state()
	_old_saves()
	await _selection()
	await _title_and_new_run()
	await _anpu_battle()
	await _anpu_death_and_growth()
	await _fallen_ally()
	await _anpu_world()
	await _cutouts()
	await _duel_restore()
	await _fallen_run_unchanged()
	if not backup.is_empty():
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	print("VERIFY_D168_HERO: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _state() -> void:
	SurvivalState.reset(true, "anpu")
	var s := SurvivalState.data()
	var st := SurvivalState.fallen_stats()
	check(SurvivalState.anpu_run() and SurvivalState.hero_name() == "ANPU", "Anpu run")
	check(st.sp_value() == 150 and st.es_bearer and st.max_es() == 48, "SP 150 with ES 48 (got %d / %d)" % [st.sp_value(), st.max_es()])
	check(int(s.fallen_hp) == 36 and int(s.fallen_en) == 24, "Full HP 36 and EN 24")
	check(s.skills == ["weaken", "seger", "mekhat", "ak"], "Anpu's four skills (got %s)" % str(s.skills))
	check(SurvivalState.fallen_sp() == 150, "Recruits and Yoch follow 150")
	check(SurvivalState.member_stats(SurvivalAllies.yoch_member("y")).sp_value() == 150, "Yoch has Anpu's SP")
	var hm := SurvivalState.find_member(SurvivalState.HERO_UID)
	check(String(hm.kind) == "anubis" and SurvivalState.member_stats(hm).sp_value() == 150, "The hero as a member matches the sheet")
	SurvivalState.update_member(SurvivalState.HERO_UID, {"hp": 10, "en": 3, "souls": [_soul()]})
	s = SurvivalState.data()
	check(int(s.fallen_hp) == 10 and int(s.fallen_en) == 3 and (s.hero_souls as Array).size() == 1, "Hero HP, EN and souls are saved")
	var grown: Dictionary = (SurvivalState.find_member(SurvivalState.HERO_UID).stats as Dictionary).duplicate()
	grown.mak += 3
	SurvivalState.update_member(SurvivalState.HERO_UID, {"stats": grown})
	check(int(SurvivalState.data().gains.mak) == 3 and SurvivalState.fallen_stats().mak == 15, "Hero stat gains go to the run")
	check(SurvivalState.party().is_empty(), "The hero is not a party member")
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file() and SurvivalState.anpu_run() and (SurvivalState.data().hero_souls as Array).size() == 1,
			"An Anpu save loads back")
	var fallen_ally := SurvivalAllies.fallen_member("f1")
	var fs := SurvivalState.member_stats(fallen_ally)
	check(fs.sp_value() == 88 and fs.max_hp == 26 and fs.max_en == 12 and fs.atk == 22 and fs.mak == 7 and fs.defense == 6
			and fs.mef == 6 and fs.agi == 9 and not fs.es_bearer, "Fallen ally sheet, SP 88")
	check(fallen_ally.skills.is_empty() and String(fallen_ally.picture).ends_with("Haunt Sanni Yaka.png"), "No skills yet; his figure")
	check(SurvivalState.add_member(fallen_ally) == "party" and bool(SurvivalState.data().fallen_joined), "He joins once")
	SurvivalState.save_to_file()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file() and String(SurvivalState.party()[0].kind) == "fallen", "A save with the Fallen ally loads")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var m: Dictionary = SurvivalState.party()[0].duplicate(true)
	check(SurvivalAllies.grow(m, rng).is_empty() and not SurvivalAllies.grow(m, rng).is_empty(), "The Fallen ally grows every 2 fights")
	SurvivalState.reset(true)
	check(not SurvivalState.anpu_run() and SurvivalState.fallen_stats().sp_value() == 73 and SurvivalState.data().skills.is_empty()
			and not SurvivalState.fallen_stats().es_bearer, "The Fallen run is as before")
	check(SurvivalState.find_member(SurvivalState.HERO_UID).is_empty(), "No hero member in the Fallen run")


func _old_saves() -> void:
	var old := SurvivalState.reset(true).duplicate(true)
	for k in ["hero", "hero_souls", "hero_fights", "fallen_joined", "fallen_notice"]:
		old.erase(k)
	old["encounter_advantage"] = "enemy"
	old["macca"] = 41
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SurvivalState.SAVE_VERSION, "state": old}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(SurvivalState.load_from_file() and SurvivalState.hero() == "fallen" and int(SurvivalState.data().macca) == 41
			and not SurvivalState.data().has("encounter_advantage"), "A save from before D-205 loads as the Fallen run")
	var bad := SurvivalState.reset(true).duplicate(true)
	bad["hero"] = "yoch"
	f = FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SurvivalState.SAVE_VERSION, "state": bad}))
	f.close()
	Engine.remove_meta(SurvivalState.META_KEY)
	check(not SurvivalState.load_from_file(), "An unknown hero is refused")
	SurvivalState.clear()


func _click(c: Control, at: Vector2, press: bool) -> void:
	var e: InputEvent
	if press:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = true
		b.position = at
		e = b
	else:
		var m := InputEventMouseMotion.new()
		m.position = at
		e = m
	c._unhandled_input(e)


func _key(c: Control, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	c._unhandled_input(e)


func _selection() -> void:
	SurvivalState.clear()
	var s: Control = load(SurvivalSelect.SCENE).instantiate()
	root.add_child(s)
	await process_frame
	check(s.HEADING == "SELECT CHARACTER" and s.index == 0 and s.HEROES.size() == 2, "Two characters, Fallen first")
	check(String(s.HEROES[0].lines[0]) == "ABSORB (2 ACT): mash Z to drain a demon's SP and devour it.", "Approved Fallen text")
	check(String(s.HEROES[1].lines[2]) == "DUAT: takes souls, consumes them or raises them to fight.", "Approved Anpu text")
	var screen := Rect2(Vector2.ZERO, Vector2(816, 624))
	check(screen.encloses(s.CARD) and screen.encloses(s.LIST) and not s.CARD.intersects(s.LIST), "Windows on screen, apart")
	for i in 2:
		var figure: Rect2 = s.figure_rect(i)
		check(figure.size.y == 176.0 and s.CARD.encloses(figure), "Figure %d whole inside the sheet (%s)" % [i, str(figure)])
		for line: Dictionary in s.sheet_lines(i):
			var w: float = s.font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.LINE_PX).x
			check(line.at.x + w <= s.CARD.end.x - 6.0 and line.at.y <= s.CARD.end.y - 10.0
					and line.at.y - s.LINE_PX > s.CARD.position.y + 244.0, "Line fits the sheet: %s %s" % [line.text, str(line.at)])
	_key(s, KEY_DOWN)
	check(s.index == 1, "Down selects Anpu")
	_key(s, KEY_DOWN)
	check(s.index == 0, "The cursor wraps")
	_click(s, s.row_rect(1).get_center(), false)
	check(s.index == 1 and not s.busy, "Hover selects")
	_click(s, s.CARD.get_center(), true)
	check(not s.busy, "Clicking the sheet does nothing")
	# o mouse de verdade, pela viewport
	var move := InputEventMouseMotion.new()
	move.position = s.row_rect(0).get_center()
	root.push_input(move, true)
	await process_frame
	check(s.index == 0, "A real mouse move reaches the screen")
	s.queue_free()
	await process_frame
	# confirmar pelo mouse: run do Anpu e cutscene
	s = load(SurvivalSelect.SCENE).instantiate()
	root.add_child(s)
	current_scene = s
	await process_frame
	Engine.set_meta(SurvivalSelect.FROM_META, SurvivalSaves.SCENE)
	_click(s, s.row_rect(1).get_center(), true)
	check(s.busy, "Click confirms")
	check(not FileAccess.file_exists(SurvivalState.SAVE_PATH), "Nothing is saved before the fade ends")
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "The same cutscene follows")
	check(SurvivalState.anpu_run() and FileAccess.file_exists(SurvivalState.SAVE_PATH), "An Anpu run is saved")
	check(not Engine.has_meta(SurvivalSelect.FROM_META), "The origin is cleared")
	current_scene.queue_free()
	await process_frame
	# relíquias do meta: só a run nova aberta pelo título
	var meta_backup := FileAccess.get_file_as_string(SurvivalMeta.SAVE_PATH) if FileAccess.file_exists(SurvivalMeta.SAVE_PATH) else ""
	var meta := SurvivalMeta.data()
	meta["unlocked"] = ["ancient_echo"]
	var mf := FileAccess.open(SurvivalMeta.SAVE_PATH, FileAccess.WRITE)
	mf.store_string(JSON.stringify(meta))
	mf.close()
	for from: String in [SurvivalSaves.SCENE, SurvivalData.WORLD_SCENE]:
		SurvivalState.clear()
		s = load(SurvivalSelect.SCENE).instantiate()
		root.add_child(s)
		current_scene = s
		await process_frame
		Engine.set_meta(SurvivalSelect.FROM_META, from)
		s.confirm()
		check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "Cutscene from " + from)
		check((SurvivalState.data().relics as Array).has("ancient_echo") == (from == SurvivalSaves.SCENE),
				"Meta relics follow the old rule (%s)" % from)
		current_scene.queue_free()
		await process_frame
	if meta_backup.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SurvivalMeta.SAVE_PATH))
	else:
		mf = FileAccess.open(SurvivalMeta.SAVE_PATH, FileAccess.WRITE)
		mf.store_string(meta_backup)
		mf.close()
	# Z confirma o Fallen
	SurvivalState.clear()
	s = load(SurvivalSelect.SCENE).instantiate()
	root.add_child(s)
	current_scene = s
	await process_frame
	_key(s, KEY_Z)
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE) and not SurvivalState.anpu_run(), "Z starts the Fallen run")
	current_scene.queue_free()
	await process_frame


func _title_and_new_run() -> void:
	SurvivalState.clear()
	Engine.remove_meta(SurvivalState.META_KEY) if Engine.has_meta(SurvivalState.META_KEY) else null
	change_scene_to_file(SurvivalSelect.TITLE_SCENE)
	check(await _wait_scene(SurvivalSelect.TITLE_SCENE), "Title")
	var title: Control = current_scene
	title.index = title.COMMANDS.find("Survival")
	title.confirm()
	check(await _wait_scene(SurvivalSaves.SCENE), "Survival opens the saves screen")
	_key(current_scene, KEY_X)
	check(await _wait_scene(SurvivalSelect.TITLE_SCENE) and not SurvivalState.has_save(), "X goes back to the title, nothing created")
	SurvivalState.reset(true, "anpu")
	title = current_scene
	title.index = title.COMMANDS.find("Survival")
	title.confirm()
	check(await _wait_scene(SurvivalSaves.SCENE), "Saves screen with a saved run")
	var saves: Control = current_scene
	saves.age = 1.0
	_key(saves, KEY_Z)
	await create_timer(saves.FADE_TIME + 0.2).timeout
	_key(saves, KEY_Z)
	check(await _wait_scene(SurvivalData.WORLD_SCENE) and SurvivalState.anpu_run(), "CONTINUE resumes in the map")
	current_scene.queue_free()
	await process_frame
	# NEW RUN: X volta ao mapa com a run intacta
	SurvivalState.reset(true, "anpu")
	SurvivalState.patch({"macca": 5})
	var w := await _world()
	current_scene = w
	w.cell = w.cell + Vector2i.UP
	w.talk()
	while w.dialogue.is_open:
		w.dialogue.shown_chars = 100000.0
		w.dialogue.advance()
	check(w.service_open, "Service bar")
	w.service_index = w.service_index_of("new_run")
	w.confirm_service_option()
	w.confirm_service_option()
	check(await _wait_scene(SurvivalSelect.SCENE), "NEW RUN opens the selection")
	_key(current_scene, KEY_X)
	check(await _wait_scene(SurvivalData.WORLD_SCENE), "X returns to the map")
	check(int(SurvivalState.data().macca) == 5 and SurvivalState.anpu_run(), "The run is intact")
	# DAILY mantém o personagem
	w = current_scene
	w._start_run(SurvivalData.daily_seed())
	check(await _wait_scene(SurvivalSelect.INTRO_SCENE), "DAILY goes to the cutscene")
	check(SurvivalState.anpu_run() and int(SurvivalState.data().seed) == SurvivalData.daily_seed()
			and int(SurvivalState.data().macca) == SurvivalData.STARTING_MACCA, "DAILY keeps Anpu")
	current_scene.queue_free()
	await process_frame


func _anpu_battle() -> void:
	var b := _battle({"encounter_id": SurvivalStrata.warden_of(1), "encounter_instance": "",
			"hero_souls": [_soul()], "bead": 3, "party": [SurvivalAllies.yoch_member("y1")], "gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 60}})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Anpu battle starts")
	var anpu: BattleUnit = b._fallen
	check(anpu.display_name == "ANPU" and anpu.is_fallen and not anpu.can_absorb and anpu.pays_item_sp, "Anpu is the protagonist")
	check(anpu.max_es() == 48 and anpu.current_es == 48 and anpu.current_sp == anpu.stats.sp_value(), "ES up at the start")
	check(b.hud.players.size() == 2 and b.hud.players[0] == anpu, "Anpu leads, Yoch behind")
	for f: BattleUnit in b.hud.opponents:
		check(f.stats.sp_value() > 90, "Foes follow SP 150 (%s %d)" % [f.display_name, f.stats.sp_value()])
	var real_hp := anpu.stats.max_hp
	_tame(b, 4000)
	var inflated := anpu.stats.max_hp - real_hp
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan" and b.active_actor == anpu), "Anpu's turn")
	var cmds: Array[String] = b._commands(anpu)
	check(cmds.has("DUAT") and cmds.has("PARTY") and not cmds.has("ABSORB") and not cmds.has("FLEE"), "DUAT and PARTY, no ABSORB, no FLEE vs Warden (%s)" % str(cmds))
	check(anpu.skills == [&"weaken", &"seger", &"mekhat", &"ak"], "His skills")
	check(b.party_rows()[0].name == "ANPU", "PARTY panel lists ANPU")
	check(anpu.acts_available == 2 and anpu.stored_acts == 0, "No opening bonus ACT")
	# item tira 2 SP
	anpu.current_hp = 50
	var sp := anpu.current_sp
	var use := func() -> void: await b._execute_command(anpu, "ITEM")
	use.call()
	check(await _drive(b, func() -> bool: return b.hud.mode == "item"), "Bag opens")
	b.submit_item(0)
	check(await _drive(b, func() -> bool: return b.hud.mode == "target"), "Item target")
	b.submit_target(0)
	await _frames(5)
	check(anpu.current_sp == sp - 2 and anpu.current_hp > 50, "Using an item costs Anpu 2 SP (%d -> %d)" % [sp, anpu.current_sp])
	# MUT / HETEM SEK com a alma do principal
	var foe: BattleUnit = b.hud.opponents[1]
	foe.current_hp = 5
	anpu.acts_available = 4
	await b.duat.mut(anpu, foe)
	check((SurvivalState.data().hero_souls as Array).size() == 2, "MUT stores the soul in the run")
	anpu.current_hp = 40
	anpu.current_en = 2
	var before := anpu.stats.sp_value()
	var yoch: BattleUnit = b._members[0]
	var yoch_before := yoch.stats.sp_value()
	var pick := func() -> void: await b.duat.hetem(anpu, 0)
	pick.call()
	check(await _drive(b, func() -> bool: return b.hud.mode == "absorb_choice"), "HETEM SEK reward")
	b.submit_absorb_choice(0)
	await _frames(3)
	check(anpu.stats.sp_value() > before and (SurvivalState.data().hero_souls as Array).size() == 1, "Stat gained, soul gone")
	# a run do teste tem +60 AGI: 150 + 60
	check(yoch_before == 210 and yoch.stats.sp_value() > yoch_before and yoch.stats.sp_value() == anpu.stats.sp_value() - inflated,
			"Yoch follows Anpu's SP in the fight (%d -> %d, Anpu %d)" % [yoch_before, yoch.stats.sp_value(), anpu.stats.sp_value() - inflated])
	var gained := 0
	for v in (SurvivalState.data().gains as Dictionary).values():
		gained += int(v)
	check(gained > 60, "The Hetem gain is in the run gains")
	anpu.current_en = 40
	anpu.acts_available = 4
	await b.duat.imiut(anpu, 0)
	check(b.duat.summons().size() == 1 and (SurvivalState.data().hero_souls as Array).is_empty(), "IMIUT raises it")
	var run_sp := SurvivalState.fallen_stats().sp_value()
	check(run_sp == anpu.stats.sp_value() - inflated, "Saved sheet equals the fighting one (%d/%d)" % [run_sp, anpu.stats.sp_value() - inflated])
	b.queue_free()
	await process_frame


func _win(b: Control) -> void:
	for f: BattleUnit in b.state.units:
		if not f.is_player:
			f.current_hp = 0
	b._result_recorded = false
	var offer := func() -> void: await b._show_result()
	offer.call()
	for _i in 30:
		if b.offer_open:
			b.answer_offer(false)
		await process_frame


func _anpu_death_and_growth() -> void:
	var b := _battle({"battles": 0})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Fight 1")
	await _win(b)
	check(int(SurvivalState.data().hero_fights) == 1 and (SurvivalState.data().growth_toast as Array).is_empty(), "No growth on fight 1")
	var sp := SurvivalState.fallen_stats().sp_value()
	b.queue_free()
	await process_frame
	var patch := SurvivalState.data().duplicate(true)
	patch.merge({"encounter_id": "pixie", "encounter_instance": "pixie#3", "growth_toast": []}, true)
	b = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	SurvivalState.patch(patch)
	root.add_child(b)
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Fight 2")
	await _win(b)
	var s := SurvivalState.data()
	var toast: Array = s.growth_toast
	check(int(s.hero_fights) == 2 and toast.size() == 1 and String(toast[0]).begins_with("ANPU +"), "Growth on fight 2: %s" % str(toast))
	var now := SurvivalState.fallen_stats()
	check(now.sp_value() > sp and int(s.fallen_hp) <= now.max_hp and int(s.fallen_en) <= now.max_en, "SP rose (%d -> %d)" % [sp, now.sp_value()])
	SurvivalState.save_to_file()
	check(SurvivalState.load_from_file(), "Grown save loads")
	b.queue_free()
	await process_frame
	# queda = fim da luta e CONTINUE
	b = _battle({"party": [SurvivalAllies.fallen_member("f1")]})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Death test starts")
	b._fallen.take_hp_damage(b._fallen.current_hp)
	check(b.state.fallen_fell() and b.state.is_over() and not b.state.player_victory(), "Anpu down ends the fight with the ally up")
	var die := func() -> void: await b._play_death()
	die.call()
	await _frames(5)
	check(b.continue_prompt_open and b.log_text().contains("ANPU FELL.") if b.has_method("log_text") else b.continue_prompt_open, "CONTINUE prompt")
	b.answer_continue(true)
	await _frames(20)
	check(b._fallen.is_alive() and b._fallen.current_es == b._fallen.max_es() and int(SurvivalState.data().continues) == SurvivalData.MAX_CONTINUES - 1,
			"CONTINUE revives Anpu with ES")
	b.queue_free()
	await process_frame


func _mash(b: Control) -> void:
	while is_instance_valid(b) and b.hud.mode != "absorb":
		await process_frame
	while is_instance_valid(b) and b._mash_active:
		b._mash_count = 10
		b._mash_wake.emit()
		await process_frame


func _fallen_ally() -> void:
	var ally := SurvivalAllies.fallen_member("f1")
	ally.stats.agi = 90
	var b := _battle({"party": [ally], "bead": 2})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Battle with the Fallen ally")
	var fallen: BattleUnit = b.hud.players[1]
	var anpu: BattleUnit = b._fallen
	check(fallen.display_name == "FALLEN" and fallen.can_absorb and fallen.pays_item_sp and not fallen.is_fallen, "Ally flags")
	check(b.temperament_of(fallen) == "brute", "BRUTE in AUTO")
	var hero_hp := anpu.stats.max_hp
	var ally_hp := fallen.stats.max_hp
	_tame(b, 40)
	fallen.stats.max_hp = 500
	fallen.current_hp = 500
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan" and b.active_actor == fallen), "His turn comes")
	var cmds: Array[String] = b._commands(fallen)
	check(cmds.has("ABSORB") and not cmds.has("FLEE") and not cmds.has("PARTY") and not cmds.has("DUAT"), "ABSORB only (%s)" % str(cmds))
	check(b.absorb_affordable(fallen) and not b.absorb_affordable(anpu), "Only he can pay ABSORB")
	fallen.current_hp = 100
	var sp := fallen.current_sp
	var use := func() -> void: await b._execute_command(fallen, "ITEM")
	use.call()
	check(await _drive(b, func() -> bool: return b.hud.mode == "item"), "Bag")
	b.submit_item(0)
	check(await _drive(b, func() -> bool: return b.hud.mode == "target"), "Item target")
	b.submit_target(1)
	await _frames(5)
	check(fallen.current_sp == sp - 2, "His item costs 2 SP")
	# MEKHAT do Anpu principal no Fallen aliado (o alvo é escolhido)
	anpu.acts_available = 4
	var def_before := fallen.stats.defense + fallen.stats.mef
	var done := [false]
	var cast := func() -> void:
		await b._execute_skill(anpu, {"skill": &"mekhat"}, false)
		done[0] = true
	cast.call()
	check(await _drive(b, func() -> bool: return b.hud.mode == "target"), "MEKHAT asks for an ally")
	b.submit_target(1)
	# D-206: balança a 55% (conjunto) sobre o cartão; texto dentro dele, na cor de cada atributo
	var fx: Node2D = b.egyptian_fx
	var groups := func() -> Array: return fx.get_children().filter(func(n: Node) -> bool: return n is CanvasGroup)
	check(await _drive(b, func() -> bool: return not groups.call().is_empty()), "The scales go into a group")
	var group: CanvasGroup = groups.call()[0]
	var inside: Control = group.get_child(0).get_child(0)
	check(groups.call().size() == 1 and is_equal_approx(group.self_modulate.a, 0.55) and inside.get("op").get_method() == "_scales",
			"Only the scales are faded, at 55%")
	for ink: Array in [[&"atk", "ffd84a"], [&"agi", "ffd84a"], [&"defense", "ffd84a"], [&"mak", "9cc2ff"], [&"mef", "9cc2ff"]]:
		check(DuatFX.stat_ink(ink[0]) == Color(ink[1]), "%s ink" % ink[0])
	var card: Rect2 = b.hud.status_rect(1)
	var design := Rect2(card.position * 1.5, card.size * 1.5)
	for step in 15:
		var y: float = DuatFX.mekhat_gain_y(design, minf(34.0, step * 3.2))
		check(y < design.end.y - 3.0 and y - 17.0 > design.position.y, "MEKHAT text inside the card (%.1f in %s)" % [y, str(design)])
	check(await _drive(b, func() -> bool: return done[0] and not b.egyptian_fx.is_busy(), 3000), "MEKHAT resolves")
	check(groups.call().is_empty() and fx.get_children().all(func(n: Node) -> bool: return n is Control),
			"The group is gone after the effect")
	check(fallen.has_status(&"mekhat") and not anpu.has_status(&"mekhat"),
			"It lands on the Fallen (%d -> %d)" % [def_before, fallen.stats.defense + fallen.stats.mef])
	fallen.remove_status(&"mekhat")
	await _frames(5)
	var foe: BattleUnit = b.hud.opponents[0]
	foe.current_sp = 0
	var hero_stats := SurvivalAllies.stats_dict(anpu.stats)
	var hero_skills := anpu.skills.duplicate()
	var sum := fallen.stats.sp_value()
	fallen.acts_available = 2
	var absorb := func() -> void: await b._perform_absorption(fallen, foe)
	absorb.call()
	_mash(b)
	check(await _drive(b, func() -> bool: return b.hud.mode == "absorb_choice", 3000), "ABSORB reward for the ally")
	check(b.absorb_fx.absorber == fallen, "The letters go to him")
	var option: Dictionary = b.absorb_options[0]
	b.submit_absorb_choice(0)
	await _frames(10)
	var learned := String(option.kind) == "skill"
	check(foe.absorbed and (fallen.skills.size() == 1 if learned else fallen.stats.sp_value() > sum), "He gains it (%s)" % str(option.label))
	check(SurvivalAllies.stats_dict(anpu.stats) == hero_stats and anpu.skills == hero_skills, "Anpu gains nothing")
	var run_gains: Dictionary = (SurvivalState.data().gains as Dictionary).duplicate()
	check(run_gains.values().all(func(v: Variant) -> bool: return int(v) == 0), "Run gains untouched")
	# desfaz o HP inflado só para o teste antes de gravar o fim da luta
	var bonus_hp := fallen.stats.max_hp - 500
	fallen.stats.max_hp = ally_hp + bonus_hp
	fallen.current_hp = mini(fallen.current_hp, fallen.stats.max_hp)
	anpu.stats.max_hp = hero_hp
	anpu.current_hp = mini(anpu.current_hp, hero_hp)
	var fight_sp := fallen.stats.sp_value()
	await _win(b)
	var m := SurvivalState.find_member("f1")
	check(SurvivalState.member_stats(m).sp_value() == fight_sp, "His sheet keeps the gain (%d/%d)" % [SurvivalState.member_stats(m).sp_value(), fight_sp])
	check((m.skills as Array).size() == fallen.skills.size(), "His skills are saved")
	SurvivalState.save_to_file()
	check(SurvivalState.load_from_file(), "Save after the ally absorbs")
	b.queue_free()
	await process_frame
	# habilidade aprendida fica na ficha dele
	ally = SurvivalAllies.fallen_member("f1")
	b = _battle({"party": [ally]})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Skill save test")
	fallen = b.hud.players[1]
	fallen.skills.append(&"lunge")
	await _win(b)
	check(SurvivalState.find_member("f1").skills == ["lunge"] and not (SurvivalState.data().skills as Array).has("lunge"),
			"A learned skill is his, not Anpu's")
	b.queue_free()
	await process_frame
	# AUTO nunca absorve
	ally = SurvivalAllies.fallen_member("f1")
	ally.stats.agi = 90
	ally["auto"] = true
	b = _battle({"party": [ally]})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan" or b.state.is_over()), "AUTO fight")
	fallen = b.hud.players[1]
	for f: BattleUnit in b.hud.opponents:
		f.current_sp = 0
	var picks := {}
	for _i in 200:
		picks[b.temperament_pick(fallen, 2)] = true
	check(picks.keys() == [&""], "AUTO only attacks while he knows no skill (%s)" % str(picks.keys()))
	for f: BattleUnit in b.hud.opponents:
		check(not f.absorbed and not f.absorb_attempted, "No ABSORB in AUTO")
	b.queue_free()
	await process_frame


func _anpu_world() -> void:
	var seed := _seed_with_partner()
	check(seed >= 0, "Seed with the partner on stratum 1")
	SurvivalState.reset(true, "anpu")
	SurvivalState.patch({"seed": seed, "hero_souls": [_soul()], "fallen_hp": 12, "fallen_en": 4})
	var w := await _world()
	check(w.notice_text == SurvivalAllies.FALLEN_NOTICE, "Fallen notice (%s)" % w.notice_text)
	var found: Array = w.npcs.filter(func(n: Dictionary) -> bool: return String(n.role) in ["fallen", "anubis"])
	check(found.size() == 1 and String(found[0].role) == "fallen" and String(found[0].picture) == SurvivalData.FALLEN_PICTURE, "Only the Fallen waits on the map")
	var npc: Dictionary = found[0]
	check(w.recruit_text(npc) == "FALLEN waits here. He will walk with you." and w.recruit_options(npc)[0].label == "TAKE FALLEN", "Recruit texts")
	var art: Texture2D = w._companion_texture(npc)
	check(art != null and art.get_size() == Vector2(94, 160), "His whole figure, no background")
	# D-195: cada figura do mapa usa o recorte dela mesma, nunca o de outra
	var cut := 0
	for other: Dictionary in w.npcs:
		var sprite: Sprite3D = w.npc_sprites.get(w._npc_key(other))
		if sprite == null or not w._is_cut_out(other):
			continue
		cut += 1
		var own := Rect2(sprite.texture.get_image().get_used_rect())
		check(sprite.region_rect == own, "%s whole on the map (%s of %s)" % [other.name, str(sprite.region_rect), str(own)])
	check(cut >= 1 and w.npc_sprites[w._npc_key(npc)].region_rect == Rect2(0, 0, 94, 160), "The Fallen sprite is 94x160")
	check(w.party[0].display_name == "ANPU" and w.party[0].stats.sp_value() == 150, "Status window shows ANPU")
	check(w.keeper_pages()[0] == "Welcome. This is the SANCTUARY: no demon can enter it. Rest here whenever you need.", "Keeper greeting")
	check(w.keeper_pages()[3] == "In battle, DUAT takes weakened souls: consume them to grow or raise them to fight." and w.keeper_pages().size() == w.KEEPER_INTRO.size(), "DUAT page")
	check(w.relic_wearers()[0].name == "ANPU", "Relic panel")
	var rows: Array = w.menu_rows()
	check(rows[0].name == "ANPU" and rows[1].type == "duat" and rows[1].uid == SurvivalState.HERO_UID, "Menu: ANPU and his DUAT")
	w.toggle_menu()
	w.menu_index = 0
	w.confirm_menu()
	# AI / INSPECT: o protagonista não tem IA, então Z abre direto o INSPECT dele.
	check(w.menu_sub == "inspect" and w.inspect_uid.is_empty(), "Always manual: the hero row opens INSPECT directly")
	w.back_menu_sub()
	check(w.menu_sub == "", "X leaves INSPECT back to the list")
	w.menu_index = 1
	w.confirm_menu()
	check(w.map_duat.view == "souls", "Soul list")
	check(w.map_duat._card() == Rect2(w._status_rect(0).position / 1.5, w._status_rect(0).size / 1.5), "Animation over Anpu's window")
	var sp := SurvivalState.fallen_stats().sp_value()
	w.confirm_menu()
	for _i in 600:
		if w.map_duat.view == "reward":
			break
		await process_frame
	var s := SurvivalState.data()
	check(w.map_duat.view == "reward" and int(s.fallen_hp) == 27 and int(s.fallen_en) == 14 and (s.hero_souls as Array).is_empty(), "HETEM SEK heals the protagonist (%d/%d)" % [s.fallen_hp, s.fallen_en])
	w.confirm_menu()
	await process_frame
	check(SurvivalState.fallen_stats().sp_value() > sp and w.menu_feedback.begins_with("ANPU gained "), "Reward saved")
	w.toggle_menu()
	# evento de atributo e oracle: valem para o Anpu
	var mak := SurvivalState.fallen_stats().mak
	w._trade("mak", "atk")
	check(SurvivalState.fallen_stats().mak == mak + 1, "Map events change Anpu")
	SurvivalState.learn_skill(&"lunge")
	check((SurvivalState.data().skills as Array).has("lunge") and (SurvivalState.data().skills as Array).has("ak"), "Oracle teaches Anpu")
	# recrutar
	w.active_event = npc
	w.event_open = true
	w.event_index = 0
	w.confirm_event()
	check(SurvivalState.party().size() == 1 and String(SurvivalState.party()[0].kind) == "fallen" and w.event_feedback.begins_with("FALLEN joins"), "TAKE FALLEN")
	check(w.party.size() == 2 and w.party[1].display_name == "FALLEN" and w.npcs.all(func(n: Dictionary) -> bool: return String(n.role) != "fallen"), "He walks with Anpu and leaves the map")
	check(w.menu_rows().filter(func(r: Dictionary) -> bool: return r.type == "duat").size() == 1, "One DUAT row")
	w.queue_free()
	await process_frame
	w = await _world()
	check(w.npcs.all(func(n: Dictionary) -> bool: return String(n.role) != "fallen"), "He does not come back")
	w.queue_free()
	await process_frame


func _duel_restore() -> void:
	var b := _battle({"hero_souls": [_soul()], "encounter_id": "pixie", "encounter_instance": "pixie",
			"duel": {"encounter": "s1_r0", "candidate": "pixie", "stats": SurvivalAllies.stats_like_battle("pixie", 150),
				"snapshot": {"fallen_hp": 36, "fallen_en": 24, "party": [], "continues": 3,
					"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 0}, "hero_souls": [_soul()]}}})
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Test fight")
	SurvivalState.patch({"hero_souls": [], "gains": {"max_hp": 0, "max_en": 0, "atk": 5, "mak": 0, "defense": 0, "mef": 0, "agi": 0}})
	b._finish_duel(false)
	check((SurvivalState.data().hero_souls as Array).size() == 1 and int(SurvivalState.data().gains.atk) == 0, "The test fight restores souls and gains")
	b.queue_free()
	await process_frame


func _fallen_run_unchanged() -> void:
	var seed := _seed_with_partner()
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": seed})
	var w := await _world()
	check(w.notice_text == SurvivalAllies.ANUBIS_NOTICE, "Anpu notice in the Fallen run")
	var found: Array = w.npcs.filter(func(n: Dictionary) -> bool: return String(n.role) in ["fallen", "anubis"])
	check(found.size() == 1 and String(found[0].role) == "anubis", "Only Anpu waits")
	check(w.keeper_pages() == Array(w.KEEPER_INTRO, TYPE_STRING, &"", null), "Keeper pages unchanged")
	check(w.menu_rows()[0].name == "FALLEN" and w.menu_rows()[1].type != "duat", "No DUAT row")
	w.queue_free()
	await process_frame
	var b := _battle({"party": [SurvivalAllies.anubis_member("a1")], "bead": 1}, "fallen")
	check(await _drive(b, func() -> bool: return b.hud.mode == "plan"), "Fallen battle")
	check(b._fallen.can_absorb and b._fallen.pays_item_sp and b._fallen.display_name == "FALLEN" and b._fallen.max_es() == 0, "Fallen as before")
	var anpu: BattleUnit = b.hud.players[1]
	check(not anpu.can_absorb and not anpu.pays_item_sp, "Anpu ally as before")
	b.queue_free()
	await process_frame
