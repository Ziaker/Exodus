class_name AnpuGlyphFX
extends RefCounted
## VFX das rezas hieroglíficas do Anpu (criador 2026-12-03): Seti/Sesher (T11), Hema/Aton Hema (N5) e Talqa Kora (T22).
## Cada efeito é tipografia: glifos da fonte NewGardiner (OFL 1.1) desenhados como formas chapadas, 100% 2D e fluidas
## (D-140 / D-221), sem gradiente, sem arco, sem hebraico; #ffd84a só no ZAHAV. Porte 1:1 dos protótipos aprovados em
## docs/vfx_refs/anpu_prayers/ (anpu_seti_c.html, anpu_hema_opcoes.html aba D, anpu_talqa_opcoes.html aba A).
## O conjurador é sempre a origem do efeito (cartão quando é aliado, figura quando é inimigo).

const FONT_PATH := "res://assets/fonts/newgardiner/NewGardiner.ttf"
const INK := Color("0a0608")
const GOLD := Color("ffd84a")
const D2R := PI / 180.0

const PAL_SETI := {"main": Color("a8693c"), "dark": Color("2a1810"), "accent": Color("9c2d35"), "light": Color("d4c198"),
	"stone": Color("1b1512"), "grain": Color(0.831, 0.757, 0.596, 0.06)}
const PAL_HEMA := {"main": Color("2e6c8a"), "dark": Color("143347"), "accent": Color("c9d7cf"), "light": Color("c9d7cf"),
	"stone": Color("0f1b24"), "grain": Color(0.788, 0.843, 0.812, 0.06)}
const PAL_TALQA := {"main": Color("638029"), "dark": Color("1d260b"), "accent": Color("cfd696"), "light": Color("cfd696"),
	"stone": Color("1a180f"), "grain": Color(0.812, 0.839, 0.588, 0.06)}

## Centro da tinta de cada glifo em em (da origem esquerda/linha de base), medido na fonte.
const GLYPHS := {
	"T11": {"ch": 0x13315, "cx": 0.494, "cy": 0.107},
	"N5": {"ch": 0x131F3, "cx": 0.227, "cy": 0.229},
	"T22": {"ch": 0x13322, "cx": 0.1555, "cy": 0.499},
}
## [dx, dy, giro em graus, tamanho, cor (0 acento, 1 principal, 2 clara)] das 12 peças da flecha-mosaico.
const SETI_MOS := [[-72, 0, 0, 34, 1], [-42, 0, 0, 34, 1], [-12, 0, 0, 34, 1], [18, 0, 0, 34, 1], [46, 0, 0, 32, 0],
	[45, 13, -37, 38, 0], [45, -13, 37, 38, 0], [36, 7, -37, 26, 0], [36, -7, 37, 26, 0], [28, 0, 90, 46, 0],
	[-92, 9, -45, 26, 2], [-92, -9, 45, 26, 2]]

static var _font: FontFile = null

var fx: Node2D


func _init(owner_fx: Node2D) -> void:
	fx = owner_fx


# ------------------------------------------------------------------ utilidades

static func font() -> FontFile:
	if _font == null:
		var bytes := FileAccess.get_file_as_bytes(FONT_PATH)
		if bytes.is_empty():
			push_warning("AnpuGlyphFX: fonte NewGardiner ausente em " + FONT_PATH)
			return null
		_font = FontFile.new()
		_font.data = bytes
	return _font


static func seg(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)


static func lerpk(a: float, b: float, k: float) -> float:
	return a + (b - a) * clampf(k, 0.0, 1.0)


static func e_in(k: float) -> float:
	return k * k * k


static func e_out(k: float) -> float:
	return 1.0 - pow(1.0 - k, 3.0)


static func e_io(k: float) -> float:
	return 4.0 * k * k * k if k < 0.5 else 1.0 - pow(-2.0 * k + 2.0, 3.0) / 2.0


static func e_back(k: float) -> float:
	return 1.0 + 2.7 * pow(k - 1.0, 3.0) + 1.7 * pow(k - 1.0, 2.0)


static func wob(t: float, at: float, amp: float, f: float = 44.0, fall: float = 12.0) -> float:
	return 0.0 if t < at else sin((t - at) * f) * amp * exp(-(t - at) * fall)


