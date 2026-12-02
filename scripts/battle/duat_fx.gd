class_name DuatFX
extends "res://scripts/battle/animal_egyptian_fx.gd"
## D-204 / D-221: AK e o DUAT do Anpu (Mut, Hetem Sek, Imiut, almas invocadas). Porte do protótipo aprovado
## (prototypes/anubis-magics/anpu_ak_duat.html) com animação 100% fluida contínua (D-221, sem trava de 10 FPS)
## e as leis da D-140 (2D chapado, contorno #0a0608, zero gradientes/blur/hebraico, #ffd84a exclusivo ZAHAV,
## recorte estrito): sem ZAHAV, AK sem tremor nem piscada, MUT treme e pisca. Desenha em coordenadas lógicas
## 544×416, as mesmas do HTML.

const SIZE := Vector2(544, 416)
const LOG := Rect2(5.33, 300, 533.33, 58.67)
const SOUL_H := 72.0
## Pés (centro de baixo) da 1ª e da 2ª alma invocada: inferior direito e superior direito.
const SOUL_FEET: Array[Vector2] = [Vector2(510, 292), Vector2(508, 112)]
const VENO := {"main": Color("638029"), "dark": Color("1d260b"), "light": Color("cfd696"), "accent": Color("9c2d35"), "stone": Color("1a180f")}
const AQUA := {"main": Color("2e6c8a"), "dark": Color("143347"), "light": Color("c9d7cf"), "accent": Color("a8693c"), "stone": Color("1b1512")}
const REED := Color("265c3a")
const LINEN := {"main": Color("d9cba6"), "dark": Color("a8976c"), "light": Color("efe6c9"), "accent": Color("a8976c"), "stone": Color("1b1512")}

const DUR := {"ak": 3.3, "mut": 3.7, "hetem": 3.0, "imiut": 3.3, "soul_attack": 1.6, "foe_soul": 1.45, "soul_fall": 1.55, "ally_tries": 1.7}
const AK_HITS: Array[float] = [1.15, 1.5, 1.85]
const MUT_KILL := 2.0
const MUT_KEEP := 3.35
## AK: o contador voa até a etiqueta VENOM entre AK_FLY e AK_SETTLED; a partir daí a água que fica e as
## etiquetas assumem e a animação não desenha mais por cima.
const AK_FLY := 2.4
const AK_SETTLED := 3.1
## Distância entre as esferas das almas sob o cartão.
const SOUL_STEP := 10.0
const HETEM_HEAL := 1.9
const HETEM_END := 2.98
const IMIUT_RISE := 3.0
const SOUL_HIT := 0.66
## sx/sy: o canto do quadrado da arte; hx/hy: o ponto da figura que a faixa atinge.
const BOLTS: Array = [[-1, -1, -0.14, 0.28], [1, 1, 0.14, 0.76], [1, -1, 0.14, 0.46], [-1, 1, -0.14, 0.62]]

var _arts := {}
var _shapes := {}


# ------------------------------------------------------------------ API

func play_ak(target: BattleUnit) -> float:
	return _add({"kind": "ak", "unit": target, "dur": DUR.ak})


## `slot`: posição no HUD de almas onde a alma nova pousa (-1 = é consumida na hora: vai ao cartão).
func play_mut(target: BattleUnit, anpu: BattleUnit, slot: int) -> float:
	return _add({"kind": "mut", "unit": target, "anpu": anpu, "slot": slot, "dur": DUR.mut})


## `card`: retângulo do cartão do Anpu; fora de combate o mapa o informa (anpu = null).
func play_hetem(anpu: BattleUnit, from_slot: int, card: Rect2 = Rect2()) -> float:
	return _add({"kind": "hetem", "unit": anpu, "slot": from_slot, "card": card, "dur": DUR.hetem, "gain": Vector2i.ZERO})


func set_hetem_gain(hp: int, en: int) -> void:
	for e in _effects:
		if e.kind == "hetem":
			e.gain = Vector2i(hp, en)


func play_imiut(anpu: BattleUnit, from_slot: int, soul: BattleUnit) -> float:
	return _add({"kind": "imiut", "unit": anpu, "slot": from_slot, "soul": soul, "dur": DUR.imiut})


func play_soul_attack(soul: BattleUnit, foe: BattleUnit) -> float:
	return _add({"kind": "soul_attack", "unit": soul, "foe": foe, "dur": DUR.soul_attack})


func play_foe_hits_soul(foe: BattleUnit, soul: BattleUnit) -> float:
	return _add({"kind": "foe_soul", "unit": foe, "soul": soul, "dur": DUR.foe_soul})


func play_soul_fall(soul: BattleUnit) -> float:
	for e in _effects:
		if e.kind == "soul_fall" and e.unit == soul:
			return float(e.at)
	return _add({"kind": "soul_fall", "unit": soul, "dur": DUR.soul_fall})


func play_ally_tries(soul: BattleUnit) -> float:
	return _add({"kind": "ally_tries", "unit": soul, "dur": DUR.ally_tries})


func hit_age(skill: StringName) -> float:
	return AK_HITS[2] if skill == &"ak" else super.hit_age(skill)


# ------------------------------------------------------------------ geometria

func art_of(path: String) -> Texture2D:
	if _arts.has(path):
		return _arts[path]
	var texture := load(path) as Texture2D
	if texture == null:
		return null
	var hud_script: Script = load("res://scripts/battle/playable_hud.gd")
	var image := texture.get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	var framed := image.get_pixel(0, 0).a > 0.15 or image.get_pixel(w - 1, h - 1).a > 0.15
	var interior: Image = image.get_region(Rect2i(2, 2, maxi(1, w - 4), maxi(1, h - 4))) if (framed and w > 8 and h > 8) else image.duplicate() as Image
	hud_script._strip_opaque_bg(interior)
	var used: Rect2i = interior.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		used = Rect2i(0, 0, interior.get_width(), interior.get_height())
	var sil: Image = hud_script.make_silhouette(interior.get_region(used))
	if framed:
		hud_script.strip_frame_lines(sil)
	var seen: Rect2i = hud_script.alpha_used_rect(sil)
	if seen.size.x > 0 and seen.size.y > 0:
		sil = sil.get_region(seen)
	var out := ImageTexture.create_from_image(sil)
	_arts[path] = out
	return out


static func soul_slot_of(soul: BattleUnit) -> int:
	return clampi(int(soul.get_meta("soul_slot", 0)), 0, SOUL_FEET.size() - 1)


func soul_rect(soul: BattleUnit) -> Rect2:
	var art := art_of(soul.sprite_path)
	var aspect := 0.8 if art == null else float(art.get_width()) / float(maxi(1, art.get_height()))
	var w := SOUL_H * aspect
	var feet := SOUL_FEET[soul_slot_of(soul)]
	# figuras largas encostam na borda sem serem cortadas (as pontas soltas pedem 8 de folga)
	return Rect2(clampf(feet.x - w / 2.0, 4.0, SIZE.x - w - 8.0), feet.y - SOUL_H, w, SOUL_H)


## Posição da alma guardada no HUD: fileira abaixo do cartão do Anpu.
static func slot_pos(card: Rect2, i: int) -> Vector2:
	return Vector2(card.position.x + 7.0 + i * SOUL_STEP, 412.0)


func _card_of(unit: BattleUnit) -> Rect2:
	if hud == null or unit == null:
		return Rect2()
	var p: int = hud.players.find(unit)
	return hud.status_rect(p) if p >= 0 else Rect2()


func _foe_rect(foe: BattleUnit) -> Rect2:
	var i: int = hud.opponents.find(foe)
	return hud.enemy_sprite_rect(i) if i >= 0 else Rect2()


func _foe_art(foe: BattleUnit) -> Texture2D:
	var i: int = hud.opponents.find(foe)
	return hud.silhouettes[i % hud.silhouettes.size()] if i >= 0 and not hud.silhouettes.is_empty() else null


static func cart_box(r: Rect2) -> Rect2:
	var w := maxf(r.size.x + 44.0, 112.0)
	return Rect2(r.get_center().x - w / 2.0, r.position.y - 10.0, w, r.size.y + 24.0)


func _unit_rect(unit: BattleUnit) -> Rect2:
	if hud != null and unit != null and unit.is_soul:
		return soul_rect(unit)
	return super._unit_rect(unit)


# ------------------------------------------------------------------ movimento

