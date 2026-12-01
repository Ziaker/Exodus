extends SceneTree
## D-193: PROTÓTIPO ANIMADO do HUD do Escudo Mágico. Nada daqui está no jogo: o desenho é posto
## por cima da tela de batalha real.
## Pedido do criador (2026-11-29): mistura de B (número) e C (selo); quebrado mostra o texto
## BROKEN (sem ícone); vidro quebrando na figura e no cartão inteiro; cor do ES azul claro, mais
## claro que o EN, também na recuperação.
##   M1 — selo + número no cartão e na figura.
##   M2 — número no cartão, selo na figura.
##
## Gravar quadros:  Godot --resolution 1632x1248 --fixed-fps 30 --path . -s prototypes/es-hud/es_hud_proto.gd -- gravar <pasta>
## Ver ao vivo:     abrir.cmd (usa dados do usuário separados; o save não é tocado)

const FPS := 30
const VARIANTS := ["M1", "M2"]
## Roteiro: [segundos, ação, legenda].
const SCRIPT_STEPS := [
	[1.5, "full", "ES cheio"],
	[1.6, "hit1", "Golpe: o ES absorve, o HP não muda"],
	[1.6, "hit2", "Outro golpe no ES"],
	[2.6, "break", "QUEBRA: o excedente some e a EN cai pela metade"],
	[2.0, "hp", "BROKEN = vulnerável: próximo golpe +50%, direto no HP"],
	[1.0, "wait", "ES quebrado"],
	[2.6, "back", "Rodada começa com EN acima de 70%: o ES volta cheio"],
	[1.6, "hit3", "Golpe no ES"],
	[1.8, "regen", "Fim da rodada: recupera 25%"],
	[1.8, "rest", "REST: recupera 40%"],
	[1.0, "wait", ""],
]


