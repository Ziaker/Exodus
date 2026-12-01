extends SceneTree
## D-193: PROTÓTIPO do HUD do Escudo Mágico (3 variações para o criador escolher).
## Nada daqui está no jogo: um desenho é posto por cima da tela de batalha real.
## Uso (sem --headless): Godot --resolution 816x624 --path . -s prototypes/es-hud/capture_es_hud.gd

const OUT := "res://prototypes/es-hud/shots"


class Overlay extends Control:
	const INK := Color("c9a6ff")
	const DIM := Color(0.79, 0.65, 1.0, 0.24)
	const BROKEN := Color("ff6a5e")
	const BACK := Color(0.04, 0.015, 0.03, 0.92)
	var battle: Control
	var variant := "A"
	## Cartão apagado (D-132): o desenho do ES escurece junto.
	var tone := 1.0

	func _t(c: Color) -> Color:
		return Color(c.r * tone, c.g * tone, c.b * tone, c.a)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var hud = battle.hud
		for i in hud.players.size():
			var u: BattleUnit = hud.players[i]
			if u.stats.es_bearer and u.is_alive():
				tone = 1.0 - hud.INACTIVE_CARD_DIM if hud.card_dimmed(u) else 1.0
				_card(hud, u, hud.status_rect(i))
				tone = 1.0
		for i in hud.opponents.size():
			var u: BattleUnit = hud.opponents[i]
			if u.stats.es_bearer and u.is_alive():
				_foe(hud, u, hud.enemy_sprite_rect(i))

	func _text(hud, s: String, at: Vector2, ink: Color, px: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
		var f: Font = hud.ui_bold
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := at.x
		if align == HORIZONTAL_ALIGNMENT_RIGHT:
			x -= w
		elif align == HORIZONTAL_ALIGNMENT_CENTER:
			x -= w * 0.5
		draw_string_outline(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0, 0, 0, 0.85))
		draw_string(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _t(ink))
		return w

	func _bar(r: Rect2, u: BattleUnit) -> void:
		draw_rect(r, _t(DIM))
		if u.es_broken:
			# Quebrado: trilho vazio riscado em vermelho.
			var x := r.position.x
			while x < r.end.x - 4.0:
				draw_line(Vector2(x, r.end.y), Vector2(x + 4.0, r.position.y), _t(BROKEN), 1.0)
				x += 8.0
			return
		var share := float(u.current_es) / float(maxi(1, u.max_es()))
		draw_rect(Rect2(r.position, Vector2(r.size.x * share, r.size.y)), _t(INK))

	func _hex(c: Vector2, radius: float, u: BattleUnit) -> void:
		var pts := PackedVector2Array()
		for k in 6:
			var a := TAU * float(k) / 6.0 - PI / 2.0
			pts.append(c + Vector2(cos(a), sin(a)) * radius)
		draw_colored_polygon(pts, BACK)
		var ring := pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, _t(BROKEN if u.es_broken else DIM), 2.0)
		if u.es_broken:
			draw_line(c + Vector2(-2, -radius), c + Vector2(2, -2), _t(BROKEN), 1.5)
			draw_line(c + Vector2(2, -2), c + Vector2(-3, 3), _t(BROKEN), 1.5)
			draw_line(c + Vector2(-3, 3), c + Vector2(1, radius), _t(BROKEN), 1.5)
			return
		# O contorno aceso encolhe junto com o ES.
		var left := 6.0 * float(u.current_es) / float(maxi(1, u.max_es()))
		for k in 6:
			var part := clampf(left - float(k), 0.0, 1.0)
			if part > 0.0:
				draw_line(pts[k], pts[k].lerp(pts[(k + 1) % 6], part), _t(INK), 2.0)
		var px := 9 if radius > 9.0 else 7
		_text(hud_ref, str(u.current_es), c + Vector2(0, px * 0.38), Color.WHITE, px, HORIZONTAL_ALIGNMENT_CENTER)

	var hud_ref

	func _card(hud, u: BattleUnit, r: Rect2) -> void:
		hud_ref = hud
		match variant:
			"A":
				# Faixa entre as duas linhas do cartão, com o valor na ponta.
				var label := "BROKEN" if u.es_broken else "%d" % u.current_es
				var w: float = hud._width("BROKEN", 7, true)
				var bar := Rect2(r.position.x + 9, r.position.y + 20.5, r.size.x - 23 - w, 3)
				_bar(bar, u)
				_text(hud, label, Vector2(r.end.x - 9, r.position.y + 24.5), BROKEN if u.es_broken else INK, 7, HORIZONTAL_ALIGNMENT_RIGHT)
			"B":
				# Só número, como HP e EN: terceiro valor na linha de baixo.
				var narrow: bool = r.size.x < hud.NARROW_PANEL_LIMIT
				if narrow:
					_compact_row(hud, u, r)
					return
				var hp_value := "%d/%d" % [u.current_hp, u.stats.max_hp]
				var en_value := "%d/%d" % [u.current_en, u.effective_max_en()]
				var x: float = r.position.x + 9 + hud._width("HP", 9) + 4 + hud._width(hp_value, 9, true) + 10 \
						+ hud._width("EN", 9) + 4 + hud._width(en_value, 9, true) + 10
				var y := r.position.y + 35
				var value := "--" if u.es_broken else "%d/%d" % [u.current_es, u.max_es()]
				var lw := _text(hud, "ES", Vector2(x, y), BROKEN if u.es_broken else Color.WHITE, 9)
				_text(hud, value, Vector2(x + lw + 4, y), BROKEN if u.es_broken else INK, 9)
			"C":
				# Selo hexagonal dentro do cartão, logo depois do número de EN.
				var hp_value := "%d/%d" % [u.current_hp, u.stats.max_hp]
				var en_value := "%d/%d" % [u.current_en, u.effective_max_en()]
				var x: float = r.position.x + 9 + hud._width("HP", 9) + 4 + hud._width(hp_value, 9, true) + 10 						+ hud._width("EN", 9) + 4 + hud._width(en_value, 9, true)
				_hex(Vector2(minf(x + 11.0, r.end.x - 9.0), r.position.y + 31), 7.5, u)

	## Cartão estreito: a linha HP / EN / ES inteira é redesenhada em 8 px para caber.
	func _compact_row(hud, u: BattleUnit, r: Rect2) -> void:
		draw_rect(Rect2(r.position.x + 2, r.position.y + 25, r.size.x - 4, 14), _t(Color(0.04, 0.015, 0.03, 1.0)))
		var x := r.position.x + 6
		var y := r.position.y + 35
		var es := "--" if u.es_broken else str(u.current_es)
		for part in [["HP", "%d/%d" % [u.current_hp, u.stats.max_hp], hud.HP_NUMBER, Color.WHITE],
				["EN", "%d/%d" % [u.current_en, u.effective_max_en()], hud.EN_NUMBER, Color.WHITE],
				["ES", es, BROKEN if u.es_broken else INK, BROKEN if u.es_broken else Color.WHITE]]:
			x += _text(hud, part[0], Vector2(x, y), part[3], 8) + 2
			x += _text(hud, part[1], Vector2(x, y), part[2], 8) + 4

	func _foe(hud, u: BattleUnit, r: Rect2) -> void:
		hud_ref = hud
		var c := Vector2(r.get_center().x, r.end.y + 6)
		match variant:
			"A":
				_bar(Rect2(c.x - 20, c.y, 40, 3), u)
			"B":
				var value := "ES --" if u.es_broken else "ES %d" % u.current_es
				_text(hud, value, c + Vector2(0, 6), BROKEN if u.es_broken else INK, 10, HORIZONTAL_ALIGNMENT_CENTER)
			"C":
				_hex(Vector2(r.get_center().x, r.end.y + 2), 12.0, u)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	ProgressStore.save_path_override = "user://capture_es_hud_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _wait_mode(b: Control, wanted: Array, limit: int = 1500) -> bool:
	for _i in limit:
		if b.hud != null and b.hud.mode in wanted:
			return true
		if b.hud != null and b.hud.mode == "react" and not wanted.has("react"):
			b.handle_back()
		if b.hud != null and b.hud.mode in ["continue", "announce"] and not wanted.has(b.hud.mode):
			b.proceed()
		await process_frame
	return false