## Tempo efetivo: congela 0,07 s no impacto (hit-stop).
static func te(t: float, hit: float) -> float:
	if t < hit:
		return t
	return hit if t < hit + 0.07 else t - 0.07


static func rnd(i: float) -> float:
	var v := sin(i * 12.9898 + 1.3) * 43758.5453
	return v - floor(v)


static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * clampf(a, 0.0, 1.0))


## Um glifo como forma: halo de tinta (e dourado no ZAHAV) sob o preenchimento; centrado pela tinta.
func glyph(name: String, p: Vector2, size: float, rot: float, col: Color, al: float = 1.0, flip: bool = false,
		halo: float = -1.0, gold: bool = false) -> void:
	if size < 3.0 or al <= 0.0:
		return
	var f := font()
	if f == null:
		return
	var d: Dictionary = GLYPHS[name]
	var xf := Transform2D(rot, p)
	if flip:
		xf = xf.scaled_local(Vector2(-1.0, 1.0))
	fx._use(xf)
	var origin := Vector2(-float(d.cx) * size, float(d.cy) * size)
	var txt := String.chr(int(d.ch))
	var fs := maxi(3, int(round(size)))
	var th := maxf(0.8, size * 0.012)
	var ink_w := th + (halo if halo >= 0.0 else maxf(2.4, size * 0.03))
	var c: CanvasItem = fx._c
	if gold:
		var gw := th + (2.0 if size < 26.0 else (3.8 if size < 50.0 else maxf(4.0, size * 0.06)))
		c.draw_string_outline(f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(1, int(ceil(gw * 0.5))), with_alpha(GOLD, al))
	c.draw_string_outline(f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(1, int(ceil(ink_w * 0.5))), with_alpha(INK, al))
	c.draw_string(f, origin, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, with_alpha(col, al))


# ------------------------------------------------------------------ geometria

## sc: ally (alvo é cartão), k (escala), aim, origin (conjurador), box (alvo), mark (etiqueta do conjurador).
static func unit_of(a: Vector2, b: Vector2) -> Dictionary:
	var d := b - a
	var l := maxf(0.001, d.length())
	return {"ux": d.x / l, "uy": d.y / l, "ang": atan2(d.y, d.x), "len": l}


static func duration(skill: StringName, rep: bool) -> float:
	match skill:
		&"seti": return 2.3
		&"sesher": return 1.9
		&"hema", &"aton_hema": return 2.0
	return 2.3 if rep else 1.7


static func hit_time(skill: StringName) -> float:
	match skill:
		&"seti": return 1.45
		&"sesher": return 0.7
		&"hema", &"aton_hema": return 0.7
	return 0.58


static func palette(skill: StringName) -> Dictionary:
	match skill:
		&"seti", &"sesher": return PAL_SETI
		&"hema", &"aton_hema": return PAL_HEMA
	return PAL_TALQA


## layer: "travel" (carga + voo), "impact" (impacto) ou "all".
func draw(e: Dictionary, sc: Dictionary, t: float, layer: String) -> void:
	var skill: StringName = e.skill
	var z := bool(e.get("z", false))
	var pal := palette(skill)
	var travel := layer == "travel" or layer == "all"
	var impact := layer == "impact" or layer == "all"
	match skill:
		&"seti", &"sesher": _seti(sc, t, z, pal, travel, impact)
		&"hema", &"aton_hema": _hema(sc, t, z, pal, travel, impact)
		_: _talqa(sc, t, bool(e.get("rep", false)), pal, travel, impact)


## Etiqueta persistente de MAK no conjurador (Hema/Aton Hema, só quando o ponteiro acertou o POINT).
func draw_marks(e: Dictionary, sc: Dictionary, t: float) -> void:
	if not bool(e.get("point", false)):
		return
	var z := bool(e.get("z", false))
	var pal := PAL_HEMA
	var tl := 0.4
	var thit := tl + 0.3
	if t < thit - 0.1:
		return
	var k: float = sc.kc
	var m := e_out(seg(t, thit - 0.1, thit + 0.22))
	var nn := 2 if z else 1
	var dur := duration(&"hema", false)
	var out := 1.0 - seg(t, dur - 0.55, dur - 0.2)
	var mk: Vector2 = sc.mark
	var fr := seg(t, thit, thit + 0.5)
	if fr > 0.0 and fr < 1.0:
		for i in 4:
			var u := clampf(fr * 1.2 - float(i) * 0.12, 0.0, 1.0)
			glyph("N5", Vector2(mk.x + (float(i) - 1.5) * 5.0 * k, mk.y - u * 28.0 * k), 26.0 * k * (1.0 - u * 0.4), 0.0,
				GOLD if z else pal.light, 1.0 - u * 0.5)
	fx._use(Transform2D.IDENTITY)
	var tag_at: Vector2 = mk + (Vector2(66.0, 25.0) if bool(sc.caster_is_card) else Vector2.ZERO)
	fx._dark_tag(tag_at, "MAK +%d" % nn, GOLD if z else pal.light, maxf(0.0, out) * m)


