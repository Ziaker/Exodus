class_name SurvivalMapDuat
extends RefCounted
## D-204: HETEM SEK fora de combate, aberto pela linha DUAT logo abaixo do Anpu nos status (tecla C).
## Lista de almas → animação sobre a janela do Anpu → escolha do status.

## Mesma escala entre o espaço da animação (544×416) e o do mapa (816×624).
const SCALE := 1.5
## As cores de raridade da recompensa do absorb.
const RARITY_INK := {"COMMON": Color("f7f3ed"), "RARE": Color("7fd4ff"), "EPIC": Color("e7a6ff")}


## O que a animação precisa de um HUD: só as fontes.
class MapHud:
	extends Control
	var ui_font: Font
	var ui_bold: Font
	var players: Array = []
	var opponents: Array = []

	func shake_offset(_unit: Variant) -> Vector2:
		return Vector2.ZERO


var world: Node
## "" fechado | "souls" | "playing" | "reward"
var view := ""
var uid := ""
var index := 0
var options: Array[Dictionary] = []
var _soul := {}
var _reward_rng: RandomNumberGenerator
var _reward_share := 1.0
var _reward_ctx: Dictionary = {}
var _layer: CanvasLayer
var fx: Node2D
var _brush: Node2D


func _init(owner: Node) -> void:
	world = owner


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _brush != null and is_instance_valid(_brush):
		_brush.free()


func active() -> bool:
	return view != ""


func souls() -> Array:
	return SurvivalState.find_member(uid).get("souls", []) as Array


func open(member_uid: String) -> void:
	var m := SurvivalState.find_member(member_uid)
	if m.is_empty():
		return
	if bool(m.get("down", false)):
		world.menu_feedback = "%s is down." % String(m.name)
		return
	if (m.get("souls", []) as Array).is_empty():
		world.menu_feedback = "Anpu holds no soul."
		return
	uid = member_uid
	index = 0
	view = "souls"
	world.menu_feedback = "HETEM SEK — Up/Down: soul   Z: destroy it   X: back"


func close() -> void:
	view = ""
	options.clear()
	if _layer != null and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	fx = null


func move(delta: int) -> void:
	match view:
		"souls": index = posmod(index + delta, maxi(1, souls().size()))
		"reward": index = posmod(index + delta, maxi(1, options.size()))
	world._redraw()


func back() -> void:
	if view == "souls":
		view = ""
		world.menu_feedback = world._menu_hint()
	world._redraw()


func confirm() -> void:
	if view == "souls":
		_play()
	elif view == "reward":
		_take()


## Posição da janela do Anpu no espaço da animação.
func _card() -> Rect2:
	for i in world.party.size():
		# D-205: o principal é sempre a primeira janela.
		if String(world.party[i].id) == uid or (uid == SurvivalState.HERO_UID and i == 0):
			var r: Rect2 = world._status_rect(i)
			return Rect2(r.position / SCALE, r.size / SCALE)
	return Rect2()


func _play() -> void:
	var from := index
	_soul = SurvivalDuat.map_take(uid, from)
	if _soul.is_empty():
		return
	view = "playing"
	_layer = CanvasLayer.new()
	_layer.layer = 62
	var hud := MapHud.new()
	hud.ui_font = world.ui_font
	hud.ui_bold = world.bold_font()
	_layer.add_child(hud)
	fx = DuatFX.new()
	fx.hud = hud
	fx.scale = Vector2(SCALE, SCALE)
	_layer.add_child(fx)
	world.add_child(_layer)
	world._redraw()
	var start: float = fx.play_hetem(null, from, _card())
	await fx.wait_age(start, DuatFX.HETEM_HEAL)
	if not _alive():
		return
	var got := SurvivalDuat.map_heal(uid)
	fx.set_hetem_gain(got.x, got.y)
	world._sync_party_from_state()
	world.menu_feedback = "%s: +%d HP, +%d EN." % [String(SurvivalState.find_member(uid).get("name", "ANPU")), got.x, got.y]
	world._redraw()
	await fx.wait_age(start, DuatFX.HETEM_END)
	if not _alive():
		return
	var m := SurvivalState.find_member(uid)
	var s := SurvivalState.data()
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(int(s.get("seed", 1)) + int(s.get("battles", 0)) * 7919 + String(_soul.name).hash() + souls().size()) % 2147483647
	_reward_rng = rng
	var stats := SurvivalState.member_stats(m)
	var share := float(SurvivalState.member_hp(m)) / float(maxi(1, stats.max_hp))
	var context := {"stratum": int(s.get("stratum", 1)),
		"count": 4 if SurvivalRelics.party_has(s, "absorb_four") else SurvivalAbsorb.OPTION_COUNT,
		"owned": m.get("skills", [])}
	_reward_share = share
	_reward_ctx = context
	options = SurvivalDuat.reward(rng, _soul, share, context)
	index = 0
	view = "reward"
	world.menu_feedback = _reward_hint()
	world._redraw()


func _reward_hint() -> String:
	var hint := "Up/Down: select   Z: choose"
	if int(SurvivalState.data().get("heart_scarab", 0)) > 0:
		hint += "   R: reroll (HEART SCARAB x%d)" % int(SurvivalState.data().get("heart_scarab", 0))
	return hint


