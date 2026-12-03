extends SceneTree
## Menu C, aba 1: Z num aliado abre o submenu AI / INSPECT. AI cicla o perfil; INSPECT lista o que cada
## skill/reza faz (texto completo). O Fallen abre INSPECT direto. X volta um nível.

var checks := 0
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _world(party: Array) -> Control:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 5, "skills": ["lunge", "energy_eat"], "party": party})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.show_notice("")
	return w


func _run() -> void:
	var pix := SurvivalAllies.new_member("ai_p", "pixie", SurvivalAllies.stats_like_battle("pixie", 73), 5)
	var w: Control = await _world([SurvivalAllies.yoch_member("ai_y"), pix])
	w.toggle_menu()
	_check(w.menu_sub == "", "the menu opens on the list")

	# Fallen: INSPECT direto, com as skills dele e o texto de cada uma.
	w.menu_index = 0
	w.confirm_menu()
	_check(w.menu_sub == "inspect" and w.inspect_uid.is_empty(), "the hero row opens INSPECT directly")
	var hero_entries: Array = w.inspect_entries("")
	_check(hero_entries.size() == 2, "the hero lists his 2 skills (%d)" % hero_entries.size())
	for e: Dictionary in hero_entries:
		_check(String(e.text).length() > 10, "%s has a description" % e.name)
	w.move_menu(1)
	_check(w.inspect_index == 1, "Down moves the skill cursor")
	w.move_menu(1)
	_check(w.inspect_index == 0, "the skill cursor wraps")
	w.back_menu_sub()
	_check(w.menu_sub == "", "X leaves the hero INSPECT to the list")

	# Aliado: escolha AI / INSPECT.
	w.menu_index = 1
	w.confirm_menu()
	_check(w.menu_sub == "choice" and w.menu_sub_index == 0 and w.inspect_uid == "ai_y", "Z on an ally opens AI / INSPECT")
	var before := AllyAI.profile_of(SurvivalState.find_member("ai_y"))
	w.confirm_menu()
	var after := AllyAI.profile_of(SurvivalState.find_member("ai_y"))
	_check(before != after and w.menu_sub == "choice", "AI cycles the profile and stays in the submenu")
	w.move_menu(1)
	_check(w.menu_sub_index == 1, "Down selects INSPECT")
	w.confirm_menu()
	_check(w.menu_sub == "inspect", "Z on INSPECT opens the skill list")
	var yoch_entries: Array = w.inspect_entries("ai_y")
	var spells: Array = SurvivalState.find_member("ai_y").get("spells", [])
	_check(yoch_entries.size() >= spells.size() and not yoch_entries.is_empty(), "Yoch lists his prayers (%d)" % yoch_entries.size())
	for e: Dictionary in yoch_entries:
		_check(String(e.text).length() > 10, "prayer %s has a description" % e.name)
	w.confirm_menu()
	_check(w.menu_sub == "inspect", "Z inside INSPECT does nothing")
	w.back_menu_sub()
	_check(w.menu_sub == "choice", "X goes back to AI / INSPECT")
	w.back_menu_sub()
	_check(w.menu_sub == "", "X goes back to the list")

	# Demônio recrutado: todas as skills do kit têm texto.
	w.menu_index = 2
	w.confirm_menu()
	var uid: String = w.inspect_uid
	var entries: Array = w.inspect_entries(uid)
	_check(entries.size() >= 2, "the recruited demon lists its kit (%d)" % entries.size())
	for e: Dictionary in entries:
		_check(String(e.text).length() > 10, "%s has a description" % e.name)
	w.toggle_menu()
	_check(w.menu_sub == "" and not w.menu_open, "closing the menu resets the submenu")

	# Todas as skills do jogo têm texto (INSPECT nunca mostra vazio).
	var empty: Array[String] = []
	for id in SkillBook.DEFS:
		if String(SkillBook.def(id).get("info", "")).length() < 10:
			empty.append(String(id))
	_check(empty.is_empty(), "every skill has an info text (missing: %s)" % str(empty))
	var empty_spells: Array[String] = []
	for id in PrayerBook.SPELLS:
		if String(PrayerBook.spell(id).get("info", "")).length() < 10:
			empty_spells.append(String(id))
	_check(empty_spells.is_empty(), "every prayer has an info text (missing: %s)" % str(empty_spells))
	print("AI INSPECT CHECKS PASSED: %d FAILED: %d" % [checks, 1 if failed else 0])
	quit(1 if failed else 0)
