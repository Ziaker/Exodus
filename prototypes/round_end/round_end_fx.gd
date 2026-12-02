extends Control
## PROTOTIPO v3 de feedback de FIM DE ROUND (3 opcoes). Nao esta ligado ao jogo.
## v1 (faixa/onda/anel genericos) e v2 (palpebra/veio/crepusculo) foram rejeitadas: v2 era so atmosfera e
## nao dizia que o round acabou. v3 tem uma regra: o jogador LE "o round acabou" e ve o numero mudar,
## usando o que o HUD ja tem (contador ROUND no canto, faixa de turnos, fonte do HUD).
##   A "FAIXA FECHA": cada nome da faixa de turnos recebe um risco (agiu), a faixa inteira apaga, aparece
##                    "ROUND 01 END" no lugar dela e a faixa volta acesa como round 02.
##   B "FAIXA DE TELA": uma tarja larga atravessa a arena com "END OF ROUND 01" e, embaixo, o que mudou
##                      ("+20% EN  ·  ACT RENEWED"); sai pelo outro lado e o anuncio ROUND 02 entra.
##   C "CONTADOR"   : o contador "ROUND 01" do canto voa grande para o centro, um risco rubro corta o 01,
##                    o 02 cai no lugar e o contador volta para o canto.

const DURATION := 2.6
const SCREEN := Vector2(544, 416)
const OCRE := Color("b17a35")
const RUBRO := Color("b0302c")
const AMEIXA := Color("1c0e11")
const CREME := Color("fff9f2")
# faixa de turnos e contador, em pixels do jogo (544x416)
const STRIP := [Rect2(193, 38, 38, 12), Rect2(241, 38, 28, 12), Rect2(280, 38, 32, 12), Rect2(323, 38, 27, 12)]
const COUNTER := Rect2(5, 1, 50, 14)

var option := "A"
var round_number := 1
var age := 0.0
var playing := false
var hud: Control
var _font: Font
var _announced := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SCREEN
	set_process(false)


func play(opt: String, n: int) -> void:
	option = opt
	round_number = n
	age = 0.0
	playing = true
	_announced = false
	_font = hud.ui_bold if hud != null and "ui_bold" in hud else ThemeDB.fallback_font
	set_process(true)


func _process(delta: float) -> void:
	age += delta
	if not _announced and age / DURATION >= 0.8 and option == "B":
		_announced = true
		_next_round()
	if option == "C" and not _announced and age / DURATION >= 0.92:
		_announced = true
		hud.battle.state.round_number = round_number + 1
	if option in ["A1", "A2"]:
		hud.position = _shake(age / DURATION)
	if age >= DURATION:
		playing = false
		set_process(false)
		hud.position = Vector2.ZERO
	queue_redraw()


func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _back(x: float) -> float:  # ease out com leve passada
	x = clampf(x, 0.0, 1.0)
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3) + c * pow(x - 1.0, 2)


func _txt(s: String, center: Vector2, px: int, col: Color, outline := true) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := (center - Vector2(w * 0.5, -px * 0.35)).round()
	if outline:
		for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
			draw_string(_font, at + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(AMEIXA, col.a))
	draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw() -> void:
	if not playing:
		return
	var t := age / DURATION
	match option:
		"A": _draw_a(t)
		"B": _draw_b(t)
		"C": _draw_c(t)
		"A1": _draw_a_impact(t, 1)
		"A2": _draw_a_impact(t, 2)


## A: risca cada nome da faixa em sequencia, apaga a faixa, ROUND 01 END, faixa renasce como 02.
func _draw_a(t: float) -> void:
	var all_struck := 0.08 + 0.09 * STRIP.size()
	for i in STRIP.size():
		var r: Rect2 = STRIP[i]
		var k := _ease((t - 0.08 - i * 0.09) / 0.08)
		var gone := _ease((t - all_struck - 0.04) / 0.06) * (1.0 - _ease((t - 0.8) / 0.06))
		if gone > 0.0:
			draw_rect(r.grow(1), Color(AMEIXA, gone))
		if k > 0.0 and t < all_struck + 0.1:
			var y := r.position.y + r.size.y * 0.5
			draw_rect(Rect2(r.position.x - 2, y - 1, (r.size.x + 4) * k, 2), Color(RUBRO, 1.0 - gone))
		var back := _ease((t - 0.8 - i * 0.03) / 0.05) * (1.0 - _ease((t - 0.93) / 0.07))
		if back > 0.0:
			draw_rect(r.grow(1), Color(OCRE, back), false, 1.0)
	var msg := _ease((t - all_struck - 0.1) / 0.06) * (1.0 - _ease((t - 0.74) / 0.05))
	if msg > 0.0 and t < 0.8:
		var rr := Rect2(186, 36, 172, 16)
		draw_rect(rr, Color(AMEIXA, 1.0))
		draw_rect(rr, Color(RUBRO, msg), false, 1.0)
		_txt("ROUND %02d  END" % round_number, rr.get_center(), 11, Color(CREME, msg), false)
	if t >= 0.8 and not _announced:
		_announced = true
		_next_round()


