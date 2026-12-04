extends SceneTree
## Criador 2026-12-04: INSPECT mostra o custo e o efeito em linhas curtas (mesmo texto, só reorganizado) e o VFX
## real da skill ao vivo. Prova: (1) o layout não perde nem inventa texto em NENHUMA skill/reza do jogo;
## (2) toda skill com VFX próprio roda no palco do preview sem erro e sem cair em "sem VFX";
## (3) o palco nunca mexe na escala da janela nem grava progresso.
const LAYOUT := preload("res://scripts/core/skill_info_layout.gd")
const SkillPreview := preload("res://scripts/ui/skill_preview.gd")
const GameSpeed := preload("res://scripts/core/game_speed.gd")
const SPELL_TYPES := preload("res://scripts/core/spell_codex_types.gd")
const SANDBOX := preload("res://tests/progress_sandbox.gd")

var checks := 0
var failed := false


func _initialize() -> void:
	SANDBOX.begin()
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", msg)
	else:
		checks += 1


func _letters(s: String) -> String:
	var out := ""
	for ch in s:
		if ch != " " and ch != "\t" and ch != "\n" and ch != "." and ch != ";" and ch != ":":
			out += ch.to_lower()
	return out


func _layout_all() -> void:
	var texts: Array = []
	for id in SkillBook.DEFS:
		texts.append([SkillBook.display_name(id), String(SkillBook.def(id).get("info", ""))])
	for id in PrayerBook.SPELLS:
		texts.append([PrayerBook.spell_name(id), String(PrayerBook.spell(id).get("info", ""))])
	_check(texts.size() == SkillBook.DEFS.size() + PrayerBook.SPELLS.size(), "the whole catalog is covered (%d texts)" % texts.size())
	var longest := 0
	for pair in texts:
		var name: String = pair[0]
		var info: String = pair[1]
		var lay: Dictionary = LAYOUT.split(info, name)
		var lines: Array = lay.lines
		_check(not lines.is_empty(), "%s has at least one effect line" % name)
		# Nenhum caractere some nem aparece: cost + linhas == texto original sem o nome e sem pontuação de corte.
		var original := _letters(info)
		var nm := _letters(name)
		var rebuilt := _letters(String(lay.cost) + " " + " ".join(lines))
		_check(original == nm + rebuilt or original == rebuilt, "%s: layout keeps every character (name prefix aside)" % name)
		_check(not String(lay.cost).begins_with(name), "%s: the cost line does not repeat the name" % name)
		for ln in lines:
			_check(not String(ln).is_empty() and not String(ln).ends_with(".") and not String(ln).ends_with(";"), "%s: clean line '%s'" % [name, ln])
			longest = maxi(longest, String(ln).length())
	print("  longest effect line: %d chars" % longest)
	var ex: Dictionary = LAYOUT.split("Shesasa 4 ACT / 19 EN (MAGI, 3T, 1/1): undodgeable 30 MAGI (+MAK); binds foes (no ATTACK/PHYS/COUNTER/dodge/FLEE) and deals 10 MAGI per global action until round end.", "Shesasa")
	_check(ex.cost == "4 ACT / 19 EN (MAGI, 3T, 1/1)" and ex.lines.size() == 2 and ex.lines[0] == "Undodgeable 30 MAGI (+MAK)", "the Shesasa example splits into cost + 2 lines")
	var ex2: Dictionary = LAYOUT.split("Refuah: heals one ally 20 HP, +10 per extra PP.", "Refuah")
	_check(ex2.cost == "" and ex2.lines == ["Heals one ally 20 HP, +10 per extra PP"], "a text without cost keeps only the effect")