# ------------------------------------------------------------------ SETI / SESHER (Opção C · Mosaico)

func _seti(sc: Dictionary, t: float, z: bool, pal: Dictionary, travel: bool, impact: bool) -> void:
	var card: bool = sc.ally
	var org: Vector2 = sc.origin
	var aim: Vector2 = sc.aim
	var kk := 0.5 if card else 1.0
	var tl := 0.5 if z else 1.0
	var tf := 0.2 if z else 0.45
	var thit := tl + tf
	var tt := te(t, thit)
	var fade := seg(tt, thit + 0.4, thit + 0.8) if card else seg(tt, thit + 0.55, thit + 1.0)
	var u := unit_of(org, aim)
	var ux: float = u.ux
	var uy: float = u.uy
	var ang: float = u.ang
	var px := -uy
	var py := ux
	var mm := (0.62 if card else 1.0) * (1.15 if z else 1.0)
	var cols: Array = [pal.accent, pal.main, pal.light]
	var wp := func(hx: float, hy: float, lx: float, ly: float) -> Vector2:
		return Vector2(hx + ux * lx * mm + px * ly * mm, hy + uy * lx * mm + py * ly * mm)
	if travel and t < tl:
		var pull := 14.0 * kk * e_io(seg(t, tl * 0.55, tl))
		for i in SETI_MOS.size():
			var pc: Array = SETI_MOS[i]
			var d0 := float(i) * 0.06
			var a := seg(t, d0, d0 + 0.45)
			var e := e_out(a)
			var r0 := ((40.0 if card else 90.0) + rnd(i) * (30.0 if card else 60.0)) * kk
			var a0 := rnd(i + 9) * 6.28
			var s := Vector2(org.x + cos(a0) * r0, org.y + sin(a0) * r0 * (1.0 if card else 0.4))
			var tg: Vector2 = wp.call(org.x - ux * pull, org.y - uy * pull, float(pc[0]), float(pc[1]))
			var spin := (1.0 - e) * (rnd(i + 3) * 8.0 - 4.0)
			if a > 0.0:
				glyph("T11", s.lerp(tg, e), float(pc[3]) * mm * (0.4 + 0.6 * e), ang + float(pc[2]) * D2R * e + spin,
					cols[int(pc[4])], a, true, -1.0, z)
	if travel and t >= tl and not (tt >= thit and t >= thit):
		var f := seg(tt, tl, thit)
		var e2 := e_out(f) * 0.6 + f * 0.4 if z else e_in(f) * 0.5 + f * 0.5
		var h := org.lerp(aim, e2)
		var st2 := 1.0 + sin(f * PI) * 0.6
		for pc: Array in SETI_MOS:
			var lx := float(pc[0]) if int(pc[4]) == 0 else (float(pc[0]) - 30.0) * st2 + 30.0
			var p: Vector2 = wp.call(h.x, h.y, lx, float(pc[1]))
			glyph("T11", p, float(pc[3]) * mm, ang + float(pc[2]) * D2R, cols[int(pc[4])], 1.0, true, -1.0, z)
	if impact and t >= thit:
		var ft := tt - thit
		var shk := wob(tt, thit, 3.0 * kk, 50.0, 9.0)
		var al := 1.0 - fade
		for i in SETI_MOS.size():
			var pc: Array = SETI_MOS[i]
			var q: Vector2 = wp.call(aim.x + ux * shk, aim.y + uy * shk, float(pc[0]) - 40.0, float(pc[1]))
			if int(pc[4]) == 0:
				glyph("T11", q, float(pc[3]) * mm * (1.0 - fade * 0.3), ang + float(pc[2]) * D2R, cols[0], al, true, -1.0, z)
			else:
				var uu := seg(ft, 0.1 + float(i) * 0.03, 0.6 + float(i) * 0.03)
				var dir := ang + PI + (rnd(i) - 0.5) * 3.4
				var dd := uu * (45.0 + rnd(i + 5) * 50.0) * kk
				glyph("T11", Vector2(q.x + cos(dir) * dd, q.y + sin(dir) * dd * (0.4 if card else 1.0) + (0.0 if card else 80.0 * uu * uu * kk)),
					float(pc[3]) * mm * (1.0 - uu * 0.4), ang + float(pc[2]) * D2R + uu * (rnd(i + 2) * 6.0 - 3.0),
					cols[int(pc[4])], 1.0 - uu, true, -1.0, z)
		_seti_burst(aim, ft, kk, card, z, pal, 26, 10, 52.0)