## B: tarja atravessa a arena com o texto e o que mudou.
func _draw_b(t: float) -> void:
	var enter := _back((t - 0.05) / 0.22)
	var leave := _ease((t - 0.68) / 0.16)
	if leave >= 1.0:
		return
	var x := lerpf(-SCREEN.x, 0.0, enter) + SCREEN.x * leave
	var band := Rect2(x, 112, SCREEN.x, 62)
	draw_rect(Rect2(0, 0, SCREEN.x, 298), Color(AMEIXA, 0.35 * _ease(t / 0.15) * (1.0 - leave)))
	draw_rect(band, Color(AMEIXA, 0.93))
	draw_rect(Rect2(band.position.x, band.position.y, band.size.x, 2), OCRE)
	draw_rect(Rect2(band.position.x, band.end.y - 2, band.size.x, 2), OCRE)
	draw_rect(Rect2(band.position.x, band.position.y + 4, band.size.x, 1), Color(RUBRO, 0.8))
	draw_rect(Rect2(band.position.x, band.end.y - 5, band.size.x, 1), Color(RUBRO, 0.8))
	var cx := band.position.x + SCREEN.x * 0.5
	_txt("END OF ROUND %02d" % round_number, Vector2(cx, 136), 22, CREME)
	_txt("+20% EN   ·   ACT RENEWED", Vector2(cx, 160), 11, Color(OCRE, _ease((t - 0.3) / 0.1)))


