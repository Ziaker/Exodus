class_name AnimalEgyptianFX
extends Node2D
## D-140 / D-202 / D-221: magias dos Animais em arte egípcia 2D fluida (zero quantização 10 FPS).
## Porte do protótipo aprovado pelo criador (prototypes/anubis-magics/anpu_seger_mekhat.html):
## SEGER (cabeças de chacal nos cantos, ondas, ícone de silêncio) e MEKHAT (balança, ânfora e pena).
## Sem dano: nada pisca nem treme. Sem ZAHAV.
## Coordenadas das animações: espaço de design 816×624 (lógico × 1.5). Marcas persistentes: lógico 544×416.

const DESIGN_SCALE := 1.5
const INK := Color("0a0608")
const PAPYRUS := Color("d4c198")

const SEGER_DUR := 2.8
const SNAP := 0.85          # a voz do alvo vira linha reta
const HIT_SEGER := 0.9      # instante logo após o SNAP: o status entra aqui
const MEKHAT_DUR := 2.9
const LEVEL := 1.2          # os pratos se igualam: o status entra aqui
const MEKHAT_MARK_AT := 2.5
## D-206 (criador 2026-11-29): no cartão a balança fica translúcida (opacidade do conjunto) e o
## ganho aparece dentro dele, amarelo em ATK, AGI e DEF e azul em MAK e MEF.
const MEKHAT_CARD_ALPHA := 0.55
const STAT_YELLOW := Color("ffd84a")
const STAT_BLUE := Color("9cc2ff")
const FAIL_DUR := 0.8
const CUT := 7.0            # nuca do chacal escondida atrás da lateral

## D-142: Seshen (Lótus Azul), Shesasa (Lago Ígneo) e Metut iguep (Nuvem de Veneno) — 100% fluido (D-221) e 2D chapado (D-140).
const SESHEN_DUR := 2.95
const HIT_SESHEN := 0.95
const SHESASA_DUR := 1.95
const HIT_SHESASA := 0.95
const SHESASA_SETTLE_START := 1.38
const SHESASA_SETTLE_END := 1.85
const METUT_DUR := 1.85
const HIT_METUT := 0.65
const METUT_SETTLE_START := 1.25
const METUT_SETTLE_END := 1.75
## D-220: Kha Heka (Opção 3 — Esvaziamento do Ba) — 100% fluido (D-221) e 2D chapado (D-140, zero 3D/órbita elíptica, zero #ffd84a).
const KHA_HEKA_DUR := 1.48
const HIT_KHA_HEKA := 0.42

## D-222 Lote 6B: Peseh Metut (Gêmeas Wadjet) — fluido (D-221), 2D chapado (D-140), zero #ffd84a fora de ZAHAV.
const PESEH_DUR := 1.60
const HIT_PESEH := 0.44          # as mandíbulas fecham: -15 PHYS e o VENOM do alvo é arrancado
const PESEH_ABSORB_AT := 1.02    # os orbes chegam ao conjurador: +HP e +2 VENOM
const PAL_PESEH := {
	"dark": Color("0f2e1e"), "main": Color("2c7a48"), "bright": Color("78c850"),
	"accent": Color("b86b35"), "light": Color("e6f5c8"), "stone": Color("0d1b14"),
	"grain": Color(0.90, 0.96, 0.78, 0.06),
}

const PAL_KHA_HEKA := {
	"dark": Color("0d2b45"), "main": Color("1b6ca8"), "bright": Color("5ec8f2"),
	"accent": Color("5ec8f2"), "light": Color("d8f4ff"), "stone": Color("09131e"),
	"grain": Color(0.37, 0.78, 0.95, 0.06),
}

const PAL_SESHEN := {
	"main": Color("6072b8"), "dark": Color("3d2159"), "light": Color("ccd3ec"),
	"accent": Color("486b42"), "ochre": Color("bfa048"), "water": Color("2b5d69"),
	"stone": Color("141221"), "grain": Color(0.80, 0.83, 0.93, 0.06),
}
const PAL_SHESASA := {
	"main": Color("b83c24"), "dark": Color("2c0d10"), "light": Color("e09348"),
	"accent": Color("d4c198"), "ember": Color("7a2016"),
	"stone": Color("180c0d"), "grain": Color(0.88, 0.58, 0.28, 0.06),
}
const PAL_METUT := {
	"main": Color("638029"), "dark": Color("1d260b"), "light": Color("cfd696"),
	"accent": Color("9c2d35"), "mist": Color("3e5218"), "wisp": Color("7d9b3b"),
	"stone": Color("1a180f"), "grain": Color(0.81, 0.84, 0.59, 0.06),
}

const PAL_DARK := {"main": Color("361c52"), "dark": Color("030106"), "light": Color("f2eef8"),
	"accent": Color("9b8ab0"), "stone": Color("361c52"), "grain": Color(0.949, 0.933, 0.973, 0.05)}
const PAL_LEAF := {"main": Color("265c3a"), "dark": Color("0f2617"), "light": Color("d4c198"),
	"accent": Color("8f2e2c"), "stone": Color("151710"), "grain": Color(0.831, 0.757, 0.596, 0.06)}
const PAL_AQUA := {"main": Color("2e6c8a"), "dark": Color("143347"), "light": Color("c9d7cf"),
	"accent": Color("a8693c"), "stone": Color("1b1512"), "grain": Color(0.831, 0.757, 0.596, 0.06)}
const JK_COAT := Color("09030f")
const JK_WHITE := Color("f2eef8")
const JK_LILAC := Color("9b8ab0")
const JK_VIOLET := Color("6b3a9e")


## Uma camada recortada: o Control corta, o filho desenha em coordenadas lógicas da tela.
class Layer:
	extends Control
	var fx: Node2D
	var op := Callable()

	func _draw() -> void:
		if op.is_valid():
			fx._c = self
			fx._base = Transform2D.IDENTITY.scaled(Vector2.ONE / 1.5)
			op.call()


var battle: Node
var hud: Control
var time := 0.0
var _effects: Array[Dictionary] = []
var _layers: Array = []
var _c: CanvasItem
var _base := Transform2D.IDENTITY
var _shesasa_flare_at: float = -10.0
var _metut_rain_at: Dictionary = {}
var _zahav_trim := false
var _anpu_gfx_inst: AnpuGlyphFX = null


func _ready() -> void:
	z_index = 50  # como o SkillGrotesqueFX: abaixo do DamageLayer (z 100)


# ------------------------------------------------------------------ API

func play_seger(target: BattleUnit, lost: StringName = &"") -> float:
	return _add({"kind": "seger", "unit": target, "dur": SEGER_DUR, "lost": lost})


func play_mekhat(target: BattleUnit, plan: Dictionary) -> float:
	return _add({"kind": "mekhat", "unit": target, "dur": MEKHAT_DUR, "plan": plan})


func play_seshen(target: BattleUnit) -> float:
	return _add({"kind": "seshen", "unit": target, "dur": SESHEN_DUR})


func play_shesasa(targets: Array) -> float:
	var units: Array = []
	for u in targets:
		if u is BattleUnit and (u as BattleUnit).is_alive():
			units.append(u)
	if units.is_empty():
		return -1.0
	return _add({"kind": "shesasa", "unit": units[0], "units": units, "dur": SHESASA_DUR})


func trigger_shesasa_flare() -> void:
	_shesasa_flare_at = time
	_compose()
	if hud != null:
		hud.queue_redraw()


func play_metut_iguep(targets: Array) -> float:
	var units: Array = []
	for u in targets:
		if u is BattleUnit and (u as BattleUnit).is_alive():
			units.append(u)
	if units.is_empty():
		return -1.0
	return _add({"kind": "metut_iguep", "unit": units[0], "units": units, "dur": METUT_DUR})


func play_kha_heka(caster: BattleUnit, target: BattleUnit) -> float:
	if target == null:
		return -1.0
	var start_age := HIT_KHA_HEKA if SkillBook.is_stone_cast() else 0.0
	return _add({"kind": "kha_heka", "caster": caster, "unit": target, "dur": KHA_HEKA_DUR}, start_age)


func play_peseh_metut(caster: BattleUnit, target: BattleUnit) -> float:
	if target == null:
		return -1.0
	return _add({"kind": "peseh_metut", "caster": caster, "unit": target, "dur": PESEH_DUR})


## Rezas hieroglíficas do Anpu (Seti/Sesher, Hema/Aton Hema, Talqa Kora). opts: point (ponteiro no POINT), rep (Talqa repetida).
func play_anpu_prayer(skill: StringName, caster: BattleUnit, target: BattleUnit, opts: Dictionary = {}) -> float:
	if target == null:
		return -1.0
	var rep := bool(opts.get("rep", false))
	var start_age := AnpuGlyphFX.hit_time(skill) if SkillBook.is_stone_cast() else 0.0
	return _add({"kind": "anpu_prayer", "skill": skill, "caster": caster, "unit": target, "rep": rep,
		"z": bool(SkillBook.def(skill).get("zahav", false)), "point": bool(opts.get("point", false)),
		"dur": AnpuGlyphFX.duration(skill, rep)}, start_age)


func trigger_metut_rain(unit: BattleUnit) -> void:
	if unit != null:
		_metut_rain_at[unit.id] = time
		_compose()
		if hud != null:
			hud.queue_redraw()


## Silenciado tentando conjurar: os chacais latem de novo.
func play_fail(target: BattleUnit) -> float:
	for e in _effects:
		if e.kind == "fail" and e.unit == target:
			return float(e.at)
	return _add({"kind": "fail", "unit": target, "dur": FAIL_DUR})


func hit_age(skill: StringName) -> float:
	match skill:
		&"mekhat": return LEVEL
		&"seshen": return HIT_SESHEN
		&"shesasa": return HIT_SHESASA
		&"metut_iguep": return HIT_METUT
		&"kha_heka": return HIT_KHA_HEKA
		&"peseh_metut": return HIT_PESEH
		&"seti", &"sesher", &"hema", &"aton_hema", &"talqa_kora": return AnpuGlyphFX.hit_time(skill)
	return HIT_SEGER


func wait_age(start: float, age_needed: float) -> void:
	while is_inside_tree() and time - start < age_needed:
		await get_tree().process_frame


func is_busy() -> bool:
	return not _effects.is_empty()


func clear_all() -> void:
	_effects.clear()
	_shesasa_flare_at = -10.0
	_metut_rain_at.clear()
	_compose()


func _has_persistent_fx() -> bool:
	if hud == null:
		return false
	for u: BattleUnit in hud.players + hud.opponents:
		if u != null and u.is_alive() and (u.is_shesasa_bound() or not u.venom_clouds.is_empty()):
			return true
	return false


## Avança o relógio (o jogo chama pelo _process; capturas e testes podem chamar direto).
func advance(delta: float) -> void:
	time += delta
	var had := not _effects.is_empty() or _has_persistent_fx()
	for i in range(_effects.size() - 1, -1, -1):
		if time - float(_effects[i].at) >= float(_effects[i].dur):
			_effects.remove_at(i)
	for uid in _metut_rain_at.keys():
		if time - float(_metut_rain_at[uid]) > 1.25:
			_metut_rain_at.erase(uid)
	if had or _has_persistent_fx():
		_compose()
		if hud != null:
			hud.queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


func _add(effect: Dictionary, start_age: float = 0.0) -> float:
	# D-255: com pedra, o VFX entra no impacto (o voo já foi feito pela rocha).
	effect["at"] = time - start_age
	_effects.append(effect)
	_compose()
	if hud != null:
		hud.queue_redraw()
	return time - start_age


# ------------------------------------------------------------------ geometria dos alvos (design)

static func _scale_rect(r: Rect2) -> Rect2:
	return Rect2(r.position * DESIGN_SCALE, r.size * DESIGN_SCALE)


## Retângulo lógico da figura ou do cartão; vazio quando a unidade não está na tela.
func _unit_rect(unit: BattleUnit) -> Rect2:
	if hud == null or unit == null:
		return Rect2()
	if unit.is_player:
		var p: int = hud.players.find(unit)
		return hud.status_rect(p) if p >= 0 else Rect2()
	var i: int = hud.opponents.find(unit)
	return hud.enemy_sprite_rect(i) if i >= 0 else Rect2()


## Caixa do mural: 216×148 sobre a figura, ou o próprio cartão.
func box_of(unit: BattleUnit) -> Rect2:
	var r := _scale_rect(_unit_rect(unit))
	if unit.is_player:
		return r
	var cy := r.position.y + r.size.y * (0.5 if unit.race == &"floater_eye" else 0.42)
	return Rect2(r.get_center().x - 108.0, cy - 74.0, 216.0, 148.0)


func _mouth_of(unit: BattleUnit) -> Vector2:
	if unit.is_player:
		var box := box_of(unit)
		return Vector2(box.position.x + box.size.x * 0.62, box.position.y + 38.0)
	var r := _scale_rect(_unit_rect(unit))
	return Vector2(r.get_center().x, r.position.y + r.size.y * (0.42 if unit.race == &"floater_eye" else 0.22))


static func _unfold(t: float, end: float) -> float:
	if t < 0.3:
		return clampf(t / 0.26, 0.0, 1.0)
	if t > end - 0.44:
		return clampf(1.0 - (t - (end - 0.44)) / 0.4, 0.0, 1.0)
	return 1.0


## Pose fluida (D-221): interpola linearmente entre quadros-chave consecutivos em `list` ([tempo, valor]).
static func _pose(t: float, list: Array) -> float:
	if list.is_empty():
		return 0.0
	if t <= float(list[0][0]):
		return float(list[0][1])
	for i in range(list.size() - 1):
		var t0 := float(list[i][0])
		var v0 := float(list[i][1])
		var t1 := float(list[i + 1][0])
		var v1 := float(list[i + 1][1])
		if t <= t1:
			if t1 <= t0 + 0.0001:
				return v1
			return lerpf(v0, v1, clampf((t - t0) / (t1 - t0), 0.0, 1.0))
	return float(list[list.size() - 1][1])


# ------------------------------------------------------------------ composição das camadas

func _running_kind_on(kind: String, unit: BattleUnit) -> bool:
	for e in _effects:
		if String(e.kind) == kind:
			if e.unit == unit:
				return true
			var list: Array = e.get("units", [])
			if list.has(unit):
				return true
	return false


func _card_shake_box(unit: BattleUnit) -> Rect2:
	var box := box_of(unit)
	if box.size == Vector2.ZERO or hud == null:
		return box
	var sh: Vector2 = hud.shake_offset(unit) * DESIGN_SCALE
	return Rect2(box.position + sh, box.size)