func _seti_burst(aim: Vector2, ft: float, kk: float, card: bool, z: bool, pal: Dictionary, sz: float, n: int, rad: float) -> void:
	var r := seg(ft, 0.0, 0.34)
	var ys := 0.45 if card else 1.0
	if r > 0.0 and r < 1.0:
		for j in n:
			var a := float(j) / float(n) * TAU
			glyph("T11", Vector2(aim.x + cos(a) * (10.0 + r * rad) * kk, aim.y + sin(a) * (10.0 + r * rad) * kk * ys),
				sz * kk * (1.0 - r), a, pal.main if j % 2 == 1 else pal.light, 1.0 - r, false, 1.4, z)
	if z:
		var r2 := seg(ft, 0.12, 0.5)
		if r2 > 0.0 and r2 < 1.0:
			for j in n + 4:
				var a := float(j) / float(n + 4) * TAU + 0.2
				glyph("T11", Vector2(aim.x + cos(a) * (16.0 + r2 * (rad + 30.0)) * kk, aim.y + sin(a) * (16.0 + r2 * (rad + 30.0)) * kk * ys),
					sz * 0.9 * kk * (1.0 - r2), a, GOLD, 1.0 - r2, false, 1.4, z)


# ------------------------------------------------------------------ HEMA / ATON HEMA (Opção D · Fio + Anéis)