static func _in(k: float) -> float:
	return k * k * k


static func _out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


static func _io(k: float) -> float:
	return 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) / 2.0


static func _back(k: float) -> float:
	return 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0)


static func _seg(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


static func _hump(t: float, a: float, b: float) -> float:
	return sin(PI * _seg(t, a, b))


static func _wobble(t: float, at: float, amp: float, freq := 38.0, fall := 9.0) -> float:
	return 0.0 if t < at else sin((t - at) * freq) * amp * exp(-(t - at) * fall)


static func _bez(a: Vector2, c: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(c, k).lerp(c.lerp(b, k), k)


static func _launch(i: int) -> float:
	return 0.5 + i * 0.19


static func _hit(i: int) -> float:
	return _launch(i) + 0.24


static func _lunge(t: float) -> float:
	return -0.14 * _hump(t, 0.0, 0.42) + (_in(_seg(t, 0.34, 0.66)) if t < 0.78 else 1.0 - _io(_seg(t, 0.82, 1.45)))


static func _ngon(c: Vector2, rx: float, ry: float, n: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := float(i) / float(n) * TAU + turn
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


static func _a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


# ------------------------------------------------------------------ peças chapadas

func _box(r: Rect2, fill: Variant, stroke: Variant = null, width := 1.0) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if fill != null:
		_c.draw_rect(r, fill)
	if stroke != null:
		_c.draw_rect(r, stroke, false, width)


## Quadrado da arte do HTML (frisos de blocos de 7).
func _hcart(box: Rect2, unfold: float, pal: Dictionary, on_card: bool, alpha := 1.0) -> void:
	if unfold <= 0.0 or alpha <= 0.0:
		return
	var w := box.size.x * unfold
	var r := Rect2(box.position.x + (box.size.x - w) / 2.0, box.position.y, w, box.size.y)
	var bh := 2.7 if on_card else 4.7
	_box(r, _a(pal.stone, alpha * (0.68 if on_card else 0.96)))
	var veil := alpha * (0.8 if on_card else 1.0)
	var cols: Array = [pal.main, pal.light, pal.accent, pal.dark]
	for y in [r.position.y, r.end.y - bh]:
		var x := r.position.x
		var i := 0
		while x < r.end.x - 0.5:
			var tile := Rect2(x, y, minf(7.0, r.end.x - x), bh)
			_box(tile, _a(cols[i % 4], veil), _a(INK, veil), 0.6)
			i += 1
			x += 7.0
	_box(r, null, _a(INK, veil), 1.2)


func _drop(at: Vector2, s: float, fill: Color, alpha := 1.0) -> void:
	var pts := PackedVector2Array()
	for p in [[0.0, -7.0], [3.6, 0.0], [3.6, 2.4], [1.8, 4.4], [-1.8, 4.4], [-3.6, 2.4], [-3.6, 0.0]]:
		pts.append(at + Vector2(p[0], p[1]) * s)
	_poly(pts, _a(fill, alpha), _a(INK, alpha), 1.0)
	var zig := PackedVector2Array()
	for p in [[-2.2, 2.0], [-1.1, 0.6], [0.0, 2.0], [1.1, 0.6], [2.2, 2.0]]:
		zig.append(at + Vector2(p[0], p[1]) * s)
	_line(zig, _a(VENO.light, alpha), maxf(0.45, 0.7 * s))


func _splash(at: Vector2, k: float, size: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var alpha := 1.0 - _in(k)
	for j in 5:
		var a := -PI / 2.0 + (j - 2) * 0.62
		var d := size * (0.45 + 0.85 * _out(k))
		var p := at + Vector2(cos(a), sin(a)) * d
		_use(Transform2D(a - PI / 2.0 + PI, p))
		_drop(Vector2.ZERO, size / 22.0 * (1.0 - 0.2 * k), VENO.main, alpha)
		_use(Transform2D.IDENTITY)
	for side in [-1.0, 1.0]:
		var x0: float = at.x + side * size * (0.15 + 0.75 * _out(k))
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(Vector2(x0 + side * i * size * 0.13, at.y + (-1.0 if i % 2 == 1 else 1.0) * size * 0.08))
		_line(pts, _a(INK, alpha), 3.4 if size > 18.0 else 2.4)
		_line(pts, _a(VENO.light, alpha), 1.6 if size > 18.0 else 1.0)


func _reed(x: float, y: float, h: float, lean: float) -> void:
	_poly(_pts([[x - 2, y], [x + lean * 0.5 - 1, y - h * 0.6], [x + lean, y - h], [x + lean * 0.5 + 1.6, y - h * 0.55], [x + 2, y]]), REED, INK, 1.0)
	var tip := minf(1.0, h / 24.0)
	if tip > 0.05:
		_poly(_pts([[x + lean - 2.4 * tip, y - h + 2 * tip], [x + lean, y - h - 8 * tip], [x + lean + 2.4 * tip, y - h + 2 * tip], [x + lean, y - h + 5 * tip]]), VENO.accent, INK, 0.6 + 0.4 * tip)


## Estrela chapada de impacto: abre depressa e recolhe.
func _burst(at: Vector2, k: float, radius: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var s := _out(k / 0.3) if k < 0.3 else 1.0 - _in((k - 0.3) / 0.7)
	if s <= 0.04:
		return
	for step in [[1.0, PAPYRUS, 1.3], [0.5, LINEN.dark, 0.8]]:
		var star := PackedVector2Array()
		for i in 16:
			var a := float(i) / 16.0 * TAU - PI / 2.0
			var rr: float = (0.4 if i % 2 == 1 else 1.0) * radius * s * float(step[0])
			star.append(at + Vector2(cos(a), sin(a)) * rr)
		_poly(star, step[1], INK, step[2])


func _sphere(at: Vector2, r: float, spin := 0.0, scale_by := Vector2.ONE, alpha := 1.0) -> void:
	if r <= 0.3:
		return
	_use(Transform2D(0.0, at) * Transform2D.IDENTITY.scaled(scale_by))
	var ball := _ngon(Vector2.ZERO, r, r, 12, -PI / 2.0)
	_poly(ball, _a(LINEN.main, alpha), null)
	var turn := Transform2D(spin * 0.35, Vector2.ZERO)
	for off in [-0.56, 0.0, 0.56]:
		var band := turn * PackedVector2Array([Vector2(-r * 1.3, off * r - r * 0.1), Vector2(r * 1.3, off * r - r * 0.1),
			Vector2(r * 1.3, off * r + r * 0.1), Vector2(-r * 1.3, off * r + r * 0.1)])
		for piece in Geometry2D.intersect_polygons(band, ball):
			_poly(piece, _a(LINEN.dark, alpha), null)
	_poly(ball, null, _a(INK, alpha), maxf(0.8, r * 0.13))
	_use(Transform2D.IDENTITY)


## Laço: fita plana em curva, com ponta de lança ou em espiral ("" = sem ponta).
func _ribbon(a: Vector2, c1: Vector2, c2: Vector2, b: Vector2, from: float, to: float, phase: float, width: float,
		wave := 4.0, tip := "curl", alpha := 1.0) -> void:
	if to - from <= 0.012:
		return
	var pts: Array[Vector2] = []
	var n := 26
	for i in n + 1:
		var k := lerpf(from, to, float(i) / n)
		var m := 1.0 - k
		var p := a * (m * m * m) + c1 * (3.0 * m * m * k) + c2 * (3.0 * m * k * k) + b * (k * k * k)
		pts.append(Vector2(p.x + sin(k * 15.0 + phase) * wave * sin(k * PI), p.y))
	var left := PackedVector2Array()
	var right: Array[Vector2] = []
	for i in pts.size():
		var d := pts[mini(n, i + 1)] - pts[maxi(0, i - 1)]
		var u := d.normalized() if d.length() > 0.0001 else Vector2.RIGHT
		var w := width * (0.45 + 0.55 * float(i) / n) / 2.0
		left.append(pts[i] + Vector2(-u.y, u.x) * w)
		right.push_front(pts[i] - Vector2(-u.y, u.x) * w)
	# quadrilátero a quadrilátero: a fita ondulada pode se cruzar e não triangular inteira
	for i in n:
		var quad := PackedVector2Array([left[i], left[i + 1], right[n - i - 1], right[n - i]])
		_poly(quad, _a(LINEN.main, alpha), null)
	var edge_r := PackedVector2Array(right)
	_line(left, _a(INK, alpha), 1.0)
	_line(edge_r, _a(INK, alpha), 1.0)
	_line(PackedVector2Array(pts), _a(LINEN.light, alpha), 0.8)
	var head := pts[n]
	var base := (head - pts[n - 2]).angle()
	if tip == "spear":
		var u := Vector2(cos(base), sin(base))
		var v := Vector2(-u.y, u.x)
		var w := width * 0.95
		_poly(PackedVector2Array([head + u * 11.0, head + v * w, head - u * 3.0, head - v * w]), _a(LINEN.light, alpha), _a(INK, alpha), 1.1)
		return
	if tip == "notch":
		var u := Vector2(cos(base), sin(base))
		var v := Vector2(-u.y, u.x)
		var hw := width * 0.52
		var prong := maxf(6.0, width * 1.45)
		var notch_depth := prong * 0.44
		var pts_tip := PackedVector2Array([
			head - u * 1.5 + v * hw,
			head + u * prong + v * (hw * 1.15),
			head + u * (prong - notch_depth),
			head + u * prong - v * (hw * 1.15),
			head - u * 1.5 - v * hw,
		])
		_poly(pts_tip, _a(LINEN.main, alpha), null)
		_line(PackedVector2Array([pts_tip[0], pts_tip[1], pts_tip[2], pts_tip[3], pts_tip[4]]), _a(INK, alpha), 1.0)
		return
	if tip == "":
		return
	var thin := minf(1.0, width / 6.5)
	var curl := PackedVector2Array([head])
	var cursor := head
	for i in range(1, 15):
		var ang := base + i * 0.48
		var step := 3.2 * thin * (1.0 - i / 18.0)
		cursor += Vector2(cos(ang), sin(ang)) * step
		curl.append(cursor)
	_line(curl, _a(INK, alpha), 3.0 * (0.45 + 0.55 * thin))
	_line(curl, _a(LINEN.main, alpha), 1.6 * (0.45 + 0.55 * thin))


## Faixas de linho atravessando uma área; `cover` devolve 0..1 para cada faixa.
func _bands(area: Rect2, cover: Callable, gap: float, slide: bool) -> Array:
	var out: Array = []
	var band_h := 7.0
	var total := int(ceil(area.size.y / band_h)) + 1
	for i in total:
		var y := area.end.y - (i + 1) * band_h
		var k: float = cover.call(i, total, clampf((y + band_h / 2.0 - area.position.y) / area.size.y, 0.0, 1.0))
		if k <= 0.0:
			continue
		var tilt := (1.0 if i % 2 == 1 else -1.0) * 3.5
		var w := area.size.x + 10.0
		var e := _out(k) if slide else 1.0
		var x0 := area.position.x - 5.0 + (1.0 if i % 2 == 1 else -1.0) * (1.0 - e) * w
		var th := band_h + (-gap if gap > 0.0 else 5.0)
		out.append({"poly": PackedVector2Array([Vector2(x0, y - tilt), Vector2(x0 + w, y + tilt),
			Vector2(x0 + w, y + tilt + th), Vector2(x0, y - tilt + th)]), "dark": i % 3 == 2,
			"light": PackedVector2Array([Vector2(x0, y - tilt + 1.8), Vector2(x0 + w, y + tilt + 1.8)])})
	return out


func _paint_bands(bands: Array, clips: Array, alpha: float) -> void:
	for band in bands:
		for clip: PackedVector2Array in clips:
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(band.poly, clip):
				_poly(piece, _a(LINEN.dark if band.dark else LINEN.main, alpha), _a(INK, alpha), 0.9)
			for seam: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(band.light, clip):
				_line(seam, _a(LINEN.light, alpha), 0.7)


## Contornos (dilatados em `grow` unidades de tela) e envelope por linha da silhueta.
func _shape_of(art: Texture2D, size: Vector2, grow: float) -> Dictionary:
	var key := "%d|%d|%d|%d" % [art.get_instance_id(), int(size.x), int(size.y), int(grow * 10.0)]
	if _shapes.has(key):
		return _shapes[key]
	var image := art.get_image()
	var k := 3.0
	var small := Vector2i(maxi(1, int(round(size.x * k))), maxi(1, int(round(size.y * k))))
	var scaled := image.duplicate() as Image
	scaled.resize(small.x, small.y, Image.INTERPOLATE_NEAREST)
	var pad := int(ceil(grow * k)) + 2
	var canvas := Image.create(small.x + pad * 2, small.y + pad * 2, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(scaled, Rect2i(Vector2i.ZERO, small), Vector2i(pad, pad))
	var mask := BitMap.new()
	mask.create_from_image_alpha(canvas, 0.16)
	mask.grow_mask(int(round(grow * k)), Rect2i(Vector2i.ZERO, canvas.get_size()))
	var polys: Array = []
	for poly: PackedVector2Array in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, canvas.get_size()), 1.5):
		var local := PackedVector2Array()
		for p in poly:
			local.append((p - Vector2(pad, pad)) / k)
		polys.append(local)
	var env: Array = []
	var rows := 30
	var w := scaled.get_width()
	var h := scaled.get_height()
	for i in rows:
		var lo := w
		var hi := -1
		for y in range(int(floor(float(i * h) / rows)), mini(h, int(ceil(float((i + 1) * h) / rows)))):
			for x in w:
				if scaled.get_pixel(x, y).a > 0.16:
					lo = mini(lo, x)
					hi = maxi(hi, x + 1)
		if hi >= 0:
			env.append([(i + 0.5) / rows, float(lo) / w, float(hi) / w])
	var out := {"polys": polys, "env": env}
	_shapes[key] = out
	return out


## Figura enfaixada: as faixas recortadas na silhueta dilatada.
func _wrapped(art: Texture2D, r: Rect2, cover: Callable, grow: float, gap: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var home := Rect2(r.position, Vector2(round(r.size.x), round(maxf(1.0, r.size.y))))
	var shape := _shape_of(art, home.size, grow)
	var clips: Array = []
	for poly: PackedVector2Array in shape.polys:
		clips.append(Transform2D(0.0, r.position) * poly)
	var pad := grow + 2.0
	_paint_bands(_bands(r.grow(pad), cover, gap, true), clips, alpha)


## Contorno que vai da silhueta (k = 0) à esfera (k = 1).
func _morph(art: Texture2D, r: Rect2, k: float, ball: Vector2, radius: float, grow: float) -> PackedVector2Array:
	var env: Array = _shape_of(art, Vector2(round(r.size.x), round(r.size.y)), 1.0).env
	var pts: Array[Vector2] = []
	for e in env:
		pts.append(Vector2(r.position.x + float(e[2]) * r.size.x + grow, r.position.y + float(e[0]) * r.size.y))
	for i in range(env.size() - 1, -1, -1):
		var e: Array = env[i]
		pts.append(Vector2(r.position.x + float(e[1]) * r.size.x - grow, r.position.y + float(e[0]) * r.size.y))
	var out := PackedVector2Array()
	for i in pts.size():
		var a := -PI / 2.0 + (i + 0.5) / pts.size() * TAU
		out.append(pts[i].lerp(ball + Vector2(cos(a), sin(a)) * radius, k))
	return out


## Casulo em transformação: faixas dentro do contorno, apertando junto com ele.
func _cocoon(shape: PackedVector2Array, squeeze: float, alpha: float) -> void:
	if alpha <= 0.0 or shape.size() < 3:
		return
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape:
		box = box.expand(p)
	var s := 1.0 - squeeze * 0.35
	var bands := _bands(Rect2(box.position, Vector2(box.size.x, box.size.y / s)), func(_i: int, _n: int, _v: float) -> float: return 1.0, 0.0, false)
	for band in bands:
		var poly := PackedVector2Array()
		for p: Vector2 in band.poly:
			poly.append(Vector2(p.x, box.position.y + (p.y - box.position.y) * s))
		band.poly = poly
		var seam := PackedVector2Array()
		for p: Vector2 in band.light:
			seam.append(Vector2(p.x, box.position.y + (p.y - box.position.y) * s))
		band.light = seam
	_paint_bands(bands, [shape], alpha)
	_poly(shape, null, _a(INK, alpha), 1.2)


func _threads(at: Vector2, k: float, radius: float, n := 10) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var alpha := 1.0 - k * k
	for i in n:
		var a := float(i) / n * TAU + 0.4
		var d := radius * (0.5 + _out(k))
		var p := at + Vector2(cos(a) * d, sin(a) * d + 14.0 * k * k)
		var seg := PackedVector2Array([p, p + Vector2(cos(a + k * 3.0), sin(a + k * 3.0)) * 6.0])
		_line(seg, _a(INK, alpha), 2.6)
		_line(seg, _a(LINEN.main, alpha), 1.4)


func _trail(path: Callable, k: float, r0: float) -> void:
	for i in range(5, 0, -1):
		var kk := k - i * 0.045
		if kk <= 0.0:
			continue
		var p: Vector2 = path.call(kk)
		if LOG.has_point(p):
			continue
		var r := r0 * (1.0 - i / 8.0)
		_poly(_ngon(p, r, r, 8), _a(LINEN.main, 0.5 * (1.0 - i / 6.0)), null)


## Golpe: três cortes correndo de um canto ao outro.
func _slash(r: Rect2, k: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var c := r.get_center()
	var head := _out(_seg(k, 0.0, 0.55))
	var tail := _in(_seg(k, 0.35, 1.0))
	if head - tail <= 0.02:
		return
	for d in [-13.0, 0.0, 13.0]:
		var a := Vector2(c.x - 26.0 + d, c.y - 30.0)
		var b := Vector2(c.x + 26.0 + d, c.y + 30.0)
		var p0 := a.lerp(b, tail)
		var p1 := a.lerp(b, head)
		var m := (p0 + p1) / 2.0
		_poly(PackedVector2Array([p0, m + Vector2(4, -3.5), p1, m + Vector2(-4, 3.5)]), PAPYRUS, INK, 1.0)


func _rim(art: Texture2D, r: Rect2, color: Color, off := 1.1, alpha := 1.0) -> void:
	if art == null or alpha <= 0.0:
		return
	for d in [Vector2(-off, 0), Vector2(off, 0), Vector2(0, -off), Vector2(0, off)]:
		_c.draw_texture_rect(art, Rect2(r.position + d, r.size), false, _a(color, alpha))


## A alma de pé: contorno, silhueta, faixas e duas pontas soltas que balançam.
func _soul_figure(art: Texture2D, r: Rect2, green: bool, t: float, cover: float, alpha: float) -> void:
	if art == null or alpha <= 0.0:
		return
	var ink: Color = hud.FLOATER_EYE_GREEN if green else Color.BLACK
	if not green:
		_rim(art, r, LINEN.dark, 1.1, alpha)
	_c.draw_texture_rect(art, r, false, _a(ink, alpha))
	if cover > 0.0:
		_wrapped(art, r, func(i: int, n: int, _v: float) -> float: return clampf(cover * (n + 2.5) - i, 0.0, 2.5) / 2.5, 1.0, 1.4, alpha)
	var loose := _seg(cover, 0.75, 1.0)
	if loose > 0.0:
		for side in [-1.0, 1.0]:
			var p := Vector2(r.get_center().x + side * r.size.x * 0.3, r.position.y + r.size.y * (0.42 if side < 0.0 else 0.6))
			var s := sin(t * 2.6 + side)
			_ribbon(p, p + Vector2(side * 10.0, -3.0 + s * 4.0), p + Vector2(side * 15.0, 6.0 - s * 5.0),
				p + Vector2(side * (17.0 + s * 2.0), 12.0 + s * 3.0), 0.0, loose, t * 3.0, 3.2, 4.0, "curl", alpha)


# ------------------------------------------------------------------ composição

func _compose() -> void:
	super._compose()
	var open: Array = []
	var clipped: Array = []  # [área, operação]
	for e in _effects:
		if not DUR.has(e.kind):
			continue
		if e.kind == "ak" and (e.unit as BattleUnit).is_player:
			var card := _unit_rect(e.unit)
			if card.size != Vector2.ZERO:
				clipped.append([card, _front.bind([e])])
				# o contador desce até a etiqueta, que passa da borda do cartão: camada sem recorte
				clipped.append([Rect2(Vector2.ZERO, SIZE), _ak_card_counter.bind(e)])
		elif e.kind == "hetem":
			var card := _hetem_card(e)
			if card.size != Vector2.ZERO:
				var low := slot_pos(card, int(e.slot)).y + 5.0
				var area := Rect2(card.position, Vector2(card.size.x, maxf(card.size.y, low - card.position.y)))
				clipped.append([area, _hetem_inside.bind(e)])
				open.append(e)
		else:
			open.append(e)
	for pair in clipped:
		var inner := _extra_layer(pair[0])
		inner.op = pair[1]
		inner.queue_redraw()
	if open.is_empty():
		return
	var layer := _extra_layer(Rect2(Vector2.ZERO, SIZE))
	layer.op = _front.bind(open)
	layer.queue_redraw()


## Uma camada própria, acima das camadas das outras magias, recortada em `area` (lógico 544×416).
func _extra_layer(area: Rect2) -> Control:
	var used := 0
	for l in _layers:
		if (l.get_parent() as Control).visible:
			used += 1
	while _layers.size() <= used:
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var made := Layer.new()
		made.fx = self
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(made)
		add_child(clip)
		_layers.append(made)
	var layer: Control = _layers[used]
	var holder: Control = layer.get_parent()
	holder.visible = true
	holder.position = area.position
	holder.size = area.size
	layer.position = -area.position
	layer.size = SIZE
	return layer


func _age(e: Dictionary) -> float:
	return time - float(e.at)


func _front(list: Array) -> void:
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	for e in list:
		var t := _age(e)
		match String(e.kind):
			"ak": _ak_front(e, t)
			"mut": _mut_front(e, t)
			"hetem": _hetem_gain(e, t)
			"imiut": _imiut_front(e, t)
			"soul_attack":
				var foe: BattleUnit = e.foe
				var r := _foe_rect(foe)
				if r.size != Vector2.ZERO:
					_slash(r, _seg(t, 0.62, 1.0))
					_threads(r.get_center(), _seg(t, 0.66, 1.1), 18.0, 7)
			"foe_soul":
				var soul: BattleUnit = e.soul
				_slash(soul_rect(soul), _seg(t, 0.62, 1.0))
			"soul_fall": _soul_scraps(e, t)
			"ally_tries": _ally_tries_front(e, t)


## Mural atrás das figuras: o HUD chama antes de desenhar os inimigos.
func draw_back(canvas: CanvasItem) -> void:
	super.draw_back(canvas)
	if _effects.is_empty():
		return
	_c = canvas
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	for e in _effects:
		var t := _age(e)
		if e.kind == "ak" and not (e.unit as BattleUnit).is_player:
			var r := _foe_rect(e.unit)
			var open := _out(_seg(t, 0.0, 0.5)) * (1.0 - _io(_seg(t, 2.45, 3.0)))
			_hcart(cart_box(r), open, VENO, false)
			if not (e.unit as BattleUnit).race == &"floater_eye":
				_rim(_foe_art(e.unit), r, VENO.light, 1.1, open)
		elif e.kind == "mut":
			var foe: BattleUnit = e.unit
			var r := _foe_rect(foe)
			var open := _out(_seg(t, 0.05, 0.45))
			_hcart(cart_box(r), open, LINEN, false, 1.0 - _io(_seg(t, 2.05, 2.4)))
			if foe.race != &"floater_eye" and t < 1.9:
				var pose := foe_pose(foe)
				_rim(_foe_art(foe), _posed(r, pose), PAPYRUS, 1.1, open * (1.0 - _seg(t, 1.3, 1.6)))
	canvas.draw_set_transform(Vector2.ZERO)


## Como a figura do inimigo deve ser desenhada agora: {"offset", "squash", "hidden", "flash"}.
func foe_pose(foe: BattleUnit) -> Dictionary:
	var out := {"offset": Vector2.ZERO, "squash": 1.0, "hidden": false, "flash": false}
	for e in _effects:
		if e.unit != foe:
			continue
		var t := _age(e)
		if e.kind == "mut":
			if t >= 1.9:
				out.hidden = true
				continue
			var offset := Vector2.ZERO
			for n in BOLTS.size():
				var h := _hit(n)
				offset.x += _wobble(t, h, -float(BOLTS[n][0]) * 7.0, 36.0, 11.0)
				offset.y += _wobble(t, h, -float(BOLTS[n][1]) * 4.0, 30.0, 11.0)
				out.squash -= 0.05 * _hump(t, h, h + 0.2)
				var raw := time - float(e.at)
				if raw >= h and raw < h + 0.07:
					out.flash = true
			offset.x += sin(t * 70.0) * 1.4 * _seg(t, 1.65, 1.9)
			out.offset = offset
		elif e.kind == "foe_soul":
			var soul: BattleUnit = e.soul
			var f := _foe_rect(foe)
			var r := soul_rect(soul)
			var k := _lunge(time - float(e.at))
			out.offset = Vector2((r.get_center().x - f.get_center().x) * 0.8 * k,
				(r.end.y - f.end.y) * 0.8 * k - 22.0 * sin(PI * clampf(k, 0.0, 1.0)))
		elif e.kind == "soul_attack" and e.foe == foe:
			pass
	for e in _effects:
		if e.kind == "soul_attack" and e.foe == foe:
			out.offset += Vector2(_wobble(_age(e), SOUL_HIT, 8.0, 34.0, 7.0), 0)
	return out


static func _posed(r: Rect2, pose: Dictionary) -> Rect2:
	var sy: float = pose.squash
	return Rect2(r.position + (pose.offset as Vector2) + Vector2(0, r.size.y * (1.0 - sy)), Vector2(r.size.x, r.size.y * sy))


## O inimigo some da tela enquanto o casulo o substitui (o HUD pergunta antes de desenhar).
func hides(foe: BattleUnit) -> bool:
	return foe_pose(foe).hidden


# ------------------------------------------------------------------ almas em campo

func _imiut_of(soul: BattleUnit) -> Dictionary:
	for e in _effects:
		if e.kind == "imiut" and e.soul == soul:
			return e
	return {}


## Desenha as almas em campo (e a que está caindo); o HUD chama depois dos inimigos.
func draw_souls(canvas: CanvasItem, souls: Array) -> void:
	_c = canvas
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	var clock := time
	for soul: BattleUnit in souls:
		if not _imiut_of(soul).is_empty():
			continue
		var fall := -1.0
		for e in _effects:
			if e.kind == "soul_fall" and e.unit == soul:
				fall = _age(e)
		if not soul.is_alive() and fall < 0.0:
			continue
		var r := soul_rect(soul)
		r.position.y += sin(clock * 2.4) * 1.3
		r.position += hud.shake_offset(soul)
		var cover := 1.0
		var alpha := 1.0
		for e in _effects:
			if e.kind == "soul_attack" and e.unit == soul:
				var foe := _foe_rect(e.foe)
				var k := _lunge(_age(e))
				r.position += Vector2((foe.get_center().x - r.get_center().x) * 0.8 * k,
					(foe.position.y + foe.size.y * 0.75 - r.get_center().y) * 0.8 * k - 26.0 * sin(PI * clampf(k, 0.0, 1.0)))
		if fall >= 0.0:
			# o fim do "inimigo a ataca" do HTML (t de 0,66 s em diante)
			var f := fall + SOUL_HIT
			r.position += Vector2(_wobble(f, SOUL_HIT, 9.0, 30.0, 5.0), _in(_seg(f, 1.25, 2.1)) * 20.0)
			alpha = 1.0 - _io(_seg(f, 1.35, 2.15))
			cover = 1.0 - _io(_seg(f, 0.85, 1.75))
		_soul_figure(art_of(soul.sprite_path), r, soul.race == &"floater_eye", clock, cover, alpha)
		if alpha > 0.0:
			_text("HP %d" % soul.current_hp, Vector2(r.get_center().x, r.position.y - 3.0), _a(Color("ff9c98"), alpha), 8, true, HORIZONTAL_ALIGNMENT_CENTER)
	canvas.draw_set_transform(Vector2.ZERO)


func _soul_scraps(e: Dictionary, age: float) -> void:
	var soul: BattleUnit = e.unit
	var r := soul_rect(soul)
	var t := age + SOUL_HIT
	for i in 11:
		var born := 0.85 + i * 0.07
		var k := _seg(t, born, born + 0.85)
		if k <= 0.0 or k >= 1.0:
			continue
		var side := 1.0 if i % 2 == 1 else -1.0
		var y0 := r.position.y + r.size.y * (1.0 - i / 11.0)
		var x := r.get_center().x + side * (6.0 + 26.0 * _out(k))
		var y := minf(r.end.y + 2.0, y0 - 12.0 * sin(PI * minf(1.0, k * 1.6)) + (r.end.y - y0) * _in(k))
		var a := side * k * (2.5 + i % 3)
		var alpha := 1.0 - _seg(k, 0.7, 1.0)
		_use(Transform2D(a, Vector2(x, y)))
		_poly(_pts([[-9, -2], [9, -3], [8, 1], [-8, 2]]), _a(LINEN.main, alpha), _a(INK, alpha), 0.8)
		_line(_pts([[-8, -0.6], [8, -1.4]]), _a(LINEN.light, alpha), 0.6)
		_use(Transform2D.IDENTITY)


func _ally_tries_front(e: Dictionary, t: float) -> void:
	var r := soul_rect(e.unit)
	var come := _out(_seg(t, 0.0, 0.4))
	var jx := _wobble(t, 0.42, 6.0, 44.0, 6.0)
	var c := r.get_center() + Vector2(jx, 0)
	var pad := lerpf(26.0, 6.0, come)
	var alpha := come * (1.0 - _seg(t, 1.35, 1.7))
	if alpha <= 0.0:
		return
	_box(Rect2(r.position.x - pad + jx, r.position.y - pad, r.size.x + pad * 2.0, r.size.y + pad * 1.6), null, Color(0.94, 0.88, 0.89, 0.75 * alpha))
	for stroke in [[Vector2(-11, -11), Vector2(11, 11), 0.4, 0.55], [Vector2(11, -11), Vector2(-11, 11), 0.55, 0.7]]:
		var k := _out(_seg(t, stroke[2], stroke[3]))
		if k <= 0.0:
			continue
		var a: Vector2 = c + stroke[0]
		var b: Vector2 = c + (stroke[0] as Vector2).lerp(stroke[1], k)
		_line(PackedVector2Array([a, b]), _a(INK, alpha), 5.0)
		_line(PackedVector2Array([a, b]), _a(Color("ff4a3d"), alpha), 2.5)


# ------------------------------------------------------------------ AK

func _ak_front(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var on_card := unit.is_player
	var r := _unit_rect(unit) if on_card else _foe_rect(unit)
	if r.size == Vector2.ZERO:
		return
	var open := _out(_seg(t, 0.0, 0.5)) * (1.0 - _io(_seg(t, 2.45, 3.0)))
	if on_card:
		_hcart(r, open, VENO, true)  # sobre o cartão (no HTML ele ficava escondido atrás)
	var rise := _io(_seg(t, 0.2, 1.1))
	var drain := _io(_seg(t, 2.35, 3.15))
	var area := r if on_card else Rect2(lerpf(r.position.x - 26.0, r.position.x - 6.0, drain), r.position.y, lerpf(r.size.x + 52.0, r.size.x + 12.0, drain), r.size.y + 16.0)
	var base := r.end.y + (0.0 if on_card else 8.0)
	var tooth := 7.0 if on_card else lerpf(11.0, 6.0, drain)
	var amp := 2.5 if on_card else lerpf(4.0, 2.0, drain)
	var surge := 1.0 + 0.08 * sin(t * 7.0)
	for h in AK_HITS:
		surge += 0.18 * _hump(t, h, h + 0.3)
	var high := (3.0 if on_card else 46.0) * rise * surge
	var stay := r.end.y - 3.0 if on_card else r.end.y + 4.0
	var top := lerpf(base - high, stay, drain)
	if rise > 0.0 and t < AK_SETTLED:
		var back := (1.0 - drain) * rise
		if back > 0.02:
			_water(area, top - high * 0.12 * (1.0 - drain), 1.4 if on_card else amp, tooth, high * (1.0 - drain) + (3.0 if on_card else 8.0), t * 26.0, AQUA.dark, AQUA.main, r if on_card else Rect2())
		_water(area, lerpf(base - high * 0.55, stay, drain), 1.4 if on_card else amp, tooth,
			lerpf(high * 0.55 + (3.0 if on_card else 6.0), 4.0 if on_card else 5.0, drain), lerpf(-t * 20.0, t * 8.0, drain), VENO.dark, VENO.main, r if on_card else Rect2())
		for i in 3:
			for side in 2:
				var grow := _back(_seg(t, 0.35 + i * 0.12, 1.05 + i * 0.12)) * (1.0 - _in(_seg(t, 2.3 + (3 - i) * 0.07, 2.75 + (3 - i) * 0.07)))
				if grow <= 0.02:
					continue
				var x := area.end.x - 5.0 - i * 7.0 if side == 1 else area.position.x + 5.0 + i * 7.0
				var sway := sin(t * 3.4 + i * 1.3 + side * 2.0) * 2.2
				_reed(x, base + 2.0, ((6.0 - i) if on_card else (52.0 - i * 11.0)) * grow, (-1.0 if side == 1 else 1.0) * (3.0 + i) + sway)
	var mid := Vector2(r.end.x - 34.0, r.position.y + 22.0) if on_card else Vector2(r.get_center().x, r.position.y + r.size.y * 0.36)
	for i in AK_HITS.size():
		var hit := AK_HITS[i]
		var off: float = ([-8.0, 8.0, 0.0] if on_card else [-18.0, 17.0, 0.0])[i]
		var at := mid + Vector2(off, 0.0 if on_card else [0.0, 16.0, 32.0][i])
		var k := _seg(t, hit - 0.48, hit)
		if k > 0.0 and k < 1.0:
			var from_y := r.position.y + 3.0 if on_card else r.position.y - 40.0
			_drop(Vector2(at.x, lerpf(from_y, at.y, _in(k) * 0.8 + k * 0.2)), (0.9 if on_card else 1.6) * minf(1.0, k * 4.0), VENO.main)
		_splash(at, _seg(t, hit, hit + 0.5), 11.0 if on_card else 26.0)
	if not on_card:
		_ak_counter(e, t)
	var settle := _seg(_io(_seg(t, AK_FLY, AK_SETTLED)), 0.45, 1.0)
	if settle > 0.0 and t < AK_SETTLED:
		if on_card:
			_ak_card_water(unit, r, t, settle)
		else:
			_ak_foe_water(unit, r, t, settle)


func _ak_card_counter(e: Dictionary) -> void:
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	_ak_counter(e, _age(e))


## O número de gotas: cresce a cada impacto e depois voa até a etiqueta VENOM.
func _ak_counter(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var on_card := unit.is_player
	var r := _unit_rect(unit) if on_card else _foe_rect(unit)
	if r.size == Vector2.ZERO:
		return
	var count := 0
	for h in AK_HITS:
		if t >= h:
			count += 1
	if count == 0:
		return
	var from := Vector2(r.end.x - 40.0, r.position.y + 22.0) if on_card else Vector2(r.get_center().x, r.position.y - 2.0)
	var to := Vector2(r.end.x - 44.0, r.position.y + 22.0) if on_card else Vector2(r.get_center().x + 7.0, r.end.y + 18.0)
	var go := _io(_seg(t, AK_FLY, AK_SETTLED))
	# D-210 (criador 2026-11-30): o contador voa até a etiqueta VENOM, que já guarda o lugar para ele.
	var venom: Rect2 = hud.status_badge_rect(unit, "venom") if t >= AK_FLY else Rect2()
	if venom.size != Vector2.ZERO:
		to = venom.get_center()
	var at := from.lerp(to, go) - Vector2(0, 0.0 if on_card else 20.0 * sin(PI * go))
	var pop := 1.0 + (0.25 if on_card else 0.55) * (1.0 - _out(_seg(t, AK_HITS[count - 1], AK_HITS[count - 1] + 0.28)))
	var s := (9.0 if on_card else 17.0) * pop
	var fade := 1.0 - _seg(t, AK_SETTLED - 0.1, AK_SETTLED)  # chega inteiro e vira a etiqueta
	if fade > 0.0:
		_box(Rect2(at - Vector2(s, s) / 2.0, Vector2(s, s)), _a(PAPYRUS, fade), _a(INK, fade), 1.3)
		_text(str(count), at + Vector2(0, (2.7 if on_card else 4.5) * pop), _a(INK, fade), int(round((7.5 if on_card else 12.0) * pop)), true, HORIZONTAL_ALIGNMENT_CENTER)


## Faixa de água aparada à área (e ao cartão, quando o alvo é um aliado).
func _water(area: Rect2, y: float, amp: float, tooth: float, thick: float, phase: float, fill: Color, top: Color, clip: Rect2) -> void:
	var up := PackedVector2Array()
	var x := area.position.x - tooth * 4.0 + fposmod(phase, tooth * 2.0)
	var i := 0
	while x <= area.end.x + tooth * 2.0:
		up.append(Vector2(x, y + (amp if i % 2 == 1 else -amp)))
		i += 1
		x += tooth
	var band := up.duplicate()
	band.append(Vector2(up[up.size() - 1].x, y + thick))
	band.append(Vector2(up[0].x, y + thick))
	var window := Rect2(area.position.x, y - amp - 2.0, area.size.x, thick + amp * 2.0 + 4.0)
	if clip.size != Vector2.ZERO:
		window = window.intersection(clip)
	if window.size.x <= 0.0 or window.size.y <= 0.0:
		return
	var frame := PackedVector2Array([window.position, Vector2(window.end.x, window.position.y), window.end, Vector2(window.position.x, window.end.y)])
	for piece in Geometry2D.intersect_polygons(band, frame):
		_poly(piece, fill, INK, 1.0)
	for crest in Geometry2D.intersect_polyline_with_polygon(up, frame):
		_line(crest, top, 1.1)


func _ak_running(unit: BattleUnit) -> bool:
	for e in _effects:
		if e.kind == "ak" and e.unit == unit and _age(e) < AK_SETTLED:
			return true
	return false


## A água do SLOW sob a figura (o rótulo e o veneno são etiquetas na fileira, D-210).
func _ak_foe_water(unit: BattleUnit, r: Rect2, t: float, alpha := 1.0) -> void:
	if unit.slow_ends_round:
		_water(Rect2(r.position.x - 6.0, r.end.y + 4.0, r.size.x + 12.0, 10.0), r.end.y + 4.0, 2.0, 6.0, 5.0, t * 8.0,
				_a(VENO.dark, alpha), _a(VENO.main, alpha), Rect2())


func _ak_card_water(unit: BattleUnit, r: Rect2, t: float, alpha := 1.0) -> void:
	if unit.slow_ends_round:
		_water(r, r.end.y - 3.0, 1.4, 5.0, 4.0, t * 6.0, _a(VENO.dark, alpha), _a(VENO.main, alpha), r)


func draw_foe_marks(canvas: CanvasItem, unit: BattleUnit, art: Rect2) -> void:
	super.draw_foe_marks(canvas, unit, art)
	if not unit.is_alive() or _ak_running(unit) or not unit.slow_ends_round:
		return
	_c = canvas
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	_ak_foe_water(unit, art, time)
	canvas.draw_set_transform(Vector2.ZERO)


func draw_card_marks(canvas: CanvasItem, unit: BattleUnit, card: Rect2) -> void:
	draw_soul_row(canvas, unit, card)
	canvas.draw_set_transform(Vector2.ZERO)


func draw_card_water(canvas: CanvasItem, unit: BattleUnit, card: Rect2, shift: Vector2) -> void:
	if not unit.is_alive() or _ak_running(unit) or not unit.slow_ends_round:
		return
	_c = canvas
	_base = Transform2D(0.0, shift)
	_use(Transform2D.IDENTITY)
	_ak_card_water(unit, card, time)
	_base = Transform2D.IDENTITY
	canvas.draw_set_transform(shift)


func card_row_reserve(unit: BattleUnit) -> float:
	var count := (unit.get_meta("souls", []) as Array).size()
	return count * SOUL_STEP + 2.0 if count > 0 else 0.0


func mark_pending(unit: BattleUnit, id: String) -> bool:
	if id in ["venom", "slow_water"]:
		return _ak_running(unit)
	return super.mark_pending(unit, id)


func mark_arriving(unit: BattleUnit, id: String) -> bool:
	if id in ["venom", "slow_water"]:
		for e in _effects:
			if e.kind == "ak" and e.unit == unit and _age(e) >= AK_FLY and _age(e) < AK_SETTLED:
				return true
	return super.mark_arriving(unit, id)


## Almas guardadas: fileira de esferas abaixo do cartão do Anpu (meta "souls").
func draw_soul_row(canvas: CanvasItem, unit: BattleUnit, card: Rect2) -> void:
	if not unit.has_meta("souls"):
		return
	draw_soul_spheres(canvas, unit, card, (unit.get_meta("souls") as Array).size(), hud.shake_offset(unit))


## Também usado pelo mapa (fora de combate).
func draw_soul_spheres(canvas: CanvasItem, unit: BattleUnit, card: Rect2, count: int, shift := Vector2.ZERO,
		base := Transform2D.IDENTITY) -> void:
	_c = canvas
	_base = base
	_use(Transform2D.IDENTITY)
	for i in count:
		var born := 1.0
		for e in _effects:
			if e.kind == "mut" and e.get("anpu") == unit and int(e.slot) == i:
				born = 0.0 if _age(e) < MUT_KEEP else _back(_seg(_age(e), 3.35, 3.65))
		if born > 0.0:
			_sphere(slot_pos(card, i) + shift, 3.4 * (0.4 + 0.6 * born), float(i))
	canvas.draw_set_transform(Vector2.ZERO)


## Item 9 (aprovado pelo criador 2026-12-01 — Opção B com ponta entalhada / 2 pontas):
## 2 faixas de linho com ponta de 2 entalhes (notch) nos cantos inferiores do inimigo elegível ao MUT,
## em animação 100% fluida contínua (D-221) e paleta LINEN. Esconde enquanto o próprio MUT já está rodando nesse alvo.
func draw_mut_bands(canvas: CanvasItem, unit: BattleUnit, art: Rect2, seed_phase: float = 0.0) -> void:
	for e in _effects:
		if e.kind == "mut" and e.get("unit") == unit:
			return
	_c = canvas
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	var qt := time
	var c := art.get_center()
	var corners: Array = [[-1.0, 1.0, 3.1], [1.0, 1.0, 4.6]]
	for b in corners:
		var sx: float = float(b[0])
		var sy: float = float(b[1])
		var ph: float = float(b[2]) + seed_phase
		var reach := 18.0 + sin(qt * 4.5 + ph) * 2.8
		var a := Vector2(c.x + sx * (art.size.x * 0.5 + 5.0), c.y + sy * (art.size.y * 0.5 + 4.0))
		var end := Vector2(c.x + sx * (art.size.x * 0.5 - 7.0), c.y + sy * (art.size.y * 0.5 - reach))
		var c1 := Vector2(a.x - sx * 6.0, a.y - sy * (reach * 0.3))
		var c2 := Vector2(end.x + sx * 8.0, end.y + sy * 4.0)
		_ribbon(a, c1, c2, end, 0.0, 1.0, qt * 6.0 + ph, 4.8, 1.8, "notch", 0.96)
	canvas.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ MUT

func _mut_front(e: Dictionary, t: float) -> void:
	var foe: BattleUnit = e.unit
	var r := _foe_rect(foe)
	var art := _foe_art(foe)
	if r.size == Vector2.ZERO or art == null:
		return
	var c := r.get_center()
	var box := cart_box(r)
	var pose := foe_pose(foe)
	var fx_offset: Vector2 = pose.offset
	var live := _posed(r, pose)
	var morph := _in(_seg(t, 1.9, 2.45))
	if t >= 1.9 and t < 2.45:
		_cocoon(_morph(art, r, morph, c, 15.0, 3.0), morph, 1.0)
	var cover := func(_i: int, _n: int, v: float) -> float:
		var best := _seg(t, 1.36 + (1.0 - v) * 0.26, 1.6 + (1.0 - v) * 0.26)
		for n in BOLTS.size():
			var d := absf(v - float(BOLTS[n][3]))
			if d < 0.2:
				var s := _hit(n) + d * 0.8
				best = maxf(best, _seg(t, s, s + 0.22))
		return best
	if t >= _hit(0) and t < 2.07:
		_wrapped(art, live, cover, 3.0, 0.0, 1.0 - _seg(t, 1.9, 2.07))
	var release := _in(_seg(t, 1.85, 2.25))
	for n in BOLTS.size():
		var sx := float(BOLTS[n][0])
		var sy := float(BOLTS[n][1])
		var out := _launch(n)
		var h := _hit(n)
		var a := Vector2(box.position.x + 3.0 if sx < 0.0 else box.end.x - 3.0, box.position.y + 6.0 if sy < 0.0 else box.end.y - 6.0)
		var end := Vector2(c.x + float(BOLTS[n][2]) * r.size.x, r.position.y + float(BOLTS[n][3]) * r.size.y)
		if t >= h:
			end += fx_offset
		if t >= out and release < 1.0:
			var head := pow(_seg(t, out, h), 1.5)
			var taut := 1.0 - _out(_seg(t, h, h + 0.35))
			var shake := _wobble(t, h, 9.0, 30.0, 8.0) if t >= h else 0.0
			var d := end - a
			var norm := Vector2(-d.y, d.x).normalized()
			var bow := sx * sy * (6.0 + 10.0 * (1.0 - taut)) + shake
			_ribbon(a, a + d * 0.33 + norm * bow, a + d * 0.67 - norm * bow * 0.6, end, release * 0.97, maxf(0.02, head), t * 10.0 + n,
				6.5, 2.0 * (1.0 - taut) if t >= h else 0.8, "spear" if t < h else "")
		_burst(a, _seg(t, out, out + 0.22), 9.0)
	for n in BOLTS.size():
		var h := _hit(n)
		var at := Vector2(c.x + float(BOLTS[n][2]) * r.size.x, r.position.y + float(BOLTS[n][3]) * r.size.y)
		_burst(at, _seg(t, h, h + 0.3), 19.0 + (6.0 if n == BOLTS.size() - 1 else 0.0))
		_threads(at, _seg(t, h, h + 0.38), 13.0, 7)
	_burst(c, _seg(t, 2.43, 2.73), 34.0)
	if t >= 2.45 and t < 2.65:
		_sphere(c, 15.0 * (1.0 + 0.7 * sin(PI * _seg(t, 2.45, 2.65))), t * 3.0)
	_threads(c, _seg(t, 2.45, 2.95), 22.0)
	var card := _card_of(e.anpu)
	if card.size == Vector2.ZERO:
		return
	var slot := int(e.slot)
	var dest := card.get_center() if slot < 0 else slot_pos(card, slot)
	var small := 8.0 if slot < 0 else 3.4
	if t >= 2.65 and t < MUT_KEEP:
		var path := func(k: float) -> Vector2: return _bez(c, Vector2(minf(c.x, dest.x) - 80.0, c.y - 90.0), dest, k)
		var k := _io(_seg(t, 2.65, MUT_KEEP))
		var at: Vector2 = path.call(k)
		_trail(path, k, lerpf(13.0, small, k))
		if not LOG.has_point(at):
			_sphere(at, lerpf(15.0, small, k), t * 7.0)
	if t >= MUT_KEEP:
		var k := _seg(t, MUT_KEEP, 3.7)
		if k < 1.0:
			var radius := small + 10.0 * _out(k)
			_poly(_ngon(dest, radius, radius, 10), null, _a(PAPYRUS, 1.0 - k), 1.3)


# ------------------------------------------------------------------ HETEM SEK

func _hetem_card(e: Dictionary) -> Rect2:
	return e.card if (e.card as Rect2).size != Vector2.ZERO else _card_of(e.unit)


## Tudo o que acontece dentro da janela do Anpu (recortado nela).
func _hetem_inside(e: Dictionary) -> void:
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	var t := _age(e)
	var card := _hetem_card(e)
	if card.size == Vector2.ZERO:
		return
	var c := card.get_center()
	var from := slot_pos(card, int(e.slot))
	var move := _io(_seg(t, 0.0, 0.6))
	var squeeze := _in(_seg(t, 0.55, 1.2))
	# os ganhos ficam dentro da janela: o quadro só fecha quando eles saem
	_hcart(card, _out(_seg(t, 0.0, 0.45)) * (1.0 - _io(_seg(t, 2.7, HETEM_END))), LINEN, true)
	if t < 1.2:
		var at := _bez(from, Vector2(from.x + 30.0, c.y - 14.0), c, move)
		var x := at.x + sin(t * 66.0) * 2.0 * squeeze
		var radius := lerpf(3.4, 15.0, move) + sin(t * 11.0) * 0.8
		_sphere(Vector2(x, at.y), radius, t * 5.0, Vector2(1.0 - squeeze * 0.45, 1.0 + squeeze * 0.18))
		if t > 0.8:
			var k := _seg(t, 0.8, 1.18)
			for d in [Vector2(-1, -0.5), Vector2(1, 0.4), Vector2(0.1, 1), Vector2(-0.3, -1)]:
				_line(PackedVector2Array([Vector2(x, at.y), Vector2(x + d.x * 6.0 * k + 2.0, at.y + d.y * 6.0 * k), Vector2(x + d.x * 13.0 * k, at.y + d.y * 12.0 * k)]), INK, 1.4)
	var shut := squeeze if t < 1.2 else 1.0 - _out(_seg(t, 1.25, 1.75))
	if t > 0.5 and t < 1.75:
		for side in [-1.0, 1.0]:
			var jx: float = c.x + side * lerpf(80.0, 5.0, shut)
			_poly(_pts([[jx, c.y - 20], [jx + side * 22, c.y - 20], [jx + side * 22, c.y + 20], [jx, c.y + 20], [jx - side * 7, c.y + 10], [jx, c.y], [jx - side * 7, c.y - 10]]), Color("17101a"), LINEN.main, 1.4)
	if t >= 1.2 and t < 2.2:
		var out := _out(_seg(t, 1.2, 1.6))
		var home := _in(_seg(t, 1.6, 2.2))
		for i in 18:
			var a := float(i) / 18.0 * TAU + 0.3
			var far := 24.0 + (i % 4) * 11.0
			var o := Vector2(c.x + cos(a) * far * 1.8 * out, c.y + sin(a) * far * 0.55 * out + 5.0 * out * out)
			var goal := Vector2(card.position.x + (24.0 if i % 2 == 1 else 66.0), card.position.y + 32.0)
			var p := o.lerp(goal, home)
			var s := (3.0 + (i % 3) * 1.6) * (1.0 - home * 0.75)
			var spin := (t - 1.2) * (7.0 + i % 5) + i
			_poly(PackedVector2Array([p + Vector2(cos(spin), sin(spin)) * s, p + Vector2(cos(spin + 2.2), sin(spin + 2.2)) * s,
				p + Vector2(cos(spin + 4.1), sin(spin + 4.1)) * s * 0.7]), LINEN.main if i % 2 == 1 else LINEN.light, INK, 0.8)
	var flash := _hump(t, 1.18, 1.38)
	if flash > 0.0:
		_box(card, _a(PAPYRUS, flash * 0.25))


## Base dos textos "+HP" e "+EN" na idade `t`: um por linha, centrados na janela, subindo um pouco.
static func hetem_gain_points(card: Rect2, t: float) -> Array[Vector2]:
	var lift := 14.0 - _out(_seg(t, 1.9, 2.8)) * 14.0
	var mid := card.get_center()
	return [Vector2(mid.x, mid.y - 4.0 + lift * 0.5), Vector2(mid.x, mid.y + 10.0 + lift * 0.5)]


## Os ganhos ficam DENTRO da janela, no mapa e na batalha (criador 2026-11-29, D-206: acima dela
## passavam sobre o nome da zona e sobre o Battle Log).
func _hetem_gain(e: Dictionary, t: float) -> void:
	var card := _hetem_card(e)
	if card.size == Vector2.ZERO:
		return
	var gain: Vector2i = e.gain
	if t >= HETEM_HEAL:
		var alpha := minf(_seg(t, 1.9, 2.05), 1.0 - _seg(t, 2.7, HETEM_END))
		if alpha > 0.0:
			var at := hetem_gain_points(card, t)
			_text("+%d HP" % gain.x, at[0], _a(Color("8be8a8"), alpha), 11, true, HORIZONTAL_ALIGNMENT_CENTER)
			_text("+%d EN" % gain.y, at[1], _a(Color("9cc2ff"), alpha), 11, true, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ IMIUT

func _imiut_front(e: Dictionary, t: float) -> void:
	var soul: BattleUnit = e.soul
	var art := art_of(soul.sprite_path)
	var card := _card_of(e.unit)
	if art == null or card.size == Vector2.ZERO:
		return
	var r := soul_rect(soul)
	var c := r.get_center()
	var from := slot_pos(card, int(e.slot))
	_hcart(Rect2(r.position.x - 9.0, r.position.y - 8.0, r.size.x + 18.0, r.size.y + 14.0),
		_out(_seg(t, 0.95, 1.4)) * (1.0 - _io(_seg(t, 2.65, 3.1))), LINEN, false)
	var path := func(k: float) -> Vector2: return _bez(from, Vector2(minf(from.x, c.x) - 40.0, minf(from.y, c.y) - 110.0), c, k)
	if t < 1.2:
		var lift := _back(_seg(t, 0.0, 0.25))
		var k := _io(_seg(t, 0.2, 1.2))
		var at: Vector2 = path.call(k)
		var radius := lerpf(3.4, 12.0, maxf(k, lift * 0.6))
		_trail(path, k, radius * 0.85)
		if not LOG.has_point(at):
			_sphere(at, radius, t * 7.0)
	var open := _io(_seg(t, 1.2, 1.9))
	if t >= 1.2 and t < 2.1:
		_cocoon(_morph(art, r, 1.0 - open, c, 12.0, 1.5), 1.0 - open, 1.0 - _seg(t, 1.8, 2.1))
	_threads(c, _seg(t, 1.2, 1.7), 14.0)
	if t >= 1.75:
		var clock := time
		var rr := Rect2(r.position + Vector2(0, sin(clock * 2.4) * 1.3 * _seg(t, 2.8, 3.2)), r.size)
		_soul_figure(art, rr, soul.race == &"floater_eye", clock, _seg(t, 2.0, 2.9), _seg(t, 1.75, 2.05))
		if t >= 2.85:
			var pop := _back(_seg(t, 2.85, 3.2))
			_text("HP 1", Vector2(c.x, rr.position.y - 3.0), Color("ff9c98"), int(round(8.0 * maxf(0.1, pop))), true, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ cursor do MUT e ficha das almas

## Alvo do MUT: HP sobre o cursor; branco quando pode, cinza quando não.
func draw_mut_cursor(canvas: CanvasItem, foe: BattleUnit, ok: bool) -> void:
	var r := _foe_rect(foe)
	if r.size == Vector2.ZERO:
		return
	_c = canvas
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	var x := r.get_center().x
	var y := r.position.y - 8.0
	_poly(_pts([[x - 6, y - 8], [x + 6, y - 8], [x, y]]), Color.WHITE if ok else Color("6d6468"), INK, 1.0)
	_text("%d/%d" % [foe.current_hp, foe.stats.max_hp], Vector2(x, y - 12.0), Color.WHITE if ok else Color("9a9094"), 9, true, HORIZONTAL_ALIGNMENT_CENTER)
	canvas.draw_set_transform(Vector2.ZERO)


## Ficha da alma sob o cursor, ao lado do menu.
func draw_soul_sheet(canvas: CanvasItem, soul: Dictionary, at: Vector2) -> void:
	_c = canvas
	_base = Transform2D.IDENTITY
	_use(Transform2D.IDENTITY)
	var w := Rect2(at, Vector2(116, 66))
	_box(w, Color(0.039, 0.016, 0.027, 0.9), Color(0.94, 0.88, 0.89, 0.55))
	var st: Dictionary = soul.stats
	var prays := bool(soul.get("prays", false))
	_text(String(soul.name).to_upper(), at + Vector2(6, 11), Color("d8b36a"), 8, true, HORIZONTAL_ALIGNMENT_LEFT)
	_text("HP 1/%d" % int(st.max_hp), at + Vector2(6, 23), Color("ff9c98"), 8, true, HORIZONTAL_ALIGNMENT_LEFT)
	var second := "PP %d" % int(soul.get("pp", 0)) if prays else "EN %d" % int(soul.get("en", 0))
	_text(second, at + Vector2(62, 23), Color("a6c6ff"), 8, true, HORIZONTAL_ALIGNMENT_LEFT)
	var cells := [["ATK", "atk", 6, 36], ["MAK", "mak", 62, 36], ["DEF", "defense", 6, 48], ["MEF", "mef", 62, 48], ["AGI", "agi", 6, 60]]
	for cell in cells:
		_text("%s %d" % [cell[0], int(st[cell[1]])], at + Vector2(cell[2], cell[3]), Color("f8f1ea"), 8, false, HORIZONTAL_ALIGNMENT_LEFT)
	canvas.draw_set_transform(Vector2.ZERO)