func _set_state(u: BattleUnit, state_name: String) -> void:
	u.es_broken = state_name == "broken"
	u.current_es = {"full": u.max_es(), "hit": int(u.max_es() * 0.55), "broken": 0}[state_name]


## O teste mexe no save do Survival: devolve o do jogador no fim.
func _restore_run_save(backup: String) -> void:
	if backup.is_empty():
		return
	var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
	f.store_string(backup)
	f.close()


func _run() -> void:
	var run_backup := ""
	if FileAccess.file_exists(SurvivalState.SAVE_PATH):
		run_backup = FileAccess.get_file_as_string(SurvivalState.SAVE_PATH)
	for layout in ["3herois", "2herois"]:
		SurvivalState.reset()
		var anubis := SurvivalAllies.anubis_member("cap_a")
		if layout == "2herois":
			anubis.stats.agi = 99  # abre a rodada: mostra o cartão aceso
		var party: Array = [anubis]
		if layout == "3herois":
			party.append(SurvivalAllies.yoch_member("cap_y"))
		SurvivalState.patch({"seed": 7, "stratum": 2, "encounter_id": SurvivalStrata.warden_of(2), "party": party,
			"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
		var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
		b.suppress_scene_change = true
		root.add_child(b)
		await _wait_mode(b, ["plan"])
		# A AGI alta só serve para ele agir primeiro: volta à ficha real antes das fotos.
		for u in b.state.units:
			if u.stats.es_bearer and u.is_player and u.stats.agi == 99:
				u.stats.agi = int(SurvivalData.ANUBIS_BASE.agi)
				u.current_sp = u.sp_base()
		await _frames(90)
		var o := Overlay.new()
		o.battle = b
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.hud.add_child(o)
		for variant in ["A", "B", "C"]:
			o.variant = variant
			for state_name in ["full", "hit", "broken"]:
				for u in b.state.units:
					if u.stats.es_bearer:
						_set_state(u, state_name)
				await _frames(6)
				var img: Image = root.get_texture().get_image()
				var name := "%s_%s_%s" % [variant, layout, state_name]
				img.save_png(ProjectSettings.globalize_path(OUT.path_join(name + ".png")))
				print("CAPTURED: ", name)
		b.queue_free()
		await _frames(6)
	SurvivalState.clear()
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	_restore_run_save(run_backup)
	quit(0)
