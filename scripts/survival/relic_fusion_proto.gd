extends Node2D
## PROTÓTIPO VISUAL (não é o sistema definitivo): RELIC FUSION — Metaphysical Binding.
## Palco preto 816x624, tudo em inglês. Seleção -> prévia -> cutscene de 4,2 s -> resultado.
## A cutscene nasce dos próprios nomes escolhidos: os contornos reais das letras (TextServer)
## são quebrados em traços, puxados por filamentos, entrelaçados e recompostos no nome novo.
## Nada aqui altera o jogo: só lê SurvivalRelics. Laboratório: F1.

signal closed

const FONT_PATH := "res://addons/gut/fonts/AnonymousPro-Bold.ttf"
const SCREEN := Vector2(816, 624)
const CENTER := Vector2(408, 312)
const DUR := 4.2
const BASE_COST := 60
const REF := 64
const GLYPH_W := 0.6

const BONE := Color("efe6d5")
const BONE_DIM := Color("e8ddd0")
const BLOOD := Color("a81c2e")
const BLOOD_HI := Color("d0485a")
const ABYSS := Color("9b8ab0")
const ABYSS_DK := Color("361c52")
const GOLD_INK := Color("f5e08e")
const GREEN_INK := Color("81e6a8")
const BLUE_INK := Color("7fd4ff")
const INK := Color("ece9dc")
const NEG_INK := Color("e07070")

const STAT_ORDER := ["atk", "mak", "defense", "mef", "agi", "max_hp", "max_en"]
const STAT_LABEL := {"atk": "ATK", "mak": "MAK", "defense": "DEF", "mef": "MEF",
	"agi": "AGI", "max_hp": "HP", "max_en": "EN"}

enum S { PICK1, PICK2, PREVIEW, CUTSCENE, RESULT }

# Marcas do ritual (segundos).
const T_ISO := 0.55
const T_UNB := 1.35
const T_ENT := 2.40
const T_CON := 2.85
const T_REC := 3.35
const COV_T0 := 3.55   # Covenant: a nova relíquia "estabilizou" em 3.35; a 2ª contração vem aqui

# ---------------------------------------------------------------- dados puros (testáveis)

static func catalog() -> Array[String]:
	return SurvivalRelics.all_ids()


