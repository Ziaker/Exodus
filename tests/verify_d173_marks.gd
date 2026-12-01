extends SceneTree
## D-210/D-211 (criador 2026-11-30): nada de marca solta ou empilhada; a marca entra quando a animação
## chega a ela. Nos cartões, uma fileira que não cobre as almas. Nos inimigos, positivas numa coluna à
## direita, negativas à esquerda, o indicador de SP sempre à direita, sem nada um em cima do outro; embaixo
## só a água do SLOW e o valor do ES, acima do Battle Log.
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


func _all_marks(u: BattleUnit) -> void:
	SkillFx.apply_status(u, &"silence", 1)
	SkillFx.apply_status(u, &"slow", 1)
	u.slow_ends_round = true
	u.venom_stacks = 3
	SkillFx.apply_status(u, &"mekhat", 1)


func _ids(u: BattleUnit) -> Array:
	return StatusIcons.of(u).map(func(i: Dictionary) -> String: return String(i.id))


func _run() -> void:
	_catalog()
	await _battle_rules()
	await _all_figures()
	SurvivalState.clear()
	print("VERIFY_D173_MARKS: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _catalog() -> void:
	var u := BattleUnit.new(&"u", "U", UnitStats.new(), true)
	_all_marks(u)
	u.weaken_mef_penalty = 4
	var ids := _ids(u)
	check(ids == ["weaken_mef", "slow_water", "silence", "venom", "mekhat"], "order in the row (%s)" % str(ids))
	var by := {}
	for i in StatusIcons.of(u):
		by[i.id] = i
	check(StatusIcons.text_for(by.venom, StatusIcons.Density.FULL) == "VENOM×3" and StatusIcons.text_for(by.venom, StatusIcons.Density.SHORT) == "VNM×3", "VENOM labels")
	check(StatusIcons.text_for(by.silence, StatusIcons.Density.FULL) == "SILENCE" and StatusIcons.text_for(by.silence, StatusIcons.Density.SHORT) == "SIL", "SILENCE labels")
	check(StatusIcons.text_for(by.mekhat, StatusIcons.Density.FULL) == "MEKHAT" and by.mekhat.kind == StatusIcons.Kind.BUFF, "MEKHAT label")
	check(by.slow_water.full == "SLOW", "the water SLOW keeps its name")
	u.slow_ends_round = false
	check(_ids(u).has("slow") and not _ids(u).has("slow_water"), "another SLOW keeps the hourglass")


func _drive(b: Control, ready: Callable, limit := 1800) -> bool:
	for _i in limit:
		if ready.call():
			return true
		match String(b.hud.mode):
			"react": b.handle_back()
			"continue", "announce", "turn": b.proceed()
		await process_frame
	return false


func _battle_rules() -> void:
	SurvivalState.reset(true, "anpu")
	var souls: Array = []
	for i in 4:
		var s := UnitStats.new()
		s.max_hp = 30
		var u := BattleUnit.new(&"s", "Soul", s, false)
		u.kind = &"pixie"
		u.sprite_path = String(SurvivalData.demon_by_id("pixie").picture)
		souls.append(SurvivalDuat.soul_of(u))
	var warden := SurvivalStrata.warden_of(1)
	SurvivalState.patch({"seed": 7, "encounter_id": warden, "encounter_instance": warden, "hero_souls": souls,
			"party": [SurvivalAllies.yoch_member("y"), SurvivalAllies.fallen_member("f")],
			"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 150}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	check(await _drive(b, func() -> bool: return b.hud != null and b.hud.mode == "plan"), "Battle")
	var hud: Control = b.hud
	var fx: Node2D = b.egyptian_fx
	var anpu: BattleUnit = b._fallen
	# a fileira do cartão deixa as almas livres
	check(fx.card_row_reserve(anpu) == 42.0 and fx.card_row_reserve(hud.players[1]) == 0.0, "the souls keep their corner")
	for who in hud.players.size():
		var card: Rect2 = hud.status_rect(who)
		var left: float = card.end.x - 6.0 - (card.size.x - 12.0 - fx.card_row_reserve(hud.players[who]))
		var souls_end: float = fx.slot_pos(card, 3).x + 3.4 if who == 0 else card.position.x
		check(left > souls_end, "card %d: the row starts after the souls (%.1f > %.1f)" % [who, left, souls_end])
	# o valor do ES do inimigo fica abaixo da água dos pés e acima do Battle Log
	var checked := 0
	for i in hud.opponents.size():
		var art: Rect2 = hud.enemy_sprite_rect(i)
		var value_base: float = art.end.y + hud.es_hud.FOE_VALUE_DROP
		checked += 1
		check(value_base - 9.0 >= art.end.y + 14.0, "foe %d: shield value under the water (%.1f)" % [i, value_base])
		check(value_base + 2.0 <= hud.BATTLE_LOG_RECT.position.y, "foe %d: shield value above the log (%.1f)" % [i, value_base])
	check(checked >= 2, "several foes measured")
	# MEKHAT e AK: a etiqueta espera a animação
	var foe: BattleUnit = hud.opponents[1]
	SkillFx.apply_status(foe, &"mekhat", 1)
	fx.play_mekhat(foe, {"weak": [&"defense", &"mef"], "top": 20, "add": {&"defense": 4, &"mef": 4}})
	fx.advance(1.3)
	check(fx.mark_pending(foe, "mekhat") and not fx.mark_pending(foe, "venom"), "MEKHAT badge waits")
	fx.advance(1.3)
	check(not fx.mark_pending(foe, "mekhat"), "MEKHAT badge enters")
	fx.clear_all()
	foe.venom_stacks = 3
	SkillFx.apply_status(foe, &"slow", 1)
	foe.slow_ends_round = true
	fx.play_ak(foe)
	fx.advance(2.0)
	check(fx.mark_pending(foe, "venom") and fx.mark_pending(foe, "slow_water"), "AK badges wait")
	check(not fx.mark_pending(foe, "slow"), "an older SLOW is not hidden")
	check(not fx.mark_arriving(foe, "venom") and hud.status_badge_rect(foe, "venom").size == Vector2.ZERO, "no place held before the counter flies")
	# o contador voa: o lugar já está guardado, vazio, sem cobrir as outras
	for who: BattleUnit in [foe, hud.players[2]]:
		if who != foe:
			fx.clear_all()
			who.venom_stacks = 3
			SkillFx.apply_status(who, &"slow", 1)
			who.slow_ends_round = true
			who.weaken_mef_penalty = 3
			fx.play_ak(who)
			fx.advance(2.0)
		fx.advance(0.6)
		check(fx.mark_arriving(who, "venom") and fx.mark_pending(who, "venom"), "the counter is on its way")
		var held: Rect2 = hud.status_badge_rect(who, "venom")
		check(held.size != Vector2.ZERO, "%s: a place is held for VENOM (%s)" % [who.display_name, str(held)])
		fx.advance(0.7)
		check(not fx.mark_pending(who, "venom"), "VENOM arrived")
		var landed: Rect2 = hud.status_badge_rect(who, "venom")
		check(landed.position.is_equal_approx(held.position) and landed.size.is_equal_approx(held.size),
				"%s: the badge appears where the counter flew (%s / %s)" % [who.display_name, str(held), str(landed)])
		fx.clear_all()
	foe.venom_stacks = 3
	fx.play_ak(foe)
	fx.advance(2.0)
	fx.advance(1.2)
	check(not fx.mark_pending(foe, "venom") and not fx.mark_pending(foe, "slow_water"), "AK badges enter")
	check(DuatFX.AK_SETTLED < float(DuatFX.DUR.ak), "the water hands over before the effect ends")
	fx.clear_all()
	# tudo ligado ao mesmo tempo desenha sem erro
	for u: BattleUnit in b.state.units:
		_all_marks(u)
		u.weaken_mef_penalty = 3
		u.apply_sun_mark()
	for _i in 30:
		hud.queue_redraw()
		await process_frame
	check(fx.has_method("draw_card_water") and not fx.has_method("_silence_icon") and not fx.has_method("_mini_scales"), "the loose icons are gone")
	b.queue_free()
	await process_frame


## Todas as marcas que existem, de uma vez.
func _every_mark(u: BattleUnit) -> void:
	_all_marks(u)
	for id: StringName in [&"mark", &"gods_message", &"sleep", &"blind", &"chaki", &"weaken", &"chill", &"snare",
			&"break", &"taunt", &"zohar", &"sturdy"]:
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
	u.next_attack_high_speed = true


func _basic_marks(u: BattleUnit) -> void:
	_all_marks(u)
	u.weaken_mef_penalty = 6
	u.weaken_mak_penalty = 6
	u.atk_stages.append({"round": 1})
	u.def_stages.append(1)
	u.haganah = {"round": 1}
	u.regen_rounds = 2


func _clash(a: Rect2, b: Rect2) -> bool:
	return a.grow(-0.05).intersects(b.grow(-0.05))


## Confere colunas, indicador de SP e "!" de todos os inimigos da tela.
func _check_layout(hud: Control, tag: String) -> void:
	var rows: int = hud.plan_options.size()
	check(rows > 0, "%s: the command window is known" % tag)
	var height: float = ceili(float(rows) / hud.menu_columns()) * hud.COMMAND_ROW + 6.0
	var menu := Rect2(hud.COMMAND_RECT.position.x, hud.COMMAND_RECT.position.y - height, hud.COMMAND_NARROW_WIDTH, height)
	var boxes: Array = []
	var signs: Array[Rect2] = []
	var bangs: Array[Rect2] = []
	var bad: Array[String] = []
	for i in hud.opponents.size():
		var art: Rect2 = hud.enemy_sprite_rect(i)
		var sign_rect: Rect2 = hud.sp_sign_rect(i)
		signs.append(sign_rect)
		if sign_rect.position.x < art.end.x or sign_rect.end.x > hud.SCREEN.x - 1.0:
			bad.append("foe %d: SP not to the right or off screen %s" % [i, str(sign_rect)])
		var bang_w: float = hud._width("!", hud.ALERT_PX)
		var bang_top: float = hud.sp_sign_top(art)
		var bang_end: float = maxf(bang_w + 4.0, art.position.x - 4.0)
		bangs.append(Rect2(bang_end - bang_w, bang_top, bang_w, hud.SIGN_HEIGHT))
		for strip: Rect2 in hud.turn_strip_rects():
			if _clash(bangs[i], strip) or _clash(sign_rect, strip):
				bad.append("foe %d: alert or SP over the turn strip" % i)
		var icons: Array = hud._status_marks(hud.opponents[i])
		var slots: Array = hud._foe_status_slots(i)
		var listed := 0
		for s: Dictionary in slots:
			var r: Rect2 = s.rect
			var positive: bool
			if s.has("more"):
				listed += int(s.more)
				positive = r.get_center().x > art.get_center().x
			else:
				listed += 1
				positive = int(s.icon.kind) == StatusIcons.Kind.BUFF
				if positive != (r.get_center().x > art.get_center().x):
					bad.append("foe %d: %s on the wrong side" % [i, s.icon.id])
			if positive and r.position.x < art.end.x:
				bad.append("foe %d: right column over the figure %s" % [i, str(r)])
			if not positive and r.end.x > art.position.x:
				bad.append("foe %d: left column over the figure %s (art %.1f)" % [i, str(r), art.position.x])
			if r.position.x < 0.0 or r.end.x > hud.SCREEN.x or r.end.y > art.end.y + 2.05 or r.position.y < 52.0:
				bad.append("foe %d: badge out of its area %s" % [i, str(r)])
			if _clash(r, menu):
				bad.append("foe %d: badge under the command window %s" % [i, str(r)])
			boxes.append([i, r])
		# cada coluna é um bloco só, sem buracos
		for side: bool in [false, true]:
			var ys: Array = slots.filter(func(s: Dictionary) -> bool: return ((s.rect as Rect2).get_center().x > art.get_center().x) == side).map(
					func(s: Dictionary) -> float: return (s.rect as Rect2).position.y)
			for n in range(1, ys.size()):
				if not is_equal_approx(ys[n] - ys[n - 1], hud.STATUS_TAG_H + hud.STATUS_ICON_GAP):
					bad.append("foe %d: broken column %s" % [i, str(ys)])
					break
		if listed != icons.size():
			bad.append("foe %d: %d of %d marks accounted for" % [i, listed, icons.size()])
	for n in boxes.size():
		var r: Rect2 = boxes[n][1]
		for m in range(n + 1, boxes.size()):
			if _clash(r, boxes[m][1]):
				bad.append("badges cross: %s x %s" % [str(r), str(boxes[m][1])])
		for k in signs.size():
			if _clash(r, signs[k]):
				bad.append("badge %s of foe %d under the SP of foe %d %s" % [str(r), boxes[n][0], k, str(signs[k])])
	# enquanto o "!" aparece, a coluna esquerda daquele inimigo sai de baixo dele, sem cobrir mais nada
	for i in hud.opponents.size():
		hud.alert_unit = hud.opponents[i]
		hud.announcement_age = 0.4
		for s: Dictionary in hud._foe_status_slots(i):
			var r: Rect2 = s.rect
			if _clash(r, bangs[i]) or _clash(r, menu):
				bad.append("foe %d during the alert: %s" % [i, str(r)])
			for k in signs.size():
				if k != i and _clash(r, signs[k]) and r.get_center().x < hud.enemy_sprite_rect(i).position.x:
					bad.append("foe %d during the alert: %s under the SP of foe %d" % [i, str(r), k])
			for other: Array in boxes:
				if other[0] != i and _clash(r, other[1]):
					bad.append("foe %d during the alert: crosses foe %d" % [i, other[0]])
	hud.alert_unit = null
	for n in signs.size():
		for m in range(n + 1, signs.size()):
			if _clash(signs[n], signs[m]):
				bad.append("two SP signs cross")
	check(bad.is_empty(), "%s: %s" % [tag, "; ".join(bad.slice(0, 6))])


## O Anpu age primeiro: sem isso os guardiões podem derrubá-lo antes da primeira escolha.
const FAST := {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 150}


func _all_figures() -> void:
	var paths: Array[String] = []
	for d: Dictionary in SurvivalData.DEMONS + SurvivalData.human_defs() + SurvivalData.RETIRED_DEMONS:
		if not paths.has(String(d.picture)):
			paths.append(String(d.picture))
	paths.append(SurvivalData.MIMIC_PICTURE)
	paths.append(SurvivalData.FALLEN_PICTURE)
	var warden := SurvivalStrata.warden_of(1)
	SurvivalState.reset(true, "anpu")
	SurvivalState.patch({"seed": 7, "encounter_id": warden, "encounter_instance": warden, "gains": FAST})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	check(await _drive(b, func() -> bool: return b.hud != null and b.hud.mode == "plan"), "Battle")
	var hud: Control = b.hud
	check(hud.opponents.size() == 3, "three columns")
	var wide: Array[String] = []
	for p in paths:
		hud.set_opponent_sprites([p] as Array[String])
		check(not b.grotesque_fx.silhouette_outlines(hud.silhouettes[0]).is_empty(), "%s has a stone outline" % p.get_file())
		if hud.enemy_sprite_rect(0).size.x > 125.0:
			wide.append(p)
	check(wide.size() >= 4, "wide figures found (%d)" % wide.size())
	var groups: Array = []
	# cada figura nas três colunas
	for p in paths:
		groups.append([p, p, p])
	# todas as vizinhanças entre as figuras largas, e largas ao lado das mais altas
	for a in wide:
		for c in wide:
			for e in wide:
				groups.append([a, c, e])
		groups.append([a, paths[0], a])
		groups.append([paths[0], a, paths[0]])
	for marks: String in ["every", "basic"]:
		for u: BattleUnit in hud.opponents:
			for list: Array in [u.atk_stages, u.mak_stages, u.def_stages, u.mef_stages, u.agi_buffs, u.sp_buffs, u.bleeds, u.burns]:
				list.clear()
			if marks == "every":
				_every_mark(u)
			else:
				u.statuses.clear()
				u.trapped_actions = 0
				u.paralyzed_acts = 0
				u.gevurah_bonus = 0.0
				u.next_attack_high_speed = false
				_basic_marks(u)
		for group: Array in groups:
			var typed: Array[String] = []
			typed.assign(group)
			hud.set_opponent_sprites(typed)
			_check_layout(hud, "%s %s" % [marks, ", ".join(typed.map(func(p: String) -> String: return p.get_file().get_basename()))])
		if marks == "basic":
			# o conjunto de uma luta comum cabe inteiro, sem "+N", em qualquer figura e vizinhança
			var cut: Array[String] = []
			for group: Array in groups:
				var typed: Array[String] = []
				typed.assign(group)
				hud.set_opponent_sprites(typed)
				for i in 3:
					if hud._foe_status_slots(i).any(func(s: Dictionary) -> bool: return s.has("more")):
						cut.append("%s col %d" % [typed[i].get_file(), i])
			check(cut.is_empty(), "a normal set fits everywhere: %s" % ", ".join(cut.slice(0, 8)))
	# o desenho com tudo ligado roda sem erro
	for _i in 10:
		hud.queue_redraw()
		await process_frame
	b.queue_free()
	await process_frame
	await _twins()


func _twins() -> void:
	var id := SurvivalStrata.warden_of(2)
	SurvivalState.reset(true, "anpu")
	SurvivalState.patch({"seed": 7, "stratum": 2, "authored_second": true, "encounter_id": id, "encounter_instance": id, "gains": FAST})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	root.add_child(b)
	check(await _drive(b, func() -> bool: return b.hud != null and b.hud.mode == "plan"), "twins battle")
	check(b.hud.opponents.size() == 2 and b.hud.opponents[0].kind == &"zaphkiel",
			"the twins are there (%s)" % str(b.hud.opponents.map(func(u: BattleUnit) -> StringName: return u.kind)))
	for u: BattleUnit in b.hud.opponents:
		_every_mark(u)
	_check_layout(b.hud, "twins")
	# o aumento de 1,5× vale na luta de verdade, e nada sobe para a fila de turnos
	var strip: Array[Rect2] = b.hud.turn_strip_rects()
	for i in 2:
		var art: Rect2 = b.hud.enemy_sprite_rect(i)
		var plain: Rect2 = b.hud.reference_enemy_rect(i)
		check(art.size.is_equal_approx(plain.size * b.hud.SANCTUARY_ANGEL_SCALE) and is_equal_approx(art.end.y, plain.end.y),
				"twin %d is 1.5x on the same floor (%s / %s)" % [i, str(art), str(plain)])
		for r: Rect2 in strip:
			check(not _clash(r, b.hud.sp_sign_rect(i)), "twin %d: SP clear of the turn strip" % i)
		check(art.position.y >= b.hud.SP_TRACK.end.y and art.position.x >= 0.0 and art.end.x <= b.hud.SCREEN.x, "twin %d fits the screen" % i)
		var top: float = b.egyptian_fx._under_header(art.position.y * 1.5 - 54.0, 17)
		check((top - 17.0) / 1.5 >= b.hud.TURN_STRIP_TOP + b.hud.TURN_STRIP_HEIGHT, "twin %d: the gain text stays under the turn strip" % i)
	b.queue_free()
	await process_frame