class Overlay extends Control:
	## Azul claro do ES: mais claro que o azul do EN (9fc5ff).
	const INK := Color("c4efff")
	const DIM := Color(0.77, 0.94, 1.0, 0.22)
	const BACK := Color(0.04, 0.015, 0.03, 0.94)
	const BREAK_SECONDS := 1.5
	## Fases da quebra: clarão, rachaduras com o vidro inteiro, cacos se soltando.
	const FLASH_END := 0.08
	const CRACK_END := 0.55

	var battle: Control
	var variant := "M1"
	var tone := 1.0
	var anim := {}
	var live := false
	var tree_owner  # este script (act / play_live)

	func state_of(u: BattleUnit) -> Dictionary:
		if not anim.has(u.id):
			anim[u.id] = {"shown": float(u.current_es), "es": u.current_es, "broken": u.es_broken,
				"hit": 9.0, "break": 9.0, "back": 9.0, "gain": 9.0, "delta": 0, "shards": [], "shot": null,
				"xf": Transform2D.IDENTITY, "area": Rect2()}
		return anim[u.id]

	func reset_anim() -> void:
		anim.clear()

	func _unit_area(u: BattleUnit) -> Rect2:
		var hud = battle.hud
		var i: int = hud.players.find(u)
		if i >= 0:
			return hud.status_rect(i)
		return hud.enemy_sprite_rect(hud.opponents.find(u))

	func _process(delta: float) -> void:
		if battle == null or battle.hud == null:
			return
		for u in battle.state.units:
			if not u.stats.es_bearer:
				continue
			var a := state_of(u)
			for k in ["hit", "break", "back", "gain"]:
				a[k] = float(a[k]) + delta
			var es: int = u.current_es
			if u.es_broken and not a.broken:
				a["break"] = 0.0
				a.delta = es - int(a.es)
				_start_break(u, a)
			elif a.broken and not u.es_broken:
				a["back"] = 0.0
				a.delta = es
				a.shown = 0.0
			elif es < int(a.es):
				a["hit"] = 0.0
				a.delta = es - int(a.es)
			elif es > int(a.es):
				a["gain"] = 0.0
				a.delta = es - int(a.es)
			a.es = es
			a.broken = u.es_broken
			var speed: float = maxf(1.0, float(u.max_es())) * delta
			a.shown = move_toward(float(a.shown), float(es), speed * (1.0 if a.back < 1.2 else 2.4))
		queue_redraw()

	# -------------------------------------------------------------- vidro

	## No cartão o vidro é o próprio cartão: a imagem dele no instante do golpe vira os cacos.
	func _start_break(u: BattleUnit, a: Dictionary) -> void:
		var card: bool = battle.hud.players.has(u)
		var area := _unit_area(u)
		a.area = area
		var rng := RandomNumberGenerator.new()
		rng.seed = 4117 + String(u.id).hash()
		if card:
			var img: Image = get_viewport().get_texture().get_image()
			a.shot = ImageTexture.create_from_image(img)
			a.xf = get_viewport().get_final_transform() * get_global_transform_with_canvas()
			a.shards = _card_shards(area, rng)
		else:
			a.shot = null
			a.shards = _pane_shards(area, rng)

	## Teia de rachaduras cobrindo o retângulo inteiro: do ponto de impacto até a borda.
	func _card_shards(r: Rect2, rng: RandomNumberGenerator) -> Array:
		var impact := r.position + r.size * Vector2(0.58, 0.46)
		var rim: Array[Vector2] = []
		var edges := [[r.position, Vector2(r.end.x, r.position.y), 7], [Vector2(r.end.x, r.position.y), r.end, 2],
				[r.end, Vector2(r.position.x, r.end.y), 7], [Vector2(r.position.x, r.end.y), r.position, 2]]
		for e in edges:
			rim.append(e[0])
			var n: int = e[2]
			for k in range(1, n):
				var f := (float(k) + rng.randf_range(-0.32, 0.32)) / float(n)
				rim.append((e[0] as Vector2).lerp(e[1], f))
		return _web(impact, rim, [0.0, 0.22, 0.55, 1.0], rng)

	## Na figura: uma redoma de vidro azul claro em volta dela.
	func _pane_shards(r: Rect2, rng: RandomNumberGenerator) -> Array:
		var centre := r.get_center() + Vector2(0, r.size.y * 0.04)
		var radii := Vector2(maxf(r.size.x * 0.62, 46.0), r.size.y * 0.58)
		var rim: Array[Vector2] = []
		var n := 16
		for k in n:
			var ang := TAU * (float(k) + rng.randf_range(-0.25, 0.25)) / float(n)
			rim.append(centre + Vector2(cos(ang), sin(ang)) * radii)
		return _web(centre + Vector2(radii.x * 0.12, -radii.y * 0.1), rim, [0.0, 0.3, 0.64, 1.0], rng)

	func _web(impact: Vector2, rim: Array[Vector2], rings: Array, rng: RandomNumberGenerator) -> Array:
		var n := rim.size()
		var points: Array = []
		for level in rings.size():
			var row: Array[Vector2] = []
			for i in n:
				var f: float = rings[level]
				if level > 0 and level < rings.size() - 1:
					f *= rng.randf_range(0.78, 1.2)
				row.append(impact.lerp(rim[i], f))
			points.append(row)
		var out: Array = []
		for level in rings.size() - 1:
			for i in n:
				var j := (i + 1) % n
				var a: Vector2 = points[level][i]
				var b: Vector2 = points[level + 1][i]
				var c: Vector2 = points[level + 1][j]
				var d: Vector2 = points[level][j]
				for tri in [[a, b, c], [a, c, d]]:
					var area := absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) * 0.5
					if area < 1.0:
						continue
					var mid: Vector2 = (tri[0] + tri[1] + tri[2]) / 3.0
					var dir := (mid - impact).normalized()
					out.append({"poly": PackedVector2Array(tri), "mid": mid, "dir": dir, "level": level,
						"speed": rng.randf_range(0.55, 1.35), "spin": rng.randf_range(-3.2, 3.2),
						"shade": rng.randf_range(0.0, 1.0)})
		return out

	func _draw_clipped(poly: PackedVector2Array, clip: Rect2, color: Color, xf_back: Transform2D,
			a: Dictionary) -> void:
		var box := PackedVector2Array([clip.position, Vector2(clip.end.x, clip.position.y), clip.end,
				Vector2(clip.position.x, clip.end.y)])
		for piece in Geometry2D.intersect_polygons(poly, box):
			if Geometry2D.triangulate_polygon(piece).is_empty():
				continue
			if a.shot == null:
				draw_colored_polygon(piece, color)
			else:
				var tex: Texture2D = a.shot
				var uvs := PackedVector2Array()
				for p in piece:
					uvs.append((a.xf as Transform2D) * (xf_back * p) / tex.get_size())
				draw_polygon(piece, PackedColorArray([color]), uvs, tex)

	func _edges(poly: PackedVector2Array, clip: Rect2, color: Color, width: float) -> void:
		for i in poly.size():
			var seg := _clip_segment(poly[i], poly[(i + 1) % poly.size()], clip)
			if not seg.is_empty():
				draw_line(seg[0], seg[1], color, width)

	func _clip_segment(p: Vector2, q: Vector2, r: Rect2) -> Array:
		var t0 := 0.0
		var t1 := 1.0
		var d := q - p
		for side in [[-d.x, p.x - r.position.x], [d.x, r.end.x - p.x], [-d.y, p.y - r.position.y], [d.y, r.end.y - p.y]]:
			var den: float = side[0]
			var num: float = side[1]
			if is_zero_approx(den):
				if num < 0.0:
					return []
				continue
			var t := num / den
			if den < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
		if t0 >= t1:
			return []
		return [p + d * t0, p + d * t1]

	func _draw_break(u: BattleUnit, a: Dictionary) -> void:
		var age: float = a["break"]
		if age >= BREAK_SECONDS or (a.shards as Array).is_empty():
			return
		var card: bool = a.shot != null
		var area: Rect2 = a.area
		# No cartão nada sai do cartão (0 px no Battle Log); na figura para no topo do log.
		var clip: Rect2 = area if card else Rect2(0, 0, 544, battle.hud.BATTLE_LOG_RECT.position.y)
		var loose := clampf((age - CRACK_END) / (BREAK_SECONDS - CRACK_END), 0.0, 1.0)
		var seconds := maxf(0.0, age - CRACK_END)
		var fade := 1.0 - clampf((loose - 0.6) / 0.4, 0.0, 1.0)
		var reach := clampf((age - FLASH_END * 0.5) / (CRACK_END - FLASH_END) * 1.7, 0.0, 1.0)
		if card and loose > 0.0:
			draw_rect(area, Color(0.01, 0.02, 0.04, 0.96 * fade))
		for s in a.shards:
			var poly: PackedVector2Array = s.poly
			var xf := Transform2D.IDENTITY
			if loose > 0.0:
				var dir: Vector2 = s.dir
				var push := (22.0 if card else 120.0) * float(s.speed)
				var fall := (55.0 if card else 150.0) * float(s.speed)
				var offset := dir * push * seconds + Vector2(0, fall * seconds * seconds)
				var mid: Vector2 = s.mid
				xf = Transform2D(0.0, mid + offset) * Transform2D(float(s.spin) * seconds * (0.5 if card else 1.0), Vector2.ZERO) \
						* Transform2D(0.0, -mid)
			var moved: PackedVector2Array = xf * poly
			var shade: float = s.shade
			if card:
				_draw_clipped(moved, clip, Color(1, 1, 1, fade), xf.affine_inverse(), a)
				if loose > 0.0:
					# Reflexo de vidro em alguns cacos.
					if shade > 0.62:
						_draw_clipped(moved, clip, Color(INK, 0.28 * fade), xf.affine_inverse(), {"shot": null})
					_edges(moved, clip, Color(INK, 0.9 * fade), 0.8)
			else:
				var body := Color(INK, (0.14 + 0.30 * shade) * fade)
				if loose <= 0.0:
					body.a *= reach
				if loose > 0.0 or reach > 0.3:
					_draw_clipped(moved, clip, body, xf.affine_inverse(), a)
				if loose > 0.0:
					_edges(moved, clip, Color(INK, 0.95 * fade), 1.0)
		if loose <= 0.0:
			# Rachaduras crescendo a partir do impacto.
			for s in a.shards:
				var level: int = s.level
				if reach * 3.0 < float(level):
					continue
				var poly: PackedVector2Array = s.poly
				_edges(poly, clip, Color(0.02, 0.05, 0.08, 0.9), 1.8 if card else 1.6)
				_edges(poly, clip, Color(INK, 1.0), 0.7)
		if age < FLASH_END:
			var flash := Color(0.88, 0.97, 1.0, 0.9 * (1.0 - age / FLASH_END))
			if card:
				draw_rect(area, flash)
			else:
				for s in a.shards:
					_draw_clipped(s.poly, clip, flash, Transform2D.IDENTITY, {"shot": null})

	# -------------------------------------------------------------- desenho

	func _draw() -> void:
		var hud = battle.hud
		for i in hud.players.size():
			var u: BattleUnit = hud.players[i]
			if u.stats.es_bearer and u.is_alive():
				tone = 1.0 - hud.INACTIVE_CARD_DIM if hud.card_dimmed(u) else 1.0
				draw_set_transform(hud.shake_offset(u))
				_card(hud, u, hud.status_rect(i))
				tone = 1.0
		for i in hud.opponents.size():
			var u: BattleUnit = hud.opponents[i]
			if u.stats.es_bearer and u.is_alive():
				draw_set_transform(hud.shake_offset(u))
				_foe(hud, u, hud.enemy_sprite_rect(i))
		draw_set_transform(Vector2.ZERO)
		for u in battle.state.units:
			if u.stats.es_bearer and u.is_alive():
				_draw_break(u, state_of(u))
		if live:
			var help := "1 2: mistura (%s)   H: golpe   B: quebrar   V: voltar   G: +25   T: REST   P: roteiro" % variant
			_text(hud, help, Vector2(272, 52), Color.WHITE, 9, HORIZONTAL_ALIGNMENT_CENTER, false)

	func _t(c: Color) -> Color:
		return Color(c.r * tone, c.g * tone, c.b * tone, c.a)

	func _text(hud, s: String, at: Vector2, ink: Color, px: int, align := HORIZONTAL_ALIGNMENT_LEFT,
			toned := true) -> float:
		var f: Font = hud.ui_bold
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := at.x
		if align == HORIZONTAL_ALIGNMENT_RIGHT:
			x -= w
		elif align == HORIZONTAL_ALIGNMENT_CENTER:
			x -= w * 0.5
		draw_string_outline(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0, 0, 0, 0.85 * ink.a))
		draw_string(f, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _t(ink) if toned else ink)
		return w

	func _flashing(a: Dictionary) -> bool:
		var age := minf(float(a.hit), minf(float(a.gain), float(a.back)))
		return age < 0.45 and int(age * 14.0) % 2 == 0

	## BROKEN: estado vulnerável. Entra tremendo e fica pulsando.
	func _broken_text(hud, a: Dictionary, at: Vector2, px: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		var age: float = a["break"]
		var ink := INK
		var jitter := Vector2.ZERO
		if age > CRACK_END and age < BREAK_SECONDS + 0.4:
			var k := 1.0 - (age - CRACK_END) / (BREAK_SECONDS + 0.4 - CRACK_END)
			jitter = Vector2(sin(age * 80.0), cos(age * 63.0)) * 2.2 * k
		ink.a = 0.72 + 0.28 * absf(sin(age * 4.2))
		_text(hud, "BROKEN", at + jitter, ink, px, align)

	func _number_text(u: BattleUnit, a: Dictionary, with_max: bool) -> String:
		var value := str(int(round(float(a.shown))))
		return value + "/%d" % u.max_es() if with_max else value

	func _hex_points(c: Vector2, radius: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for k in 6:
			var ang := TAU * float(k) / 6.0 - PI / 2.0
			pts.append(c + Vector2(cos(ang), sin(ang)) * radius)
		return pts

	## Selo: o contorno aceso encolhe e cresce com o ES. `label` vazio = sem número dentro.
	func _hex(hud, c: Vector2, radius: float, u: BattleUnit, a: Dictionary, label: bool) -> void:
		var pulse := 0.0
		if a.hit < 0.3:
			pulse = (1.0 - a.hit / 0.3) * 0.3
		if a.gain < 0.5:
			pulse = sin(a.gain / 0.5 * PI) * 0.25
		var rad := radius * (1.0 + pulse)
		var pts := _hex_points(c, rad)
		draw_colored_polygon(pts, _t(BACK))
		var ring := pts.duplicate()
		ring.append(pts[0])
		draw_polyline(ring, _t(DIM), 2.0)
		var left := 6.0 * float(a.shown) / float(maxi(1, u.max_es()))
		var ink := Color.WHITE if a.hit < 0.4 and int(a.hit * 14.0) % 2 == 0 else INK
		for k in 6:
			var part := clampf(left - float(k), 0.0, 1.0)
			if part > 0.0:
				var tip := pts[k].lerp(pts[(k + 1) % 6], part)
				draw_line(pts[k], tip, _t(ink), 2.0)
				if part < 1.0 and (a.back < 1.3 or a.gain < 0.9):
					draw_circle(tip, 2.0, _t(INK))
		if label:
			var px := 9 if radius > 9.0 else 7
			_text(hud, _number_text(u, a, false), c + Vector2(0, px * 0.38), INK, px, HORIZONTAL_ALIGNMENT_CENTER)

	## Número que sobe: -dano ou +recuperação, na cor do ES.
	func _popup(hud, a: Dictionary, at: Vector2, px: int, align := HORIZONTAL_ALIGNMENT_RIGHT) -> void:
		var age := minf(float(a.hit), float(a.gain))
		if a.broken or age >= 1.1 or int(a.delta) == 0 or a.back < 1.1:
			return
		var c := INK
		c.a = 1.0 - maxf(0.0, age - 0.7) / 0.4
		_text(hud, "%+d" % int(a.delta), at + Vector2(0, -6.0 * age), c, px, align)

	## Receber ES (volta, fim de rodada, REST): luz azul clara no cartão.
	func _card_gain(a: Dictionary, r: Rect2) -> void:
		var age := minf(float(a.gain), float(a.back))
		if age >= 0.9 or a.broken:
			return
		var k := 1.0 - age / 0.9
		draw_rect(r.grow(-0.5), Color(INK, 0.9 * k), false, 1.5)
		draw_rect(r.grow(-1.0), Color(INK, 0.16 * k))
		var sweep := clampf(age / 0.6, 0.0, 1.0)
		var x := r.position.x + (r.size.x + 24.0) * sweep - 24.0
		var band := Rect2(x, r.position.y + 1, 24, r.size.y - 2).intersection(r.grow(-1.0))
		if band.size.x > 0.0:
			draw_rect(band, Color(INK, 0.30 * (1.0 - sweep)))

	## Receber ES na figura: aro e faíscas azul claro subindo.
	func _foe_gain(a: Dictionary, r: Rect2) -> void:
		var age := minf(float(a.gain), float(a.back))
		if age >= 1.0 or a.broken:
			return
		var k := 1.0 - age
		var centre := Vector2(r.get_center().x, r.end.y - r.size.y * age)
		var ring := PackedVector2Array()
		for i in 25:
			var ang := TAU * float(i) / 24.0
			ring.append(centre + Vector2(cos(ang) * r.size.x * 0.52, sin(ang) * 7.0))
		draw_polyline(ring, Color(INK, 0.9 * k), 1.6)
		for i in 14:
			var seed_f := fposmod(float(i) * 0.6180339, 1.0)
			var p := Vector2(r.position.x + r.size.x * seed_f,
					r.end.y - fposmod(seed_f * 3.7 + age * (0.7 + seed_f), 1.0) * r.size.y)
			draw_rect(Rect2(p, Vector2(2, 3.0 + 3.0 * seed_f)), Color(INK, 0.85 * k))

	## Cartão estreito (3 heróis): a linha HP / EN / ES inteira é redesenhada em 8 px.
	func _narrow_row(hud, u: BattleUnit, a: Dictionary, r: Rect2) -> void:
		draw_rect(Rect2(r.position.x + 2, r.position.y + 25, r.size.x - 4, 14), _t(Color(0.04, 0.015, 0.03, 1.0)))
		var x := r.position.x + 6
		var y := r.position.y + 35
		for part in [["HP", "%d/%d" % [u.current_hp, u.stats.max_hp], hud.HP_NUMBER],
				["EN", "%d/%d" % [u.current_en, u.effective_max_en()], hud.EN_NUMBER]]:
			x += _text(hud, part[0], Vector2(x, y), Color.WHITE, 8) + 2
			x += _text(hud, part[1], Vector2(x, y), part[2], 8) + 4
		if u.es_broken:
			_broken_text(hud, a, Vector2(x, y), 8)
		elif variant == "M1":
			_hex(hud, Vector2(x + 7, y - 3), 6.0, u, a, false)
			_text(hud, _number_text(u, a, false), Vector2(x + 15, y), Color.WHITE if _flashing(a) else INK, 8)
		else:
			x += _text(hud, "ES", Vector2(x, y), Color.WHITE, 8) + 2
			_text(hud, _number_text(u, a, false), Vector2(x, y), Color.WHITE if _flashing(a) else INK, 8)

	func _card(hud, u: BattleUnit, r: Rect2) -> void:
		var a := state_of(u)
		if r.size.x < hud.NARROW_PANEL_LIMIT:
			_narrow_row(hud, u, a, r)
		else:
			var hp_value := "%d/%d" % [u.current_hp, u.stats.max_hp]
			var en_value := "%d/%d" % [u.current_en, u.effective_max_en()]
			var x: float = r.position.x + 9 + hud._width("HP", 9) + 4 + hud._width(hp_value, 9, true) + 10 \
					+ hud._width("EN", 9) + 4 + hud._width(en_value, 9, true) + 10
			var y := r.position.y + 35
			if u.es_broken:
				_broken_text(hud, a, Vector2(x, y), 9)
			else:
				var ink := Color.WHITE if _flashing(a) else INK
				if variant == "M1":
					_hex(hud, Vector2(x + 7, y - 3.5), 7.0, u, a, false)
					_text(hud, _number_text(u, a, true), Vector2(x + 17, y), ink, 9)
				else:
					x += _text(hud, "ES", Vector2(x, y), Color.WHITE, 9) + 4
					_text(hud, _number_text(u, a, true), Vector2(x, y), ink, 9)
		_card_gain(a, r)
		_popup(hud, a, Vector2(r.end.x - 9, r.position.y + 28), 9)

	func _foe(hud, u: BattleUnit, r: Rect2) -> void:
		var a := state_of(u)
		var c := Vector2(r.get_center().x, r.end.y + 4)
		_foe_gain(a, r)
		if u.es_broken:
			_broken_text(hud, a, c + Vector2(0, 9), 10, HORIZONTAL_ALIGNMENT_CENTER)
		elif variant == "M1":
			# Selo + número lado a lado.
			_hex(hud, c + Vector2(-12, 5), 8.0, u, a, false)
			_text(hud, _number_text(u, a, false), c + Vector2(0, 9), Color.WHITE if _flashing(a) else INK, 11)
		else:
			_hex(hud, c + Vector2(0, 4), 12.0, u, a, true)
		_popup(hud, a, c + Vector2(26, 9), 10, HORIZONTAL_ALIGNMENT_LEFT)

	# -------------------------------------------------------------- ao vivo

	func _input(event: InputEvent) -> void:
		if not live or not (event is InputEventKey) or not event.pressed or event.echo:
			return
		match event.keycode:
			KEY_1: variant = "M1"
			KEY_2: variant = "M2"
			KEY_H: tree_owner.act("hit1")
			KEY_B: tree_owner.act("break")
			KEY_V: tree_owner.act("back")
			KEY_G: tree_owner.act("regen")
			KEY_T: tree_owner.act("rest")
			KEY_P: tree_owner.play_live()
			_: return
		get_viewport().set_input_as_handled()


var battle: Control
var overlay: Overlay
var playing := false


func _initialize() -> void:
	ProgressStore.save_path_override = "user://es_hud_proto_progress.json"
	ProgressStore.clear()
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _wait_plan(limit: int = 1500) -> void:
	for _i in limit:
		if battle.hud != null and battle.hud.mode == "plan":
			return
		if battle.hud != null and battle.hud.mode == "react":
			battle.handle_back()
		if battle.hud != null and battle.hud.mode in ["continue", "announce"]:
			battle.proceed()
		await process_frame


func _holder_units() -> Array:
	return battle.state.units.filter(func(u: BattleUnit) -> bool: return u.stats.es_bearer)


func _start(heroes: int, anubis_acts: bool) -> void:
	if battle != null:
		battle.queue_free()
		await _frames(6)
	SurvivalState.reset()
	var anubis := SurvivalAllies.anubis_member("proto_a")
	if anubis_acts:
		anubis.stats.agi = 99  # abre a rodada: o cartão dele fica aceso
	var party: Array = [anubis]
	if heroes == 3:
		party.append(SurvivalAllies.yoch_member("proto_y"))
	SurvivalState.patch({"seed": 7, "stratum": 2, "encounter_id": SurvivalStrata.warden_of(2), "party": party,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 40}})
	battle = load(SurvivalData.BATTLE_SCENE).instantiate()
	battle.suppress_scene_change = true
	root.add_child(battle)
	await _wait_plan()
	for u in _holder_units():
		if u.is_player and u.stats.agi == 99:
			u.stats.agi = int(SurvivalData.ANUBIS_BASE.agi)
			u.current_sp = u.sp_base()
	await _frames(100)  # o letreiro de abertura some
	overlay = Overlay.new()
	overlay.battle = battle
	overlay.tree_owner = self
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.hud.add_child(overlay)


## As ações usam as regras reais do jogo (BattleUnit).
func act(action: String) -> void:
	for u: BattleUnit in _holder_units():
		var share := float(u.max_es()) / 48.0
		match action:
			"hit1", "hit2", "hit3":
				var amount := {"hit1": 15, "hit2": 14, "hit3": 30}[action] as int
				var dmg := maxi(1, int(amount * share))
				if u.current_es > 0:
					dmg = mini(dmg, u.current_es - 1)
				if dmg > 0:
					u.take_damage(dmg)
					battle.hud.shake(u)
			"break":
				# Sem tremor: o próprio cartão / a redoma é que se parte.
				if not u.es_broken:
					u.take_damage(u.current_es + 12)
			"hp":
				u.take_damage(mini(10, maxi(1, u.current_hp / 4)))
				battle.hud.shake(u)
			"back":
				u.current_en = u.effective_max_en()
				if u.es_round_start():
					battle._event("%s  ES BACK" % battle.short_name(u))
			"regen", "rest":
				u.current_en = u.effective_max_en()
				u.es_rested = false
				var got := u.es_round_end() if action == "regen" else u.es_rest()
				if got > 0:
					battle._event("%s  %s  +%d ES" % [battle.short_name(u), "ROUND END" if action == "regen" else "REST", got])


func _restore_units() -> void:
	for u: BattleUnit in _holder_units():
		u.current_hp = u.stats.max_hp
		u.current_en = u.effective_max_en()
		u.es_begin_battle()
	overlay.reset_anim()


func play_live() -> void:
	if playing:
		return
	playing = true
	_restore_units()
	for step in SCRIPT_STEPS:
		act(String(step[1]))
		await create_timer(float(step[0])).timeout
	playing = false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "gravar":
		await _record(args[1])
		SurvivalState.clear()
		ProgressStore.clear()
		quit(0)
		return
	await _start(2, true)
	overlay.live = true
	play_live()


func _record(folder: String) -> void:
	var meta := {"fps": FPS, "layouts": {}, "captions": []}
	var first := true
	for layout in [["2herois", 2, true], ["3herois", 3, false]]:
		for variant in VARIANTS:
			await _start(int(layout[1]), bool(layout[2]))
			overlay.variant = variant
			var dir := folder.path_join("%s_%s" % [variant, layout[0]])
			DirAccess.make_dir_recursive_absolute(dir)
			var card: Rect2 = battle.hud.status_rect(1)
			var boss: Rect2 = battle.hud.enemy_sprite_rect(0)
			meta.layouts[layout[0]] = {
				"card": [card.position.x - 3, card.position.y - 8, card.size.x + 6, card.size.y + 14],
				"boss": [boss.get_center().x - 82, boss.position.y - 22, 164, boss.size.y + 54]}
			await _frames(2)
			var n := 0
			for step in SCRIPT_STEPS:
				if first:
					meta.captions.append([n, int(round(float(step[0]) * FPS)), step[2], step[1]])
				act(String(step[1]))
				for _i in int(round(float(step[0]) * FPS)):
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(dir.path_join("%04d.png" % n))
					n += 1
			first = false
			print("RECORDED ", variant, " ", layout[0], " ", n, " frames")
	var f := FileAccess.open(folder.path_join("meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
