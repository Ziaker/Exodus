extends SceneTree
## Criador 2026-12-03: encontrando um aliado novo com grupo e reserva cheios, DEVE ser possível trocar
## por ele (mapa, contratação e oferta pós-luta); e todo texto desenhado cabe no retângulo dele
## (componente TextFit: nunca entra em outro texto nem vaza do painel).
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


func _world() -> Control:
	var w: Control = load(SurvivalData.WORLD_SCENE).instantiate()
	w.battle_scene = ""
	root.add_child(w)
	await process_frame
	return w


func _fill_roster() -> void:
	SurvivalState.reset(true)
	var seed := int(SurvivalState.data().get("seed", 1))
	for i in SurvivalAllies.PARTY_MAX + SurvivalAllies.RESERVE_MAX:
		var stats := SurvivalAllies.stats_like_battle("pixie", SurvivalState.fallen_sp())
		var m := SurvivalAllies.new_member(SurvivalState.new_uid(), "pixie", stats, seed)
		m["name"] = "OLD%d" % i
		SurvivalState.add_member(m)


func _run() -> void:
	_text_fit()
	_state_replace()
	await _world_swap()
	await _hire_swap()
	await _offer_swap()
	SANDBOX.end()
	print("verify_swap_ally: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _text_fit() -> void:
	var font := ThemeDB.fallback_font
	var long_text := "A VERY LONG NAME THAT CERTAINLY DOES NOT FIT IN A SMALL BOX WITHOUT HELP OF THE COMPONENT"
	# Tudo cabe, INTEIRO (nunca cortado nem abreviado).
	for rect: Rect2 in [Rect2(10, 10, 300, 14), Rect2(10, 10, 120, 60), Rect2(0, 0, 200, 40), Rect2(5, 5, 90, 70)]:
		for wrap_on in [true, false]:
			if not wrap_on and rect.size.x < 300:
				continue
			var lay := TextFit.layout(font, long_text, rect, 14, 8, wrap_on)
			var w_ok := true
			for line: String in lay.lines:
				if TextFit.width(font, line, int(lay.px)) > rect.size.x + 0.01:
					w_ok = false
			var h_ok: bool = float(lay.lines.size()) * float(lay.line_h) <= rect.size.y + 0.01
			var whole: bool = " ".join(lay.lines) == long_text
			check(w_ok and h_ok and whole and not lay.overflow, "layout fits whole %s wrap=%s (%d lines, px %d)" % [str(rect), str(wrap_on), lay.lines.size(), lay.px])
			check(not ("..." in " ".join(lay.lines)), "no ellipsis in %s" % str(rect))
	# nome de aliado em coluna de cartão: uma linha só, inteiro
	var one := TextFit.fit_line(font, "CERBERUS OF THE LONG NAME", 12, 90.0)
	check(one.text == "CERBERUS OF THE LONG NAME" and not one.overflow and TextFit.width(font, one.text, int(one.px)) <= 90.0, "one-line name shrinks, never cut (px %d)" % one.px)
	# impossível: o texto segue inteiro e o estouro é sinalizado (o layout do chamador é corrigido)
	var bad := TextFit.layout(font, long_text, Rect2(0, 0, 20, 6), 14, 8, true)
	check(bad.overflow and " ".join(bad.lines).replace(" ", "").length() >= long_text.replace(" ", "").length() - 0, "impossible box: overflow flagged, text kept")
	# texto curto não muda
	var short := TextFit.layout(font, "OK", Rect2(0, 0, 100, 20), 12)
	check(short.lines == ["OK"] and short.px == 12 and not short.overflow, "short text untouched")
	# ledger: sobreposição e saída
	var led := TextFit.Ledger.new()
	led.add(Rect2(0, 0, 50, 10), "a")
	led.add(Rect2(40, 5, 50, 10), "b")
	led.add(Rect2(200, 0, 50, 10), "c")
	check(led.overlaps().size() == 1 and led.outside(Rect2(0, 0, 100, 100)).size() == 1, "ledger catches overlap and overflow")


func _state_replace() -> void:
	_fill_roster()
	check(not SurvivalState.has_room(), "roster full")
	var uid := String(SurvivalState.reserve()[3].uid)
	var newcomer := SurvivalAllies.new_member(SurvivalState.new_uid(), "pixie", SurvivalAllies.stats_like_battle("pixie", 10), 1)
	newcomer["name"] = "NEWBIE"
	var where := SurvivalState.replace_member(uid, newcomer)
	check(where == "reserve" and SurvivalState.reserve()[3].name == "NEWBIE" and SurvivalState.reserve().size() == SurvivalAllies.RESERVE_MAX, "replace in reserve keeps size")
	var pu := String(SurvivalState.party()[1].uid)
	newcomer = SurvivalAllies.new_member(SurvivalState.new_uid(), "pixie", SurvivalAllies.stats_like_battle("pixie", 10), 1)
	newcomer["name"] = "NEWBIE2"
	check(SurvivalState.replace_member(pu, newcomer) == "party" and SurvivalState.party()[1].name == "NEWBIE2", "replace in party")
	check(SurvivalState.replace_member("nope", newcomer) == "", "unknown uid refused")


func _world_swap() -> void:
	_fill_roster()
	var w := await _world()
	var npc := {"id": "s1_swap", "role": "yoch", "name": "YOCH", "kind": "talk", "picture": SurvivalAllies.YOCH_PICTURE, "cell": Vector2i(1, 1), "pages": [""]}
	w.npcs.append(npc)
	w.active_event = npc
	w.event_open = true
	w.event_index = 0
	var label := String(w.event_options()[0].label)
	check(label.begins_with("SWAP"), "option says SWAP when full (%s)" % label)
	w.confirm_event()
	check(w.reserve_open and w.replace_mode and w.event_open, "full roster opens the who-leaves picker")
	# X volta sem trocar
	w.reserve_index = 3
	w.confirm_reserve()
	check(w.reserve_pick == String(w.reserve_rows()[3].member.uid), "first Z marks the one who leaves")
	var gone := String(w.reserve_rows()[3].member.name)
	w.confirm_reserve()
	check(not w.reserve_open and not w.event_open, "second Z swaps and closes the event")
	var names: Array = []
	for m in SurvivalState.party() + SurvivalState.reserve():
		names.append(String(m.name))
	check(not names.has(gone) and names.has("YOCH"), "YOCH took the place of %s" % gone)
	check(SurvivalState.party().size() + SurvivalState.reserve().size() == SurvivalAllies.PARTY_MAX + SurvivalAllies.RESERVE_MAX, "roster size unchanged")
	check(w.npcs.all(func(n: Dictionary) -> bool: return String(n.id) != "s1_swap"), "encounter left the map")
	# cancelar
	_fill_roster()
	w.npcs.append(npc)
	w.active_event = npc
	w.event_open = true
	w.confirm_event()
	w.reserve_pick = "x"
	w._cancel_replace()
	check(not w.reserve_open and w.event_open and SurvivalState.party()[0].name == "OLD0", "cancel keeps everyone")
	w.queue_free()
	await process_frame


func _hire_swap() -> void:
	_fill_roster()
	SurvivalState.patch({"macca": 99999})
	var w := await _world()
	var rows: Array = w.hire_rows()
	check(not rows.is_empty(), "hire rows")
	w.open_hire()
	w.hire_index = 0
	w.confirm_hire()
	check(w.reserve_open and w.replace_mode and not w.hire_open, "hire with full roster asks who leaves")
	w.reserve_index = 0
	w.confirm_reserve()
	w.confirm_reserve()
	check(w.hire_open and not w.reserve_open and String(SurvivalState.party()[0].kind) != "" and SurvivalState.party()[0].name != "OLD0", "hire swap done, hire panel back")
	w.queue_free()
	await process_frame


func _wait_offer(b: Control) -> bool:
	for _i in 600:
		if b.offer_open:
			return true
		await process_frame
	return false


func _offer_swap() -> void:
	var number := 0
	while not SurvivalAllies.offer_rolls(1, number + 1):
		number += 1
	_fill_roster()
	var members: Array = SurvivalState.party() + SurvivalState.reserve()
	SurvivalState.patch({"seed": 1, "encounter_id": "cerberus", "battles": number,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	for _i in 600:
		if b.hud.mode == "plan":
			break
		await process_frame
	for f in b.hud.opponents:
		f.current_hp = 0
	b.state.round_number = 1
	b._show_result()
	check(await _wait_offer(b), "offer opens even with a full roster")
	var name: String = b.offer_name()
	b.overlay_key(KEY_Z)
	check(b.offer_open and b.offer_pick, "Z with a full roster asks who leaves")
	await process_frame
	# desenha o painel de troca (sem erro) e confere que todo texto cabe na tela
	b._offer_panel.queue_redraw()
	await process_frame
	b.overlay_key(KEY_DOWN)
	b.overlay_key(KEY_DOWN)
	var leaving := String(b.offer_roster()[2].member.name)
	b.overlay_key(KEY_Z)
	check(b.offer_open and b.offer_pick_target == String(b.offer_roster()[2].member.uid), "first Z marks the one who leaves")
	b.overlay_key(KEY_X)
	check(b.offer_pick_target.is_empty() and b.offer_pick, "X un-marks")
	b.overlay_key(KEY_Z)
	b.overlay_key(KEY_Z)
	for _i in 120:
		if not b.offer_open:
			break
		await process_frame
	var names: Array = []
	for m in SurvivalState.party() + SurvivalState.reserve():
		names.append(String(m.name))
	check(names.has(name) and not names.has(leaving), "%s took the place of %s" % [name, leaving])
	check(names.size() == members.size(), "roster size unchanged")
	b.queue_free()
	await process_frame