## C: o contador do canto vira protagonista; 01 e cortado, 02 cai.
func _draw_c(t: float) -> void:
	var go := _back((t - 0.04) / 0.2)
	var ret := _ease((t - 0.78) / 0.14)
	var big := Vector2(SCREEN.x * 0.5, 140)
	var small := COUNTER.get_center()
	var pos := small.lerp(big, go).lerp(small, ret)
	var scl := lerpf(1.0, 3.2, go) * (1.0 - ret) + ret
	draw_rect(Rect2(0, 0, SCREEN.x, 298), Color(AMEIXA, 0.45 * go * (1.0 - ret)))
	if go > 0.0 and ret < 1.0:
		draw_rect(COUNTER, Color(AMEIXA, 0.95))
	var px := int(round(11 * scl))
	var label := "ROUND "
	var lw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var nw := _font.get_string_size("00", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var left := pos.x - (lw + nw) * 0.5
	_txt(label, Vector2(left + lw * 0.5, pos.y), px, CREME)
	var num_c := Vector2(left + lw + nw * 0.5, pos.y)
	var cut := _ease((t - 0.3) / 0.08)
	var fall := _ease((t - 0.42) / 0.14)
	_txt("%02d" % round_number, num_c + Vector2(0, 40.0 * fall * scl / 3.2), px, Color(CREME, 1.0 - fall))
	if cut > 0.0 and fall < 1.0:
		var h := px * 0.35
		draw_line(num_c + Vector2(-nw * 0.6, h), num_c + Vector2(-nw * 0.6 + nw * 1.2 * cut, -h * 1.6), Color(RUBRO, 1.0 - fall), maxf(2.0, scl * 1.2))
	if t > 0.5:
		var drop := _back((t - 0.5) / 0.14)
		_txt("%02d" % (round_number + 1), num_c + Vector2(0, -30.0 * (1.0 - drop) * scl / 3.2), px, Color(OCRE.lightened(0.2), _ease((t - 0.5) / 0.06)))
	var sub := _ease((t - 0.2) / 0.08) * (1.0 - _ease((t - 0.72) / 0.06))
	if sub > 0.0:
		_txt("ROUND END", pos + Vector2(0, -px * 0.95), int(round(px * 0.45)), Color(RUBRO.lightened(0.25), sub))


func _next_round() -> void:
	hud.battle.state.round_number = round_number + 1
	hud.announce("ROUND %02d" % (round_number + 1))


# ------------------------------------------------------------------ A com impacto (v4)
# Mesma leitura da opcao A aprovada como direcao (riscar a faixa, fechar, ROUND 01 END, renascer como 02),
# com mais impacto: golpe por nome (clarao, faiscas, tremor), a faixa desaba com clarao, a mensagem
# bate grande com recuo, a arena escurece, e a faixa renasce nome a nome com estouro ocre.
# A1 = impacto medio, A2 = impacto forte.

const STRIKE_T := [0.06, 0.14, 0.22, 0.30]   # quando cada nome e riscado
const SLAM_T := 0.42                         # mensagem bate
const RELIGHT_T := 0.76                      # faixa renasce


func _shake(t: float) -> Vector2:
	var amp := 0.0
	var imp := 2.0 if option == "A2" else 1.0
	for st in STRIKE_T:
		amp = maxf(amp, _pulse(t, st + 0.01, 0.035) * imp)
	amp = maxf(amp, _pulse(t, SLAM_T + 0.01, 0.06) * imp * 2.0)
	if amp <= 0.0:
		return Vector2.ZERO
	var k := int(age * 60.0)
	return Vector2(((k * 7) % 3) - 1, ((k * 5) % 3) - 1) * round(amp)


func _pulse(t: float, at: float, w: float) -> float:
	return maxf(0.0, 1.0 - absf(t - at) / w)


func _draw_a_impact(t: float, imp: int) -> void:
	var strong := imp == 2
	var rects: Array = hud.turn_strip_rects()
	var strip_box: Rect2 = rects[0]
	for rr in rects: strip_box = strip_box.merge(rr)
	strip_box = strip_box.grow(2)
	var cy := strip_box.get_center().y
	# arena escurece a partir da batida, volta ao renascer
	var dim := _ease((t - SLAM_T + 0.02) / 0.05) * (1.0 - _ease((t - RELIGHT_T) / 0.1))
	if dim > 0.0:
		draw_rect(Rect2(0, 16, SCREEN.x, 282), Color(AMEIXA, (0.55 if strong else 0.35) * dim))
	# 1) golpes: cada nome e cortado com clarao e faiscas
	for i in rects.size():
		var r: Rect2 = rects[i]
		var st: float = lerpf(STRIKE_T[0], STRIKE_T[3], float(i) / maxf(1.0, rects.size() - 1))
		var k := _ease((t - st) / 0.03)
		var covered := t >= SLAM_T - 0.02 and t < RELIGHT_T
		if k > 0.0 and t < SLAM_T - 0.02:
			var flash := _pulse(t, st + 0.015, 0.03)
			if flash > 0.0:
				draw_rect(r.grow(2 if strong else 1), Color(CREME, 0.85 * flash))
			var y := r.position.y + r.size.y * 0.5
			var th := 3.0 if strong else 2.0
			# corte diagonal leve (golpe), do canto inferior esquerdo ao superior direito
			var a := Vector2(r.position.x - 4, y + 3)
			var b := Vector2(r.end.x + 4, y - 3)
			draw_line(a, a.lerp(b, k), RUBRO, th)
			draw_line(a + Vector2(0, -1), a.lerp(b, k) + Vector2(0, -1), Color(CREME, 0.5 * flash), 1.0)
			# faiscas
			var sp := _ease((t - st) / 0.1)
			if sp > 0.0 and sp < 1.0:
				for j in (8 if strong else 4):
					var ang := -PI * 0.5 + (j - 3.5) * 0.45 + i
					var d := (6.0 + 16.0 * sp) * (1.2 if strong else 1.0)
					var p := r.get_center() + Vector2(cos(ang), sin(ang) * 0.6) * d + Vector2(0, 6.0 * sp * sp)
					draw_rect(Rect2(p.round(), Vector2(2, 2) if j % 2 == 0 else Vector2(1, 1)), Color(OCRE.lightened(0.3), 1.0 - sp))
		# faixa desaba: cobre os nomes
	# 2) batida: a mensagem cai grande e assenta com recuo; clarao horizontal
	if t >= SLAM_T - 0.02 and t < RELIGHT_T + 0.02:
		var land := _back((t - SLAM_T + 0.02) / 0.06)
		var px := int(round(lerpf(32.0, 15.0 if strong else 13.0, land)))
		var w := _font.get_string_size("ROUND %02d  END" % round_number, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var box := Rect2(Vector2(strip_box.get_center().x - w * 0.5 - 12, cy - px * 0.5 - 4).round(), Vector2(w + 24, px + 8).round())
		draw_rect(strip_box.merge(box), AMEIXA)
		draw_rect(Rect2(strip_box.position.x - 8, strip_box.position.y, 8, strip_box.size.y), AMEIXA)
		draw_rect(box, Color(RUBRO, 1.0), false, 2.0 if strong else 1.0)
		var burst := _pulse(t, SLAM_T + 0.01, 0.05)
		if burst > 0.0:
			# risco de luz que atravessa a tela na altura da faixa
			draw_rect(Rect2(0, cy - 1, SCREEN.x, 2), Color(OCRE, burst))
			draw_rect(Rect2(0, cy - 2, SCREEN.x, 4), Color(OCRE, 0.35 * burst))
			draw_rect(box.grow(3), Color(CREME, 0.6 * burst), false, 1.0)
		var fade_out := 1.0 - _ease((t - RELIGHT_T + 0.04) / 0.05)
		_txt("ROUND %02d  END" % round_number, box.get_center() + Vector2(0, -1), px, Color(CREME, fade_out), strong)
	# 3) renascer: nomes estouram em ocre um a um, contador vira 02
	for i in rects.size():
		var r: Rect2 = rects[i]
		var pop := _pulse(t, RELIGHT_T + 0.02 + i * 0.035, 0.04)
		if pop > 0.0:
			draw_rect(r.grow(1 + int(pop * (3 if strong else 2))), Color(OCRE, 0.55 * pop))
			draw_rect(r.grow(1 + int(pop * (3 if strong else 2))), Color(CREME, pop), false, 1.0)
	if t >= RELIGHT_T and not _announced:
		_announced = true
		_next_round()
	var cflash := _pulse(t, RELIGHT_T + 0.03, 0.06)
	if cflash > 0.0:
		draw_rect(COUNTER.grow(1), Color(OCRE, 0.5 * cflash))