func _hema(sc: Dictionary, t: float, z: bool, pal: Dictionary, travel: bool, impact: bool) -> void:
	var card: bool = sc.ally
	var org: Vector2 = sc.origin
	var aim: Vector2 = sc.aim
	var kk := 0.62 if card else 1.0
	var tl := 0.4
	var tf := 0.3
	var thit := tl + tf
	var tt := te(t, thit)
	var nb := 24 if z else 18
	var length: float = maxf(0.001, (aim - org).length())
	var u := unit_of(org, aim)
	var px: float = -float(u.uy)
	var py: float = float(u.ux)
	var gap := 0.035
	var r0 := (32.0 if z else 26.0) * kk
	var rs := [0.25, 0.48, 0.74, 1.0]
	var bcol := func(i: int) -> Color:
		return pal.main if i % 2 == 1 else (GOLD if (z and i % 4 == 0) else pal.light)
	var rcol := func(i: int) -> Color:
		return pal.main if i % 2 == 1 else (GOLD if (z and i == 3) else pal.light)
	var ring := func(c: Vector2, i: int, k: float, al: float) -> void:
		var rr: float = r0 * float(rs[i])
		glyph("N5", c, 2.0 * rr * k / 0.37, 0.0, rcol.call(i), al, false, maxf(1.0, rr * 0.07))
	var bead := func(p: Vector2, i: int, al: float, k: float = 1.0) -> void:
		glyph("N5", p, (12.0 - float(i) * 0.22) * kk / 0.37 * k, 0.0, bcol.call(i), al, false, 1.0)
	var coil := func(c: Vector2, i: int, k: float, sp: float) -> Vector2:
		var a := float(i) * 0.6 + sp
		var r := (r0 * 0.8 + float(i) * (1.6 if z else 1.4) * kk) * k
		return c + Vector2(cos(a), sin(a)) * r
	var line_at := func(e: float, i: int, amp: float, ph: float) -> Array:
		var ee := maxf(0.0, e - float(i + 3) * gap)
		var lat := sin(float(i) * 0.55 - ph * 12.0) * amp * minf(1.0, ee * length / 30.0)
		return [org + (aim - org) * ee + Vector2(px, py) * lat, ee]
	if travel and t < tl:
		for i in nb:
			var k := e_back(maxf(0.001, seg(t, float(i) * 0.008, float(i) * 0.008 + 0.22)))
			bead.call(coil.call(org, i, 1.0, t * 6.0), i, 1.0, k)
		for i in 4:
			ring.call(org, i, e_back(maxf(0.001, seg(t, 0.12 + float(i) * 0.06, 0.12 + float(i) * 0.06 + 0.22))), 1.0)
	if travel and t >= tl and not (tt >= thit and t >= thit):
		var f := seg(tt, tl, thit)
		var e := e_in(f) * 0.4 + f * 0.6
		var amp := 24.0 * kk * sin(PI * minf(1.0, f * 1.1))
		for i in range(nb - 1, -1, -1):
			var p: Array = line_at.call(e, i, amp, t)
			if float(p[1]) <= 0.0:
				bead.call(coil.call(org, i, 1.0 - f, t * 6.0), i, 1.0)
			else:
				bead.call(p[0], i, 1.0)
		var hd := org.lerp(aim, e)
		for i in 4:
			ring.call(hd, i, 1.0 + sin(f * PI) * 0.08 * (1.0 if i % 2 == 1 else -1.0), 1.0)
	if impact and t >= thit:
		var ft := tt - thit
		var u1 := e_out(seg(ft, 0.0, 0.2))
		var u2 := seg(ft, 0.22, 0.5)
		for i in 4:
			var uu := seg(ft, float(i) * 0.05, float(i) * 0.05 + 0.32)
			var al := 1.0 - seg(ft, float(i) * 0.05 + 0.1, float(i) * 0.05 + 0.34)
			if al > 0.0:
				ring.call(aim, i, 1.0 + e_out(uu) * (0.55 + float(i) * 0.12), al)
		if u2 < 1.0:
			for i in nb:
				var pl: Array = line_at.call(1.0, i, 0.0, 0.0)
				var q: Vector2 = coil.call(aim, i, 1.4, ft * 7.0)
				var at: Vector2 = (pl[0] as Vector2).lerp(q, u1)
				var a := atan2(q.y - aim.y, q.x - aim.x)
				var dd := e_out(u2) * (18.0 + float(i)) * kk
				bead.call(at + Vector2(cos(a), sin(a)) * dd, i, 1.0 - u2, 1.0 - u2 * 0.4)


# ------------------------------------------------------------------ TALQA KORA (Opção A · Chuva)

func _spear(tip: Vector2, d: Vector2, size: float, col: Color, al: float, z: bool = false) -> void:
	var dn := d.normalized()
	glyph("T22", tip - dn * 0.34 * size, size, atan2(-dn.x, dn.y), col, al, false, -1.0, z)


## Salva de lanças: onda 1 cai em varredura; a repetição (onda 2) sobe por baixo.
func _talqa_plan(sc: Dictionary, wave: int, pal: Dictionary) -> Array:
	var card: bool = sc.ally
	var k: float = sc.kc
	var aim: Vector2 = sc.aim
	var org: Vector2 = sc.origin
	var out: Array = []
	var w := 30.0 if card else 26.0
	var n := 7 if wave == 0 else 6
	for i in n:
		var ex: float
		var ey: float
		var dir: Vector2
		var dl: float
		var big := 1.0
		var col: Color
		var sp: float
		if wave == 0:
			ex = aim.x + (float(i) - 3.0) * w
			ey = aim.y + (8.0 if i % 2 == 1 else -4.0) * k
			dir = Vector2(-(float(i) - 3.0) * 0.07, 1.0)
			dl = float(i) * 0.045
			col = pal.light if i % 2 == 1 else pal.main
			sp = (float(i) - 3.0) * 9.0
		else:
			ex = aim.x + (float(i) - 2.5) * w
			ey = aim.y + (-6.0 if i % 2 == 1 else 6.0) * k
			dir = Vector2((float(i) - 2.5) * 0.06, -1.0)
			dl = float(i) * 0.04
			big = 1.18
			col = pal.main if i % 2 == 1 else pal.light
			sp = (float(i) - 2.5) * 9.0
		var e := Vector2(ex, ey)
		var s: Vector2
		var d: Vector2
		if card:
			s = Vector2(org.x + sp, org.y)
			d = (e - s).normalized()
		else:
			d = dir.normalized()
			s = e - d * 78.0 * k
		out.append({"E": e, "S": s, "d": d, "dl": dl, "fd": 0.13, "big": big, "col": col})
	return out