static func stats_text(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for k in STAT_ORDER:
		if stats.has(k) and int(stats[k]) != 0:
			parts.append("%s%d %s" % ["+" if int(stats[k]) > 0 else "-", absi(int(stats[k])), STAT_LABEL[k]])
	return " / ".join(parts)


static func sum_stats(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in b.keys():
		out[k] = int(out.get(k, 0)) + int(b[k])
	return out


static func covenant_of(a: String, b: String) -> Dictionary:
	for c in SurvivalRelics.COVENANTS:
		var p: Array = c.pair
		if (p[0] == a and p[1] == b) or (p[0] == b and p[1] == a):
			return c
	return {}


static func cost_for(stratum: int) -> int:
	return maxi(1, BASE_COST * maxi(1, stratum))


## Prévia completa de uma fusão (a e b = ids básicos distintos).
static func combine(a: String, b: String, stratum: int = 1) -> Dictionary:
	var ra := SurvivalRelics.relic(a)
	var rb := SurvivalRelics.relic(b)
	var cov := covenant_of(a, b)
	var fn := fused_name(String(ra.name), String(rb.name), a, b)
	var base_stats := sum_stats(ra.effect, rb.effect)
	var base_lines: Array[String] = []
	for r in [ra, rb]:
		if r.has("perk"):
			base_lines.append(String(r.info))
	var replaced := false
	if not cov.is_empty() and String(cov.id) == "mammon":
		base_lines.clear()   # MAMMON substitui os efeitos básicos do par
		replaced = true
	var total_stats := base_stats
	var total_lines := base_lines.duplicate()
	if not cov.is_empty():
		total_stats = sum_stats(base_stats, cov.effect)
		if String(cov.perk) != "":
			total_lines.append(String(cov.info))
	return {
		"a": a, "b": b, "name_a": String(ra.name), "name_b": String(rb.name),
		"name": String(fn.name), "word_a": int(fn.ia), "word_b": int(fn.ib), "a_first": bool(fn.a_first),
		"info_a": _info_of(ra), "info_b": _info_of(rb),
		"base_stats": base_stats, "base_lines": base_lines, "replaced": replaced,
		"cov": cov, "total_stats": total_stats, "total_lines": total_lines,
		"slots": 1, "cost": cost_for(stratum),
	}


## Nome fundido: 1 palavra de cada relíquia (ignora "OF"), ordem e palavras sorteadas de forma
## determinística pelo par (o mesmo par dá sempre o mesmo nome).
static func fused_name(name_a: String, name_b: String, a: String, b: String) -> Dictionary:
	var wa := name_a.split(" ")
	var wb := name_b.split(" ")
	var ca: Array[int] = []
	var cb: Array[int] = []
	for i in wa.size():
		if wa[i] != "OF":
			ca.append(i)
	for i in wb.size():
		if wb[i] != "OF":
			cb.append(i)
	var h := absi(("%s|%s" % [a, b]).hash())
	var ia: int = ca[h % ca.size()]
	var ib: int = cb[(h / 7) % cb.size()]
	var a_first := (h / 3) % 2 == 0
	var w1: String = wa[ia] if a_first else wb[ib]
	var w2: String = wb[ib] if a_first else wa[ia]
	return {"name": "%s %s" % [w1, w2], "ia": ia, "ib": ib, "a_first": a_first}


static func _info_of(r: Dictionary) -> String:
	var s := stats_text(r.effect)
	if r.has("perk"):
		s = (s + " / " if s != "" else "") + String(r.info)
	return s


static func effects_line(stats: Dictionary, lines: Array) -> String:
	var parts: Array[String] = []
	var st := stats_text(stats)
	if st != "":
		parts.append(st)
	for l in lines:
		parts.append(String(l))
	return " / ".join(parts) if not parts.is_empty() else "NO EFFECT"


# ---------------------------------------------------------------- estado

var font: FontFile
var state := S.PICK1
var items: Array = []
var holders := {}
var cursor := 0
var first := -1
var second := -1
var edit := 1   # slot sendo escolhido na tela de escolha: 0 = FIRST, 1 = SECOND (Tab alterna com o outro travado)
var macca := 340
var stratum := 1
var feedback := ""
var preview: Dictionary = {}
var paid := false
var charges := 0              # quantas vezes a Macca foi cobrada (auditoria)
var last_result: Dictionary = {}
var unequipped_from: Array[String] = []
var equip_opts: Array[String] = ["NOBODY"]   # quem veste a relíquia nova (padrão: quem usava os componentes)
var equip_i := 0

# cutscene / laboratório
var t := 0.0
var playing := false
var speed := 1.0
var variant := 0              # 0 A tipográfica · 1 B orgânica · 2 C febril
var k_fil := 1.0
var k_frag := 1.0
var k_int := 1.0
var k_imp := 1.0
var audio_on := false
var lab_open := false
var result_age := 0.0
var _glyphs: Array = []
var _fils: Array = []
var _cov_name := ""
var _has_cov := false
var _skip: CanvasLayer
var _player: AudioStreamPlayer
var _wav_cache := {}
var _contour_cache := {}
var _hover := -1
var _lab: Control
var _rows_top := 112.0
const ROW_H := 19.0


func _ready() -> void:
	font = load(FONT_PATH).duplicate()
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_lab = Control.new()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	layer.add_child(_lab)
	_lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lab.draw.connect(_draw_lab)
	reset_inventory()


func reset_inventory() -> void:
	items.clear()
	for id in catalog():
		items.append(_basic_item(id))
	holders = {"shard_of_urim": "FALLEN", "ember_tooth": "YOCH", "swift_sandal": "ALLY 1",
		"golden_calf": "ALLY 2"}
	macca = 340
	charges = 0
	state = S.PICK1
	cursor = 0
	first = -1
	second = -1
	edit = 1
	paid = false
	feedback = ""
	_stop_skip()
	queue_redraw()


func _basic_item(id: String) -> Dictionary:
	var r := SurvivalRelics.relic(id)
	var lines: Array[String] = []
	if r.has("perk"):
		lines.append(String(r.info))
	return {"id": id, "fused": false, "name": String(r.name), "stats": (r.effect as Dictionary).duplicate(),
		"lines": lines, "cov": ""}


func _selectable(i: int) -> bool:
	return i >= 0 and i < items.size() and not bool(items[i].fused) and i != _held()


## Índice da relíquia travada no slot que NÃO está sendo escolhido.
func _held() -> int:
	return first if edit == 1 else second


func _jump(i: int, dir: int) -> void:
	if state not in [S.PICK1, S.PICK2]:
		return
	cursor = i
	if not _selectable(cursor):
		_step_cursor(dir)


func _move(d: int) -> void:
	if state in [S.PICK1, S.PICK2]:
		_step_cursor(d)
	elif state == S.RESULT and equip_opts.size() > 1:
		equip_i = (equip_i + d + equip_opts.size()) % equip_opts.size()


func _step_n(d: int) -> void:
	for _k in absi(d):
		_step_cursor(signi(d))


func _step_cursor(d: int) -> void:
	var n := items.size()
	var i := cursor
	for _k in n:
		i = (i + d + n) % n
		if _selectable(i):
			cursor = i
			return


func item_info(it: Dictionary) -> String:
	var s := effects_line(it.stats, it.lines)
	if String(it.cov) != "":
		s += "  [COVENANT: %s]" % String(it.cov)
	return s


# ---------------------------------------------------------------- fluxo

func press_z() -> void:
	match state:
		S.PICK1:
			if _selectable(cursor):
				first = cursor
				edit = 1
				state = S.PICK2
				_step_cursor(1)
				for pi in items.size():   # o cursor já começa num parceiro de pacto, se existir
					if _selectable(pi) and not bool(items[pi].fused) and not covenant_of(String(items[first].id), String(items[pi].id)).is_empty():
						cursor = pi
						break
		S.PICK2:
			if _selectable(cursor):
				if edit == 1:
					second = cursor
				else:
					first = cursor
				preview = combine(String(items[first].id), String(items[second].id), stratum)
				state = S.PREVIEW
		S.PREVIEW:
			confirm()
		S.RESULT:
			var who := equip_opts[equip_i] if equip_i < equip_opts.size() else "NOBODY"
			if who != "NOBODY" and not last_result.is_empty():
				holders["fusion:%s+%s" % [String(last_result.a), String(last_result.b)]] = who
			state = S.PICK1
			first = -1
			second = -1
			cursor = 0
			if not _selectable(0):
				_step_cursor(1)
			result_age = 0.0
	queue_redraw()


func press_x() -> void:
	match state:
		S.PICK1:
			closed.emit()
		S.PICK2:
			if first >= 0 and second >= 0:
				state = S.PREVIEW   # cancelar a troca de slot: mantém o par atual
				queue_redraw()
				return
			state = S.PICK1
			cursor = first
			first = -1
		S.PREVIEW:
			state = S.PICK2
			cursor = second
			second = -1
		S.CUTSCENE:
			pass   # sem cancelar depois de confirmar: só SKIP
	queue_redraw()


## Tab: troca qual slot está sendo escolhido, mantendo o outro travado.
func press_tab() -> void:
	if first < 0 or second < 0 or not (state == S.PICK2 or state == S.PREVIEW):
		return
	if state == S.PREVIEW:
		edit = 0
		state = S.PICK2
	else:
		edit = 1 - edit
	cursor = first if edit == 0 else second
	queue_redraw()


## Cobra, consome, equipa a nova relíquia desequipada e inicia a cutscene. Uma única vez por fusão.
func confirm() -> bool:
	if state != S.PREVIEW:
		return false
	if macca < int(preview.cost):
		feedback = "NOT ENOUGH MACCA"
		return false
	_snap = {"items": items.duplicate(true), "first": first, "second": second, "holders": holders.duplicate(), "macca": macca, "cursor": cursor}
	macca -= int(preview.cost)
	charges += 1
	paid = true
	var a := String(preview.a)
	var b := String(preview.b)
	unequipped_from.clear()
	equip_opts = []
	equip_i = 0
	for id in [a, b]:
		if holders.has(id):
			if not equip_opts.has(String(holders[id])):
				equip_opts.append(String(holders[id]))
			unequipped_from.append("%s (%s)" % [String(holders[id]), SurvivalRelics.name_of(id)])
			holders.erase(id)
	var cov: Dictionary = preview.cov
	var fused := {"id": "fusion:%s+%s" % [a, b], "fused": true, "name": String(preview.name),
		"stats": preview.total_stats, "lines": preview.total_lines,
		"cov": String(cov.get("name", "")), "parts": [a, b]}
	var keep: Array = []
	for i in items.size():
		if i != first and i != second:
			keep.append(items[i])
	keep.append(fused)
	items = keep
	last_result = preview.duplicate(true)
	feedback = ""
	equip_opts.append("NOBODY")
	_begin_ritual(last_result)
	return true


func _begin_ritual(res: Dictionary) -> void:
	_cov_name = String((res.cov as Dictionary).get("name", ""))
	_has_cov = _cov_name != ""
	_build_ritual(res, _cov_name)
	state = S.CUTSCENE
	t = 0.0
	playing = true
	result_age = 0.0
	_start_skip()
	_play_audio()


## Replay no laboratório: mesma fusão, sem cobrar nem consumir de novo.
func replay() -> void:
	if last_result.is_empty():
		return
	_begin_ritual(last_result)


## Demonstração do laboratório: roda a cutscene de um par SEM mexer no inventário.
func demo(a: String, b: String) -> void:
	equip_opts = ["NOBODY"]
	equip_i = 0
	last_result = combine(a, b, stratum)
	_begin_ritual(last_result)


func finish() -> void:
	t = DUR
	playing = false
	stop_audio()
	_stop_skip()
	state = S.RESULT
	result_age = 0.0
	queue_redraw()


func seek(time: float) -> void:
	t = clampf(time, 0.0, DUR)
	queue_redraw()


func _start_skip() -> void:
	_stop_skip()
	var card: CanvasLayer = load("res://scripts/survival/survival_skip_card.gd").new()
	card.pressed.connect(finish)
	add_child(card)
	_skip = card


func _stop_skip() -> void:
	if _skip != null:
		_skip.queue_free()
		_skip = null


func _process(delta: float) -> void:
	if state == S.CUTSCENE:
		if playing:
			t += delta * speed
			if t >= DUR:
				finish()
		queue_redraw()
	elif state == S.RESULT:
		result_age += delta
		ui_t += delta
		queue_redraw()
	else:
		ui_t += delta
		queue_redraw()
	if lab_open:
		_lab.queue_redraw()


# ---------------------------------------------------------------- entrada

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.echo and state in [S.PICK1, S.PICK2]:
		# segurar as setas repete o movimento
		var ke := (ev as InputEventKey).keycode
		if ke == KEY_UP or ke == KEY_LEFT:
			_step_cursor(-1)
		elif ke == KEY_DOWN or ke == KEY_RIGHT:
			_step_cursor(1)
		queue_redraw()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var k := (ev as InputEventKey).keycode
		match k:
			KEY_F1: lab_open = not lab_open; _lab.queue_redraw()
			KEY_UP, KEY_LEFT: _move(-1)
			KEY_DOWN, KEY_RIGHT: _move(1)
			KEY_TAB: press_tab()
			KEY_HOME: _jump(0, 1)
			KEY_END: _jump(items.size() - 1, -1)
			KEY_PAGEUP: if state in [S.PICK1, S.PICK2]: _step_n(-5)
			KEY_PAGEDOWN: if state in [S.PICK1, S.PICK2]: _step_n(5)
			KEY_Z, KEY_ENTER: press_z()
			KEY_X, KEY_ESCAPE: press_x()
			_: if lab_open: _lab_key(k)
		queue_redraw()
	elif ev is InputEventMouseMotion and state in [S.PICK1, S.PICK2]:
		var i := _row_at((ev as InputEventMouseMotion).position)
		if i >= 0 and _selectable(i):
			cursor = i
			queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_move(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_move(1)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			press_x()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if state in [S.PICK1, S.PICK2]:
				var i := _row_at(mb.position)
				if i >= 0 and _selectable(i):
					cursor = i
					press_z()
			elif state in [S.PREVIEW, S.RESULT]:
				press_z()


func _row_at(p: Vector2) -> int:
	if p.x < 14 or p.x > 500 or p.y < 90 or p.y >= 90 + items.size() * 21.0:
		return -1
	return int((p.y - 90.0) / 21.0)


func _lab_key(k: int) -> void:
	match k:
		KEY_SPACE: playing = not playing
		KEY_R: replay()
		KEY_N: demo("shard_of_urim", "dry_well")
		KEY_V: demo("shard_of_urim", "ember_tooth")
		KEY_COMMA: seek(t - 0.05); playing = false
		KEY_PERIOD: seek(t + 0.05); playing = false
		KEY_BRACKETLEFT: speed = maxf(0.1, speed * 0.5)
		KEY_BRACKETRIGHT: speed = minf(4.0, speed * 2.0)
		KEY_1: variant = 0
		KEY_2: variant = 1
		KEY_3: variant = 2
		KEY_Q: k_fil = maxf(0.0, k_fil - 0.25)
		KEY_W: k_fil = minf(2.0, k_fil + 0.25)
		KEY_A: k_frag = maxf(0.0, k_frag - 0.25)
		KEY_S: k_frag = minf(2.0, k_frag + 0.25)
		KEY_D: k_int = maxf(0.0, k_int - 0.25)
		KEY_F: k_int = minf(2.0, k_int + 0.25)
		KEY_E: k_imp = maxf(0.0, k_imp - 0.25)
		KEY_T: k_imp = minf(2.0, k_imp + 0.25)
		KEY_M: audio_on = not audio_on; if not audio_on: stop_audio()
		KEY_I: reset_inventory()
		KEY_MINUS: stratum = maxi(1, stratum - 1)
		KEY_EQUAL: stratum += 1


# ---------------------------------------------------------------- texto

func _txt(s: String, x: float, y: float, px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, cv: CanvasItem = null) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var dx := x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		dx = x - w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		dx = x - w
	(cv if cv != null else self).draw_string(font, Vector2(roundf(dx), roundf(y)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## Desenha "+3 ATK / -2 DEF / texto" em fichas, com o negativo em vermelho-osso e o perk em dourado menu.
func _effects_runs(s: String, x: float, y: float, px: int, base: Color, perk: bool) -> void:
	var cx := x
	var toks := s.split(" / ")
	for i in toks.size():
		var tk := String(toks[i])
		var col := base
		if tk.begins_with("-") and _is_stat_token(tk):
			col = NEG_INK
		elif not _is_stat_token(tk):
			col = GOLD_INK
		if i > 0:
			_txt(" / ", cx, y, px, Color(1, 1, 1, 0.45))
			cx += font.get_string_size(" / ", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		_txt(tk, cx, y, px, col)
		cx += font.get_string_size(tk, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func _is_stat_token(tk: String) -> bool:
	var w := tk.split(" ")
	return w.size() == 2 and (w[0].begins_with("+") or w[0].begins_with("-")) and w[0].substr(1).is_valid_int() \
			and STAT_LABEL.values().has(w[1])


func _divider(y: float, fade: float) -> void:
	# A linha "se dissolve": dentes de 6 px somem ao acaso conforme fade -> 1.
	var x := 20.0
	var n := 0
	while x < SCREEN.x - 20.0:
		if _h(n * 3 + 11) > fade:
			draw_line(Vector2(x, y), Vector2(minf(x + 6.0, SCREEN.x - 20.0), y), Color(1, 1, 1, 0.25 * (1.0 - fade)), 1.0)
		x += 6.0
		n += 1


# ---------------------------------------------------------------- desenho principal

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color.BLACK)
	match state:
		S.PICK1, S.PICK2:
			_draw_pick()
		S.PREVIEW:
			_draw_preview(0.0)
		S.CUTSCENE:
			_draw_cutscene()
		S.RESULT:
			_draw_result()


# ---------------------------------------------------------------- HUD (uma tela só, tudo visível)
# Esquerda: as 23 relíquias com atributos/efeito/portador. Direita: os 2 vãos + prévia viva do resultado
# (ao passar o cursor na 2ª relíquia o resultado já aparece). Linguagem de janelas do jogo (survival_select.gd).

const WIN_FILL := Color("252531f2")
const WIN_OUT := Color("080b14")
const WIN_HI := Color("b9b8c5")
const WIN_LO := Color("515163")
const CUR_FILL := Color("5c546d99")
const CUR_LINE := Color("a7a0b466")
const DIM_INK := Color("9a98a8")
const LIST_R := Rect2(8, 62, 492, 528)
const RIGHT_X := 508.0
const RIGHT_W := 300.0
var ui_t := 0.0
var _snap: Dictionary = {}


func _prev() -> Dictionary:
	return preview if state == S.PREVIEW else last_result


func _anchor(which: int, nm: String) -> Dictionary:
	var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var cx := RIGHT_X + RIGHT_W * 0.5
	return {"cx": cx, "y": 112.0 if which == 0 else 180.0, "px": 18, "left": cx - w * 0.5}


func _draw_anchor_name(which: int, nm: String, col: Color) -> void:
	var a := _anchor(which, nm)
	_txt(nm, float(a.left), float(a.y), 18, col)


func _wrap(s: String, px: int, width: float) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for w in s.split(" "):
		var t2 := w if line == "" else line + " " + w
		if font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width and line != "":
			out.append(line)
			line = w
		else:
			line = t2
	if line != "":
		out.append(line)
	return out


func _covenant_hints(id: String) -> Array[String]:
	var out: Array[String] = []
	for c in SurvivalRelics.COVENANTS:
		var p: Array = c.pair
		if p[0] == id or p[1] == id:
			var other := String(p[1] if p[0] == id else p[0])
			out.append("+ %s = %s (%s)" % [SurvivalRelics.name_of(other), String(c.name), String(c.info)])
	return out


func _dim(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


func _win(r: Rect2, a := 1.0) -> void:
	draw_rect(r, _dim(WIN_FILL, a))
	draw_rect(r, _dim(WIN_OUT, a), false, 1)
	draw_rect(r.grow(-1), _dim(WIN_HI, a), false, 1)
	draw_rect(r.grow(-2), _dim(WIN_LO, a), false, 1)


func _cur(r: Rect2, a := 1.0) -> void:
	draw_rect(r, _dim(CUR_FILL, a))
	draw_rect(r, _dim(CUR_LINE, a), false, 1)


func _ctr(s: String, x: float, y: float, px: int, col: Color) -> void:
	_txt(s, x, y, px, col, HORIZONTAL_ALIGNMENT_CENTER)


## Letras em contorno com traço duplo e "boil" de 12 fps (a mesma assinatura da cutscene). Só em textos grandes.
func _scr(s: String, cx: float, base_y: float, px: int, col: Color, a := 1.0) -> void:
	var sc := float(px) / float(REF)
	var x := cx - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	var f := int(ui_t * 12.0)
	for i in s.length():
		var ch := s[i]
		var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if ch != " ":
			var n := 0
			draw_string(font, Vector2(x, base_y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _dim(col, a))   # base legível
			for poly in _contours(ch):
				var p1 := PackedVector2Array()
				var p2 := PackedVector2Array()
				for j in poly.size():
					var q: Vector2 = poly[j]
					var o := Vector2(x, base_y) + q * sc
					p1.append(o + Vector2(_h(f * 31 + i * 17 + j * 7 + n) - 0.5, _h(f * 47 + i * 13 + j * 11 + n) - 0.5) * 0.9)
					p2.append(o + Vector2(_h(f * 13 + i * 5 + j * 3 + 77) - 0.5, _h(f * 17 + i * 9 + j * 5 + 31) - 0.5) * 2.6)
				p1.append(p1[0])
				p2.append(p2[0])
				draw_polyline(p1, _dim(col, a * 0.75), 1.0, false)
				if px >= 24:
					draw_polyline(p2, Color(BLOOD_HI.r, BLOOD_HI.g, BLOOD_HI.b, 0.4 * a), 1.0, false)
				n += 1
		x += cw


func _slot_item(k: int) -> Dictionary:
	if state == S.PICK1 or state == S.PICK2:
		var i := first if k == 0 else second
		if k == edit and state == S.PICK2 and _selectable(cursor):
			return items[cursor]
		return items[i] if i >= 0 and i < items.size() else {}
	var p := _prev()
	return _basic_item(String(p.a if k == 0 else p.b))


func _draw_pick() -> void:
	_hud(0.0, true)


func _draw_preview(fade: float, names := true) -> void:
	_hud(fade, names)


func _hud(fade: float, names: bool) -> void:
	var a := 1.0 - fade
	var picking := state == S.PICK1 or state == S.PICK2
	_scr("RELIC FUSION", 200, 44, 30, BONE, a)
	_txt("MACCA %d M" % macca, 724, 26, 16, _dim(GOLD_INK, a), HORIZONTAL_ALIGNMENT_RIGHT)
	_txt("FUSION COST %d M  (STRATUM %d)" % [cost_for(stratum), stratum], 724, 48, 14, _dim(NEG_INK if macca < cost_for(stratum) else INK, a), HORIZONTAL_ALIGNMENT_RIGHT)
	_list(a, picking)
	_slots(a, names)
	_panel(a, picking)
	if state == S.PICK1 or state == S.PICK2:
		var tab_hint := "   Tab: swap slot" if (state == S.PICK2 and first >= 0 and second >= 0) else ""
		if state == S.PICK2:
			tab_hint += "   * = covenant"
		_txt("Up/Down: move   Z: choose%s   X: %s" % [tab_hint, "leave" if state == S.PICK1 else "back"], 8, 610, 14, _dim(DIM_INK, a))


func _list(a: float, picking: bool) -> void:
	_win(LIST_R, a)
	_txt("RELIC", 24, 82, 12, _dim(DIM_INK, a))
	_txt("ATTRIBUTES / EFFECT", 186, 82, 12, _dim(DIM_INK, a))
	_txt("WORN BY", 488, 82, 12, _dim(DIM_INK, a), HORIZONTAL_ALIGNMENT_RIGHT)
	for i in items.size():
		var it: Dictionary = items[i]
		var y := 90.0 + i * 21.0
		var dead := bool(it.fused) or i == _held()
		var sel := picking and i == cursor
		if sel:
			_cur(Rect2(14, y, LIST_R.size.x - 12, 20), a)
		var ink := _dim(INK, a * (0.4 if dead else 1.0))
		_txt(String(it.name), 24, y + 15, 15, _dim(GREEN_INK, a) if i == _held() else ink)
		if state == S.PICK2 and i != _held() and not bool(it.fused) and not covenant_of(String(items[_held()].id), String(it.id)).is_empty():
			_txt("*", 11, y + 18, 18, _dim(BONE, a))
		if i == _held():
			_txt("1" if edit == 1 else "2", 14, y + 15, 12, _dim(GREEN_INK, a))
		var eff := effects_line(it.stats, it.lines)
		_txt(eff, 186, y + 15, 13, _dim(GOLD_INK if not (it.lines as Array).is_empty() else INK, a * (0.4 if dead else 1.0)))
		var who := "BOUND" if bool(it.fused) else String(holders.get(String(it.id), ""))
		_txt(who, 488, y + 15, 12, _dim(DIM_INK, a), HORIZONTAL_ALIGNMENT_RIGHT)


func _slots(a: float, names: bool) -> void:
	var r := Rect2(RIGHT_X, 62, RIGHT_W, 150)
	_win(r, a)
	for k in 2:
		var it := _slot_item(k)
		var y0 := 62.0 + k * 74.0
		var cand := k == edit and state == S.PICK2
		var label := "FIRST" if k == 0 else "SECOND"
		_txt(label, r.position.x + 12, y0 + 22, 12, _dim(DIM_INK, a))
		if k == 1:
			draw_line(Vector2(r.position.x + 8, y0 + 3), Vector2(r.end.x - 8, y0 + 3), _dim(WIN_LO, a), 1.0)
		if it.is_empty():
			_ctr("-", r.get_center().x, y0 + 50, 18, _dim(DIM_INK, a * 0.6))
			continue
		if names:
			_scr(String(it.name), r.get_center().x, y0 + 50, 18, BONE, a * (0.7 if cand else 1.0))
		var info := effects_line(it.stats, it.lines)
		var ws := _wrap(info, 13, RIGHT_W - 24.0)
		_ctr(ws[0] if not ws.is_empty() else "", r.get_center().x, y0 + 68, 13, _dim(GREEN_INK if not cand else INK, a))


func _row(x: float, y: float, label: String, value: String, vcol: Color, a: float, px := 14) -> float:
	_txt(label, x, y, 12, _dim(DIM_INK, a))
	var yy := y
	for w in _wrap(value, px, RIGHT_W - 126.0):
		_txt(w, x + 96, yy, px, _dim(vcol, a))
		yy += px + 5.0
	return maxf(yy, y + 19.0)


func _panel(a: float, picking: bool) -> void:
	var r := Rect2(RIGHT_X, 220, RIGHT_W, 370)
	_win(r, a)
	var x := r.position.x + 12
	var y := r.position.y + 26
	var p: Dictionary = {}
	if state == S.PICK2 and _selectable(cursor):
		p = combine(String(items[first].id), String(items[cursor].id), stratum) if edit == 1 			else combine(String(items[cursor].id), String(items[second].id), stratum)
	elif state == S.PREVIEW or state == S.CUTSCENE or state == S.RESULT:
		p = _prev()
	if p.is_empty():
		# 1ª escolha: detalhe da relíquia sob o cursor
		var it: Dictionary = items[cursor]
		_txt("HIGHLIGHTED", x, y, 12, _dim(DIM_INK, a))
		y += 26
		_txt(String(it.name), x, y, 18, _dim(BONE, a))
		y += 28
		y = _row(x, y, "ATTRIBUTES", stats_text(it.stats) if stats_text(it.stats) != "" else "none", GREEN_INK, a)
		y += 4
		y = _row(x, y, "EFFECT", String(it.lines[0]) if not (it.lines as Array).is_empty() else "none", GOLD_INK, a)
		y += 4
		y = _row(x, y, "WORN BY", String(holders.get(String(it.id), "nobody")), INK, a)
		y += 4
		var hints: Array[String] = [] if bool(it.fused) else _covenant_hints(String(it.id))
		_txt("COVENANTS", x, y, 12, _dim(DIM_INK, a))
		if hints.is_empty():
			_txt("none", x + 96, y, 14, _dim(INK, a))
		for hn in hints:
			for w in _wrap(hn, 13, RIGHT_W - 126.0):
				_txt(w, x + 96, y, 13, _dim(ABYSS, a))
				y += 18
		return
	var live := state == S.PICK2 or state == S.PREVIEW
	var veiled := state == S.CUTSCENE
	_txt("FUSION PREVIEW" if live else ("BINDING..." if veiled else "RESULT"), x, y, 12, _dim(DIM_INK, a))
	y += 28
	_txt("? ? ?" if veiled else String(p.name), x, y, 22, _dim(BONE, a))
	y += 30
	y = _row(x, y, "BASE", "REPLACED BY MAMMON" if bool(p.replaced) else effects_line(p.base_stats, p.base_lines), INK, a)
	y += 4
	var cov: Dictionary = p.cov
	if not cov.is_empty() and not veiled:
		y = _row(x, y, "COVENANT", "%s  %s" % [String(cov.name), String(cov.info)], ABYSS, a)
		y += 4
	y = _row(x, y, "TOTAL", effects_line(p.total_stats, p.total_lines), GREEN_INK, a, 15)
	y += 10
	var short := macca < int(p.cost)
	y = _row(x, y, "SLOTS", "1", INK, a)
	y = _row(x, y + 2, "COST", "%d M" % int(p.cost), NEG_INK if short else GOLD_INK, a)
	y = _row(x, y + 2, "MACCA", "%d M  ->  %d M" % [macca, macca - int(p.cost)], INK, a)
	y += 8
	var warn := _equipped_warning(p) if state == S.PREVIEW or live else ""
	if warn != "":
		for w in _wrap(warn, 12, RIGHT_W - 24.0):
			_txt(w, x, y, 12, _dim(NEG_INK, a))
			y += 16
	_txt("THIS BINDING CANNOT BE UNDONE.", x, r.end.y - 36, 13, _dim(BLOOD_HI, a))
	if state == S.PREVIEW:
		_txt("NOT ENOUGH MACCA    TAB: CHANGE  X: BACK" if short else "Z: BIND   TAB: CHANGE   X: BACK", x, r.end.y - 14, 15, _dim(INK, a))
	elif live:
		_txt("Z: CONFIRM THIS PAIR", x, r.end.y - 14, 14, _dim(DIM_INK, a))


func _equipped_warning(p: Dictionary) -> String:
	var who: Array[String] = []
	for id in [String(p.a), String(p.b)]:
		if holders.has(id):
			who.append("%s ON %s" % [SurvivalRelics.name_of(id), String(holders[id])])
	return "WILL BE UNEQUIPPED: " + ", ".join(who) if not who.is_empty() else ""


# ---------------------------------------------------------------- tela de resultado

func _draw_result() -> void:
	var p := last_result
	var k := clampf(result_age / 0.5, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var dy := lerpf(0.0, -212.0, e)
	_scr(String(p.name), CENTER.x, 312.0 + dy, 34, BONE)
	if _has_cov:
		var cy := lerpf(428.0, 176.0, e)
		_ctr("COVENANT", 408, cy - 38, 13, _dim(ABYSS, 0.9))
		_scr(_cov_name, 408, cy, 30, BONE)
	var a := clampf((result_age - 0.25) / 0.45, 0.0, 1.0)
	if a <= 0.0:
		return
	var rows: Array = []
	rows.append(["TOTAL WHEN EQUIPPED", effects_line(p.total_stats, p.total_lines), GREEN_INK])
	rows.append(["BASE", "REPLACED BY MAMMON" if bool(p.replaced) else effects_line(p.base_stats, p.base_lines), INK])
	if _has_cov:
		rows.append(["COVENANT %s" % String((p.cov as Dictionary).name), String((p.cov as Dictionary).info), ABYSS])
	rows.append(["EQUIPMENT SLOTS", "1", INK])
	rows.append(["FUSION COST PAID", "%d M" % int(p.cost), GOLD_INK])
	rows.append(["MACCA LEFT", "%d M" % macca, INK])
	if not unequipped_from.is_empty():
		rows.append(["UNEQUIPPED", ", ".join(unequipped_from), NEG_INK])
	rows.append(["EQUIP ON", "", INK])
	var top := 214.0 if _has_cov else 196.0
	var h := 24.0 + rows.size() * 30.0
	var r := Rect2(88, top, 640, h)
	_win(r, a)
	for i in rows.size():
		var y := r.position.y + 34 + i * 30.0
		_txt(String(rows[i][0]), r.position.x + 20, y, 13, _dim(DIM_INK, a))
		if String(rows[i][0]) == "EQUIP ON":
			var ox := r.position.x + 230
			for oi in equip_opts.size():
				var on := oi == equip_i
				var label := "[%s]" % equip_opts[oi] if on else equip_opts[oi]
				_txt(label, ox, y, 16, _dim(BONE if on else DIM_INK, a))
				ox += font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22.0
			continue
		_txt(String(rows[i][1]), r.position.x + 230, y, 16, _dim(rows[i][2], a))
	_ctr(("Up/Down: who wears it   Z: CONTINUE" if equip_opts.size() > 1 else "Z: CONTINUE"), 408, 606, 15, _dim(DIM_INK, a))


# ---------------------------------------------------------------- ruído determinístico

static func _h(n: int) -> float:
	return fposmod(sin(float(n) * 127.1 + 311.7) * 43758.5453, 1.0)


func _hf(a: float, b: int) -> float:
	return _h(int(a * 1000.0) * 31 + b * 7)


func _frame() -> int:
	return int(floor(t * 12.0))   # rabisco: jitter em passos de 12 FPS (D-125)


# ---------------------------------------------------------------- geometria das letras

func _contours(ch: String) -> Array:
	if _contour_cache.has(ch):
		return _contour_cache[ch]
	var out: Array = []
	var ts := TextServerManager.get_primary_interface()
	var rids := font.get_rids()
	if ts != null and not rids.is_empty() and ts.get_name().findn("dummy") < 0:
		var gi := ts.font_get_glyph_index(rids[0], REF, ch.unicode_at(0), 0)
		var c: Dictionary = ts.font_get_glyph_contours(rids[0], REF, gi)
		var pts: PackedVector3Array = c.get("points", PackedVector3Array())
		var ends: PackedInt32Array = c.get("contours", PackedInt32Array())
		var s := 0
		for e in ends:
			var poly := _flatten(pts.slice(s, e + 1))
			if poly.size() >= 3:
				out.append(poly)
			s = e + 1
	_contour_cache[ch] = out
	return out


static func _flatten(src: PackedVector3Array) -> PackedVector2Array:
	var n := src.size()
	var out := PackedVector2Array()
	if n < 3:
		return out
	# começa num ponto "on"; se todos forem controles, no ponto médio dos dois primeiros
	var start := -1
	for i in n:
		if src[i].z >= 0.5:
			start = i
			break
	var seq: Array = []
	if start < 0:
		var m := (Vector2(src[0].x, src[0].y) + Vector2(src[1].x, src[1].y)) * 0.5
		seq.append([m, true])
		for i in range(1, n):
			seq.append([Vector2(src[i].x, src[i].y), false])
		seq.append([Vector2(src[0].x, src[0].y), false])
	else:
		for k in n:
			var q := src[(start + k) % n]
			seq.append([Vector2(q.x, q.y), q.z >= 0.5])
	seq.append(seq[0])
	var cur: Vector2 = seq[0][0]
	out.append(cur)
	var i := 1
	while i < seq.size():
		var pt: Vector2 = seq[i][0]
		if bool(seq[i][1]):
			out.append(pt)
			cur = pt
			i += 1
		else:
			var nxt: Vector2 = seq[mini(i + 1, seq.size() - 1)][0]
			var end := nxt if bool(seq[mini(i + 1, seq.size() - 1)][1]) else (pt + nxt) * 0.5
			for s in range(1, 6):
				var u := float(s) / 5.0
				out.append(cur.lerp(pt, u).lerp(pt.lerp(end, u), u))
			cur = end
			i += 2 if bool(seq[mini(i + 1, seq.size() - 1)][1]) else 1
	return out


## Posições do centro de cada letra de uma linha centrada em `cx`, na linha de base `y`.
func _line_layout(s: String, cx: float, y: float, px: float) -> Array:
	var out: Array = []
	var total := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	var x := cx - total * 0.5
	for i in s.length():
		var ch := s[i]
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
		out.append({"ch": ch, "x": x, "y": y, "w": w})
		x += w
	return out


func _build_ritual(res: Dictionary, cov: String) -> void:
	_glyphs.clear()
	_fils.clear()
	var name_a := String(res.name_a)
	var name_b := String(res.name_b)
	var wa: PackedStringArray = name_a.split(" ")
	var wb: PackedStringArray = name_b.split(" ")
	var ia := int(res.word_a)
	var ib := int(res.word_b)
	var a_first := bool(res.a_first)
	var px := 30.0
	var rs := px / float(REF)
	var start_a := _line_layout(name_a, CENTER.x, 256.0, px)
	var start_b := _line_layout(name_b, CENTER.x, 384.0, px)
	var res_line := _line_layout(String(res.name), CENTER.x, 312.0, px)
	var anc_a := _anchor(0, name_a)
	var anc_b := _anchor(1, name_b)
	var pre_px := float(anc_a.px)
	var pre_a := _line_layout(name_a, float(anc_a.cx), float(anc_a.y), pre_px)
	var pre_b := _line_layout(name_b, float(anc_b.cx), float(anc_b.y), pre_px)
	var off_a := 0 if a_first else wb[ib].length() + 1
	var off_b := wa[ia].length() + 1 if a_first else 0
	var idx := 0
	for g in 2:
		var st: Array = start_a if g == 0 else start_b
		var pr: Array = pre_a if g == 0 else pre_b
		var words: PackedStringArray = wa if g == 0 else wb
		var chosen := ia if g == 0 else ib
		var off := off_a if g == 0 else off_b
		var word_i := 0
		var in_word := 0
		for i in st.size():
			if String(st[i].ch) == " ":
				word_i += 1
				in_word = 0
				continue
			var keep := word_i == chosen
			var target: Dictionary = res_line[off + in_word] if keep else st[i]
			_add_glyph(g, st[i], target, pr[i], px, rs, pre_px, idx)
			(_glyphs[_glyphs.size() - 1] as Dictionary)["keep"] = keep
			in_word += 1
			idx += 1
	if cov != "":
		var cl := _line_layout(cov, CENTER.x, 428.0, 34.0)
		for i in cl.size():
			if String(cl[i].ch) == " ":
				continue
			_add_glyph(3, cl[i], cl[i], cl[i], 34.0, 34.0 / float(REF), 34.0, idx)
			(_glyphs[_glyphs.size() - 1] as Dictionary)["keep"] = true
			idx += 1
	_build_filaments()


func _add_glyph(group: int, st: Dictionary, rs: Dictionary, pr: Dictionary, st_px: float, res_scale: float, pre_px: float, idx: int) -> void:
	var polys := _contours(String(st.ch))
	var g := {"group": group, "ch": String(st.ch), "idx": idx,
		"start": Vector2(st.x, st.y), "res": Vector2(rs.x, rs.y), "pre": Vector2(pr.x, pr.y),
		"s0": st_px / float(REF), "s_res": res_scale if group < 3 else st_px / float(REF),
		"s_pre": pre_px / float(REF), "pre_px": pre_px, "px_start": st_px, "px_res": int(round(res_scale * REF)) if group < 3 else int(st_px),
		"chunks": []}
	if group == 3:
		g["px_res"] = 34
	# quebra cada contorno em traços de 4..7 pontos (sobrepostos num ponto)
	var ci := 0
	for poly in polys:
		var n: int = poly.size()
		var per := maxi(3, int(round(float(n) / 4.0)))
		var s := 0
		while s < n - 1:
			var e := mini(n, s + per + 1)
			var pts := PackedVector2Array()
			for j in range(s, e):
				pts.append(poly[j])
			if e >= n and s + per >= n - 1:
				pts.append(poly[0])
			var c := Vector2.ZERO
			for q in pts:
				c += q
			c /= float(pts.size())
			var sd := idx * 131 + ci * 17 + group * 7
			(g.chunks as Array).append({"pts": pts, "c": c, "seed": sd,
				"delay": _h(sd + 1) * 0.35, "dir": Vector2.from_angle(_h(sd + 2) * TAU),
				"mag": 10.0 + _h(sd + 3) * 22.0, "spin": (_h(sd + 4) - 0.5) * 2.4})
			ci += 1
			s += per
	_glyphs.append(g)


func _build_filaments() -> void:
	# tethers: letra -> seu próprio traço ; suturas: traço de A <-> traço de B
	var ca: Array = []
	var cb: Array = []
	for gi in _glyphs.size():
		var g: Dictionary = _glyphs[gi]
		for ki in (g.chunks as Array).size():
			if int(g.group) == 0:
				ca.append([gi, ki])
			elif int(g.group) == 1:
				cb.append([gi, ki])
	for i in range(0, ca.size(), 4):
		_fils.append({"kind": 0, "a": ca[i], "seed": 900 + i})
	for i in range(0, cb.size(), 4):
		_fils.append({"kind": 0, "a": cb[i], "seed": 1500 + i})
	var n := mini(ca.size(), cb.size())
	n = 0
	for gi in _glyphs.size():
		var g: Dictionary = _glyphs[gi]
		if int(g.group) < 3 and bool(g.get("keep", true)):
			for ki in range(0, (g.chunks as Array).size(), 3):
				_fils.append({"kind": 2, "a": [gi, ki], "seed": 2400 + gi * 9 + ki})


# ---------------------------------------------------------------- tempo e curvas

static func _ease_in_out(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


static func _ease_in(u: float, p: float = 3.0) -> float:
	return pow(clampf(u, 0.0, 1.0), p)


static func _ease_out(u: float, p: float = 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), p)


static func _out_back(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	var c1 := 1.9
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)


func _unrest() -> float:
	# 0..1: o quanto a matéria está "febril" neste instante
	return clampf(_ease_in_out((t - 0.4) / 0.6) * (1.0 - _ease_in_out((t - 2.9) / 0.5)), 0.0, 1.0)


func _vp() -> Dictionary:
	# variações A/B/C = intensidades, mesma coreografia
	var m := [Vector3(1.7, 0.6, 0.6), Vector3(0.7, 1.8, 0.6), Vector3(0.7, 0.7, 2.0)][variant] as Vector3
	return {"frag": m.x * k_frag, "fil": m.y * k_fil, "int": m.z * k_int}


## Estado de um traço no instante t: posição central, escala, giro, alongamento (dir) e "in-flight" 0..1.
func _chunk_pos(g: Dictionary, ck: Dictionary, tm: float) -> Dictionary:
	var gp := int(g.group)
	var vp := _vp()
	var fr: float = vp.frag
	var home_start: Vector2 = g.start
	var scl: float = g.s0
	var pre_k := 0.0
	if gp < 2:
		pre_k = 1.0 - _ease_in_out(tm / T_ISO)
		home_start = (g.start as Vector2).lerp(g.pre, pre_k) if gp < 2 else g.start
		scl = lerpf(g.s0, g.s_pre, pre_k)
	var c: Vector2 = ck.c
	var s0_pos: Vector2 = home_start + c * scl
	var seed: int = ck.seed
	var res_pos: Vector2 = (g.res as Vector2) + c * float(g.s_res)
	var dir: Vector2 = ck.dir
	var pos := s0_pos
	var stretch := 1.0
	var rot := 0.0
	var sc := scl
	var alpha := 1.0
	var flight := 0.0
	var radial := Vector2.ZERO
	if gp == 2:
		# "+": nasce da massa depois da convergência
		alpha = 0.0
	if gp == 3:
		alpha = 0.0
	if gp < 2:
		var drift: Vector2 = dir * float(ck.mag) * fr
		var swirl_sign := 1.0 if gp == 0 else -1.0
		if tm < T_ISO:
			var tremble := _ease_in((tm - 0.35) / 0.2, 1.6)
			pos = s0_pos + Vector2(_hf(tm * 12.0, seed) - 0.5, _hf(tm * 12.0, seed + 5) - 0.5) * 2.0 * 2.0 * tremble * fr
		elif tm < T_CON:
			# VÓRTICE: as duas palavras giram juntas num funil que acelera e fecha
			var sp := _spiral(g, ck, tm)
			pos = sp.pos
			radial = sp.tan
			rot = float(ck.spin) * 0.6 * sp.v * fr
			stretch = 1.0 + 3.0 * pow(sp.v, 0.8) * fr
			flight = 1.0
			sc = scl * (1.0 - 0.3 * _ease_in((sp.v - 0.8) / 0.2, 2.0))
		else:
			var d: float = ck.delay * 0.8
			var u := clampf(((tm - T_CON) / (T_REC - T_CON) - d) / (1.0 - d), 0.0, 1.0)
			var e := _out_back(u)
			var from_p: Vector2 = _spiral(g, ck, T_CON - 0.0001).pos
			pos = from_p.lerp(res_pos, e)
			# arco: curva lateral que se desfaz
			var perp := (res_pos - from_p).orthogonal().normalized()
			pos += perp * sin(u * PI) * 26.0 * (1.0 - u) * fr * (1.0 if gp == 0 else -1.0)
			stretch = lerpf(2.4, 1.0, _ease_out(u, 2.0))
			rot = lerpf(float(ck.spin) * 1.7, 0.0, _ease_out(u, 2.5)) * fr
			sc = lerpf(scl * 0.65, float(g.s_res), _ease_out(u, 2.0))
			flight = 1.0 - _ease_in((u - 0.55) / 0.45, 2.0)
	return {"pos": pos, "sc": sc, "rot": rot, "stretch": stretch, "alpha": alpha, "flight": flight, "radial": radial}


## Espiral do vórtice: raio encolhe, ângulo acelera (v^1.7), disco achatado em elipse. Mesma direção nas duas palavras.
func _spiral(g: Dictionary, ck: Dictionary, tm: float) -> Dictionary:
	var seed: int = ck.seed
	var fr: float = _vp().frag
	var scl: float = g.s0
	var p1: Vector2 = (g.start as Vector2) + (ck.c as Vector2) * scl
	var rel := p1 - CENTER
	var r0 := rel.length()
	var a0 := rel.angle()
	var w := clampf((tm - T_ISO) / (T_CON - T_ISO), 0.0, 1.0)
	var d := clampf(0.02 + 0.3 * (r0 / 230.0) * _h(seed + 11), 0.0, 0.34)
	var v := clampf((w - d) / (1.0 - d), 0.0, 1.0)
	var ent := clampf(v / 0.8, 0.0, 1.0)
	var r := r0 * (1.0 - 0.5 * _ease_in_out(ent)) * (1.0 + 0.05 * sin(v * 17.0 + float(seed)) * ent)
	var col_k := clampf((v - 0.8) / 0.2, 0.0, 1.0)
	# antecipação: leve recuo antes de despencar
	r *= 1.0 + 0.06 * sin(clampf(col_k * 3.0, 0.0, 1.0) * PI)
	r = r * (1.0 - _ease_in(col_k, 3.2)) + 2.0 + 3.0 * _h(seed + 9)
	var turns := TAU * (1.15 + 0.5 * _h(seed + 7))
	var th := a0 + turns * pow(v, 1.7)
	var u := Vector2(cos(th), sin(th))
	var pos := CENTER + Vector2(u.x * r, u.y * r * 0.78)
	var tan := Vector2(-u.y, u.x * 0.78).normalized()
	return {"pos": pos, "tan": tan, "v": v}


# ---------------------------------------------------------------- warp espacial

func _warp(p: Vector2, tm: float) -> Vector2:
	var w := float(_vp()["int"])
	var act := clampf(_ease_in_out((tm - T_ISO) / 1.1) * (1.0 - _ease_in_out((tm - T_REC) / 0.5)), 0.0, 1.0)
	if act <= 0.0 or w <= 0.0:
		return p
	var rel := p - CENTER
	var d := rel.length()
	var near := exp(-d / 150.0)
	# compressão anisotrópica horizontal + onda de interferência
	var o := p
	o.x = CENTER.x + rel.x * (1.0 - 0.18 * near * act * w)
	o.y += sin(rel.x * 0.09 + tm * 14.0) * 3.0 * near * act * w
	o.x += sin(rel.y * 0.13 - tm * 9.0) * 2.5 * near * act * w
	return o


# ---------------------------------------------------------------- cutscene

func _flash_at(tm: float) -> float:
	# impacto breve em branco ósseo: sobe em 30 ms, cai em ~320 ms
	if tm < 2.80 or tm >= 3.18:
		return 0.0
	if tm < 2.83:
		return (tm - 2.80) / 0.03
	return _ease_out(1.0 - (tm - 2.83) / 0.35, 3.0)


var _flash_v := 0.0


## Durante o impacto o que sobra da matéria vira negativo (tinta escura sobre o osso).
func _inkc(c: Color) -> Color:
	if _flash_v <= 0.3:
		return c
	var k := clampf((_flash_v - 0.3) / 0.4, 0.0, 1.0)
	return Color(c.r * (1.0 - k) + 0.03 * k, c.g * (1.0 - k) + 0.01 * k, c.b * (1.0 - k) + 0.05 * k, maxf(c.a, 0.9 * k * minf(1.0, c.a * 3.0)))


func _draw_cutscene() -> void:
	var tm := t
	var vp := _vp()
	_flash_v = _flash_at(tm) * k_imp
	if _flash_v > 0.0:
		draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(BONE.r, BONE.g, BONE.b, clampf(_flash_v, 0.0, 1.0)))
	# 0..0.55: a interface some; os nomes ficam e vão para as posições do ritual
	if tm < T_ISO + 0.05:
		var f := _ease_in_out(tm / (T_ISO * 0.8))
		var keep := [items, first, second, holders, macca]
		if not _snap.is_empty():
			items = _snap.items
			first = _snap.first
			second = _snap.second
			holders = _snap.holders
			macca = _snap.macca
		_draw_preview(f, false)
		items = keep[0]
		first = keep[1]
		second = keep[2]
		holders = keep[3]
		macca = keep[4]
	var un := _unrest()
	# campo de interferência (Moiré) localizado
	_draw_moire(tm, vp)
	# filamentos
	_draw_filaments(tm, vp)
	# letras
	_draw_glyphs(tm, vp)
	# implosão: linhas convergentes + impacto ósseo
	_draw_impact(tm)
	if _has_cov:
		_draw_covenant(tm, vp)
	_draw_lab_timeline_hint()


func _draw_glyphs(tm: float, vp: Dictionary) -> void:
	var fidx := int(floor(tm * 12.0))
	var rest_a := 0.0
	for g in _glyphs:
		var gp := int(g.group)
		if gp == 3:
			continue
		var fully_whole := tm < 0.3 or tm >= T_REC + 0.12
		for ck in g.chunks:
			var st := _chunk_pos(g, ck, tm)
			if fully_whole:
				continue
			if not bool(g.get("keep", true)) and tm >= T_CON + 0.02:
				continue
			var col := BONE
			var u_alpha := 1.0
			if tm >= T_REC - 0.1:
				u_alpha = 1.0 - clampf((tm - (T_REC - 0.1)) / 0.22, 0.0, 1.0)
			elif tm < 0.55:
				u_alpha = clampf((tm - 0.3) / 0.25, 0.0, 1.0)
			_draw_chunk(ck, st, tm, fidx, Color(col.r, col.g, col.b, u_alpha), vp)
	# letras inteiras (estado de repouso): antes de quebrar e depois de recompor
	if tm < 0.55:
		var k := _ease_in_out(tm / T_ISO)
		for g in _glyphs:
			if int(g.group) > 1:
				continue
			var a_w := 1.0 - clampf((tm - 0.3) / 0.25, 0.0, 1.0)
			if a_w <= 0.0:
				continue
			var pos := (g.start as Vector2).lerp(g.pre, 1.0 - k)
			var tremble := _ease_in((tm - 0.35) / 0.6, 1.6)
			pos += Vector2(_hf(tm * 12.0, int(g.idx)) - 0.5, _hf(tm * 12.0, int(g.idx) + 3) - 0.5) * 2.0 * tremble
			var px := int(round(lerpf(float(g.px_start), float(g.pre_px), 1.0 - k)))
			draw_string(font, pos, String(g.ch), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(BONE.r, BONE.g, BONE.b, a_w))
	if tm >= T_REC - 0.1:
		var a_r := clampf((tm - (T_REC - 0.1)) / 0.22, 0.0, 1.0)
		for g in _glyphs:
			if int(g.group) > 2 or not bool(g.get("keep", true)):
				continue
			var pos: Vector2 = _warp(g.res, tm)
			if _has_cov:
				pos = _cov_squeeze(pos, tm)
			var col := Color(BONE.r, BONE.g, BONE.b, a_r)
			if int(g.group) == 2:
				col.a = a_r
			draw_string(font, pos, String(g.ch), HORIZONTAL_ALIGNMENT_LEFT, -1, int(g.px_res), col)


func _cov_squeeze(p: Vector2, tm: float) -> Vector2:
	# 2ª contração do Covenant: a palavra aperta em direção ao centro e solta com follow-through
	var k := _cov_contract(tm)
	return CENTER + (p - CENTER) * (1.0 - 0.14 * k)


func _cov_contract(tm: float) -> float:
	if tm < COV_T0:
		return 0.0
	var u := (tm - COV_T0) / 0.14
	if u < 1.0:
		return _ease_in(u, 2.0)
	var v := (tm - COV_T0 - 0.14) / 0.3
	return maxf(0.0, (1.0 - _ease_out(v, 2.0))) * (1.0 + 0.25 * sin(v * 9.0) * (1.0 - v))


func _draw_chunk(ck: Dictionary, st: Dictionary, tm: float, fidx: int, col: Color, vp: Dictionary) -> void:
	var pts := PackedVector2Array()
	var sc: float = st.sc
	var stretch: float = st.stretch
	var rot: float = st.rot
	var dir: Vector2 = Vector2.from_angle(rot + float(ck.seed % 7)) if st.radial == Vector2.ZERO else st.radial
	var seed: int = ck.seed
	var jit: float = 0.9 + 2.4 * _unrest() * float(vp.frag)
	for q in ck.pts:
		var rel: Vector2 = ((q as Vector2) - (ck.c as Vector2)) * sc
		# alongamento anisotrópico ao longo de `dir`, compressão perpendicular
		var par := dir * rel.dot(dir) * stretch
		var per := (rel - dir * rel.dot(dir)) * (1.0 / sqrt(maxf(stretch, 1.0)))
		var v := (par + per).rotated(rot * 0.35)
		v += Vector2(_h(fidx * 31 + seed + int(q.x * 3.0)) - 0.5, _h(fidx * 47 + seed + int(q.y * 3.0)) - 0.5) * jit
		pts.append(_warp((st.pos as Vector2) + v, tm))
	_stroke(pts, col, 1.8)
	# 2º traço deslocado (rabisco duplo), em sangue quando febril
	var pts2 := PackedVector2Array()
	for p in pts:
		pts2.append(p + Vector2(_h(fidx * 13 + seed) - 0.5, _h(fidx * 17 + seed) - 0.5) * (0.4 + 2.4 * _unrest()))
	_stroke(pts2, Color(BLOOD_HI.r, BLOOD_HI.g, BLOOD_HI.b, col.a * 0.6 * _unrest() * (1.0 - 0.85 * _ease_in_out((tm - 1.4) / 0.5))), 1.1)
	# rasgo analógico: cópia deslocada em faixa horizontal
	if float(vp["int"]) > 0.0 and _unrest() > 0.35 and _h(fidx * 7 + seed) > 0.86:
		var off := Vector2((_h(fidx + seed) - 0.5) * 22.0 * float(vp["int"]), 0)
		var pts3 := PackedVector2Array()
		for p in pts:
			pts3.append(p + off)
		_stroke(pts3, Color(ABYSS.r, ABYSS.g, ABYSS.b, col.a * 0.7), 1.2)


func _stroke(pts: PackedVector2Array, col: Color, w: float) -> void:
	if pts.size() >= 2 and col.a > 0.01:
		draw_polyline(pts, _inkc(col), w, false)


# ---------------------------------------------------------------- filamentos

func _chunk_world(gi: int, ki: int, tm: float) -> Vector2:
	var g: Dictionary = _glyphs[gi]
	var ck: Dictionary = (g.chunks as Array)[ki]
	return _warp(_chunk_pos(g, ck, tm).pos, tm)


func _home_world(gi: int, ki: int, tm: float) -> Vector2:
	var g: Dictionary = _glyphs[gi]
	var ck: Dictionary = (g.chunks as Array)[ki]
	var pre_k := 1.0 - _ease_in_out(tm / T_ISO) if int(g.group) < 2 else 0.0
	var h: Vector2 = (g.start as Vector2).lerp(g.pre, pre_k) if int(g.group) < 2 else g.start
	return h + (ck.c as Vector2) * lerpf(float(g.s0), float(g.s_pre), pre_k)


func _draw_filaments(tm: float, vp: Dictionary) -> void:
	var fk: float = vp.fil
	if fk <= 0.0:
		return
	var fidx := int(floor(tm * 12.0))
	_draw_arms(tm, fk, fidx)
	for f in _fils:
		var kind: int = f.kind
		var seed: int = f.seed
		if kind == 0:
			# tether: ancora na própria letra, estica até o traço que se solta e rompe
			if tm < 0.6 or tm > 2.0:
				continue
			var a := _home_world(f.a[0], f.a[1], tm)
			var b := _chunk_world(f.a[0], f.a[1], tm)
			var dist := a.distance_to(b)
			var life := _ease_in((tm - 0.62) / 0.3, 1.5)
			var maxlen := 24.0 + 34.0 * _h(seed)
			var broken := dist > maxlen and tm > 1.0
			var vis := life * (1.0 - _ease_in((tm - 1.5 - 0.3 * _h(seed + 2)) / 0.5, 1.5))
			if vis <= 0.01:
				continue
			var end := b
			if broken:
				end = a.lerp(b, clampf(maxlen / maxf(dist, 1.0), 0.0, 1.0) * (1.0 - _ease_in((tm - 1.0) / 0.9, 1.2)))
			_fiber(a, end, seed, 3.2 * fk, 0.55, fidx, Color(BONE_DIM.r, BONE_DIM.g, BONE_DIM.b, 0.8 * vis), tm, 2.0 + 6.0 * (1.0 - clampf(dist / 60.0, 0.0, 1.0)))
		elif kind == 1:
			var s0 := 1.2 + 0.4 * _h(seed)
			var e0 := T_CON - 0.02
			if tm < s0 or tm > e0 + 0.04:
				continue
			var a2 := _chunk_world(f.a[0], f.a[1], tm)
			var b2 := _chunk_world(f.b[0], f.b[1], tm)
			var grow := _ease_out((tm - s0) / 0.45, 2.0)
			var tens := clampf(1.0 - a2.distance_to(b2) / 260.0, 0.0, 1.0)
			var tail := 1.0 - _ease_in((tm - (T_CON - 0.08)) / 0.1, 2.0)
			var wid := (3.4 + 3.2 * tens) * fk
			var mid := a2.lerp(b2, grow)
			var col1 := Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.9 * tail)
			var col2 := Color(BONE_DIM.r, BONE_DIM.g, BONE_DIM.b, 0.6 * tail)
			# duas fibras de fases opostas = entrelaçamento
			_fiber(a2, mid, seed, wid, 1.0 - tens * 0.5, fidx, col1, tm, 12.0 + 18.0 * (1.0 - tens), 0.0)
			_fiber(a2, mid, seed + 50, wid * 0.7, 1.0 - tens * 0.5, fidx, col2, tm, 12.0 + 18.0 * (1.0 - tens), PI)
		else:
			# resíduo de sutura: do traço já no lugar até o centro, encolhe e some
			var s2 := T_CON + 0.05 + 0.2 * _h(seed)
			if tm < s2 or tm > T_REC + 0.25:
				continue
			var k := (tm - s2) / (T_REC + 0.25 - s2)
			var a3 := _chunk_world(f.a[0], f.a[1], tm)
			var end3 := CENTER.lerp(a3, _ease_in(k, 1.6))
			var al := (1.0 - _ease_in(k, 2.0)) * 0.7
			if al <= 0.02:
				continue
			_fiber(a3, end3, seed, 2.2 * fk, 0.5, fidx, Color(BONE_DIM.r, BONE_DIM.g, BONE_DIM.b, al), tm, 3.0)
	# Covenant: as fibras remanescentes voltam a se tensionar a partir das letras do resultado
	if _has_cov and tm >= COV_T0 - 0.02 and tm < DUR:
		var k := clampf((tm - COV_T0) / 0.18, 0.0, 1.0) * (1.0 - _ease_in((tm - 3.95) / 0.25, 1.6))
		if k > 0.02:
			var n := 0
			for g in _glyphs:
				if int(g.group) > 1 or not bool(g.get("keep", true)):
					continue
				var a4: Vector2 = _cov_squeeze(g.res, tm) + Vector2(float(g.px_res) * 0.25, -float(g.px_res) * 0.3)
				_fiber(a4, CENTER.lerp(a4, 1.0 - 0.75 * k), 700 + n, 1.3 * fk, 0.35 * (1.0 - k) + 0.1, int(floor(tm * 12.0)),
						Color(ABYSS.r, ABYSS.g, ABYSS.b, 0.85 * k), tm, 2.0)
				n += 1


## Braços do vórtice: espirais grossas e afilando, uma família sangue (relíquia A) e outra osso (B).
func _draw_arms(tm: float, fk: float, fidx: int) -> void:
	if tm < 0.7 or tm > T_CON + 0.02:
		return
	var grow := _ease_out(clampf((tm - 0.7) / 0.7, 0.0, 1.0), 2.0)
	var wr := clampf((tm - T_ISO) / (T_CON - T_ISO), 0.0, 1.0)
	var shrink := 1.0 - _ease_in((tm - T_ENT) / (T_CON - T_ENT), 2.6)
	var R := 215.0 * grow * shrink
	if R < 3.0:
		return
	var rot := 7.2 * pow(wr, 1.7)
	var arms := 5
	for k in arms:
		var col := Color(BLOOD.r, BLOOD.g, BLOOD.b, 0.92) if k % 2 == 0 else Color(BONE_DIM.r, BONE_DIM.g, BONE_DIM.b, 0.8)
		var th0 := TAU * float(k) / float(arms) + 0.3
		var prev := Vector2.ZERO
		for i in 31:
			var s := float(i) / 30.0
			var rr := R * pow(1.0 - s, 1.25) + 1.5
			var th := th0 + rot + s * (3.4 + 0.8 * sin(float(k)))
			var jit := (_h(fidx * 19 + k * 31 + i) - 0.5) * 3.0 * fk
			var pt := CENTER + Vector2(cos(th) * (rr + jit), sin(th) * (rr + jit) * 0.78)
			if i > 0:
				var wd := (6.5 * (1.0 - s * 0.85) * (0.8 + 0.4 * _h(k * 7 + i))) * fk
				if wd >= 1.0:
					draw_line(_warp(prev, tm), _warp(pt, tm), _inkc(col), wd, false)
					if wd > 2.4:
						draw_circle(_warp(pt, tm), wd * 0.5, _inkc(col))
			prev = pt


## Fibra orgânica: espessura variável, ondulação secundária, ramo lateral e pontos de ancoragem.
func _fiber(a: Vector2, b: Vector2, seed: int, width: float, slack: float, fidx: int, col: Color, tm: float, amp: float, phase := 0.0) -> void:
	var ln := a.distance_to(b)
	if ln < 2.0 or col.a < 0.02:
		return
	col = _inkc(col)
	var n := clampi(int(ln / 7.0), 5, 18)
	var dirv := (b - a) / ln
	var nrm := dirv.orthogonal()
	var ph := _h(seed) * TAU + phase
	var pts: Array = []
	for i in n + 1:
		var s := float(i) / float(n)
		var env := pow(sin(PI * s), 0.8)
		var wave := sin(s * (3.0 + 2.0 * _h(seed + 1)) * PI + ph + tm * 5.0) + 0.45 * sin(s * 9.0 * PI + ph * 1.7 + tm * 9.0)
		var jit := (_h(fidx * 29 + seed + i * 3) - 0.5) * 2.4
		pts.append(a.lerp(b, s) + nrm * (amp * slack * env * wave + jit * env))
	for i in n:
		var wv := width * (0.45 + 0.9 * _h(seed + i * 5 + 3)) * (0.6 + 0.4 * sin(PI * float(i) / float(n)))
		draw_line(pts[i], pts[i + 1], col, maxf(1.0, wv), false)
		if wv > 2.2:
			draw_circle(pts[i + 1], wv * 0.5, col)
	# ramificação orgânica (ramo curto) a meio do caminho
	if _h(seed + 77) > 0.35 and ln > 24.0:
		var bi := int(n * (0.3 + 0.4 * _h(seed + 78)))
		var side := 1.0 if _h(seed + 79) > 0.5 else -1.0
		var q: Vector2 = pts[bi]
		var q2 := q + (nrm * side * 0.8 + dirv * 0.4).normalized() * (8.0 + 14.0 * _h(seed + 80))
		var q3 := q2 + (nrm * side * 0.3 + dirv * (0.5 + 0.5 * _h(seed + 81))).normalized() * 7.0
		draw_line(q, q2, col, maxf(1.0, width * 0.5), false)
		draw_line(q2, q3, Color(col.r, col.g, col.b, col.a * 0.7), 1.0, false)
	# âncoras
	draw_circle(a, maxf(1.0, width * 0.7), col)
	draw_circle(b, maxf(1.0, width * 0.7), col)


# ---------------------------------------------------------------- moiré e impacto

func _draw_moire(tm: float, vp: Dictionary) -> void:
	var ik: float = vp["int"]
	if ik <= 0.0:
		return
	var grow := _ease_in_out((tm - 0.8) / 0.9)
	var collapse := 1.0 - _ease_in((tm - T_ENT) / (T_CON - T_ENT), 2.5)
	var cut := _ease_in_out((tm - T_REC) / 0.35)
	var k := grow * collapse * (1.0 - cut)
	if _has_cov:
		# o Covenant atravessa o espaço com a mesma interferência, uma única vez
		var cp := clampf((tm - (COV_T0 + 0.12)) / 0.3, 0.0, 1.0)
		if cp > 0.0 and cp < 1.0:
			var r := 40.0 + 460.0 * _ease_out(cp, 2.0)
			var al := (1.0 - cp) * 0.9 * ik
			_moire_rings(r, 0.8, 9, al, tm, 0.72)
			_moire_rings(r, 0.8, 9, al, tm, 0.72, Vector2(5.0, 2.0), 1.02)
	if k <= 0.02:
		return
	var R := lerpf(70.0, 210.0, 1.0 - collapse * 0.55) * k
	var off := Vector2(7.0 * sin(tm * 2.1), 4.0 * cos(tm * 1.7)) * ik
	var al := 0.6 * k * ik
	_moire_rings(R, 0.0, 20, al, tm, 0.78, Vector2.ZERO)
	_moire_rings(R, 0.0, 20, al * 0.9, tm, 0.78, off * 2.0, 1.025)


func _moire_rings(R: float, inner: float, count: int, al: float, tm: float, squash: float, off := Vector2.ZERO, spread := 1.0) -> void:
	if al <= 0.01:
		return
	for i in count:
		var r := R * lerpf(inner, 1.0, float(i + 1) / float(count)) * spread
		var pts := PackedVector2Array()
		for j in 49:
			var a := TAU * float(j) / 48.0
			var wob := 1.0 + 0.05 * sin(a * 3.0 + tm * 6.0 + float(i))
			pts.append(CENTER + off + Vector2(cos(a) * r * wob, sin(a) * r * wob * squash))
		draw_polyline(pts, _inkc(Color(ABYSS.r, ABYSS.g, ABYSS.b, al * (0.5 + 0.5 * float(i % 2)))), 1.0, false)


func _draw_impact(tm: float) -> void:
	var ki: float = k_imp
	# 2.40–2.85: as fibras puxam; linhas de implosão convergem ao centro
	if tm > 2.55 and tm < 2.9:
		var u := clampf((tm - 2.55) / 0.3, 0.0, 1.0)
		var fidx := int(floor(tm * 12.0))
		for i in 26:
			var ang := TAU * (float(i) + _h(i + fidx) * 0.6) / 26.0
			var r1 := lerpf(260.0, 12.0, _ease_in(u, 2.0))
			var r2 := r1 + 34.0 + 50.0 * _h(i)
			draw_line(CENTER + Vector2.from_angle(ang) * r2 * Vector2(1.0, 0.8),
					CENTER + Vector2.from_angle(ang) * r1 * Vector2(1.0, 0.8),
					_inkc(Color(BONE.r, BONE.g, BONE.b, 0.55 * u * ki)), 1.0, false)


# ---------------------------------------------------------------- Covenant

func _draw_covenant(tm: float, vp: Dictionary) -> void:
	# o nome do pacto surge em destaque, das fibras que voltaram a se tensionar
	var t0 := 3.78
	var u := clampf((tm - t0) / 0.3, 0.0, 1.0)
	if u <= 0.0:
		return
	var fidx := int(floor(tm * 12.0))
	_txt("COVENANT", 408, 384, 11, Color(ABYSS.r, ABYSS.g, ABYSS.b, u), HORIZONTAL_ALIGNMENT_CENTER)
	for g in _glyphs:
		if int(g.group) != 3:
			continue
		var d := float(g.idx % 7) * 0.012
		var uu := clampf((tm - t0 - d) / 0.26, 0.0, 1.0)
		var e := _out_back(uu)
		var pos: Vector2 = Vector2(CENTER.x, 392.0).lerp(g.res, e)
		# espremido em largura, esticando para o lugar
		var dist := 1.0 - uu
		var sc_x := 1.0 + 0.0
		var col := BONE
		if dist > 0.0:
			# resíduos: o glifo chega como traços (matéria) e depois vira texto
			for ck in g.chunks:
				var pts := PackedVector2Array()
				var s: float = g.s_res
				for q in ck.pts:
					var rel: Vector2 = ((q as Vector2) - (ck.c as Vector2)) * s * (1.0 + 1.4 * dist)
					rel += Vector2(_h(fidx * 11 + int(ck.seed)) - 0.5, _h(fidx * 5 + int(ck.seed)) - 0.5) * 3.0 * dist
					pts.append(pos + (ck.c as Vector2) * s + rel)
				_stroke(pts, Color(col.r, col.g, col.b, 0.9), 1.8)
		var a := _ease_out(uu, 2.0)
		draw_string(font, pos + Vector2(1, 1), String(g.ch), HORIZONTAL_ALIGNMENT_LEFT, -1, int(g.px_res), Color(BLOOD.r, BLOOD.g, BLOOD.b, a))
		draw_string(font, pos, String(g.ch), HORIZONTAL_ALIGNMENT_LEFT, -1, int(g.px_res), Color(col.r, col.g, col.b, a))


func _draw_lab_timeline_hint() -> void:
	pass


# ---------------------------------------------------------------- laboratório (F1)

func _draw_lab() -> void:
	if not lab_open:
		return
	var r := Rect2(0, 440, 816, 184)
	_lab.draw_rect(r, Color(0, 0, 0, 0.9))
	_lab.draw_rect(r, Color(1, 1, 1, 0.3), false, 1.0)
	_txt("LAB (F1 hides)   t=%.2f / %.1f s   speed x%.2f   %s   variant %s   audio %s   stratum %d" % [
		t, DUR, speed, "PLAY" if playing else "PAUSE", ["A TYPOGRAPHIC", "B ORGANIC", "C FEVERISH"][variant],
		"ON" if audio_on else "OFF", stratum], 12, 458, 10, GOLD_INK, HORIZONTAL_ALIGNMENT_LEFT, _lab)
	_txt("Space pause  R replay  ,/. step  [ ] speed  1/2/3 variant  N plain  V covenant  M audio  I reset inventory  -/= stratum",
			12, 476, 10, INK, HORIZONTAL_ALIGNMENT_LEFT, _lab)
	_txt("Q/W filaments %.2f   A/S fragmentation %.2f   D/F interference %.2f   E/T impact %.2f" % [k_fil, k_frag, k_int, k_imp],
			12, 494, 10, INK, HORIZONTAL_ALIGNMENT_LEFT, _lab)
	var bar := Rect2(12, 512, 792, 10)
	_lab.draw_rect(bar, Color(1, 1, 1, 0.18))
	_lab.draw_rect(Rect2(bar.position, Vector2(bar.size.x * t / DUR, bar.size.y)), Color(1, 1, 1, 0.7))
	for m in [T_ISO, T_UNB, T_ENT, T_CON, T_REC]:
		_lab.draw_line(Vector2(12 + 792.0 * m / DUR, 508), Vector2(12 + 792.0 * m / DUR, 526), BLOOD_HI, 1.0)
	_txt("Isolation | Unbinding | Entanglement | Convergence | Reconstitution | Revelation", 12, 540, 10, INK, HORIZONTAL_ALIGNMENT_LEFT, _lab)
	_txt("Click the bar to scrub.", 12, 556, 10, INK, HORIZONTAL_ALIGNMENT_LEFT, _lab)


func _input(ev: InputEvent) -> void:
	if lab_open and ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var p := (ev as InputEventMouseButton).position
		if Rect2(12, 504, 792, 24).has_point(p):
			if state != S.CUTSCENE:
				state = S.CUTSCENE
			playing = false
			seek((p.x - 12.0) / 792.0 * DUR)
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- áudio procedural

func _play_audio() -> void:
	if not audio_on:
		return
	var key := "cov" if _has_cov else "plain"
	if not _wav_cache.has(key):
		_wav_cache[key] = _make_wav(_has_cov)
	_player.stream = _wav_cache[key]
	_player.pitch_scale = speed
	_player.play()


func stop_audio() -> void:
	if _player != null:
		_player.stop()


func _make_wav(cov: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(DUR * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for i in n:
		var tt := float(i) / float(rate)
		var s := 0.0
		# atrito seco (desintegração): ruído filtrado em estalos
		if tt > 0.55 and tt < 1.5:
			var env := sin(PI * clampf((tt - 0.55) / 0.95, 0.0, 1.0))
			var nz := rng.randf_range(-1.0, 1.0)
			lp += (nz - lp) * 0.35
			s += (nz - lp) * 0.18 * env * (1.0 if rng.randf() > 0.7 else 0.25)
		# tensão crescente de fibras: glissando agudo-grave com vibrato fino
		if tt > 1.35 and tt < 2.85:
			var u := (tt - 1.35) / 1.5
			var f := 110.0 + 520.0 * u * u
			s += sin(TAU * f * tt + 0.8 * sin(TAU * 31.0 * tt)) * 0.10 * sin(PI * minf(u, 1.0) * 0.5 + 0.2) * u
		# interferência analógica discreta (hum + AM)
		if tt > 1.2 and tt < 2.9:
			s += sin(TAU * 60.0 * tt) * 0.03 * (0.5 + 0.5 * sin(TAU * 7.0 * tt))
		# impacto grave na convergência
		if tt >= 2.8 and tt < 3.5:
			var d := tt - 2.8
			s += sin(TAU * (46.0 - 14.0 * d) * d) * 0.65 * exp(-d * 7.0)
			s += rng.randf_range(-1.0, 1.0) * 0.25 * exp(-d * 28.0)
		# ressonância adicional exclusiva do Covenant
		if cov and tt >= COV_T0 + 0.12 and tt < DUR:
			var d := tt - COV_T0 - 0.12
			s += (sin(TAU * 98.0 * d) + 0.6 * sin(TAU * 147.5 * d + 1.0)) * 0.22 * exp(-d * 4.0)
		# dissipação e silêncio
		var fade := 1.0 - clampf((tt - (DUR - 0.5)) / 0.5, 0.0, 1.0)
		var v := clampi(int(s * fade * 32000.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