func _compose() -> void:
	var ops: Array = []
	for e in _effects:
		var unit: BattleUnit = e.unit
		if _unit_rect(unit).size == Vector2.ZERO:
			continue
		var age := time - float(e.at)
		match String(e.kind):
			"seger": _compose_seger(ops, e, age)
			"mekhat": _compose_mekhat(ops, e, age)
			"fail": _compose_fail(ops, e, age)
			"seshen": _compose_seshen(ops, e, age)
			"shesasa": _compose_shesasa(ops, e, age)
			"metut_iguep": _compose_metut_iguep(ops, e, age)
			"kha_heka": _compose_kha_heka(ops, e, age)
			"peseh_metut": _compose_peseh_metut(ops, e, age)
			"anpu_prayer": _compose_anpu_prayer(ops, e, age)
	# D-142: camadas persistentes em inimigos (Shesasa unificada) e cartões aliados com recorte estrito por cartão.
	if hud != null:
		var bound_foes: Array[BattleUnit] = []
		for foe: BattleUnit in hud.opponents:
			if foe != null and foe.is_alive() and foe.is_shesasa_bound() and not _running_kind_on("shesasa", foe):
				bound_foes.append(foe)
		if not bound_foes.is_empty():
			ops.append([null, _draw_shesasa_foes_persist_front.bind(bound_foes, _shesasa_flare_level())])
		for hero: BattleUnit in hud.players:
			if hero == null or not hero.is_alive():
				continue
			var card := _card_shake_box(hero)
			if card.size == Vector2.ZERO:
				continue
			if hero.is_shesasa_bound() and not _running_kind_on("shesasa", hero):
				ops.append([card, _draw_shesasa_card.bind(hero, card, 1.0, 1.0, 0.78, 1.0, 0.0, _shesasa_flare_level(), 0.0)])
			if not hero.venom_clouds.is_empty() and not _running_kind_on("metut_iguep", hero):
				ops.append([_metut_card_clip(card), _draw_metut_card.bind(hero, card, 1.0, 1.0)])
	while _layers.size() < ops.size():
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var layer := Layer.new()
		layer.fx = self
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(layer)
		add_child(clip)
		_layers.append(layer)
	for i in _layers.size():
		var layer: Control = _layers[i]
		var clip: Control = layer.get_parent()
		clip.visible = i < ops.size()
		if not clip.visible:
			layer.op = Callable()
			continue
		var area := Rect2(0, 0, 544, 416)
		if ops[i][0] != null:
			var d: Rect2 = ops[i][0]
			area = Rect2(d.position / DESIGN_SCALE, d.size / DESIGN_SCALE)
		clip.position = area.position
		clip.size = area.size
		layer.position = -area.position
		layer.size = Vector2(544, 416)
		layer.op = ops[i][1]
		layer.queue_redraw()
	# Terceiro item da operação = opacidade do conjunto; vale também para devolver as camadas livres.
	for i in _layers.size():
		var faded: bool = i < ops.size() and (ops[i] as Array).size() > 2
		_fade(_layers[i].get_parent(), float(ops[i][2]) if faded else 1.0)


## Opacidade de conjunto: o recorte entra num CanvasGroup (as formas não se misturam entre si) e
## sai dele quando a camada volta a ser opaca.
func _fade(clip: Control, alpha: float) -> void:
	var group := clip.get_parent() as CanvasGroup
	if alpha < 1.0:
		if group == null:
			group = CanvasGroup.new()
			var at := clip.get_index()
			add_child(group)
			move_child(group, at)
			clip.reparent(group, false)
		group.self_modulate = Color(1, 1, 1, alpha)
	elif group != null:
		var at := group.get_index()
		clip.reparent(self, false)
		move_child(clip, at)
		remove_child(group)
		group.queue_free()


## Três cabeças nos cantos. edge: lateral de onde saem; dir: para onde olham.
func _pack(box: Rect2, m: Vector2, ally: bool) -> Array:
	var left := box.position.x + 3.0
	var right := box.end.x - 3.0
	var bh := 4.0 if ally else 7.0
	var upper := func(edge: float, dir: float, sc: float) -> Dictionary:
		return {"edge": edge, "dir": dir, "sc": sc, "y": box.position.y + bh + 1.0 + 77.0 * sc}
	var lower := func(edge: float, dir: float, sc: float) -> Dictionary:
		return {"edge": edge, "dir": dir, "sc": sc, "y": box.end.y - bh - 1.0 + 30.0 * sc}
	if ally:
		return [upper.call(right, -1.0, 0.38), lower.call(right, -1.0, 0.38), lower.call(left, 1.0, 0.36)]
	return [upper.call(left, 1.0, 1.0), upper.call(right, -1.0, 1.0), lower.call(left, 1.0, 0.9)]


static func _muzzle(j: Dictionary) -> Vector2:
	return Vector2(float(j.edge) + float(j.dir) * (42.0 - CUT) * float(j.sc), float(j.y) - 43.0 * float(j.sc))


static func _head_clip(j: Dictionary) -> Rect2:
	return Rect2(float(j.edge) if float(j.dir) > 0.0 else float(j.edge) - 90.0, float(j.y) - 90.0, 90.0, 110.0)


static func _aim(from: Vector2, m: Vector2) -> Vector2:
	return Vector2(m.x + (-6.0 if from.x < m.x else 6.0), m.y)


