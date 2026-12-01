extends "res://scripts/survival/survival_world.gd"
## PROTÓTIPO: o overworld real do Survival, trocando só o desenho da lua. O jogo não é alterado.

const MOON_ART := preload("res://prototypes/moon-hud/moon_art.gd")
const VARIANT_NAMES := ["A  RELIQUARY", "B  ORBIT", "C  PENDULUM"]

var variant := 0


func _draw_moon(_at: Vector2, index: int) -> void:
	var progress := float(posmod(_moon_steps, SurvivalFortune.MOON_STEPS)) / float(SurvivalFortune.MOON_STEPS)
	match variant:
		0: _reliquary(index, progress)
		1: _orbit(index, progress)
		2: _pendulum(index, progress)


func _title(index: int) -> String:
	var n := SurvivalFortune.moon_name(index)
	return "%s MOON" % n


func _title_color(index: int) -> Color:
	if index == SurvivalFortune.MOON_FULL:
		return MOON_ART.RED.lightened(0.25)
	if index == SurvivalFortune.MOON_NEW:
		return Color("9a8f8f")
	return MOON_ART.BONE


## Mesmas palavras do aviso atual de lua cheia/nova; as outras fases não têm efeito (D-181).
func _effect(index: int) -> String:
	if index == SurvivalFortune.MOON_FULL:
		return "DEMONS GROW STRONGER"
	if index == SurvivalFortune.MOON_NEW:
		return "DEMONS GROW WEAKER"
	return ""


func _shadow(text: String, x: float, y: float, col: Color, size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_str(text, x + 1, y + 1, Color(0, 0, 0, 0.9), size, true, align)
	_str(text, x, y, col, size, true, align)


## A: lua grande num relicário; o aro enche até a próxima fase.
func _reliquary(index: int, progress: float) -> void:
	var c := Vector2(FRAME_RECT.position.x + 42, FRAME_RECT.position.y + 42)
	var plate := Rect2(c.x + 18, c.y - 19, 101, 38) # termina antes do aviso do topo (x 171)
	hud.draw_rect(plate, Color(MOON_ART.PLUM, 0.82))
	hud.draw_line(plate.position, Vector2(plate.end.x, plate.position.y), MOON_ART.RUST, 1.0)
	hud.draw_line(Vector2(plate.position.x, plate.end.y), plate.end, MOON_ART.RUST, 1.0)
	hud.draw_circle(c, 33.0, Color(MOON_ART.PLUM, 0.94))
	hud.draw_arc(c, 32.0, 0.0, TAU, 48, MOON_ART.WINE, 3.0)
	hud.draw_arc(c, 32.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, MOON_ART.OCHRE, 3.0)
	hud.draw_texture(MOON_ART.texture(index, 24, 2), c - Vector2(24, 24))
	_shadow(_title(index), c.x + 39, c.y - 3, _title_color(index), 13)
	_shadow("%d STEPS LEFT" % (SurvivalFortune.MOON_STEPS - posmod(_moon_steps, SurvivalFortune.MOON_STEPS)),
			c.x + 39, c.y + 13, MOON_ART.FOG, 9)
	if not _effect(index).is_empty():
		_shadow(_effect(index), c.x - 32, c.y + 50, _title_color(index), 10)


## B: as 8 fases em órbita; a atual vai grande no centro.
func _orbit(index: int, progress: float) -> void:
	var c := Vector2(FRAME_RECT.position.x + 58, FRAME_RECT.position.y + 58)
	hud.draw_circle(c, 52.0, Color(MOON_ART.PLUM, 0.78))
	hud.draw_arc(c, 40.0, 0.0, TAU, 64, MOON_ART.WINE, 1.0)
	var gap := 0.27 # folga angular em volta de cada lua pequena
	var from := -PI * 0.5 + TAU * index / 8.0 + gap
	var span := TAU / 8.0 - gap * 2.0
	hud.draw_arc(c, 40.0, from, from + span, 12, MOON_ART.CRIMSON, 3.0)
	hud.draw_arc(c, 40.0, from, from + span * progress, 12, MOON_ART.BONE, 3.0)
	for i in 8:
		var a := -PI * 0.5 + TAU * i / 8.0
		var p := (c + Vector2.from_angle(a) * 40.0).round()
		if i == index:
			hud.draw_circle(p, 10.0, MOON_ART.OCHRE)
		hud.draw_texture(MOON_ART.texture(i, 14, 1, i != index), p - Vector2(7, 7))
	hud.draw_texture(MOON_ART.texture(index, 22, 2), c - Vector2(22, 22))
	var tx := FRAME_RECT.position.x + 10
	_shadow(_title(index), tx, c.y + 68, _title_color(index), 12)
	_shadow("%d STEPS LEFT" % (SurvivalFortune.MOON_STEPS - posmod(_moon_steps, SurvivalFortune.MOON_STEPS)),
			tx, c.y + 82, MOON_ART.FOG, 9)
	if not _effect(index).is_empty():
		_shadow(_effect(index), tx, c.y + 96, _title_color(index), 10)


## C: as fases penduradas numa corrente na borda esquerda; o prumo desce até a próxima.
func _pendulum(index: int, progress: float) -> void:
	var x := FRAME_RECT.position.x + 24
	var top := FRAME_RECT.position.y + 8
	var ys: Array[float] = []
	var y := top + 6.0
	for i in 8:
		var half := 18.0 if i == index else 8.0
		y += half
		ys.append(y)
		y += half + (14.0 if i == index else 6.0)
	hud.draw_rect(Rect2(x - 20, top - 2, 40, y - top), Color(MOON_ART.PLUM, 0.62))
	hud.draw_line(Vector2(x, top - 2), Vector2(x, ys[7]), MOON_ART.WINE, 1.0)
	for i in 8:
		var p := Vector2(x, ys[i]).round()
		if i == index:
			hud.draw_rect(Rect2(p - Vector2(19, 19), Vector2(38, 38)), MOON_ART.PLUM)
			hud.draw_rect(Rect2(p - Vector2(18.5, 18.5), Vector2(37, 37)), MOON_ART.OCHRE, false, 1.0)
			hud.draw_texture(MOON_ART.texture(i, 16, 2), p - Vector2(16, 16))
		else:
			hud.draw_texture(MOON_ART.texture(i, 16, 1, i > index), p - Vector2(8, 8))
	if index < 7:
		var a := Vector2(x, ys[index] + 20.0)
		var b := Vector2(x, ys[index + 1] - 9.0)
		hud.draw_line(a, b, MOON_ART.CRIMSON, 4.0)
		hud.draw_line(a, a.lerp(b, progress), MOON_ART.BONE, 4.0)
	_shadow(_title(index), x + 26, ys[index] + 1, _title_color(index), 12)
	_shadow("%d STEPS LEFT" % (SurvivalFortune.MOON_STEPS - posmod(_moon_steps, SurvivalFortune.MOON_STEPS)),
			x + 26, ys[index] + 15, MOON_ART.FOG, 9)
	if not _effect(index).is_empty():
		_shadow(_effect(index), x + 26, ys[index] + 28, _title_color(index), 10)