## D-241 Heart Scarab fora de combate: um novo sorteio com o mesmo RNG substitui a oferta.
## Consome o scarab só quando a troca acontece; a oferta antiga não pode ser recuperada.
func reroll() -> bool:
	if view != "reward" or _reward_rng == null or _soul.is_empty():
		return false
	var left := int(SurvivalState.data().get("heart_scarab", 0))
	if left <= 0:
		world.menu_feedback = "No HEART SCARAB — the offer is unchanged."
		world._redraw()
		return false
	var fresh := SurvivalDuat.reward(_reward_rng, _soul, _reward_share, _reward_ctx)
	if fresh.is_empty():
		world.menu_feedback = "The new offer is empty — the old one stays."
		world._redraw()
		return false
	if not SurvivalState.consume_item("heart_scarab"):
		world.menu_feedback = "No HEART SCARAB — the offer is unchanged."
		world._redraw()
		return false
	options = fresh
	index = 0
	world.menu_feedback = "HEART SCARAB spent: new offer (%d left)." % (left - 1)
	world._redraw()
	return true


func _alive() -> bool:
	return fx != null and is_instance_valid(fx) and fx.is_inside_tree() and view == "playing"


func _take() -> void:
	var chosen: Dictionary = options[clampi(index, 0, options.size() - 1)]
	var gain_text := SurvivalDuat.map_reward(uid, chosen, _reward_rng)
	world._sync_party_from_state()
	var told := "%s gained %s." % [String(SurvivalState.find_member(uid).get("name", "ANPU")),
		gain_text if not gain_text.is_empty() else String(chosen.label)]
	close()
	if not souls().is_empty():
		view = "souls"
		index = 0
	world.menu_feedback = told
	world._redraw()


## Desenha a lista de almas ou a recompensa dentro do painel do menu.
func draw(b: Rect2) -> void:
	var y := b.position.y + 60.0
	if view == "souls":
		world._text(world.bold_font(), "HETEM SEK — choose a soul", b.position.x + 18, y, 12, world.GOLD_INK)
		y += 30.0
		var list := souls()
		for i in list.size():
			var soul: Dictionary = list[i]
			var selected := i == index
			if selected:
				world._overlay.draw_rect(Rect2(b.position.x + 12, y - 13, b.size.x - 24, 34), Color(1, 1, 1, 0.16))
			world._text(world.bold_font(), ("> " if selected else "  ") + String(soul.name).to_upper(), b.position.x + 18, y + 1, 12, Color.WHITE if selected else world.INK)
			var st: Dictionary = soul.stats
			var second := "PP %d" % int(soul.pp) if bool(soul.prays) else "EN %d" % int(soul.en)
			world._text(world.ui_font, "HP 1/%d  %s  ATK %d  MAK %d  DEF %d  MEF %d  AGI %d" % [int(st.max_hp), second,
				int(st.atk), int(st.mak), int(st.defense), int(st.mef), int(st.agi)], b.position.x + 36, y + 16, 10, world.INK)
			y += 38.0
	elif view == "reward":
		world._text(world.bold_font(), "HETEM SEK  ·  %s — choose 1 of %d" % [String(_soul.name).to_upper(), options.size()], b.position.x + 18, y, 12, world.GOLD_INK)
		y += 34.0
		for i in options.size():
			var option: Dictionary = options[i]
			var selected := i == index
			world._overlay.draw_rect(Rect2(b.position.x + 120, y - 16, b.size.x - 240, 26), Color(1, 1, 1, 0.16 if selected else 0.04))
			world._text(world.bold_font(), ("> " if selected else "  ") + String(option.label), b.position.x + 132, y + 2, 12, Color.WHITE if selected else world.INK)
			world._text(world.ui_font, String(option.rarity), b.end.x - 132, y + 2, 10, RARITY_INK.get(String(option.rarity), Color.WHITE), HORIZONTAL_ALIGNMENT_RIGHT)
			y += 32.0
		# O que a opção selecionada FAZ (sem omissão), quebrado em linhas.
		var owned: Array = SurvivalState.find_member(uid).get("skills", [])
		var detail := SurvivalAbsorb.option_detail(options[clampi(index, 0, options.size() - 1)], owned)
		if detail != "":
			world._overlay.draw_multiline_string(world.ui_font, Vector2(b.position.x + 30, y + 8), detail,
					HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 60, 11, -1, world.INK)
	world._text(world.ui_font, world.menu_feedback, b.get_center().x, b.end.y - 14, 11, world.INK, HORIZONTAL_ALIGNMENT_CENTER)


## As almas guardadas, abaixo da janela do Anpu no mapa.
func draw_spheres(canvas: CanvasItem, count: int, r: Rect2) -> void:
	if count <= 0:
		return
	if _brush == null:
		_brush = DuatFX.new()
	_brush.hud = canvas
	_brush.draw_soul_spheres(canvas, null, Rect2(r.position / SCALE, r.size / SCALE), count, Vector2.ZERO,
		Transform2D.IDENTITY.scaled(Vector2(SCALE, SCALE)))