func _talqa(sc: Dictionary, t: float, rep: bool, pal: Dictionary, travel: bool, impact: bool) -> void:
	var k: float = sc.kc
	var ts_ := 0.45
	var thit := ts_ + 0.13
	var tt := te(t, thit)
	var sz := 66.0 * k
	var t2 := ts_ + 0.5
	var dur := duration(&"talqa_kora", rep)
	var w1 := _talqa_plan(sc, 0, pal)
	var w2: Array = _talqa_plan(sc, 1, pal) if rep else []
	if travel and t < ts_:
		var c := e_out(seg(t, 0.05, ts_))
		for s: Dictionary in w1:
			_spear(s.S, s.d, sz * float(s.big) * c, s.col, 1.0)
	if travel:
		_talqa_wave(w1, ts_, ts_, tt, sz, k, pal, true)
		if rep:
			_talqa_wave(w2, t2, ts_, tt, sz, k, pal, true)
	if impact:
		_talqa_wave(w1, ts_, ts_, tt, sz, k, pal, false)
		if rep:
			_talqa_wave(w2, t2, ts_, tt, sz, k, pal, false)
		if rep and tt > t2 + 0.35:
			var out := 1.0 - seg(tt, dur - 0.35, dur - 0.1)
			var aim: Vector2 = sc.aim
			fx._use(Transform2D.IDENTITY)
			fx._dark_tag(Vector2(aim.x + (96.0 if bool(sc.ally) else 0.0), aim.y - (20.0 if bool(sc.ally) else 78.0 * k)),
				"+15 PHYS · ATK", pal.light, maxf(0.0, out))


func _talqa_wave(list: Array, t0: float, ts_: float, tt: float, sz: float, k: float, pal: Dictionary, travel: bool) -> void:
	for s: Dictionary in list:
		var tstart: float = t0 + float(s.dl)
		var fd: float = s.fd
		var f := e_in(seg(tt, tstart, tstart + fd))
		var size := sz * float(s.big)
		var dir: Vector2 = s.d
		var ee: Vector2 = s.E
		var ss: Vector2 = s.S
		if tt < tstart:
			if travel:
				var g := (1.0 if tt >= ts_ else 0.0) if is_equal_approx(t0, ts_) else e_out(seg(tt, t0 - 0.2, t0 - 0.05))
				if g > 0.0:
					_spear(ss, dir, size * g, s.col, 1.0)
			continue
		if travel:
			if f >= 1.0:
				continue
			for j in range(3, 0, -1):
				var ff := maxf(0.0, f - float(j) * 0.14)
				_spear(ss.lerp(ee, ff), dir, size * (1.0 - float(j) * 0.1), s.col, 0.5 - float(j) * 0.12)
			_spear(ss.lerp(ee, f), dir, size, s.col, 1.0)
			continue
		if f < 1.0:
			continue
		var sl := tt - (tstart + fd)
		var out := e_in(seg(sl, 0.5, 0.8))
		if out >= 1.0:
			continue
		var wb := wob(tt, tstart + fd, 2.4 * k, 50.0, 11.0)
		var back := lerpk(0.0, 0.45, out)
		_spear(ee + dir * wb + (ss - ee) * back, dir, size * (1.0 - out * 0.4), s.col, 1.0 - out)
		if sl < 0.4:
			var a0 := atan2(dir.y, dir.x) + PI
			for q in 3:
				var a := a0 + (float(q) - 1.0) * 0.9
				glyph("T22", ee + Vector2(cos(a), sin(a)) * sl * 70.0 * k + Vector2(0.0, 60.0 * sl * sl * k),
					sz * 0.22 * (1.0 - sl / 0.4), a + sl * 8.0, pal.light if q % 2 == 1 else pal.main, 1.0 - sl / 0.4)