func _compose_seger(ops: Array, e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var un := _unfold(t, SEGER_DUR)
	var m := _mouth_of(unit)
	if ally and un > 0.25:
		ops.append([box, _cartouche.bind(box, un, PAL_DARK, true)])
	if un > 0.25:
		var half := box.size.x * (1.0 - un) / 2.0
		var x0 := box.position.x + half + 3.0
		var x1 := box.end.x - half - 3.0
		var area := Rect2(x0 - 2.0, box.position.y, x1 - x0 + 4.0, box.size.y)
		if ally:
			area = area.intersection(box)
		ops.append([area, _voice.bind(t, m, ally)])
		var dogs := _pack(box, m, ally)
		if t >= 0.1 and t < 2.2:
			for i in dogs.size():
				var enter := _pose(t, [[0.1, 0.85], [0.2, 0.35], [0.25, 0.0], [1.85, 0.4], [2.0, 0.85]])
				var bark := 0.0
				for at_ in [0.3 + i * 0.1, SNAP - 0.2, SNAP + 0.15]:
					if t >= at_ - 0.001 and t < at_ + 0.17:
						bark = 1.0
				var head_area := area.intersection(_head_clip(dogs[i]))
				if head_area.size.x > 0.0 and head_area.size.y > 0.0:
					ops.append([head_area, _jackal.bind(dogs[i], bark, enter)])
		ops.append([area, _barks.bind(t, dogs, m, ally)])
	ops.append([null, _seger_over.bind(e, t)])


func _compose_mekhat(ops: Array, e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var un := _unfold(t, MEKHAT_DUR)
	if ally and un > 0.25:
		ops.append([box, _cartouche.bind(box, un, PAL_LEAF, true)])
	if un > 0.25:
		var cx := box.get_center().x
		var area := Rect2(cx - box.size.x * un / 2.0, box.position.y, box.size.x * un, box.size.y)
		if ally:
			ops.append([area, _scales.bind(e, t), MEKHAT_CARD_ALPHA])
		else:
			ops.append([area, _scales.bind(e, t)])
	ops.append([null, _mekhat_over.bind(e, t)])


func _compose_fail(ops: Array, e: Dictionary, age: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var m := _mouth_of(unit)
	var dogs := _pack(box, m, ally)
	for j in dogs:
		var head_area := _head_clip(j)
		if ally:
			head_area = head_area.intersection(box)
		ops.append([head_area, _jackal.bind(j, 1.0 if age < 0.3 else 0.0, 0.0)])
	ops.append([box if ally else null, _fail_waves.bind(age, dogs, m, ally)])


## Mural atrás das figuras inimigas: o HUD chama antes de desenhar os inimigos.
func draw_back(canvas: CanvasItem) -> void:
	if _effects.is_empty() and not _has_persistent_fx():
		return
	_c = canvas
	_base = Transform2D.IDENTITY.scaled(Vector2.ONE / DESIGN_SCALE)
	for e in _effects:
		var unit: BattleUnit = e.unit
		if unit.is_player or _unit_rect(unit).size == Vector2.ZERO:
			continue
		var t := time - float(e.at)
		match String(e.kind):
			"seger": _cartouche(box_of(unit), _unfold(t, SEGER_DUR), PAL_DARK, false)
			"mekhat": _cartouche(box_of(unit), _unfold(t, MEKHAT_DUR), PAL_LEAF, false)
			"fail": _cartouche(box_of(unit), 1.0, PAL_DARK, false)
			"seshen": _draw_seshen_foe_back(e, t)
			"shesasa": _draw_shesasa_foe_back(e, t)
			"metut_iguep": _draw_metut_foe_back(e, t)
			"kha_heka": _draw_kha_heka_foe_back(e, t)
			"peseh_metut": _draw_peseh_foe_back(e, t)
			"anpu_prayer": _draw_anpu_foe_back(e, t)
	if hud != null:
		var bound_foes: Array[BattleUnit] = []
		for foe: BattleUnit in hud.opponents:
			if foe != null and foe.is_alive() and foe.is_shesasa_bound() and not _running_kind_on("shesasa", foe):
				bound_foes.append(foe)
		if not bound_foes.is_empty():
			_draw_shesasa_foes_persist_back(bound_foes, _shesasa_flare_level())
	canvas.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ marcas persistentes
## D-210 / D-142: silêncio, MEKHAT, veneno e SLOW são etiquetas na fileira do HUD;
## Shesasa e Metut iguep mantêm marcas compactas em campo sobre os inimigos em `draw_back`/`_compose` e `draw_foe_marks`
## (e nos cartões aliados via camadas recortadas em `_compose`).

func draw_foe_marks(canvas: CanvasItem, unit: BattleUnit, art: Rect2) -> void:
	if unit == null or not unit.is_alive() or art.size == Vector2.ZERO:
		return
	_c = canvas
	_base = Transform2D.IDENTITY.scaled(Vector2.ONE / DESIGN_SCALE)
	var r := _scale_rect(art)
	if not unit.venom_clouds.is_empty() and not _running_kind_on("metut_iguep", unit):
		_draw_metut_foe_persist(unit, r)
	canvas.draw_set_transform(Vector2.ZERO)


func draw_card_marks(_canvas: CanvasItem, _unit: BattleUnit, _card: Rect2) -> void:
	pass


## Chamado pelo HUD antes de desenhar a fileira do cartão.
func draw_card_water(_canvas: CanvasItem, _unit: BattleUnit, _card: Rect2, _shift: Vector2) -> void:
	pass


## Largura do cartão que a fileira deixa livre à esquerda.
func card_row_reserve(_unit: BattleUnit) -> float:
	return 0.0


## A etiqueta `id` ainda espera a animação chegar a ela?
func mark_pending(unit: BattleUnit, id: String) -> bool:
	return id == "mekhat" and _mekhat_running(unit)


## A etiqueta `id` ainda não apareceu, mas algo está voando até o lugar dela?
func mark_arriving(_unit: BattleUnit, _id: String) -> bool:
	return false


## A marca do Mekhat só entra no fim da animação.
func _mekhat_running(unit: BattleUnit) -> bool:
	for e in _effects:
		if e.kind == "mekhat" and e.unit == unit and (time - float(e.at)) < MEKHAT_MARK_AT:
			return true
	return false


# ------------------------------------------------------------------ primitivas chapadas

func _use(xf: Transform2D) -> void:
	_c.draw_set_transform_matrix(_base * xf)


func _poly(pts: PackedVector2Array, fill: Variant, stroke: Variant = INK, width: float = 1.0) -> void:
	if pts.size() < 3:
		return
	if fill != null and Geometry2D.triangulate_polygon(pts).size() > 0:
		_c.draw_colored_polygon(pts, fill)
	if stroke != null:
		var closed := pts.duplicate()
		closed.append(pts[0])
		closed.append(pts[1])
		_c.draw_polyline(closed, stroke, width)


func _line(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	_c.draw_polyline(pts, color, width)


static func _pts(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list:
		out.append(Vector2(p[0], p[1]))
	return out


func _text(s: String, at: Vector2, color: Color, px: int, bold: bool, align: int) -> void:
	var font: Font = hud.ui_bold if bold else hud.ui_font
	var width := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := at.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= width / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= width
	_c.draw_string(font, Vector2(x + 0.6, at.y + 0.6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.7))
	_c.draw_string(font, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _dark_tag(center: Vector2, tag: String, color: Color, alpha: float = 1.0) -> void:
	if alpha <= 0.0:
		return
	var font: Font = hud.ui_bold
	var width := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var r := Rect2(center.x - (width + 12.0) / 2.0, center.y - 8.0, width + 12.0, 15.0)
	color.a *= alpha
	_c.draw_rect(r, Color(0.039, 0.024, 0.031, 0.92 * alpha))
	_c.draw_rect(r, color, false, 1.0)
	_c.draw_string(font, Vector2(center.x - width / 2.0, center.y + 3.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


func _border(x: float, y: float, w: float, h: float, pal: Dictionary) -> void:
	_c.draw_rect(Rect2(x, y, w, h), INK)
	var step := 12.0 if h <= 5.0 else 14.0
	var colors: Array = [pal.main, pal.light, pal.accent, pal.dark]
	var bx := x + 1.5
	var i := 0
	while bx < x + w - 1.5:
		var bw := minf(step - 1.5, x + w - 1.5 - bx)
		if bw > 0.0:
			_c.draw_rect(Rect2(bx, y + 1.0, bw, maxf(1.0, h - 2.0)), colors[i % 4])
		i += 1
		bx += step
	if _zahav_trim:
		_c.draw_rect(Rect2(x, y, w, 1.0), STAT_YELLOW)
		_c.draw_rect(Rect2(x, y + h - 1.0, w, 1.0), STAT_YELLOW)


func _cartouche(box: Rect2, unfold: float, pal: Dictionary, ally: bool, min_unfold: float = 0.25) -> void:
	if unfold <= min_unfold:
		return
	_use(Transform2D.IDENTITY)
	var w := maxf(8.0, box.size.x * unfold)
	var x := box.position.x + (box.size.x - w) / 2.0
	var y := box.position.y
	var h := box.size.y
	var bh := 4.0 if ally else 7.0
	var stone: Color = pal.stone
	stone.a = 0.68 if ally else 0.96
	_c.draw_rect(Rect2(x, y, w, h), stone)
	var yy := y + bh + 3.0
	while yy < y + h - bh - 2.0:
		_c.draw_rect(Rect2(x + 3.0, yy, w - 6.0, 1.0), pal.grain)
		yy += 6.0
	_border(x, y, w, bh, pal)
	_border(x, y + h - bh, w, bh, pal)
	_c.draw_rect(Rect2(x, y, 3.0, h), INK)
	_c.draw_rect(Rect2(x + w - 3.0, y, 3.0, h), INK)
	var edge: Color = STAT_YELLOW if _zahav_trim else pal.light
	_c.draw_rect(Rect2(x + 1.0, y + bh, 1.5, h - bh * 2.0), edge)
	_c.draw_rect(Rect2(x + w - 2.5, y + bh, 1.5, h - bh * 2.0), edge)


# ------------------------------------------------------------------ SEGER

func _jk_shape(pts: PackedVector2Array) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	closed.append(pts[1])
	_line(closed, JK_WHITE, 3.0)
	_poly(pts, JK_COAT, INK, 1.6)


## Cabeça de chacal de perfil, focinho para +x; a boca fica em (30, -44).
func _jackal_head(xf: Transform2D, bark: float) -> void:
	var head := xf * Transform2D(0.0, Vector2(8, -44)) * Transform2D(-bark * 0.16, Vector2.ZERO) * Transform2D(0.0, Vector2(-8, 44))
	var jaw := head * Transform2D(0.0, Vector2(15, -43)) * Transform2D(bark * 0.55, Vector2.ZERO) * Transform2D(0.0, Vector2(-15, 43))
	_use(jaw)
	_jk_shape(_pts([[14, -43], [36, -43], [35, -40], [22, -37], [12, -39]]))
	if bark > 0.0:
		for px in [24, 31]:
			_poly(_pts([[px - 2, -43], [px, -46.5], [px + 2, -43]]), JK_WHITE, INK, 0.8)
	_use(head)
	if bark > 0.0:
		_poly(_pts([[17, -43], [36, -44], [34, -41], [20, -39]]), JK_VIOLET, null)
	_jk_shape(_pts([[7, -50], [8, -76], [16, -57]]))
	_jk_shape(_pts([[15, -56], [22, -77], [24, -54]]))
	_jk_shape(_pts([[1, -50], [8, -57], [19, -56], [26, -51], [41, -48], [42, -44], [26, -43], [15, -43], [6, -41]]))
	_poly(_pts([[10, -56], [9.6, -68], [13.4, -58]]), JK_VIOLET, null)
	_poly(_pts([[18, -57], [21.4, -69], [22, -56]]), JK_VIOLET, null)
	_poly(_pts([[14, -52], [18.5, -54], [23, -50.5], [18, -49]]), JK_WHITE, INK, 1.0)
	_c.draw_rect(Rect2(17.6, -53.0, 1.8, 3.4), INK)
	_line(_pts([[14, -52], [7, -50]]), JK_LILAC, 1.4)
	_poly(_pts([[39, -48.5], [43, -48], [43, -45], [40, -45]]), JK_VIOLET, INK, 0.8)
	if bark > 0.0:
		for px in [25, 32]:
			_poly(_pts([[px - 2, -43], [px, -39.5], [px + 2, -43]]), JK_WHITE, INK, 0.8)


func _jackal(j: Dictionary, bark: float, enter: float) -> void:
	var sc: float = j.sc
	var dir: float = j.dir
	var origin := Vector2(float(j.edge) - dir * sc * (CUT + enter * 40.0), float(j.y) - (1.0 if bark > 0.0 else 0.0))
	_jackal_head(Transform2D(0.0, origin) * Transform2D.IDENTITY.scaled(Vector2(dir * sc, sc)), bark)


## A voz do alvo: dois traços por lado, uma dobra só; viram linhas retas e somem.
func _voice(t: float, m: Vector2, ally: bool) -> void:
	if t < 0.2 or t >= 1.25:
		return
	_use(Transform2D.IDENTITY)
	for side in [-1.0, 1.0]:
		for i in 2:
			var flat := t >= SNAP
			var k := 3.0 if flat else fmod(t * 10.0 + float(i) * 2.0, 6.0)
			var x: float = m.x + side * ((3.0 if ally else 14.0) + k * (2.0 if ally else 6.0))
			var y := m.y + (i - 0.5) * (10.0 if ally else 16.0)
			var s := 5.0 if ally else 8.0
			var z := 0.0 if flat else s * 0.35
			var zig := PackedVector2Array([Vector2(x, y), Vector2(x + side * s * 0.5, y - z), Vector2(x + side * s, y)])
			_line(zig, INK, 3.4)
			_line(zig, PAL_DARK.light, 1.4)


## Onda do latido: um arco anguloso que cresce enquanto avança de a até b.
func _bark_wave(a: Vector2, b: Vector2, k: float, size: float, color: Color) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	var u := (b - a).normalized()
	var c := a.lerp(b, k)
	var half := size * (0.5 + 0.7 * k)
	var bow := half * 0.5
	var pts := PackedVector2Array()
	for p in [Vector2(-1.0, 1.0), Vector2(-0.45, 0.2), Vector2(0.45, 0.2), Vector2(1.0, 1.0)]:
		pts.append(Vector2(c.x - u.y * p.x * half - u.x * p.y * bow, c.y + u.x * p.x * half - u.y * p.y * bow))
	_line(pts, INK, 6.0 if size > 9.0 else 3.8)
	_line(pts, color, 3.2 if size > 9.0 else 1.8)


func _barks(t: float, dogs: Array, m: Vector2, ally: bool) -> void:
	_use(Transform2D.IDENTITY)
	for i in dogs.size():
		var from := _muzzle(dogs[i])
		for at_ in [0.3 + i * 0.1, SNAP - 0.2, SNAP + 0.15]:
			for w in 2:
				_bark_wave(from, _aim(from, m), (t - at_ - w * 0.14) / 0.42, 5.0 if ally else 13.0,
					PAL_DARK.accent if w == 1 else PAL_DARK.light)


func _fail_waves(age: float, dogs: Array, m: Vector2, ally: bool) -> void:
	_use(Transform2D.IDENTITY)
	for j in dogs:
		var from := _muzzle(j)
		for w in 2:
			_bark_wave(from, _aim(from, m), (age - w * 0.14) / 0.42, 5.0 if ally else 13.0,
				PAL_DARK.accent if w == 1 else PAL_DARK.light)


## Fora do recorte: etiquetas e custo perdido.
func _seger_over(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var r := _scale_rect(_unit_rect(unit))
	var post := t - SNAP
	var lost: StringName = e.lost
	_use(Transform2D.IDENTITY)
	if not ally and t < SNAP and lost != &"":
		_dark_tag(Vector2(r.get_center().x, box.position.y - 11.0), "CASTING", PAL_DARK.light)
	if not ally and post > 0.3 and unit.is_silenced():
		_dark_tag(Vector2(r.get_center().x, box.position.y - 11.0), "SILENCE", PAL_DARK.accent)
	if lost != &"" and unit.is_silenced() and post > 0.04 and post < 1.35:
		var d := SkillBook.def(lost)
		var cost := int(d.get("pp", 0)) if unit.prays and int(d.get("pp", 0)) > 0 else int(d.get("en", 0))
		if cost > 0:
			var label := "-%d %s" % [cost, "PP" if unit.prays and int(d.get("pp", 0)) > 0 else "EN"]
			_text(label, Vector2(r.get_center().x, _under_header(r.position.y - 6.0 - minf(34.0, post * 38.4), 19)),
				PAL_DARK.light, 19, true, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------------ MEKHAT

## Faixa de zigue-zague do Nilo, aparada entre x0 e x1.
func _nile_band(x0: float, x1: float, y: float, amp: float, tooth: float, thick: float, phase: float, fill: Color, top: Color) -> void:
	var up := PackedVector2Array()
	var down: Array[Vector2] = []
	var x := x0 - tooth * 2.0
	var i := 0
	while x <= x1 + tooth * 2.0:
		var px := x + fmod(phase, tooth)
		var py := y + (amp if i % 2 == 1 else -amp)
		up.append(Vector2(px, py))
		down.push_front(Vector2(px, py + thick))
		i += 1
		x += tooth * 0.5
	var band := up.duplicate()
	band.append_array(PackedVector2Array(down))
	var window := PackedVector2Array([Vector2(x0, y - amp - 3.0), Vector2(x1, y - amp - 3.0),
		Vector2(x1, y + thick + amp + 2.0), Vector2(x0, y + thick + amp + 2.0)])
	for piece in Geometry2D.intersect_polygons(band, window):
		_poly(piece, fill, null)
		var edge: PackedVector2Array = piece.duplicate()
		edge.append(piece[0])
		_line(edge, INK, 1.6)
	for piece in Geometry2D.intersect_polyline_with_polygon(up, window):
		_line(piece, top, 1.8)


func _egypt_jar(xf: Transform2D, pal: Dictionary) -> void:
	_use(xf)
	var jar := _pts([[-7, -18], [7, -18], [5, -10], [14, -1], [12, 14], [4, 21], [-4, 21], [-12, 14], [-14, -1], [-5, -10]])
	_poly(jar, pal.accent, INK, 2.0)
	_line(_pts([[-11, -3], [11, -3]]), INK, 1.6)
	_line(_pts([[-13, 3], [13, 3]]), pal.light, 2.2)
	_line(_pts([[-11, 9], [11, 9]]), INK, 1.6)


func _maat_feather(at: Vector2, s: float, pal: Dictionary) -> void:
	_use(Transform2D(0.0, at) * Transform2D.IDENTITY.scaled(Vector2(s, s)))
	_poly(_pts([[0, 0], [-4, -6], [-5, -17], [-1, -24], [4, -25], [6, -18], [4, -7]]), pal.light, INK, 1.6)
	_line(_pts([[0, 0], [1.5, -21]]), pal.accent, 1.5)
	for i in range(1, 5):
		_line(_pts([[0.3 * i, -4.5 * i], [-4, -4.5 * i - 2.5]]), INK, 0.9)
	_use(Transform2D.IDENTITY)


## A balança de Maat: o lado fraco começa alto, a ânfora derrama a água do Nilo e os pratos se igualam.
func _scales(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var plan: Dictionary = e.plan
	var weak_stats: Array = plan.weak
	var pal := PAL_LEAF
	var water := PAL_AQUA
	var weak := -1 if weak_stats.is_empty() else (0 if weak_stats[0] == &"atk" else 1)
	var d := 1.0 if weak == 1 else -1.0
	var cx := box.get_center().x
	var beam_y := box.position.y + (31.0 if ally else 52.0)
	var base := box.end.y - (5.0 if ally else 12.0)
	var span := 70.0 if ally else 72.0
	_use(Transform2D.IDENTITY)
	var grow := clampf(t / 0.35, 0.0, 1.0)
	var lean := 0.0 if weak < 0 else _pose(t, [[0.0, 1.0], [0.75, 0.7], [0.9, 0.45], [1.0, 0.2], [LEVEL - 0.05, -0.08], [LEVEL + 0.05, 0.0]])
	var tilt := -d * lean * (0.1 if ally else 0.24)
	var foot := 9.0 if ally else 16.0
	var neck := 5.0 if ally else 9.0
	_poly(_pts([[cx - foot, base + 1], [cx + foot, base + 1], [cx + neck, base - neck], [cx - neck, base - neck]]), pal.accent, INK, 1.8)
	var pole := lerpf(base - 6.0, beam_y - 6.0, grow)
	_poly(_pts([[cx - 2.6, base - 6], [cx + 2.6, base - 6], [cx + 2.6, pole], [cx - 2.6, pole]]), pal.light, INK, 1.8)
	if grow >= 1.0:
		var ends: Array[Vector2] = []
		for s in [-1.0, 1.0]:
			ends.append(Vector2(cx + s * span * cos(tilt), beam_y + s * span * sin(tilt)))
		_line(PackedVector2Array(ends), INK, 6.0)
		_line(PackedVector2Array(ends), pal.light, 3.0)
		for i in 2:
			var end := ends[i]
			var drop := 12.0 if ally else 32.0
			var pw := 13.0 if ally else 20.0
			var py := end.y + drop
			for s in [-1.0, 1.0]:
				var cord := PackedVector2Array([end, Vector2(end.x + s * pw, py)])
				_line(cord, INK, 3.0)
				_line(cord, pal.light, 1.2)
			if i == weak and t >= 0.6:
				var level := _pose(t, [[0.6, 2.0], [0.75, 4.0], [0.9, 6.0], [1.05, 8.0]]) * (0.6 if ally else 1.2)
				_nile_band(end.x - pw + 3.0, end.x + pw - 3.0, py - level, 1.6, 8.0, level + 2.0, t * 40.0, water.main, water.light)
			var depth := 5.0 if ally else 8.0
			_poly(_pts([[end.x - pw - 3, py], [end.x + pw + 3, py], [end.x + pw * 0.6, py + depth], [end.x - pw * 0.6, py + depth]]), pal.accent, INK, 1.8)
			_line(_pts([[end.x - pw - 2, py + 1.2], [end.x + pw + 2, py + 1.2]]), pal.light, 1.6)
			_poly(_pts([[end.x - 4, end.y], [end.x, end.y - 4], [end.x + 4, end.y], [end.x, end.y + 4]]), pal.main, INK, 1.4)
		if weak >= 0 and t >= 0.35 and t < 1.55:
			var jx := ends[weak].x + d * (12.0 if ally else 22.0)
			var jy := box.position.y + (14.0 if ally else 22.0)
			var sc := 0.5 if ally else 0.85
			var turn := _pose(t, [[0.35, 0.15], [0.45, 0.45], [0.55, 0.62], [1.35, 0.35], [1.45, 0.1]])
			_egypt_jar(Transform2D(0.0, Vector2(jx, jy)) * Transform2D.IDENTITY.scaled(Vector2(-d * sc, sc)) * Transform2D(turn, Vector2.ZERO), water)
			_use(Transform2D.IDENTITY)
			if t >= 0.55 and t < 1.2:
				var sx := jx - d * (9.0 if ally else 17.0)
				var sy := jy + (3.0 if ally else 6.0)
				var stop := ends[weak].y + (11.0 if ally else 28.0)
				var zig := PackedVector2Array()
				var y := sy
				var n := 0
				while y <= minf(stop, sy + (t - 0.55) * 420.0):
					zig.append(Vector2(sx + sin(float(n) * PI + t * 24.0) * 3.0, y))
					n += 1
					y += 5.0 if ally else 8.0
				if zig.size() > 1:
					_line(zig, INK, 4.4 if ally else 6.0)
					_line(zig, water.main, 2.4 if ally else 3.4)
					_line(zig, water.light, 1.1)
		if t >= LEVEL:
			var pop := _pose(t, [[LEVEL, 0.6], [LEVEL + 0.1, 1.15], [LEVEL + 0.2, 1.0]])
			_maat_feather(Vector2(cx, beam_y - 6.0), (0.5 if ally else 1.0) * pop, pal)
		else:
			_poly(_pts([[cx - 4, beam_y - 6], [cx + 4, beam_y - 6], [cx, beam_y - 13]]), pal.accent, INK, 1.4)


func _mekhat_over(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var box := box_of(unit)
	var r := _scale_rect(_unit_rect(unit))
	var plan: Dictionary = e.plan
	var post := t - LEVEL
	_use(Transform2D.IDENTITY)
	if not ally and post > 0.3:
		_dark_tag(Vector2(r.get_center().x, box.position.y - 11.0), "MEKHAT", PAL_LEAF.light)
	if not (plan.weak as Array).is_empty() and post > 0.04 and post < 1.5:
		var parts: Array[String] = []
		for stat: StringName in plan.weak:
			parts.append("+%d %s" % [int(plan.add[stat]), "DEF" if stat == &"defense" else String(stat).to_upper()])
		var rise := minf(34.0, post * 38.4)
		if ally:
			_mekhat_card_gain(plan.weak, parts, r, rise)
		else:
			_text("  ".join(parts), Vector2(r.get_center().x, _under_header(r.position.y - 20.0 - rise, 17)), PAL_LEAF.light, 17, true,
					HORIZONTAL_ALIGNMENT_CENTER)


## Texto que sobe de cima de uma figura grande (os gêmeos) para na fila de turnos, sem entrar no cabeçalho.
func _under_header(baseline: float, px: int) -> float:
	return maxf(baseline, (hud.TURN_STRIP_TOP + hud.TURN_STRIP_HEIGHT + 2.0) * DESIGN_SCALE + float(px))


static func stat_ink(stat: StringName) -> Color:
	return STAT_BLUE if stat in [&"mak", &"mef"] else STAT_YELLOW


## Base do texto dentro do cartão (design): sobe um pouco, de baixo do meio para o meio.
static func mekhat_gain_y(card: Rect2, rise: float) -> float:
	return card.get_center().y + 6.0 + (14.0 - rise / 34.0 * 14.0) * 0.5 * DESIGN_SCALE


## Uma linha centrada no cartão, cada atributo na sua cor.
func _mekhat_card_gain(stats: Array, parts: Array[String], card: Rect2, rise: float) -> void:
	var font: Font = hud.ui_bold
	var x := card.get_center().x - font.get_string_size("  ".join(parts), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2.0
	for i in parts.size():
		_text(parts[i], Vector2(x, mekhat_gain_y(card, rise)), stat_ink(stats[i]), 17, true, HORIZONTAL_ALIGNMENT_LEFT)
		x += font.get_string_size(parts[i] + "  ", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x


# ------------------------------------------------------------------ D-142: SESHEN · SHESASA · METUT IGUEP (100% 2D Fluida)

static func _hash(n: float) -> float:
	var s := sin(n * 127.1 + 311.7) * 43758.5453
	return s - floor(s)


static func _clip_poly_x(pts: PackedVector2Array, x0: float, x1: float) -> PackedVector2Array:
	var out := pts
	for pass_idx in 2:
		if out.size() < 3:
			return PackedVector2Array()
		var res := PackedVector2Array()
		var n := out.size()
		for i in n:
			var a := out[i]
			var b := out[(i + 1) % n]
			var a_in := (a.x >= x0) if pass_idx == 0 else (a.x <= x1)
			var b_in := (b.x >= x0) if pass_idx == 0 else (b.x <= x1)
			var bx := x0 if pass_idx == 0 else x1
			if a_in:
				res.append(a)
				if not b_in:
					var denom := b.x - a.x
					var u := (bx - a.x) / denom if absf(denom) > 0.0001 else 0.0
					res.append(a.lerp(b, clampf(u, 0.0, 1.0)))
			elif b_in:
				var denom := b.x - a.x
				var u := (bx - a.x) / denom if absf(denom) > 0.0001 else 0.0
				res.append(a.lerp(b, clampf(u, 0.0, 1.0)))
		out = res
	return out


static func _clip_line_x(pts: PackedVector2Array, x0: float, x1: float) -> PackedVector2Array:
	var res := PackedVector2Array()
	for p in pts:
		res.append(Vector2(clampf(p.x, x0, x1), p.y))
	if res.size() < 2:
		return PackedVector2Array()
	var filtered := PackedVector2Array([res[0]])
	for i in range(1, res.size()):
		var prev := filtered[filtered.size() - 1]
		if res[i].distance_squared_to(prev) > 0.01:
			filtered.append(res[i])
	return filtered


func _shesasa_flare_level() -> float:
	var age := time - _shesasa_flare_at
	return clampf(1.0 - age / 0.35, 0.0, 1.0) if age >= 0.0 and age < 0.35 else 0.0


func _seshen_foe_box(unit: BattleUnit) -> Rect2:
	var r := _scale_rect(_unit_rect(unit))
	if r.size == Vector2.ZERO:
		return Rect2()
	var half_w := maxf(108.0, r.size.x * 0.5 + 32.0)
	var y0 := maxf(54.0, r.position.y - 44.0)
	var y1 := minf(438.0, r.end.y + 24.0)
	return Rect2(r.get_center().x - half_w, y0, half_w * 2.0, maxf(100.0, y1 - y0))


func _foe_all_box(units: Array) -> Rect2:
	var min_x := 816.0
	var max_x := 0.0
	var min_y := 624.0
	var max_y := 0.0
	for u in units:
		if not (u is BattleUnit):
			continue
		var r := _scale_rect(_unit_rect(u as BattleUnit))
		if r.size == Vector2.ZERO:
			continue
		min_x = minf(min_x, r.position.x)
		max_x = maxf(max_x, r.end.x)
		min_y = minf(min_y, r.position.y)
		max_y = maxf(max_y, r.end.y)
	if max_x <= min_x:
		return Rect2(118.0, 96.0, 580.0, 220.0)
	var x0 := maxf(16.0, min_x - 36.0)
	var x1 := minf(800.0, max_x + 36.0)
	var y0 := maxf(54.0, min_y - 52.0)
	var y1 := minf(438.0, max_y + 12.0)
	return Rect2(x0, y0, maxf(120.0, x1 - x0), maxf(100.0, y1 - y0))


## Faixa aquática egípcia em zigue-zague (Nilo), usada por Seshen.
func _draw_nile_band(x0: float, x1: float, y: float, amp: float, tooth_w: float, thickness: float, phase: float, fill: Color, stroke_top: Color) -> void:
	if x1 <= x0 + 2.0 or tooth_w <= 0.5:
		return
	var half := tooth_w * 0.5
	var ph := fposmod(phase, tooth_w)
	var start_x := x0 - tooth_w * 2.0
	var top := PackedVector2Array()
	var bot: Array[Vector2] = []
	var x := start_x
	var step_idx := 0
	while x <= x1 + tooth_w * 2.0:
		var zx := x + ph
		var zy := y + (-amp if step_idx % 2 == 0 else amp)
		top.append(Vector2(zx, zy))
		bot.push_front(Vector2(zx, zy + thickness))
		step_idx += 1
		x += half
	if top.size() < 2:
		return
	var raw_poly := top.duplicate()
	for p in bot:
		raw_poly.append(p)
	var clipped := _clip_poly_x(raw_poly, x0, x1)
	var clipped_top := _clip_line_x(top, x0, x1)
	_use(Transform2D.IDENTITY)
	_poly(clipped, fill, INK, 1.4)
	_line(clipped_top, stroke_top, 1.5)


func _lotus_petal(pos: Vector2, length: float, width: float, ang: float, col_a: Color, col_b: Color, hi: Color) -> void:
	var xf := Transform2D(ang, pos)
	_use(xf)
	_poly(_pts([[0, 0], [length * 0.38, -width], [length, 0]]), col_a, INK, 1.3)
	_poly(_pts([[0, 0], [length * 0.38, width], [length, 0]]), col_b, INK, 1.3)
	_line(_pts([[length * 0.14, 0], [length * 0.90, 0]]), hi, 1.0)
	_use(Transform2D.IDENTITY)


func _speckled_sepal(pos: Vector2, length: float, width: float, ang: float, pal: Dictionary) -> void:
	var xf := Transform2D(ang, pos)
	_use(xf)
	_poly(_pts([[0, 0], [length * 0.42, -width], [length, 0], [length * 0.42, width]]), pal.accent, INK, 1.4)
	_line(_pts([[length * 0.15, 0], [length * 0.85, 0]]), Color("9bb58e"), 1.0)
	_c.draw_rect(Rect2(length * 0.24, -width * 0.35, 2.0, 2.0), INK)
	_c.draw_rect(Rect2(length * 0.46, width * 0.20, 2.0, 2.0), INK)
	_c.draw_rect(Rect2(length * 0.62, -width * 0.15, 2.0, 2.0), INK)
	_use(Transform2D.IDENTITY)


func _blue_lotus_cup(cx: float, cy: float, sc: float, bloom: float, sway_t: float, pal: Dictionary) -> void:
	if bloom <= 0.04:
		return
	var root_xf := Transform2D(0.0, Vector2(cx, cy)) * Transform2D.IDENTITY.scaled(Vector2(sc, sc))
	var spread := 0.24 + bloom * 0.76
	var sway := sin(sway_t * 2.2) * 0.045 * bloom
	_use(root_xf)
	_poly(_pts([[-2.5, 2], [2.5, 2], [2.0, 9], [-2.0, 9]]), pal.accent, INK, 1.3)
	var back_angs := [-0.86, -0.44, 0.0, 0.44, 0.86]
	for a: float in back_angs:
		var ang := -PI * 0.5 + a * spread + sway
		var plen := (32.0 - absf(a) * 5.0) * (0.45 + bloom * 0.55)
		_use(root_xf * Transform2D(ang, Vector2(a * 4.0 * bloom, 2.0)))
		_poly(_pts([[0, 0], [plen * 0.38, -5.6], [plen, 0]]), pal.light, INK, 1.3)
		_poly(_pts([[0, 0], [plen * 0.38, 5.6], [plen, 0]]), pal.main, INK, 1.3)
		_line(_pts([[plen * 0.14, 0], [plen * 0.90, 0]]), pal.light, 1.0)
	if bloom > 0.30:
		_use(root_xf)
		var core_h := 11.0 * bloom
		_poly(_pts([[-10.0 * bloom, 2], [-7.5 * bloom, -core_h * 0.48], [7.5 * bloom, -core_h * 0.48], [10.0 * bloom, 2]]), pal.ochre, INK, 1.2)
		for k in 7:
			var u := float(k) / 6.0 - 0.5
			var sx := u * 15.0 * bloom
			var tx := sx * 1.42 + sin(sway_t * 2.0 + float(k)) * 1.2
			var ty := -core_h - (1.0 - absf(u) * 1.2) * 7.5 * bloom
			_line(_pts([[sx, 0], [tx, ty]]), INK, 2.8)
			_line(_pts([[sx, 0], [tx, ty]]), pal.dark, 1.6)
			_c.draw_rect(Rect2(tx - 1.2, ty - 1.2, 2.4, 2.4), pal.ochre)
	var front_angs := [-0.64, -0.22, 0.22, 0.64]
	for a: float in front_angs:
		var ang := -PI * 0.5 + a * spread + sway * 0.6
		var plen := (25.0 - absf(a) * 4.0) * (0.45 + bloom * 0.55)
		_use(root_xf * Transform2D(ang, Vector2(a * 5.0 * bloom, 4.0)))
		_poly(_pts([[0, 0], [plen * 0.38, -5.2], [plen, 0]]), pal.main, INK, 1.3)
		_poly(_pts([[0, 0], [plen * 0.38, 5.2], [plen, 0]]), pal.light, INK, 1.3)
		_line(_pts([[plen * 0.14, 0], [plen * 0.90, 0]]), pal.light, 1.0)
	var sep_len := 25.0 * (0.5 + bloom * 0.5)
	for side_s: float in [-1.0, 1.0]:
		_use(root_xf * Transform2D(-PI * 0.5 + side_s * 1.02 * spread + sway * 0.4, Vector2(side_s * 4.0, 5.0)))
		_poly(_pts([[0, 0], [sep_len * 0.42, -5.2], [sep_len, 0], [sep_len * 0.42, 5.2]]), pal.accent, INK, 1.4)
		_line(_pts([[sep_len * 0.15, 0], [sep_len * 0.85, 0]]), Color("9bb58e"), 1.0)
		_c.draw_rect(Rect2(sep_len * 0.24, -5.2 * 0.35, 2.0, 2.0), INK)
		_c.draw_rect(Rect2(sep_len * 0.46, 5.2 * 0.20, 2.0, 2.0), INK)
		_c.draw_rect(Rect2(sep_len * 0.62, -5.2 * 0.15, 2.0, 2.0), INK)
	_use(root_xf)
	_poly(_pts([[0, 6], [-7, 0], [0, -14.0 * bloom], [7, 0]]), pal.accent, INK, 1.4)
	_c.draw_rect(Rect2(-2.0, -4.0 * bloom, 2.0, 2.0), INK)
	_c.draw_rect(Rect2(1.0, -8.0 * bloom, 2.0, 2.0), INK)
	_use(Transform2D.IDENTITY)


func _drowsy_eye(x: float, y: float, r: float, close_frac: float, pal: Dictionary) -> void:
	_use(Transform2D.IDENTITY)
	var top_h := r * (0.75 - close_frac * 0.72)
	var bot_h := r * 0.65
	var pts := _pts([
		[x - r * 1.45, y], [x - r * 0.4, y - top_h], [x + r * 0.55, y - top_h],
		[x + r * 1.5, y], [x + r * 0.5, y + bot_h], [x - r * 0.45, y + bot_h],
	])
	_poly(pts, pal.main if close_frac > 0.75 else pal.light, INK, 1.5)
	_line(_pts([[x + r * 1.4, y], [x + r * 2.25, y + r * 0.18]]), INK, 1.8)
	_line(_pts([[x - r * 1.45, y], [x - r * 0.4, y + bot_h * 0.45], [x + r * 0.55, y + bot_h * 0.45], [x + r * 1.5, y]]), INK, 1.6)
	if close_frac < 0.75:
		_c.draw_rect(Rect2(x - r * 0.35, y - r * 0.25, r * 0.7, r * 0.65), pal.dark)
	_line(_pts([[x - r * 1.35, y - r * 0.9], [x, y - r * 1.15], [x + r * 1.8, y - r * 0.65]]), pal.light, 1.4)


func _seshen_metrics(t: float) -> Dictionary:
	return {
		"unfold": _unfold(t, SESHEN_DUR),
		"bloom": 0.0 if t < 0.14 else (clampf((t - 0.14) / 0.52, 0.0, 1.0) if t < 0.72 else (clampf(1.0 - (t - 2.38) / 0.46, 0.0, 1.0) if t > 2.38 else 1.0)),
		"spin": t * 2.35,
	}


func _draw_seshen_foe_back(e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var box := _seshen_foe_box(unit)
	var r := _scale_rect(_unit_rect(unit))
	var m := _seshen_metrics(t)
	var un := float(m.unfold)
	var bl := float(m.bloom)
	_cartouche(box, un, PAL_SESHEN, false, 0.02)
	if un > 0.10:
		var fx := r.get_center().x
		var fy := r.end.y - 4.0
		var ww := (box.size.x - 16.0) * clampf(t / 0.36, 0.0, 1.0)
		_draw_nile_band(fx - ww * 0.5, fx + ww * 0.5, fy + 4.0, 2.8, 16.0, 10.0, t * 26.0, PAL_SESHEN.water, PAL_SESHEN.light)
		# Friso 100% 2D chapado (elevação mural egípcia, zero profundidade/órbita 3D).
		_blue_lotus_cup(fx - 84.0, fy - 2.0, 0.62, bl * 0.72, t + 0.6, PAL_SESHEN)
		_blue_lotus_cup(fx + 84.0, fy - 2.0, 0.62, bl * 0.72, -t + 0.6, PAL_SESHEN)
		_blue_lotus_cup(fx - 52.0, fy - 4.0, 1.05, bl, t, PAL_SESHEN)
		_blue_lotus_cup(fx + 52.0, fy - 4.0, 1.05, bl, -t, PAL_SESHEN)
		_blue_lotus_cup(fx, fy - 4.0, 1.45, bl, t * 0.7, PAL_SESHEN)


func _compose_seshen(ops: Array, e: Dictionary, t: float) -> void:
	var unit: BattleUnit = e.unit
	var ally := unit.is_player
	var m := _seshen_metrics(t)
	var un := float(m.unfold)
	var bloom := float(m.bloom)
	if not ally:
		var box := _seshen_foe_box(unit)
		var r := _scale_rect(_unit_rect(unit))
		ops.append([null, func() -> void:
			if un <= 0.10:
				return
			var fx := r.get_center().x
			var fy := r.end.y - 4.0
			_blue_lotus_cup(fx - 64.0, fy - 2.0, 0.68, bloom, t + 0.4, PAL_SESHEN)
			_blue_lotus_cup(fx + 64.0, fy - 2.0, 0.68, bloom, -t + 0.4, PAL_SESHEN)
			if t > 0.36 and t < 2.55:
				for i in 10:
					var u := fposmod((t - 0.36) * 0.72 + float(i) * 0.19, 1.0)
					var sway_x := sin(t * 2.2 + float(i)) * 10.0
					var px := box.position.x + 22.0 + (float(i) / 9.0) * (box.size.x - 44.0) + sway_x
					var py := fy - 8.0 - u * 108.0
					if i % 2 == 0:
						_lotus_petal(Vector2(px, py), 11.5, 2.7, -PI * 0.5 + sin(t * 2.0 + float(i)) * 0.35, PAL_SESHEN.light, PAL_SESHEN.main, PAL_SESHEN.light)
					else:
						_use(Transform2D.IDENTITY)
						_poly(_pts([[px, py - 3.2], [px + 3.2, py], [px, py + 3.2], [px - 3.2, py]]),
							PAL_SESHEN.ochre if i % 4 == 1 else PAL_SESHEN.dark, INK, 1.2)
			if t > 0.65 and t < 2.48:
				_drowsy_eye(fx, box.position.y + 24.0, 12.0, clampf((t - 0.72) / 0.55, 0.0, 1.0), PAL_SESHEN)
			if t >= HIT_SESHEN and t < SESHEN_DUR - 0.25:
				_use(Transform2D.IDENTITY)
				_dark_tag(Vector2(fx, box.position.y - 11.0), "DROWSY · MAG -10", PAL_SESHEN.light)
		])
		return
	var card := _card_shake_box(unit)
	ops.append([card, func() -> void:
		_cartouche(card, un, PAL_SESHEN, true, 0.02)
		if un <= 0.08:
			return
		var bot_y := card.end.y - 4.0
		_draw_nile_band(card.position.x + 3.0, card.end.x - 3.0, bot_y - 5.0, 2.2, 14.0, 8.0, t * 28.0, PAL_SESHEN.water, PAL_SESHEN.light)
		_blue_lotus_cup(card.position.x + 32.0, bot_y - 4.0, 0.56, bloom, t, PAL_SESHEN)
		_blue_lotus_cup(card.get_center().x, bot_y - 3.0, 0.76, bloom, t + 0.9, PAL_SESHEN)
		_blue_lotus_cup(card.end.x - 32.0, bot_y - 4.0, 0.56, bloom, -t, PAL_SESHEN)
		if t > 0.34 and t < 2.52:
			for i in 8:
				var u := fposmod((t - 0.34) * 0.85 + float(i) * 0.21, 1.0)
				var px := card.position.x + 18.0 + (float(i) / 7.0) * (card.size.x - 36.0) + sin(t * 2.4 + float(i)) * 7.0
				var py := bot_y - 6.0 - u * (card.size.y - 14.0)
				if i % 2 == 0:
					_lotus_petal(Vector2(px, py), 9.0, 2.1, -PI * 0.5 + sin(t * 2.4 + float(i)) * 0.4, PAL_SESHEN.light, PAL_SESHEN.main, PAL_SESHEN.light)
				else:
					_use(Transform2D.IDENTITY)
					_poly(_pts([[px, py - 2.3], [px + 2.3, py], [px, py + 2.3], [px - 2.3, py]]), PAL_SESHEN.ochre, INK, 1.1)
		if t > 0.65 and t < 2.48:
			var cf := clampf((t - 0.72) / 0.55, 0.0, 1.0)
			_drowsy_eye(card.get_center().x - card.size.x * 0.14, card.position.y + 27.0, 4.6, cf, PAL_SESHEN)
			_drowsy_eye(card.get_center().x + card.size.x * 0.26, card.position.y + 27.0, 4.6, cf, PAL_SESHEN)
	])


# ------------------------------------------------------------------ D-142: SHESASA (Lago Ígneo -> Braseiro Compacto)

func _flame_band(x0: float, x1: float, base_y: float, h: float, tooth_w: float, phase: float, col_back: Color, col_front: Color) -> void:
	if h <= 1.2 or x1 <= x0 + 2.0 or tooth_w <= 0.5:
		return
	var half := tooth_w * 0.5
	var ph := fposmod(phase, tooth_w * 2.0)
	var start_x := x0 - tooth_w * 2.0
	var end_x := x1 + tooth_w * 2.0
	var back_poly := PackedVector2Array([Vector2(start_x + ph, base_y + 2.0)])
	var front_poly := PackedVector2Array([Vector2(start_x + ph, base_y + 2.0)])
	var idx := 0
	var x := start_x
	while x <= end_x:
		var fx := x + ph
		var peak := 0.0 if idx % 2 == 0 else h * (0.72 + float((idx * 37) % 10) * 0.04)
		var lean := 3.5 if idx % 4 == 1 else (-3.5 if idx % 4 == 3 else 0.0)
		back_poly.append(Vector2(fx + lean, base_y - peak))
		front_poly.append(Vector2(fx - lean * 0.5, base_y - peak * 0.56))
		idx += 1
		x += half
	back_poly.append(Vector2(x + ph, base_y + 2.0))
	front_poly.append(Vector2(x + ph, base_y + 2.0))
	_use(Transform2D.IDENTITY)
	_poly(_clip_poly_x(back_poly, x0, x1), col_back, INK, 1.3)
	_poly(_clip_poly_x(front_poly, x0, x1), col_front, INK, 1.0)


func _soul_hand(base: Vector2, dir: float, sc: float, reach: float, grip: float) -> void:
	if reach <= 0.04 or sc <= 0.05:
		return
	var xf := Transform2D(0.0, base) * Transform2D.IDENTITY.scaled(Vector2(dir * sc, sc))
	var h := 42.0 * reach
	var lx := 12.0 * reach + grip * 7.0
	_use(xf)
	var arm := _pts([
		[-6, 4], [6, 4], [lx + 4, -h * 0.62], [lx + 8, -h * 0.86],
		[lx + 1, -h * 0.96], [lx - 6, -h * 0.80], [lx - 4, -h * 0.58],
	])
	_poly(arm, PAL_SHESASA.dark, INK, 1.6)
	_poly(_pts([[lx - 5, -h * 0.54], [lx + 5, -h * 0.54], [lx + 5.5, -h * 0.63], [lx - 5.5, -h * 0.63]]), PAL_SHESASA.main, INK, 1.2)
	_line(_pts([[lx - 4, -h * 0.585], [lx + 4, -h * 0.585]]), PAL_SHESASA.accent, 1.1)
	var px := lx + 2.0
	var py := -h * 0.86
	var curl := grip * 0.55
	var fingers := [
		[-5.0, -2.0, 13.0, -1.95 + curl * 0.9],
		[-1.0, -4.0, 16.0, -1.62 + curl * 1.0],
		[3.0, -3.0, 15.0, -1.32 + curl * 1.0],
		[6.0, 1.0, 11.0, -0.78 + curl * 0.7],
	]
	for f in fingers:
		var p0 := Vector2(px + float(f[0]), py + float(f[1]))
		var flen := float(f[2])
		var ang := float(f[3])
		var p1 := p0 + Vector2(cos(ang), sin(ang)) * (flen * 0.58)
		var tip_a := ang + 0.55 + curl * 0.55
		var p2 := p1 + Vector2(cos(tip_a), sin(tip_a)) * (flen * 0.55)
		_line(PackedVector2Array([p0, p1, p2]), INK, 3.8)
		_line(PackedVector2Array([p0, p1, p2]), PAL_SHESASA.dark, 2.0)
		_line(PackedVector2Array([p1, p2]), PAL_SHESASA.accent, 1.0)
	_use(Transform2D.IDENTITY)


func _shesasa_state(t: float) -> Dictionary:
	var post := maxf(0.0, t - HIT_SHESASA)
	var settle := clampf((t - SHESASA_SETTLE_START) / (SHESASA_SETTLE_END - SHESASA_SETTLE_START), 0.0, 1.0)
	return {
		"unfold": 1.0 - settle if t >= SHESASA_SETTLE_START else clampf(t / 0.24, 0.0, 1.0),
		"lake_rise": clampf(t / 0.50, 0.0, 1.0),
		"hand_reach": 0.0 if t < 0.28 else clampf((t - 0.28) / 0.54, 0.0, 1.0),
		"grip": 0.78 if post > 0.0 else 0.0,
		"flare_cast": 1.0 if (post > 0.0 and post < 0.45) else 0.42,
		"settle": settle,
	}


func _draw_shesasa_foe_back(e: Dictionary, t: float) -> void:
	var units: Array = e.get("units", [e.unit])
	var box := _foe_all_box(units)
	var st := _shesasa_state(t)
	var settle := float(st.settle)
	var un := float(st.unfold)
	var lr := float(st.lake_rise)
	_cartouche(box, un, PAL_SHESASA, false, 0.02)
	if lr <= 0.05:
		return
	var bot_y := box.end.y - 7.0
	var x0 := box.position.x + 3.0
	var x1 := box.end.x - 3.0
	var back_h := lerpf((28.0 + float(st.flare_cast) * 26.0) * lr, 12.0, settle)
	var ember_h := lerpf(24.0 * lr, 7.0, settle)
	_use(Transform2D.IDENTITY)
	_c.draw_rect(Rect2(x0, bot_y - ember_h, x1 - x0, ember_h), PAL_SHESASA.ember)
	_flame_band(x0, x1, bot_y - lerpf(8.0, 3.0, settle), back_h, lerpf(22.0, 16.0, settle), time * 46.0, PAL_SHESASA.main, PAL_SHESASA.light)
	var bsc := lerpf(0.92, 0.48, settle)
	var spread := lerpf(24.0, 18.0, settle)
	for u in units:
		var r := _scale_rect(_unit_rect(u as BattleUnit))
		if r.size == Vector2.ZERO:
			continue
		var cx := r.get_center().x
		_soul_hand(Vector2(cx - spread, bot_y - 3.0), 1.0, bsc, float(st.hand_reach), float(st.grip))
		_soul_hand(Vector2(cx + spread, bot_y - 3.0), -1.0, bsc, float(st.hand_reach), float(st.grip))


func _compose_shesasa(ops: Array, e: Dictionary, t: float) -> void:
	var units: Array = e.get("units", [e.unit])
	var is_ally := (e.unit as BattleUnit).is_player
	var st := _shesasa_state(t)
	var settle := float(st.settle)
	if is_ally:
		for u in units:
			var hu := u as BattleUnit
			if hu == null or not hu.is_alive():
				continue
			var card := _card_shake_box(hu)
			if card.size != Vector2.ZERO:
				ops.append([card, _draw_shesasa_card.bind(hu, card, float(st.lake_rise), float(st.hand_reach), float(st.grip), settle, float(st.unfold), 0.0, float(st.flare_cast))])
		return
	var box := _foe_all_box(units)
	ops.append([null, func() -> void:
		var lr := float(st.lake_rise)
		if lr <= 0.05:
			return
		var bot_y := box.end.y - 7.0
		var x0 := box.position.x + 3.0
		var x1 := box.end.x - 3.0
		var fh := lerpf((20.0 + float(st.flare_cast) * 20.0) * lr, 9.0, settle)
		_flame_band(x0, x1, bot_y, fh, lerpf(18.0, 14.0, settle), -time * 54.0, PAL_SHESASA.ember, PAL_SHESASA.main)
		if settle > 0.4:
			_border(x0, bot_y - 1.0, x1 - x0, 4.0, PAL_SHESASA)
		var fsc := lerpf(0.78, 0.40, settle)
		var spread := lerpf(36.0, 26.0, settle)
		for u in units:
			var r := _scale_rect(_unit_rect(u as BattleUnit))
			if r.size == Vector2.ZERO:
				continue
			var cx := r.get_center().x
			_soul_hand(Vector2(cx - spread, bot_y), 1.0, fsc, float(st.hand_reach), float(st.grip))
			_soul_hand(Vector2(cx + spread, bot_y), -1.0, fsc, float(st.hand_reach), float(st.grip))
		_draw_shesasa_embers(x0, x1, bot_y, lerpf(box.size.y - 24.0, 32.0, settle), 9 if settle > 0.8 else 20)
	])


func _draw_shesasa_foes_persist_back(units: Array[BattleUnit], flare: float) -> void:
	var box := _foe_all_box(units)
	var bot_y := box.end.y - 7.0
	var x0 := box.position.x + 3.0
	var x1 := box.end.x - 3.0
	_use(Transform2D.IDENTITY)
	_c.draw_rect(Rect2(x0, bot_y - 7.0, x1 - x0, 7.0), PAL_SHESASA.ember)
	_flame_band(x0, x1, bot_y - 3.0, 12.0 + flare * 8.0, 16.0, time * 46.0, PAL_SHESASA.main, PAL_SHESASA.light)
	var bsc := 0.48 + flare * 0.08
	var grip := 0.78 + flare * 0.22
	for u in units:
		var r := _scale_rect(_unit_rect(u))
		if r.size == Vector2.ZERO:
			continue
		var cx := r.get_center().x
		_soul_hand(Vector2(cx - 18.0, bot_y - 3.0), 1.0, bsc, 1.0, grip)
		_soul_hand(Vector2(cx + 18.0, bot_y - 3.0), -1.0, bsc, 1.0, grip)


func _draw_shesasa_foes_persist_front(units: Array[BattleUnit], flare: float) -> void:
	var box := _foe_all_box(units)
	var bot_y := box.end.y - 7.0
	var x0 := box.position.x + 3.0
	var x1 := box.end.x - 3.0
	_use(Transform2D.IDENTITY)
	_flame_band(x0, x1, bot_y, 9.0 + flare * 6.0, 14.0, -time * 54.0, PAL_SHESASA.ember, PAL_SHESASA.main)
	_border(x0, bot_y - 1.0, x1 - x0, 4.0, PAL_SHESASA)
	var fsc := 0.40 + flare * 0.08
	var grip := 0.78 + flare * 0.22
	for u in units:
		var r := _scale_rect(_unit_rect(u))
		if r.size == Vector2.ZERO:
			continue
		var cx := r.get_center().x
		_soul_hand(Vector2(cx - 26.0, bot_y), 1.0, fsc, 1.0, grip)
		_soul_hand(Vector2(cx + 26.0, bot_y), -1.0, fsc, 1.0, grip)
	_draw_shesasa_embers(x0, x1, bot_y, 32.0 + flare * 24.0, 9)


func _draw_shesasa_card(unit: BattleUnit, box: Rect2, lake_rise: float, hand_reach: float, grip: float, settle: float, unfold: float, flare: float, flare_cast: float = 0.0) -> void:
	_cartouche(box, unfold, PAL_SHESASA, true, 0.02)
	if lake_rise <= 0.05:
		return
	var x0 := box.position.x + 2.0
	var x1 := box.end.x - 2.0
	var bot_y := box.end.y - lerpf(4.0, 1.0, settle)
	var phase_off := float(abs(unit.id.hash() % 11))
	var fh1 := lerpf((16.0 + flare_cast * 16.0) * lake_rise, 7.0 + flare * 5.0, settle)
	var fh2 := lerpf((11.0 + flare_cast * 10.0) * lake_rise, 4.8 + flare * 3.5, settle)
	_flame_band(x0, x1, bot_y - 1.0, fh1, lerpf(16.0, 12.0, settle), time * 44.0 + phase_off, PAL_SHESASA.main, PAL_SHESASA.light)
	_flame_band(x0, x1, bot_y, fh2, lerpf(14.0, 10.0, settle), -(time * 52.0 + phase_off), PAL_SHESASA.ember, PAL_SHESASA.main)
	var h_out := lerpf(0.56, 0.24 + flare * 0.06, settle)
	var h_in := lerpf(0.62, 0.22 + flare * 0.06, settle)
	var cx := box.get_center().x
	_soul_hand(Vector2(lerpf(box.position.x + 28.0, box.position.x + 8.0, settle), bot_y), 1.0, h_out, hand_reach, grip)
	_soul_hand(Vector2(lerpf(cx - 32.0, box.position.x + box.size.x * 0.38, settle), bot_y), 1.0, h_in, hand_reach, grip)
	_soul_hand(Vector2(lerpf(cx + 32.0, box.position.x + box.size.x * 0.72, settle), bot_y), -1.0, h_in, hand_reach, grip)
	_soul_hand(Vector2(lerpf(box.end.x - 28.0, box.end.x - 8.0, settle), bot_y), -1.0, h_out, hand_reach, grip)
	_draw_shesasa_embers(x0, x1, bot_y, lerpf(box.size.y - 14.0, 14.0 + flare * 10.0, settle), 4)


func _draw_shesasa_embers(x0: float, x1: float, bot_y: float, max_rise: float, count: int) -> void:
	_use(Transform2D.IDENTITY)
	for i in count:
		var fi := float(i)
		var spd := 0.75 + _hash(fi * 11.0) * 0.55
		var u := fposmod(time * spd + _hash(fi * 23.0), 1.0)
		var ex := x0 + 10.0 + _hash(fi * 17.0) * maxf(8.0, x1 - x0 - 20.0) + sin(time * 8.0 + fi) * 4.0
		var ey := bot_y - 5.0 - u * max_rise
		var sz := (2.6 if max_rise < 40.0 else 3.6) if i % 3 == 0 else 2.2
		_c.draw_rect(Rect2(ex - sz * 0.5 - 1.0, ey - sz * 0.5 - 1.0, sz + 2.0, sz + 2.0), INK)
		_c.draw_rect(Rect2(ex - sz * 0.5, ey - sz * 0.5, sz, sz), PAL_SHESASA.light if i % 2 == 0 else PAL_SHESASA.accent)


# ------------------------------------------------------------------ D-142: METUT IGUEP (Nuvem Mural Egípcia 𓇲 igp)

func _egypt_cloud(cx: float, cy: float, sc: float, bob: float, body_col: Color, belly_col: Color, hi_col: Color) -> void:
	if sc <= 0.04:
		return
	var xf := Transform2D(0.0, Vector2(cx, cy)) * Transform2D.IDENTITY.scaled(Vector2(sc, sc))
	var lw := maxf(1.6, 1.5 / maxf(0.28, sc))
	_use(xf)
	var outer := _pts([
		[-74, 14], [-78, 8], [-70, 0], [-56, -4],
		[-48, -14 + bob], [-30, -14 + bob],
		[-22, -26 - bob], [22, -26 - bob],
		[30, -14 + bob], [48, -14 + bob],
		[56, -4], [70, 0], [78, 8], [74, 14],
	])
	_poly(outer, body_col, INK, lw)
	_poly(_pts([[-72, 13], [-75, 8], [-64, 3], [64, 3], [75, 8], [72, 13]]), belly_col, INK, lw * 0.72)
	_line(_pts([[-70, 12], [70, 12]]), PAL_METUT.dark, maxf(1.6, 1.4 / maxf(0.32, sc)))
	_line(_pts([[-46, -11 + bob], [-31, -11 + bob], [-21, -22 - bob], [21, -22 - bob], [31, -11 + bob], [46, -11 + bob]]),
		hi_col, maxf(2.0, 1.7 / maxf(0.32, sc)))
	# Risco 2 da D-142: abaixo de 0.38x desenhar forma limpa sem volutas de 1 px.
	if sc >= 0.38:
		var clw := maxf(1.4, 1.2 / maxf(0.35, sc))
		for s: float in [-1.0, 1.0]:
			_line(_pts([[s * 14, -6], [s * 24, -12], [s * 34, -6], [s * 28, 0], [s * 20, -2]]), INK, clw)
			_line(_pts([[s * 44, -2], [s * 54, -5], [s * 60, 0]]), hi_col, clw * 0.85)
		_poly(_pts([[0, -17 - bob], [7, -11 - bob], [0, -5 - bob], [-7, -11 - bob]]), PAL_METUT.dark, hi_col, clw * 0.8)
	_poly(_pts([[0, -14 - bob], [3, -11 - bob], [0, -8 - bob], [-3, -11 - bob]]), PAL_METUT.accent, null, 0.0)
	_use(Transform2D.IDENTITY)


func _egypt_wisp(cx: float, cy: float, sc: float, bob: float) -> void:
	if sc <= 0.04:
		return
	var xf := Transform2D(0.0, Vector2(cx, cy)) * Transform2D.IDENTITY.scaled(Vector2(sc, sc))
	var lw := maxf(1.5, 1.4 / maxf(0.30, sc))
	_use(xf)
	_poly(_pts([
		[-32, 8], [-35, 3], [-26, -3], [-16, -3],
		[-10, -12 + bob], [10, -12 + bob], [16, -3], [26, -3], [35, 3], [32, 8],
	]), PAL_METUT.wisp, INK, lw)
	_poly(_pts([[-30, 7], [-31, 3], [31, 3], [30, 7]]), PAL_METUT.main, INK, lw * 0.65)
	_line(_pts([[-10, -9 + bob], [10, -9 + bob]]), PAL_METUT.light, maxf(1.6, 1.4 / maxf(0.35, sc)))
	_use(Transform2D.IDENTITY)


static func _zigzag_x(w: float) -> float:
	var m := fposmod(w, 12.0)
	return lerpf(-2.2, 2.2, m / 6.0) if m < 6.0 else lerpf(2.2, -2.2, (m - 6.0) / 6.0)


func _zigzag_rain(x: float, y0: float, length: float, phase: float) -> void:
	if length < 6.0:
		return
	var pts := PackedVector2Array([Vector2(x + _zigzag_x(-phase), y0)])
	var k_start := int(floor(-phase / 6.0)) + 1
	var k := k_start
	while true:
		var y := y0 + float(k) * 6.0 + phase
		if y >= y0 + length - 0.05:
			break
		if y > y0 + 0.05:
			pts.append(Vector2(x + (-2.2 if posmod(k, 2) == 0 else 2.2), y))
		k += 1
	pts.append(Vector2(x + _zigzag_x(length - phase), y0 + length))
	if pts.size() < 2:
		return
	_use(Transform2D.IDENTITY)
	_line(pts, INK, 2.8)
	_line(pts, PAL_METUT.light, 1.2)


func _venom_drop(x: float, y: float, sz: float) -> void:
	_use(Transform2D.IDENTITY)
	_poly(_pts([
		[x, y - sz * 1.45], [x + sz * 0.72, y + sz * 0.15], [x + sz * 0.45, y + sz * 0.88],
		[x, y + sz * 1.15], [x - sz * 0.45, y + sz * 0.88], [x - sz * 0.72, y + sz * 0.15],
	]), PAL_METUT.main, INK, 1.3)
	_line(_pts([[x, y - sz * 0.85], [x, y + sz * 0.55]]), PAL_METUT.light, 1.1)
	_c.draw_rect(Rect2(x - 1.3, y + sz * 0.35, 2.6, 2.2), PAL_METUT.accent)


func _oct_vapor_pop(cx: float, cy: float, bt: float, sc: float) -> void:
	_use(Transform2D.IDENTITY)
	if bt < 0.50:
		var r := (2.5 + bt * 7.5) * sc
		var oct := PackedVector2Array()
		for k in 8:
			var a := float(k) / 8.0 * TAU + PI / 8.0
			oct.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
		_poly(oct, PAL_METUT.main, INK, 1.2)
		_c.draw_rect(Rect2(cx - 1.2, cy - 1.2, 2.4, 2.4), PAL_METUT.light)
	elif bt < 0.72:
		var bp := (bt - 0.50) / 0.22
		var r0 := (3.0 + bp * 4.0) * sc
		var r1 := (7.0 + bp * 6.0) * sc
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_line(PackedVector2Array([Vector2(cx, cy) + d * r0, Vector2(cx, cy) + d * r1]), PAL_METUT.light, 1.3)


func _venom_splash(cx: float, cy: float, p: float) -> void:
	var r0 := 2.5 + p * 7.0
	var r1 := 7.0 + p * 10.0
	_use(Transform2D.IDENTITY)
	for d: Vector2 in [Vector2(-0.9, -0.5), Vector2(0, -1), Vector2(0.9, -0.5)]:
		var a: Vector2 = Vector2(cx, cy) + d * r0
		var b: Vector2 = Vector2(cx, cy) + d * r1
		_line(PackedVector2Array([a, b]), INK, 2.4)
		_line(PackedVector2Array([a, b]), PAL_METUT.light, 1.2)


func _metut_state(t: float) -> Dictionary:
	var settle := clampf((t - METUT_SETTLE_START) / (METUT_SETTLE_END - METUT_SETTLE_START), 0.0, 1.0)
	return {
		"settle": settle,
		"unfold": 1.0 - settle if t >= METUT_SETTLE_START else clampf(t / 0.24, 0.0, 1.0),
		"cloud_form": clampf(t / 0.64, 0.0, 1.0),
	}


func _draw_metut_foe_back(e: Dictionary, t: float) -> void:
	var units: Array = e.get("units", [e.unit])
	var box := _foe_all_box(units)
	var st := _metut_state(t)
	var settle := float(st.settle)
	_cartouche(box, float(st.unfold), PAL_METUT, false, 0.02)
	var back_sc := float(st.cloud_form) * (1.0 - settle)
	if back_sc > 0.06:
		var rects: Array[Rect2] = []
		for u in units:
			var bu := u as BattleUnit
			if bu == null:
				continue
			var r := _scale_rect(_unit_rect(bu))
			if r.size == Vector2.ZERO:
				continue
			rects.append(r)
			var idx := float(abs(bu.id.hash() % 7))
			var drift := sin(time * 1.8 + idx * 1.5) * 9.0
			_egypt_cloud(r.get_center().x + drift, r.get_center().y - 24.0, back_sc * 1.05, sin(time * 6.0 + idx) * 1.5, PAL_METUT.mist, PAL_METUT.dark, PAL_METUT.main)
		for i in range(rects.size() - 1):
			var mid_x := (rects[i].get_center().x + rects[i + 1].get_center().x) * 0.5
			var mid_y := (rects[i].get_center().y + rects[i + 1].get_center().y) * 0.5 - 16.0
			var b_drift := (-1.0 if i % 2 == 0 else 1.0) * sin(time * 1.6) * 7.0
			_egypt_cloud(mid_x + b_drift, mid_y, back_sc * 0.80, sin(time * 6.0 + float(i + 2)) * 1.4, PAL_METUT.mist, PAL_METUT.dark, PAL_METUT.main)


func _metut_card_clip(card: Rect2) -> Rect2:
	var log_bot: float = (hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE + 0.5) if hud != null else card.position.y
	var top := minf(card.position.y, log_bot)
	return Rect2(card.position.x, top, card.size.x, card.end.y - top)


func _compose_metut_iguep(ops: Array, e: Dictionary, t: float) -> void:
	var units: Array = e.get("units", [e.unit])
	var is_ally := (e.unit as BattleUnit).is_player
	var st := _metut_state(t)
	var settle := float(st.settle)
	var cloud_form := float(st.cloud_form)
	if is_ally:
		for u in units:
			var hu := u as BattleUnit
			if hu == null or not hu.is_alive():
				continue
			var card := _card_shake_box(hu)
			if card.size != Vector2.ZERO:
				ops.append([_metut_card_clip(card), func() -> void:
					_cartouche(card, float(st.unfold), PAL_METUT, true, 0.02)
					_draw_metut_card(hu, card, cloud_form, settle)
				])
		return
	ops.append([null, func() -> void:
		if cloud_form <= 0.05:
			return
		for u in units:
			var bu := u as BattleUnit
			if bu == null:
				continue
			var r := _scale_rect(_unit_rect(bu))
			if r.size == Vector2.ZERO:
				continue
			var idx_i := absi(bu.id.hash() % 7)
			var idx := float(idx_i)
			var drift_top := -sin(time * 2.0 + idx * 1.7) * lerpf(7.0, 4.0, settle)
			var c_sc := cloud_form * lerpf(0.94, 0.48, settle)
			var c_y := lerpf(r.position.y - 20.0, r.position.y - 34.0, settle)
			var bob := sin(time * 6.0 + idx) * 1.3
			_egypt_cloud(r.get_center().x + drift_top, c_y, c_sc, bob, PAL_METUT.main, PAL_METUT.mist, PAL_METUT.light)
			var bt := fposmod(time + idx * 0.37, 0.90)
			var pop_x := r.get_center().x + (-28.0 if idx_i % 2 == 0 else 28.0)
			_oct_vapor_pop(pop_x, c_y - 4.0 - bt * 14.0, bt, lerpf(0.95, 0.65, settle))
	])


func _draw_metut_foe_persist(unit: BattleUnit, r: Rect2) -> void:
	var idx_i := absi(unit.id.hash() % 7)
	var idx := float(idx_i)
	var drift_top := -sin(time * 2.0 + idx * 1.7) * 4.0
	var c_y := r.position.y - 34.0
	var bob := sin(time * 6.0 + idx) * 1.3
	var rain_age := time - float(_metut_rain_at.get(unit.id, -10.0))
	var squeeze := 0.93 if rain_age >= 0.0 and rain_age < 0.26 else 1.0
	var c_sc := 0.48 * squeeze
	var cy_eff := c_y + (1.0 - squeeze) * 12.0
	if rain_age >= 0.0 and rain_age < 1.15:
		var base_under := cy_eff + 13.0 * c_sc
		var drop_h := maxf(40.0, r.end.y - 10.0 - base_under)
		for d in 4:
			var delay := float(d % 2) * 0.09
			var u := (rain_age - delay) / 0.56
			if u <= 0.0 or u >= 1.0:
				continue
			var dx := r.get_center().x + (float(d) - 1.5) * 16.0
			var dy := base_under + u * drop_h
			_zigzag_rain(dx, base_under, minf(24.0, dy - base_under), time * 26.0 + float(d) * 4.0)
			_venom_drop(dx, dy, 3.8)
			if u > 0.80:
				_venom_splash(dx, r.end.y - 6.0, (u - 0.80) / 0.20)
	_egypt_cloud(r.get_center().x + drift_top, cy_eff, c_sc, bob, PAL_METUT.main, PAL_METUT.mist, PAL_METUT.light)
	var bt := fposmod(time + idx * 0.37, 0.90)
	var pop_x := r.get_center().x + (-28.0 if idx_i % 2 == 0 else 28.0)
	_oct_vapor_pop(pop_x, cy_eff - 4.0 - bt * 14.0, bt, 0.65)


func _draw_metut_card(unit: BattleUnit, box: Rect2, cloud_form: float, settle: float) -> void:
	if cloud_form <= 0.05:
		return
	var idx := float(absi(unit.id.hash() % 7))
	var top_y := box.position.y + lerpf(4.0, 1.0, settle)
	var bot_y := box.end.y - lerpf(4.0, 10.0, settle)
	var drift := sin(time * 2.2 + idx * 1.5) * lerpf(5.0, 3.0, settle)
	var bob := sin(time * 6.0 + idx) * 1.0
	var log_bot: float = (hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE + 0.5) if hud != null else box.position.y
	var target_cx := box.position.x + box.size.x * 0.30
	var target_cy: float = log_bot + 4.8
	var main_cx := lerpf(box.get_center().x, target_cx, settle) + drift * 0.16
	var main_cy := lerpf(top_y + 16.0, target_cy, settle)
	var compact_sc := 0.20
	var rain_age := time - float(_metut_rain_at.get(unit.id, -10.0))
	var squeeze := 0.93 if rain_age >= 0.0 and rain_age < 0.26 else 1.0
	if rain_age >= 0.0 and rain_age < 1.05:
		var streams := 3 if settle > 0.5 else 4
		for d in streams:
			var delay := float(d % 2) * 0.08
			var u := (rain_age - delay) / 0.48
			if u <= 0.0 or u >= 1.0:
				continue
			var inv_dx := box.position.x + 36.0 + (float(d) / maxf(1.0, float(streams - 1))) * (box.size.x - 72.0)
			var dx := lerpf(inv_dx, main_cx - 5.5 + float(d) * 5.5, settle)
			var rain_top := lerpf(top_y + 12.0, main_cy + 2.8, settle)
			var rain_bot := lerpf(bot_y, box.position.y + 30.0, settle)
			var dy := rain_top + u * maxf(10.0, rain_bot - rain_top)
			_zigzag_rain(dx, rain_top, minf(11.0, dy - rain_top), time * 26.0 + float(d) * 4.0)
			_venom_drop(dx, dy, 2.0)
	if 1.0 - settle > 0.06:
		var fsc := cloud_form * (1.0 - settle) * 0.44
		_egypt_cloud(box.position.x + 48.0 - drift * 0.5, top_y + 16.0, fsc, bob, PAL_METUT.mist, PAL_METUT.dark, PAL_METUT.wisp)
		_egypt_cloud(box.end.x - 48.0 + drift * 0.5, top_y + 16.0, fsc, -bob, PAL_METUT.mist, PAL_METUT.dark, PAL_METUT.wisp)
	_egypt_cloud(main_cx, main_cy, cloud_form * squeeze * lerpf(0.60, compact_sc, settle), bob, PAL_METUT.main, PAL_METUT.mist, PAL_METUT.light)


# ------------------------------------------------------------------ D-220 KHA HEKA (Opção 3 — Esvaziamento do Ba · 2D Fluida)

static func _kh_seg(t: float, a: float, b: float) -> float:
	if b <= a + 0.0001:
		return 1.0 if t >= b else 0.0
	return clampf((t - a) / (b - a), 0.0, 1.0)


static func _kh_ease_in(u: float) -> float:
	return u * u


static func _kh_ease_out(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)


static func _kh_ease_io(u: float) -> float:
	return 2.0 * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 2.0) * 0.5


static func _kh_ease_back(u: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(u - 1.0, 3.0) + c1 * pow(u - 1.0, 2.0)


static func _kh_ngon(cx: float, cy: float, r: float, n: int, spin: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := (float(i) / float(n)) * TAU + spin
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return pts


static func _kh_unfold(t: float) -> float:
	if t < 0.16:
		return _kh_ease_out(_kh_seg(t, 0.0, 0.16))
	if t > 1.20:
		return 1.0 - _kh_ease_io(_kh_seg(t, 1.20, KHA_HEKA_DUR))
	return 1.0


func _kha_heka_foe_box(unit: BattleUnit) -> Rect2:
	return _seshen_foe_box(unit)


func _kha_heka_dest(caster: BattleUnit, target_is_player: bool) -> Vector2:
	if caster != null and _unit_rect(caster).size != Vector2.ZERO:
		return _scale_rect(_unit_rect(caster)).get_center()
	if target_is_player:
		return Vector2(408.0, 210.0)
	return Vector2(140.0, 540.0)


## Esfera mandala egípcia concêntrica 100% 2D chapada (sempre raio único r — ZERO elipse rx != ry).
func _ba_mandala_sphere(cx: float, cy: float, r: float, spin: float) -> void:
	if r <= 1.2:
		return
	_use(Transform2D.IDENTITY)
	var outer := _kh_ngon(cx, cy, r, 16, spin * 0.2)
	_poly(outer, PAL_KHA_HEKA.main, INK, maxf(1.4, r * 0.12))
	var mid := _kh_ngon(cx, cy, r * 0.68, 12, -spin * 0.3)
	_poly(mid, PAL_KHA_HEKA.bright, INK, 1.2)
	var core := _kh_ngon(cx, cy, r * 0.36, 8, spin * 0.4)
	_poly(core, PAL_KHA_HEKA.dark, PAL_KHA_HEKA.light, 1.1)
	for i in 4:
		var a := (float(i) / 4.0) * TAU + spin * 0.15
		_line(_pts([
			[cx + cos(a) * r * 0.48, cy + sin(a) * r * 0.48],
			[cx + cos(a) * r * 0.90, cy + sin(a) * r * 0.90],
		]), PAL_KHA_HEKA.light, 1.4)


func _kha_heka_burst(cx: float, cy: float, k: float, radius: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	_use(Transform2D.IDENTITY)
	var s := _kh_ease_out(k / 0.3) if k < 0.3 else 1.0 - _kh_ease_in((k - 0.3) / 0.7)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 16:
		var a := (float(i) / 16.0) * TAU - PI * 0.5
		var rr := (0.38 if i % 2 == 1 else 1.0) * radius * s
		outer.append(Vector2(cx + cos(a) * rr, cy + sin(a) * rr))
		inner.append(Vector2(cx + cos(a) * rr * 0.54, cy + sin(a) * rr * 0.54))
	_poly(outer, PAL_KHA_HEKA.light, INK, 1.5)
	_poly(inner, PAL_KHA_HEKA.bright, INK, 1.0)


func _kha_heka_arrival_ring(cx: float, cy: float, k: float, max_r: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	_use(Transform2D.IDENTITY)
	var alpha := 1.0 - _kh_ease_in(k)
	var rad := 4.0 + max_r * _kh_ease_out(k)
	var ring := _kh_ngon(cx, cy, rad, 14, k * 0.4)
	var closed := ring.duplicate()
	closed.append(ring[0])
	_line(closed, Color(PAL_KHA_HEKA.light, alpha), 2.2)


func _draw_kha_heka_silhouette_echo(tex: Texture2D, rect: Rect2, col: Color, outline: bool) -> void:
	if tex == null or rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	_use(Transform2D.IDENTITY)
	var region := Rect2(Vector2.ZERO, tex.get_size())
	if outline:
		var off := 1.6
		var ink_col := Color(INK, col.a)
		for d: Vector2 in [Vector2(-off, 0.0), Vector2(off, 0.0), Vector2(0.0, -off), Vector2(0.0, off)]:
			_c.draw_texture_rect_region(tex, Rect2(rect.position + d, rect.size), region, ink_col)
	_c.draw_texture_rect_region(tex, rect, region, col)


func _draw_kha_heka_foe_back(e: Dictionary, t: float) -> void:
	var target: BattleUnit = e.unit
	var box := _kha_heka_foe_box(target)
	if box.size == Vector2.ZERO:
		return
	var un := _kh_unfold(t)
	_cartouche(box, un, PAL_KHA_HEKA, false, 0.02)
	var rim_alpha := _kh_seg(t, 0.04, 0.18) * (1.0 - _kh_seg(t, 0.44, 0.56))
	if rim_alpha > 0.02 and hud != null and hud.silhouettes.size() > 0:
		var idx: int = hud.opponents.find(target)
		if idx >= 0:
			var tex: Texture2D = hud.silhouettes[idx % hud.silhouettes.size()]
			var art := _scale_rect(hud.enemy_sprite_rect(idx))
			var region := Rect2(Vector2.ZERO, tex.get_size())
			var rim_col := Color(PAL_KHA_HEKA.bright, rim_alpha)
			_use(Transform2D.IDENTITY)
			for d: Vector2 in [Vector2(-2.5, 0.0), Vector2(2.5, 0.0), Vector2(0.0, -2.5), Vector2(0.0, 2.5)]:
				_c.draw_texture_rect_region(tex, Rect2(art.position + d, art.size), region, rim_col)


func _compose_kha_heka(ops: Array, e: Dictionary, t: float) -> void:
	var target: BattleUnit = e.unit
	var caster: BattleUnit = e.get("caster")
	var ally := target.is_player
	var box := _card_shake_box(target) if ally else _kha_heka_foe_box(target)
	if box.size == Vector2.ZERO:
		return
	var feet := Vector2(box.get_center().x + 46.0, box.get_center().y) if ally else Vector2(_scale_rect(_unit_rect(target)).get_center().x, _scale_rect(_unit_rect(target)).end.y - 14.0)
	var dest := _kha_heka_dest(caster, ally)
	if ally:
		ops.append([box, _draw_kha_heka_card.bind(box, feet, t)])
	else:
		ops.append([box, _draw_kha_heka_foe_front.bind(target, box, feet, t)])
	# Voo + chegada estritamente FORA do Battle Log (0 px sobre BATTLE_LOG_RECT).
	var log_top: float = hud.BATTLE_LOG_RECT.position.y * DESIGN_SCALE if hud != null else 450.0
	var log_bot: float = hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE if hud != null else 504.0
	var top_strip := Rect2(0.0, 0.0, 544.0 * DESIGN_SCALE, log_top)
	var bot_strip := Rect2(0.0, log_bot, 544.0 * DESIGN_SCALE, 416.0 * DESIGN_SCALE - log_bot)
	ops.append([top_strip, _draw_kha_heka_flight_and_arrival.bind(feet, dest, ally, box, t)])
	ops.append([bot_strip, _draw_kha_heka_flight_and_arrival.bind(feet, dest, ally, box, t)])


func _draw_kha_heka_foe_front(target: BattleUnit, box: Rect2, feet: Vector2, t: float) -> void:
	_use(Transform2D.IDENTITY)
	var r := _scale_rect(_unit_rect(target))
	var idx: int = hud.opponents.find(target) if hud != null else -1
	var tex: Texture2D = hud.silhouettes[idx % hud.silhouettes.size()] if (idx >= 0 and hud != null and not hud.silhouettes.is_empty()) else null
	if t >= 0.06 and t < 0.64:
		var delays: Array[float] = [0.0, 0.06, 0.12]
		for i in delays.size():
			var u := _kh_seg(t, 0.06 + delays[i], 0.50 + delays[i])
			if u <= 0.0 or u >= 1.0:
				continue
			var k := _kh_ease_in(u)
			var sc := 1.06 * (1.0 - k * 0.80)
			var cx := lerpf(r.get_center().x, feet.x, k)
			var cy := lerpf(r.get_center().y, feet.y, k)
			var a := (1.0 - k * 0.35) * 0.82
			var col: Color = PAL_KHA_HEKA.bright if i % 2 == 0 else PAL_KHA_HEKA.main
			col.a = a
			if tex != null:
				var sz := r.size * sc
				_draw_kha_heka_silhouette_echo(tex, Rect2(Vector2(cx, cy) - sz * 0.5, sz), col, true)
			else:
				var w := 42.0 * sc
				var h := 56.0 * sc
				_poly(_pts([[cx - w, cy - h], [cx + w, cy - h], [cx + w, cy + h], [cx - w, cy + h]]), col, Color(INK, a), 1.4)
		for i in 12:
			var dly := float(i % 4) * 0.045
			var u := _kh_seg(t, 0.08 + dly, 0.46 + dly)
			if u <= 0.0 or u >= 1.0:
				continue
			var ek := _kh_ease_in(u)
			var sx := r.get_center().x + (float(i) - 5.5) * 7.0
			var sy := r.get_center().y - 34.0 + float(i % 3) * 18.0
			var px := lerpf(sx, feet.x, ek)
			var py := lerpf(sy, feet.y, ek)
			_poly(_pts([[px, py - 6.0], [px + 3.5, py + 2.0], [px, py + 6.0], [px - 3.5, py + 2.0]]), PAL_KHA_HEKA.light, INK, 1.1)
	if t >= 0.02 and t < 0.54:
		var base_r := lerpf(4.0, 18.0, _kh_ease_back(_kh_seg(t, 0.02, HIT_KHA_HEKA))) if t < HIT_KHA_HEKA else 18.0
		_ba_mandala_sphere(feet.x, feet.y, base_r, t * 5.0)
	_kha_heka_burst(feet.x, feet.y, _kh_seg(t, HIT_KHA_HEKA - 0.02, HIT_KHA_HEKA + 0.24), 26.0)


func _draw_kha_heka_card(box: Rect2, feet: Vector2, t: float) -> void:
	var un := _kh_unfold(t)
	_cartouche(box, un, PAL_KHA_HEKA, true, 0.02)
	_use(Transform2D.IDENTITY)
	if t >= 0.06 and t < 0.64:
		var delays: Array[float] = [0.0, 0.06, 0.12]
		for i in delays.size():
			var u := _kh_seg(t, 0.06 + delays[i], 0.50 + delays[i])
			if u <= 0.0 or u >= 1.0:
				continue
			var k := _kh_ease_in(u)
			var w := lerpf(box.size.x - 10.0, 14.0, k)
			var h := lerpf(box.size.y - 8.0, 10.0, k)
			var cx := lerpf(box.get_center().x, feet.x, k)
			var cy := box.get_center().y
			var stroke_col: Color = PAL_KHA_HEKA.bright if i % 2 == 0 else PAL_KHA_HEKA.main
			_c.draw_rect(Rect2(cx - w * 0.5, cy - h * 0.5, w, h), INK, false, 3.2)
			_c.draw_rect(Rect2(cx - w * 0.5, cy - h * 0.5, w, h), stroke_col, false, 1.8)
		for i in 8:
			var u := _kh_seg(t, 0.08 + float(i % 3) * 0.045, 0.52)
			if u <= 0.0 or u >= 1.0:
				continue
			var ek := _kh_ease_in(u)
			var px := lerpf(box.position.x + 18.0 + float(i) * 24.0, feet.x, ek)
			var py := lerpf(box.position.y + 12.0 + float(i % 2) * 26.0, feet.y, ek)
			_poly(_pts([[px - 4.0, py], [px + 2.0, py - 2.5], [px + 5.0, py], [px + 2.0, py + 2.5]]), PAL_KHA_HEKA.light, INK, 1.0)
	if t >= 0.02 and t < 0.54:
		var card_r := lerpf(3.0, 13.5, _kh_ease_back(_kh_seg(t, 0.02, HIT_KHA_HEKA))) if t < HIT_KHA_HEKA else 13.5
		_ba_mandala_sphere(feet.x, feet.y, card_r, t * 5.0)
	_kha_heka_burst(feet.x, feet.y, _kh_seg(t, HIT_KHA_HEKA - 0.02, HIT_KHA_HEKA + 0.24), 20.0)


func _draw_kha_heka_flight_and_arrival(feet: Vector2, dest: Vector2, target_is_player: bool, box: Rect2, t: float) -> void:
	_use(Transform2D.IDENTITY)
	var fly_a := 0.52
	if t >= fly_a and t < 1.04:
		var delays: Array[float] = [0.0, 0.06, 0.12]
		for i in delays.size():
			var k := _kh_seg(t, fly_a + delays[i], fly_a + delays[i] + 0.36)
			if k <= 0.0 or k >= 1.0:
				continue
			var ctrl := Vector2(box.get_center().x + 12.0 + float(i) * 22.0, (dest.y + feet.y) * 0.5) if target_is_player \
				else Vector2(feet.x - 95.0 - float(i) * 42.0, maxf(60.0, feet.y - 48.0 + float(i) * 24.0))
			var rad := (9.5 - float(i) * 0.8) if target_is_player else (11.0 - float(i))
			var at := _kh_bez(feet, ctrl, dest, _kh_ease_io(k))
			for j in range(4, 0, -1):
				var kk := k - float(j) * 0.055
				if kk <= 0.0:
					continue
				var ap := _kh_bez(feet, ctrl, dest, _kh_ease_io(kk))
				var aa := 0.55 * (1.0 - float(j) / 5.0)
				var gcol: Color = PAL_KHA_HEKA.bright if j % 2 == 1 else PAL_KHA_HEKA.main
				gcol.a = aa
				_poly(_kh_ngon(ap.x, ap.y, rad * (1.0 - float(j) * 0.14), 8, float(j) * 0.3), gcol, Color(INK, aa), 1.0)
			_ba_mandala_sphere(at.x, at.y, rad, t * 11.0 + float(i))
	if t >= 0.88 and t < 1.36:
		var arr_k := _kh_seg(t, 0.88, 1.26)
		var max_r := 32.0 if target_is_player else 24.0
		_kha_heka_arrival_ring(dest.x, dest.y, arr_k, max_r)
		_kha_heka_burst(dest.x, dest.y, _kh_seg(t, 0.88, 1.14), 24.0 if target_is_player else 20.0)


static func _kh_bez(p0: Vector2, p1: Vector2, p2: Vector2, u: float) -> Vector2:
	var m := 1.0 - u
	return p0 * (m * m) + p1 * (2.0 * m * u) + p2 * (u * u)




# ------------------------------------------------------------------ D-222 Lote 6B: PESEH METUT (Gêmeas Wadjet)
# Referência canônica: docs/vfx_refs/d222/peseh_metut_vfx_canon.html (Opção 2). 100% fluido (D-221) e 2D chapado
# (D-140, zero gradiente, zero ctx.arc/círculo, zero hebraico, #ffd84a só em ZAHAV).

func _pm_unfold(t: float) -> float:
	if t < 0.14:
		return _kh_ease_out(_kh_seg(t, 0.0, 0.14))
	if t > 1.24:
		return 1.0 - _kh_ease_io(_kh_seg(t, 1.24, 1.54))
	return 1.0


func _pm_target_center(target: BattleUnit) -> Vector2:
	return _scale_rect(_unit_rect(target)).get_center()


## Cabeça esguia de naja de perfil. `dir` = +1 entra pela direita olhando para a esquerda; -1 o contrário.
func _pm_cobra_head(hx: float, hy: float, sc: float, dir: float, open_amt: float, a: float) -> void:
	var jaw := clampf(open_amt, 0.04, 1.0) * 0.42
	var pt := func(lx: float, ly: float) -> Vector2:
		return Vector2(hx + lx * dir * sc, hy + ly * sc)
	var px := hx + 12.0 * dir * sc
	var py := hy
	var rot := func(lx: float, ly: float, ang: float) -> Vector2:
		var ca := cos(ang)
		var sa := sin(ang)
		return Vector2(px + (lx * ca - ly * sa) * dir * sc, py + (lx * sa + ly * ca) * sc)
	var ink := Color(INK, a)
	var dark := Color(PAL_PESEH.dark, a)
	var main := Color(PAL_PESEH.main, a)
	var bright := Color(PAL_PESEH.bright, a)
	var light := Color(PAL_PESEH.light, a)
	var accent := Color(PAL_PESEH.accent, a)
	_poly(PackedVector2Array([pt.call(10, -14), pt.call(56, -11), pt.call(64, 0), pt.call(54, 11), pt.call(10, 12)]), dark, ink, 1.8)
	_poly(PackedVector2Array([pt.call(18, -7), pt.call(52, -6), pt.call(54, 5), pt.call(18, 6)]), accent, ink, 1.3)
	_poly(PackedVector2Array([pt.call(14, -3), pt.call(46, -2), pt.call(46, 2), pt.call(14, 2)]), bright, ink, 1.0)
	_poly(PackedVector2Array([Vector2(px, py - 4.0 * sc), rot.call(-38, -3, jaw), rot.call(-34, 3, -jaw), Vector2(px, py + 4.0 * sc)]), Color(INK, a), ink, 1.1)
	_poly(PackedVector2Array([rot.call(4, -12, jaw), rot.call(-40, -9, jaw), rot.call(-44, -2, jaw), rot.call(-6, -2, jaw)]), main, ink, 1.8)
	_poly(PackedVector2Array([rot.call(4, 2, -jaw), rot.call(-36, 2, -jaw), rot.call(-32, 9, -jaw), rot.call(4, 8, -jaw)]), dark, ink, 1.8)
	_poly(PackedVector2Array([rot.call(-37, -2, jaw), rot.call(-30, -2, jaw), rot.call(-34, 13, jaw)]), light, ink, 1.5)
	_poly(PackedVector2Array([rot.call(-31, 2, -jaw), rot.call(-25, 2, -jaw), rot.call(-29, -9, -jaw)]), light, ink, 1.4)
	var ec: Vector2 = rot.call(-14, -7, jaw)
	_poly(PackedVector2Array([Vector2(ec.x - 5.0 * dir * sc, ec.y), Vector2(ec.x, ec.y - 2.8 * sc),
		Vector2(ec.x + 5.0 * dir * sc, ec.y), Vector2(ec.x, ec.y + 2.8 * sc)]), light, ink, 1.2)


## Pinça simétrica: duas najas entram pelos lados, arremetem e fecham sobre (cx, cy) em HIT_PESEH.
func _pm_twin_wadjet(cx: float, cy: float, ally: bool, t: float) -> void:
	if t > 0.84:
		return
	_use(Transform2D.IDENTITY)
	var alpha := _kh_ease_out(_kh_seg(t, 0.0, 0.08)) if t < 0.08 else ((1.0 - _kh_seg(t, 0.68, 0.84)) if t > 0.68 else 1.0)
	var slide_in := _kh_ease_out(_kh_seg(t, 0.28 - 0.28, 0.28)) if t < 0.28 else 1.0
	var lunge := 0.0
	if t >= 0.28 and t < HIT_PESEH:
		lunge = _kh_ease_in(_kh_seg(t, 0.28, HIT_PESEH))
	elif t >= HIT_PESEH:
		lunge = 1.0
	var retract := _kh_ease_io(_kh_seg(t, 0.56, 0.84)) if t >= 0.56 else 0.0
	var start_off := 96.0 if ally else 84.0
	var ready_off := 34.0 if ally else 38.0
	var clamp_off := 18.0 if ally else 22.0
	var offset := (lerpf(start_off, ready_off, slide_in) if t < 0.28 else lerpf(ready_off, clamp_off, lunge)) + retract * 40.0
	var open_amt := 0.95 if t < 0.30 else (lerpf(0.95, 0.05, _kh_ease_in(_kh_seg(t, 0.30, HIT_PESEH))) if t < HIT_PESEH else 0.05)
	var sc := (0.66 if ally else 0.96) * 1.4   # +40% (criador 2026-12-02)
	_pm_cobra_head(cx - offset, cy, sc, -1.0, open_amt, clampf(alpha, 0.0, 1.0))
	_pm_cobra_head(cx + offset, cy, sc, 1.0, open_amt, clampf(alpha, 0.0, 1.0))


func _pm_burst(cx: float, cy: float, k: float, radius: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	_use(Transform2D.IDENTITY)
	var s := _kh_ease_out(k / 0.3) if k < 0.3 else 1.0 - _kh_ease_in((k - 0.3) / 0.7)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 16:
		var a := (float(i) / 16.0) * TAU - PI * 0.5
		var rr := (0.38 if i % 2 == 1 else 1.0) * radius * s
		outer.append(Vector2(cx + cos(a) * rr, cy + sin(a) * rr))
		inner.append(Vector2(cx + cos(a) * rr * 0.54, cy + sin(a) * rr * 0.54))
	_poly(outer, PAL_PESEH.light, INK, 1.5)
	_poly(inner, PAL_PESEH.bright, INK, 1.0)


func _pm_mandala(cx: float, cy: float, r: float, spin: float, a: float = 1.0) -> void:
	if r <= 1.2:
		return
	_use(Transform2D.IDENTITY)
	_poly(_kh_ngon(cx, cy, r, 12, spin * 0.25), Color(PAL_PESEH.main, a), Color(INK, a), maxf(1.3, r * 0.12))
	_poly(_kh_ngon(cx, cy, r * 0.66, 8, -spin * 0.35), Color(PAL_PESEH.bright, a), Color(INK, a), 1.1)
	_poly(_kh_ngon(cx, cy, r * 0.32, 4, spin * 0.5), Color(PAL_PESEH.dark, a), Color(PAL_PESEH.light, a), 1.0)


func _pm_arrival_ring(cx: float, cy: float, k: float, max_r: float) -> void:
	if k <= 0.0 or k >= 1.0:
		return
	_use(Transform2D.IDENTITY)
	var ring := _kh_ngon(cx, cy, 4.0 + max_r * _kh_ease_out(k), 12, k * 0.4)
	var closed := ring.duplicate()
	closed.append(ring[0])
	_line(closed, Color(PAL_PESEH.light, 1.0 - _kh_ease_in(k)), 2.0)


## Três orbes mandala de veneno em arco (do ponto da mordida ao conjurador) + chegada (anel, estrela, losangos +2 VENOM).
func _pm_flight_and_arrival(bite: Vector2, dest: Vector2, ally: bool, box: Rect2, t: float) -> void:
	_use(Transform2D.IDENTITY)
	var fly_a := 0.56
	if t >= fly_a and t < 1.10:
		for i in 3:
			var dly := float(i) * 0.06
			var k := _kh_seg(t, fly_a + dly, fly_a + dly + 0.34)
			if k <= 0.0 or k >= 1.0:
				continue
			var ctrl := Vector2(box.get_center().x + 10.0 + float(i) * 20.0, 232.0 * 1.0) if ally \
				else Vector2(bite.x - 96.0 - float(i) * 38.0, bite.y + 8.0 + float(i) * 18.0)
			var rad := (9.0 - float(i) * 0.7) if ally else (10.0 - float(i))
			var at := _kh_bez(bite, ctrl, dest, _kh_ease_io(k))
			for j in range(4, 0, -1):
				var kk := k - float(j) * 0.055
				if kk <= 0.0:
					continue
				var ap := _kh_bez(bite, ctrl, dest, _kh_ease_io(kk))
				var aa := 0.55 * (1.0 - float(j) / 5.0)
				var gcol: Color = PAL_PESEH.bright if j % 2 == 1 else PAL_PESEH.main
				gcol.a = aa
				_poly(_kh_ngon(ap.x, ap.y, rad * (1.0 - float(j) * 0.14), 8, float(j) * 0.3), gcol, Color(INK, aa), 1.0)
			_pm_mandala(at.x, at.y, rad, t * 11.0 + float(i))
	if t >= PESEH_ABSORB_AT:
		_pm_arrival_ring(dest.x, dest.y, _kh_seg(t, PESEH_ABSORB_AT, PESEH_ABSORB_AT + 0.36), 34.0 if ally else 30.0)
		_pm_burst(dest.x, dest.y, _kh_seg(t, PESEH_ABSORB_AT, PESEH_ABSORB_AT + 0.22), 22.0 if ally else 20.0)
		var vp := _kh_seg(t, PESEH_ABSORB_AT + 0.08, PESEH_ABSORB_AT + 0.50)
		if vp > 0.0 and vp < 1.0:
			var va := sin(vp * PI)
			for vi in 2:
				var ox := (-28.0 if vi == 0 else 28.0) if ally else (-22.0 if vi == 0 else 22.0)
				var vx := dest.x + ox
				var vy := (dest.y - 10.0 - vp * (16.0 + float(vi) * 5.0)) if ally else (dest.y - 6.0 - vp * (12.0 + float(vi) * 4.0))
				var hw := 6.0 if ally else 5.0
				var hh := 8.0 if ally else 7.0
				_poly(PackedVector2Array([Vector2(vx, vy - hh), Vector2(vx + hw, vy), Vector2(vx, vy + hh), Vector2(vx - hw, vy)]),
					Color(PAL_PESEH.bright, va), Color(INK, va), 1.5)


func _draw_peseh_foe_back(e: Dictionary, t: float) -> void:
	var target: BattleUnit = e.unit
	var box := _kha_heka_foe_box(target)
	if box.size == Vector2.ZERO:
		return
	_cartouche(box, _pm_unfold(t), PAL_PESEH, false, 0.02)


func _draw_peseh_foe_front(target: BattleUnit, t: float) -> void:
	var c := _pm_target_center(target) + Vector2(0.0, -4.0)
	_pm_twin_wadjet(c.x, c.y, false, t)
	_pm_burst(c.x, c.y, _kh_seg(t, HIT_PESEH - 0.01, HIT_PESEH + 0.24), 26.0)
	# Flash papiro (hit-stop 0.08 s) sobre a figura.
	if t >= HIT_PESEH and t < HIT_PESEH + 0.08 and hud != null and not hud.silhouettes.is_empty():
		var idx: int = hud.opponents.find(target)
		if idx >= 0:
			var tex: Texture2D = hud.silhouettes[idx % hud.silhouettes.size()]
			_draw_kha_heka_silhouette_echo(tex, _scale_rect(hud.enemy_sprite_rect(idx)), PAPYRUS, false)


func _draw_peseh_card(box: Rect2, t: float) -> void:
	_cartouche(box, _pm_unfold(t), PAL_PESEH, true, 0.02)
	var c := box.get_center()
	_pm_twin_wadjet(c.x, c.y, true, t)
	_pm_burst(c.x, c.y, _kh_seg(t, HIT_PESEH - 0.01, HIT_PESEH + 0.24), 20.0)


func _compose_peseh_metut(ops: Array, e: Dictionary, t: float) -> void:
	var target: BattleUnit = e.unit
	var caster: BattleUnit = e.get("caster")
	var ally := target.is_player
	var box := _card_shake_box(target) if ally else _kha_heka_foe_box(target)
	if box.size == Vector2.ZERO:
		return
	var bite := box.get_center() if ally else (_pm_target_center(target) + Vector2(0.0, -4.0))
	var dest := _kha_heka_dest(caster, ally)
	if caster == target:
		dest = bite + Vector2(0.0, -34.0)
	var log_top: float = hud.BATTLE_LOG_RECT.position.y * DESIGN_SCALE if hud != null else 450.0
	var log_bot: float = hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE if hud != null else 504.0
	var top_strip := Rect2(0.0, 0.0, 544.0 * DESIGN_SCALE, log_top)
	var bot_strip := Rect2(0.0, log_bot, 544.0 * DESIGN_SCALE, 416.0 * DESIGN_SCALE - log_bot)
	if ally:
		# Cartão aliado: tudo estritamente recortado ao cartão (0 px sobre o Battle Log).
		ops.append([box, _draw_peseh_card.bind(box, t)])
	else:
		ops.append([top_strip, _draw_peseh_foe_front.bind(target, t)])
	# Voo + chegada estritamente FORA do Battle Log.
	ops.append([top_strip, _pm_flight_and_arrival.bind(bite, dest, ally, box, t)])
	ops.append([bot_strip, _pm_flight_and_arrival.bind(bite, dest, ally, box, t)])


# ------------------------------------------------------------------ REZAS DO ANPU: Seti, Hema, Talqa Kora (glifos NewGardiner)
# Protótipos aprovados pelo criador em 2026-12-03 (docs/vfx_refs/anpu_prayers/). O desenho vive em AnpuGlyphFX.

func _anpu_gfx() -> AnpuGlyphFX:
	if _anpu_gfx_inst == null:
		_anpu_gfx_inst = AnpuGlyphFX.new(self)
	return _anpu_gfx_inst


static func _anpu_unfold(t: float, dur: float) -> float:
	if t < 0.16:
		return _kh_ease_out(_kh_seg(t, 0.0, 0.16))
	if t > dur - 0.45:
		return 1.0 - _kh_ease_io(_kh_seg(t, dur - 0.45, dur - 0.1))
	return 1.0


## Geometria compartilhada: o conjurador é sempre a origem (cartão aliado ou figura inimiga).
func _anpu_scene(e: Dictionary) -> Dictionary:
	var target: BattleUnit = e.unit
	var caster: BattleUnit = e.get("caster")
	var ally := target.is_player
	var box := _card_shake_box(target) if ally else _kha_heka_foe_box(target)
	if box.size == Vector2.ZERO:
		return {}
	var aim := box.get_center() if ally else (_pm_target_center(target) + Vector2(0.0, -4.0))
	var origin := _kha_heka_dest(caster, ally)
	var caster_is_card := caster != null and caster.is_player
	var mark := origin
	if caster != null and not caster_is_card and _unit_rect(caster).size != Vector2.ZERO:
		var cr := _scale_rect(_unit_rect(caster))
		mark = cr.get_center() + Vector2(cr.size.x * 0.62 + 10.0, -10.0)
	if caster == null or caster == target:
		origin = aim + Vector2(0.0, -120.0)
		mark = origin
	return {"ally": ally, "kc": 0.62 if ally else 1.0, "aim": aim, "origin": origin, "box": box, "mark": mark,
		"caster_is_card": caster_is_card}


func _anpu_foe_back(e: Dictionary, t: float) -> void:
	var box := _kha_heka_foe_box(e.unit)
	if box.size == Vector2.ZERO:
		return
	_zahav_trim = bool(e.get("z", false))
	_cartouche(box, _anpu_unfold(t, float(e.dur)), AnpuGlyphFX.palette(e.skill), false, 0.02)
	_zahav_trim = false


func _draw_anpu_foe_back(e: Dictionary, t: float) -> void:
	_anpu_foe_back(e, t)


func _anpu_draw(e: Dictionary, sc: Dictionary, t: float, layer: String) -> void:
	_anpu_gfx().draw(e, sc, t, layer)
	# Flash papiro (hit-stop) sobre a figura atingida.
	var hit := AnpuGlyphFX.hit_time(e.skill)
	if not bool(sc.ally) and layer == "all" and t >= hit and t < hit + 0.09 and hud != null and not hud.silhouettes.is_empty():
		var idx: int = hud.opponents.find(e.unit)
		if idx >= 0:
			var tex: Texture2D = hud.silhouettes[idx % hud.silhouettes.size()]
			_draw_kha_heka_silhouette_echo(tex, _scale_rect(hud.enemy_sprite_rect(idx)), PAPYRUS, false)


func _anpu_card_layer(e: Dictionary, sc: Dictionary, t: float, unfold: float) -> void:
	_zahav_trim = bool(e.get("z", false))
	_cartouche(sc.box, unfold, AnpuGlyphFX.palette(e.skill), true, 0.02)
	_zahav_trim = false
	_anpu_gfx().draw(e, sc, t, "impact")


func _anpu_marks(e: Dictionary, sc: Dictionary, t: float) -> void:
	_anpu_gfx().draw_marks(e, sc, t)


func _compose_anpu_prayer(ops: Array, e: Dictionary, t: float) -> void:
	var sc := _anpu_scene(e)
	if sc.is_empty():
		return
	var log_top: float = hud.BATTLE_LOG_RECT.position.y * DESIGN_SCALE if hud != null else 450.0
	var log_bot: float = hud.BATTLE_LOG_RECT.end.y * DESIGN_SCALE if hud != null else 504.0
	var top_strip := Rect2(0.0, 0.0, 544.0 * DESIGN_SCALE, log_top)
	var bot_strip := Rect2(0.0, log_bot, 544.0 * DESIGN_SCALE, 416.0 * DESIGN_SCALE - log_bot)
	if bool(sc.ally):
		# Cartão aliado: o impacto fica estritamente recortado ao cartão; carga e voo fora do Battle Log.
		ops.append([sc.box, _anpu_card_layer.bind(e, sc, t, _anpu_unfold(t, float(e.dur)))])
		ops.append([top_strip, _anpu_draw.bind(e, sc, t, "travel")])
		ops.append([bot_strip, _anpu_draw.bind(e, sc, t, "travel")])
	else:
		ops.append([top_strip, _anpu_draw.bind(e, sc, t, "all")])
		ops.append([bot_strip, _anpu_draw.bind(e, sc, t, "all")])
	if (e.skill == &"hema" or e.skill == &"aton_hema") and bool(e.get("point", false)):
		var caster: BattleUnit = e.get("caster")
		if caster != null and caster.is_player:
			ops.append([_card_shake_box(caster), _anpu_marks.bind(e, sc, t)])
		else:
			ops.append([top_strip, _anpu_marks.bind(e, sc, t)])