func _codex_checks() -> void:
	SurvivalState.reset(true)
	SurvivalState.patch({"seed": 5, "skills": ["lunge", "mazz_bite"], "party": []})
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	w.enemies_enabled = false
	root.add_child(w)
	w.set_process(false)
	for _i in 4:
		await process_frame
	w.toggle_menu()
	w.menu_tab = 2
	_check(w.codex_mode == "demons", "the CODEX tab opens on DEMONS")
	w.confirm_menu()
	_check(w.codex_mode == "spells" and w.codex_index == 0, "Z in CODEX switches to SPELLS and rewinds the cursor")
	var entries: Array = w.spell_codex_entries()
	_check(entries.size() == SkillBook.DEFS.size() + PrayerBook.SPELLS.size(), "the spell codex lists the whole catalog (%d)" % entries.size())
	var by_id := {}
	for e in entries:
		by_id[String(e.id)] = e
	_check(bool(by_id["lunge"].known) and by_id["lunge"].name == "LUNGE", "a skill the hero knows is SEEN")
	_check(bool(by_id["mazz_bite"].known), "the other known skill is SEEN too")
	var hidden := 0
	for e in entries:
		if not bool(e.known):
			hidden += 1
			_check(e.name == "???" and String(e.text).is_empty(), "an unseen spell leaks no name or text")
	_check(hidden > 0 and hidden < entries.size(), "some spells are still unseen (%d)" % hidden)
	# Origem (abas) e função (filtro): toda magia tem as duas, e as três abas juntas cobrem o catálogo inteiro.
	for e in entries:
		_check(SPELL_TYPES.ORIGINS.has(e.origin) and SPELL_TYPES.FUNCTIONS.has(e.function), "%s has an origin and a function (%s/%s)" % [e.id, e.origin, e.function])
	_check(w.spell_origin == &"prayer" and w.spell_function == &"all", "the spell codex opens on REZAS / ALL")
	var total := 0
	for o in SPELL_TYPES.ORIGINS:
		w.spell_origin = o
		var in_tab: Array = w.spell_codex_view()
		total += in_tab.size()
		var by_fn := 0
		for f in SPELL_TYPES.FUNCTIONS:
			w.spell_function = f
			var filtered: Array = w.spell_codex_view()
			by_fn += filtered.size()
			for e in filtered:
				_check(e.origin == o and e.function == f, "the filter shows only %s/%s (%s)" % [o, f, e.id])
		w.spell_function = &"all"
		_check(by_fn == in_tab.size(), "the 3 functions split the %s tab with nothing left over" % o)
	_check(total == entries.size(), "the 3 origin tabs cover the whole catalog (%d)" % total)
	for id in PrayerBook.SPELLS:
		_check(SPELL_TYPES.origin_of(id) == &"prayer", "%s is a prayer" % id)
	for id in SkillBook.DEFS:
		_check(SPELL_TYPES.origin_of(id) == (&"animal" if bool(SkillBook.def(id).get("egyptian", false)) else &"mazik"), "%s origin follows the egyptian flag" % id)
	w.spell_origin = &"prayer"
	w.cycle_spell_origin(1)
	_check(w.spell_origin == &"animal" and w.codex_index == 0, "Tab goes to the ANIMAL tab")
	w.cycle_spell_origin(1)
	w.cycle_spell_origin(1)
	_check(w.spell_origin == &"prayer", "the origin tabs wrap")
	w.cycle_spell_function()
	_check(w.spell_function == &"attack", "F cycles the function filter")
	for _k in 3:
		w.cycle_spell_function()
	_check(w.spell_function == &"all", "the function filter wraps back to ALL")
	w.move_menu(1)
	_check(w.codex_index == 1, "Down moves the spell cursor")
	w.move_menu(-1)
	w.move_menu(-1)
	_check(w.codex_index == w.spell_codex_view().size() - 1, "the spell cursor wraps over the visible tab")
	w.confirm_menu()
	_check(w.codex_mode == "demons", "Z again returns to DEMONS")
	w.toggle_menu()
	w.queue_free()
	await process_frame


func _run() -> void:
	_layout_all()
	await _codex_checks()
	var window_scale_before := root.content_scale_size
	var p := SkillPreview.new()
	p.is_wanted = func() -> bool: return true
	root.add_child(p)
	for _i in 10:
		await process_frame
	_check(root.content_scale_size == window_scale_before, "the preview stage leaves the window content scale alone")
	var vfx_ids: Array[StringName] = []
	for id in SkillBook.DEFS:
		if SkillPreview.has_vfx(id):
			vfx_ids.append(id)
	for id in PrayerBook.SPELLS:
		_check(SkillPreview.has_vfx(id), "prayer %s has a preview" % id)
		vfx_ids.append(id)
	_check(vfx_ids.size() >= 30, "the catalog has skills with own VFX (%d)" % vfx_ids.size())
	var silent: Array[String] = []
	for id in vfx_ids:
		p.show_skill(id)
		for _f in 8:
			await process_frame
		if not p.playing:
			silent.append(String(id))
	_check(silent.is_empty(), "every skill with own VFX plays in the preview (silent: %s)" % str(silent))
	# Egípcia que o preview considera ligada ao combate nunca cai no visual do Seger.
	for id in SkillBook.DEFS:
		if bool(SkillBook.def(id).get("egyptian", false)):
			_check(SkillPreview.has_vfx(id), "egyptian %s is wired to its own VFX" % id)
	p.show_skill(&"lunge")
	_check(not p.playing, "a skill without own VFX shows no stage")
	_check(not ProgressStore.load_gains().has("x") and ProgressStore.load_pp() == 0, "the preview never wrote progress")
	_check(is_equal_approx(Engine.time_scale, GameSpeed.base()) or Engine.time_scale == 1.0, "the preview never touched the game speed")
	SANDBOX.end()
	print("verify_skill_info_preview: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)
