extends "res://prototypes/dungeon-crawler/dungeon_proto.gd"
## Overworld do Survival Mode. D-066: a run tem 5 estratos; cada um tem um
## labirinto, 7 demônios e um GUARDIÃO
## no ponto mais fundo. Santuário central com o atendente (cura, loja, relíquias,
## descida) e, D-074, 3 eventos por estrato como figuras SMT no corredor.
## Totalmente isolado da lore e do ProgressStore do jogo principal.

const SURVIVAL_PANEL_RECT := Rect2(362, 540, 444, 77)
const SERVICE_BAR_RECT := Rect2(6, 502, 804, 116)
const GOLD_INK := Color("f5e08e")
const GREEN_INK := Color("81e6a8")
const BLUE_INK := Color("7fd4ff")
const CYAN_INK := Color("6ef0e8")
const PURPLE_INK := Color("d69bff")
const PANEL_RECT := Rect2(108, 56, 600, 400)
const CHEST_HEIGHT := 0.34
const STAIRS_HEIGHT := 0.54
const WAYSTONE_HEIGHT := 0.52

const TITLE_SCENE := "res://scenes/title/Title.tscn"
const NECROPOLE_VISUAL := preload("res://scripts/survival/necropole_visual.gd")

var service_open := false
var service_index := 0
var service_feedback := ""
var service_pending := ""
var relic_open := false
var relic_index := 0
var shop_open := false
var shop_index := 0
var shop_feedback := ""
var event_open := false
var event_index := 0
var event_feedback := ""
var active_event: Dictionary = {}
var relic_choice_open := false
var relic_choice_index := 0
var cleared_open := false
var loot_toast := ""
## Fase 1/2/3: baús, escadas de descida, waystones, mapa completo, pausa e menu em abas.
var stairs_prop: Dictionary = {}
var waystones: Array = []
var chests: Array = []
var prop_sprites: Dictionary = {}
var props_seen: Dictionary = {}
var stairs_open := false
var stairs_index := 0
var stairs_feedback := ""
var waystone_open := false
var waystone_index := 0
var waystone_feedback := ""
var active_waystone: Dictionary = {}
var map_open := false
var map_pan := Vector2i.ZERO
var map_cell_px := 10
var pause_open := false
var pause_index := 0
var pause_controls := false
var menu_tab := 0
var heal_index := 0
var heal_target := -1
var codex_index := 0
var _step_counter := 0
var _pending_advantage := "normal"
var _current_zone_code := ""
## Meta lido do disco uma vez (o HUD redesenha muito; recarrega após finish_run).
var _meta_cache: Dictionary = {}
## Um único overlay para relíquias, loja, escolha do guardião e fim de run.
var _overlay_layer: CanvasLayer
var _overlay: Control
## D-129: sprites 3D dos Floater Eyes voando junto de humanos ou Maziks no corredor (host_id -> Array[Sprite3D]).
const FLOATER_EYE_HEIGHT := 0.24
const FLOATER_EYE_INK := Color("36ce72")
var floater_sprites: Dictionary = {}
## Criador 2026-11-27 ("os NPCs têm que ser visíveis de longe, como os inimigos"): sprite 3D de cada NPC no corredor.
const NPC_HEIGHT := 0.6
var npc_sprites: Dictionary = {}  # id do NPC (String) -> Sprite3D
var _floater_time: float = 0.0


func _init() -> void:
	battle_scene = SurvivalData.BATTLE_SCENE


func _maze_rows() -> Array:
	return SurvivalState.maze_rows()


func _build_world() -> void:
	if SurvivalState.stratum() != 1:
		super._build_world()
		return
	parallax.hide()
	viewport.transparent_bg = false
	var world := Node3D.new()
	viewport.add_child(world)
	_build_camera(world)
	var necropole := NECROPOLE_VISUAL.new()
	world.add_child(necropole)
	necropole.install(pivot, camera)
	_build_enemy_sprites(world)


## D-129: além da silhueta do inimigo principal, cria 1 ou 2 sprites 2D verdes de Floater Eyes
## voando ao lado do humano ou Mazik que eles acompanham.
func _build_enemy_sprites(world: Node3D) -> void:
	super._build_enemy_sprites(world)
	npc_sprites.clear()
	for npc in npcs:
		var tex: Texture2D = load(String(npc.picture))
		if tex == null:
			continue
		var sprite := Sprite3D.new()
		sprite.name = "Npc:%s" % _npc_key(npc)
		sprite.texture = tex
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.centered = true
		sprite.shaded = false
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var fit := NPC_HEIGHT / (float(tex.get_height()) * sprite.pixel_size)
		sprite.scale = Vector3(fit, fit, fit)
		sprite.position = Vector3(float(npc.cell.x), NPC_HEIGHT * 0.5, float(npc.cell.y))
		world.add_child(sprite)
		npc_sprites[_npc_key(npc)] = sprite
	floater_sprites.clear()
	var run_seed := int(SurvivalState.data().get("seed", 1))
	var eye_tex: Texture2D = load(SurvivalData.FLOATER_EYE_PICTURE)
	if eye_tex == null:
		return
	for enemy in enemies.entries:
		var id := String(enemy.id)
		var count := SurvivalData.floater_eye_count(run_seed, id)
		if count <= 0:
			continue
		var list: Array = []
		for i in count:
			var eye := Sprite3D.new()
			eye.name = "FloaterEye:%s:%d" % [id, i]
			eye.texture = eye_tex
			eye.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			eye.centered = true
			eye.shaded = false
			eye.modulate = FLOATER_EYE_INK
			var fit := FLOATER_EYE_HEIGHT / (float(eye_tex.get_height()) * eye.pixel_size)
			eye.scale = Vector3(fit, fit, fit)
			world.add_child(eye)
			list.append(eye)
		floater_sprites[id] = list
	_update_floater_sprites()
	_build_props(world)


func _process(delta: float) -> void:
	super._process(delta)
	_pull_camera_from_rock(delta)
	_update_npc_sprites()
	_floater_time += delta
	_update_floater_sprites()


## Criador 2026-11-27 ("virar pra frente quando perto de uma parede quebra o visual, não é pra não conseguir ver nada"):
## a câmera fica na borda de trás da célula; na Necrópole, quando a célula de TRÁS é parede, a rocha entra nessa borda e,
## ao virar para a frente, a tela enche de rocha (preto). Nesse caso a câmera recua para o centro da célula (suave).
func _pull_camera_from_rock(delta: float) -> void:
	if camera == null or SurvivalState.stratum() != 1:
		return
	var target := 0.0 if is_wall(cell - DIRS[facing]) else 0.5
	camera.position.z = move_toward(camera.position.z, target, delta * 2.5)


## Posiciona cada Floater Eye flutuando ao lado e acima do humano/Mazik acompanhado,
## acompanhando o eixo lateral da câmera para permanecer sempre visível no corredor.
func _npc_key(npc: Dictionary) -> String:
	return String(npc.get("id", "%d_%d" % [npc.cell.x, npc.cell.y]))


## Some o sprite do NPC que já saiu (recrutado) e quando a figura grande dele já está na tela (de frente, 1 tile).
func _update_npc_sprites() -> void:
	var near_key := _npc_key(npc_near()) if (npc_picture.visible and not npc_near().is_empty()) else ""
	for key in npc_sprites.keys():
		var sprite: Sprite3D = npc_sprites[key]
		var alive := false
		for npc in npcs:
			if _npc_key(npc) == key:
				alive = true
		if not alive or not is_instance_valid(sprite):
			if is_instance_valid(sprite):
				sprite.queue_free()
			npc_sprites.erase(key)
			continue
		sprite.visible = key != near_key
	var active_pid := ""
	if stairs_open and not stairs_prop.is_empty():
		active_pid = String(stairs_prop.id)
	elif waystone_open and not active_waystone.is_empty():
		active_pid = String(active_waystone.id)
	for pid in prop_sprites.keys():
		var psp: Sprite3D = prop_sprites[pid]
		if psp != null and is_instance_valid(psp):
			psp.visible = (String(pid) != active_pid)


func _update_floater_sprites() -> void:
	if floater_sprites.is_empty():
		return
	var right := Vector3.RIGHT
	if camera != null and is_instance_valid(camera):
		var cam_x := camera.global_transform.basis.x
		cam_x.y = 0.0
		if cam_x.length_squared() > 0.0001:
			right = cam_x.normalized()
	for id in floater_sprites.keys():
		var host: Sprite3D = enemy_sprites.get(id)
		if host == null or not is_instance_valid(host):
			continue
		var eyes: Array = floater_sprites[id]
		for i in eyes.size():
			var eye: Sprite3D = eyes[i]
			if eye == null or not is_instance_valid(eye):
				continue
			var side := 0.28 if eyes.size() == 1 else (-0.30 if i == 0 else 0.30)
			var hover_y := 0.17 + sin(_floater_time * 3.0 + float(i) * 2.2) * 0.025
			eye.position = host.position + right * side + Vector3(0.0, hover_y, 0.0)


func _can_step(from: Vector2i, to: Vector2i) -> bool:
	return super._can_step(from, to) and SurvivalStrata.edge_is_open(from, to, SurvivalState.stratum())


## Criador 2026-11-27: só se fala com o NPC (e só aparece a figura grande dele) no PRÓPRIO bloco; de frente, a distância
## é vista pelo sprite 3D no corredor, sem o zoom da figura.
func npc_near() -> Dictionary:
	return npc_at(cell)


## Atendente + eventos ainda não resolvidos do estrato.
func _npc_defs() -> Array:
	var out: Array = SurvivalData.NPCS.duplicate(true)
	out[0].cell = SurvivalStrata.entrance(SurvivalState.stratum()) + Vector2i.UP
	var s := SurvivalState.data()
	var done: Array = s.get("events_done", [])
	for ev in SurvivalStrata.layout(int(s.get("seed", 1)), SurvivalState.stratum()).events:
		if done.has(String(ev.id)):
			continue
		var def: Dictionary = SurvivalData.EVENT_DEFS[String(ev.kind)]
		out.append({"id": String(ev.id), "role": "event", "kind": String(ev.kind),
			"cell": ev.cell, "picture": String(def.picture), "name": String(def.name),
			"pages": [String(def.text)]})
	# D-111: recrutáveis do estrato (encontros e, às vezes, o Yoch).
	out.append_array(_recruit_npcs())
	return out


func _enemy_defs() -> Array:
	var s := SurvivalState.data()
	var defeated: Array = s.get("defeated", [])
	var cleared: Array = s.get("cleared_instances", [])
	var out: Array = []
	for e in SurvivalData.stratum_enemy_defs(int(s.get("seed", 1)), SurvivalState.stratum()):
		var eid := String(e.id)
		if cleared.has(eid) or (cleared.is_empty() and defeated.has(eid)):
			continue
		out.append(e)
	return out


const NECROPOLE_SHORT_ZONES := {
	"I": "PORTICO",
	"II": "AVENUE",
	"III": "CLOISTER",
	"IV": "OSSUARY",
	"V": "SEPULCHRE",
}


func _location_title() -> String:
	var stratum := SurvivalState.stratum()
	# Criador 2026-11-27: todo texto do Survival em inglês (era "NECRÓPOLE SATURNINA").
	if stratum == 1:
		var z := SurvivalProps.necropole_zone_of(cell)
		var short_z := String(NECROPOLE_SHORT_ZONES.get(String(z.code), String(z.code)))
		return "SATURNINE NECROPOLIS · %s" % short_z
	return "%s — STRATUM %d/%d" % [SurvivalData.LOCATION_NAME, stratum, SurvivalStrata.COUNT]


func _default_facing() -> int:
	return 0 # Norte: começa olhando de frente para o Curandeiro/Vendedor.


func meta() -> Dictionary:
	if _meta_cache.is_empty():
		_meta_cache = SurvivalMeta.data()
	return _meta_cache


## Criador 2026-11-27 ("use cores para certas ações"): palavras de mecânica coloridas nas falas do curandeiro.
## Lugares e chefe em dourado, descanso/cura em verde, ações de menu em azul (as mesmas cores do HUD do Survival).
const KEYWORD_COLORS := {
	"WARDEN": GOLD_INK, "STRATA": GOLD_INK, "STRATUM": GOLD_INK,
	"SANCTUARY": GREEN_INK, "HEAL": GREEN_INK, "CONTINUE": GREEN_INK, "REST": GREEN_INK,
	"ABSORB": BLUE_INK, "ACT": BLUE_INK, "SHOP": BLUE_INK, "RELICS": BLUE_INK, "HIRE": BLUE_INK,
	"RESERVE": BLUE_INK, "DESCEND": BLUE_INK,
}
const INTRO_SCENE := "res://scenes/survival/SurvivalIntro.tscn"


func _ready() -> void:
	super._ready()
	dialogue.highlights = KEYWORD_COLORS
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 60
	_overlay = Control.new()
	_overlay.name = "SurvivalOverlay"
	_overlay.size = SCREEN
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_overlay_layer.add_child(_overlay)
	add_child(_overlay_layer)
	# Vindo da cutscene de entrada: o Fallen acorda piscando por cima do mapa real.
	if Engine.has_meta("exodus_survival_wake_blink"):
		Engine.remove_meta("exodus_survival_wake_blink")
		var blink_layer := CanvasLayer.new()
		blink_layer.layer = 100
		blink_layer.name = "WakeBlink"
		blink_layer.add_child(preload("res://scripts/survival/survival_wake_blink.gd").new())
		add_child(blink_layer)
	var s := SurvivalState.data()
	if not String(s.get("last_loot", "")).is_empty():
		loot_toast = "RELIC FOUND: %s — equip it at RELICS" % SurvivalRelics.name_of(String(s.last_loot))
		SurvivalState.patch({"last_loot": ""})
	if not (s.get("pending_relic_choice", []) as Array).is_empty():
		relic_choice_open = true
		relic_choice_index = 0
	# D-111: uma luta-teste nunca termina no mapa. Se o save ainda tem uma (o jogo fechou no meio
	# dela), ela é desfeita como derrota: tudo volta ao snapshot e o candidato continua no mapa.
	var stale: Dictionary = s.get("duel", {})
	if not stale.is_empty():
		var snap: Dictionary = stale.get("snapshot", {})
		SurvivalState.patch({"duel": {},
			"fallen_hp": int(snap.get("fallen_hp", s.get("fallen_hp", 1))),
			"fallen_en": int(snap.get("fallen_en", s.get("fallen_en", 0))),
			"party": (snap.get("party", s.get("party", [])) as Array).duplicate(true),
			"continues": int(snap.get("continues", s.get("continues", 0)))})
		_sync_party_from_state()
		s = SurvivalState.data()
	# D-111: aviso do Yoch no começo do estrato em que ele está, e crescimento dos aliados.
	var st := SurvivalState.stratum()
	if SurvivalAllies.yoch_in_stratum(int(s.get("seed", 1)), st) and not bool(s.get("yoch_joined", false)) \
			and int(s.get("yoch_notice", 0)) != st:
		show_notice(SurvivalAllies.YOCH_NOTICE)
		SurvivalState.patch({"yoch_notice": st})
	_show_growth()
	_check_cleared()
	_redraw()


func _redraw() -> void:
	if _overlay != null:
		_overlay.queue_redraw()
	if hud != null:
		hud.queue_redraw()
	if automap != null:
		automap.queue_redraw()


func _map_cell(c: Vector2i) -> void:
	super._map_cell(c)
	_update_props_seen()
	if SurvivalState.stratum() == 1:
		var z := SurvivalProps.necropole_zone_of(c)
		var zcode := String(z.code)
		if _current_zone_code.is_empty():
			_current_zone_code = zcode
		elif zcode != _current_zone_code:
			_current_zone_code = zcode
			show_notice("ZONE %s · %s" % [zcode, String(z.name)])
	_check_cleared()


func _is_modal_open() -> bool:
	return super._is_modal_open() or service_open or relic_open or cleared_open \
			or shop_open or event_open or relic_choice_open or hire_open or reserve_open or menu_open \
			or stairs_open or waystone_open or map_open or pause_open


func _build_party() -> void:
	var s := SurvivalState.data()
	var fallen := BattleUnit.new(&"fallen", "FALLEN", SurvivalState.fallen_stats(), true, true)
	fallen.current_hp = clampi(int(s.get("fallen_hp", fallen.stats.max_hp)), 1, fallen.stats.max_hp)
	fallen.current_en = clampi(int(s.get("fallen_en", fallen.stats.max_en)), 0, fallen.stats.max_en)
	party = [fallen]
	for member: Dictionary in SurvivalState.party():
		var stats := SurvivalState.member_stats(member)
		var ally := BattleUnit.new(StringName(member.uid), String(member.name), stats, true)
		ally.current_hp = SurvivalState.member_hp(member)
		if SurvivalAllies.prays(member):
			ally.start_praying(int(member.get("pp", 0)))
		else:
			ally.current_en = clampi(int(member.get("en", stats.max_en)), 0, stats.max_en)
		party.append(ally)


func _status_rect(i: int) -> Rect2:
	if party.size() <= STATUS_RECTS.size():
		return super._status_rect(i)
	var first: Rect2 = STATUS_RECTS[0]
	var last: Rect2 = STATUS_RECTS[1]
	var gap := last.position.x - first.end.x
	var width := floorf((last.end.x - first.position.x - 2.0 * gap) / 3.0)
	return Rect2(first.position.x + i * (width + gap), first.position.y, width, first.size.y)


func _sync_party_from_state() -> void:
	_build_party()
	_redraw()


# ------------------------------------------------------------ santuário (barra)

## D-066/D-068/D-075: a barra muda com o estado (preço da cura, descida, OMEN).
func service_options() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var price := SurvivalState.heal_price()
	var out: Array[Dictionary] = [
		{"id": "heal", "label": "HEAL FREE" if price == 0 else "HEAL %dM" % price},
		{"id": "shop", "label": "SHOP"},
		{"id": "relics", "label": "RELICS"},
		{"id": "hire", "label": "HIRE"},
		{"id": "reserve", "label": "RESERVE"},
	]
	if SurvivalState.warden_down() and SurvivalState.stratum() < SurvivalStrata.COUNT:
		out.append({"id": "descend", "label": "DESCEND"})
	if int(s.get("battles", 0)) == 0 and SurvivalState.stratum() == 1 \
			and int(meta().omen_unlocked) > 0:
		out.append({"id": "omen", "label": "OMEN %d" % SurvivalState.omen()})
	out.append_array([
		{"id": "new_run", "label": "NEW RUN"},
		{"id": "daily", "label": "DAILY"},
		{"id": "title", "label": "TITLE"},
		{"id": "leave", "label": "LEAVE"},
	])
	return out


func service_index_of(id: String) -> int:
	var opts := service_options()
	for i in opts.size():
		if String(opts[i].id) == id:
			return i
	return -1


func talk() -> bool:
	if busy or _is_modal_open():
		return false
	var npc := npc_near()
	if npc.is_empty():
		var prop := prop_near()
		if not prop.is_empty():
			return _interact_prop(prop)
		return false
	var role := String(npc.get("role", ""))
	if role == "sanctuary" and not bool(meta().get("keeper_intro", false)):
		# 1ª conversa (no perfil): o curandeiro ensina o modo; a barra abre quando a fala acaba.
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		keeper_intro_active = true
		var pages: Array[String] = []
		pages.assign(KEEPER_INTRO)
		dialogue.open(String(npc.name), pages)
		_redraw()
		return true
	if role == "sanctuary":
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		service_open = true
		service_index = 0
		service_pending = ""
		service_feedback = "%s. SHOP sells items and relics.  Left/Right: select  Z: confirm  X: leave" % (
				"HEAL is free once per stratum" if SurvivalState.heal_price() == 0 else "HEAL costs Macca now")
		_redraw()
		return true
	if role in ["recruit", "yoch"]:
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		active_event = npc
		event_open = true
		event_index = 0
		event_feedback = recruit_text(npc)
		_redraw()
		return true
	if role == "event":
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		active_event = npc
		event_open = true
		event_index = 0
		event_feedback = String((npc.pages as Array)[0])
		_redraw()
		return true
	return super.talk()


## Criador 2026-11-26: na 1ª vez que fala com o curandeiro, ele apresenta as mecânicas do
## modo de forma didática (texto em inglês, como todo o Survival). Texto PLACEHOLDER: o
## criador revisa. Cada página cabe nas 2 linhas da caixa.
const KEEPER_INTRO := [
	"Welcome, Fallen. This is the SANCTUARY: no demon can enter it. Rest here whenever you need.",
	"Below lie 5 STRATA. In each one a WARDEN waits in the deepest cell, framed in gold on your map.",
	"Demons hunt you. Within 6 steps, each step you take they take one too. Touch one and the battle begins.",
	"In battle, ABSORB costs 2 ACT. If it works, pick 1 of 3 offers: stronger stats or a new skill.",
	"If you fall, you may CONTINUE 3 times per run, with HP and EN restored. With none left, the run ends.",
	"Talk to me for help. HEAL is free once per stratum. SHOP sells items and relics.",
	"RELICS: equip what you find, 1 per ally. HIRE buys allies; RESERVE swaps who fights with you.",
	"Defeat the WARDEN and DESCEND opens. Clear all 5 strata to finish the run. Left/Right: choose  Z: confirm  X: leave.",
]
var keeper_intro_active := false


## Fecha o tutorial: grava no perfil e abre a barra do santuário normalmente.
func _on_dialogue_toggled() -> void:
	if dialogue.is_open or not keeper_intro_active:
		super._on_dialogue_toggled()
		return
	keeper_intro_active = false
	var m := SurvivalMeta.data()
	m["keeper_intro"] = true
	SurvivalMeta.save(m)
	_meta_cache = {}
	var npc := talking_npc
	super._on_dialogue_toggled()
	if not npc.is_empty() and npc_near() == npc:
		talk()


var _trimmed_pictures := {}


## As figuras dos eventos (D-074) não têm todas 185 px como as do VX: a do Jack Frost
## mercador tem 216 px com espaço vazio embaixo e flutuava. Aqui a figura é recortada
## na parte opaca e os pés ficam na mesma linha de chão de uma figura de 185 px.
func _show_picture(npc: Dictionary) -> void:
	var role := String(npc.get("role", ""))
	if role in ["recruit", "yoch"]:
		# D-111: o candidato aparece de frente como os eventos (figura recortada, pés no chão);
		# o Yoch é a arte do Masakado completamente amarela.
		var tex: Texture2D = cutout(String(npc.picture), SurvivalAllies.YOCH_INK if role == "yoch" else Color(0, 0, 0, 0))
		var sz := tex.get_size() * NPC_PICTURE_SCALE
		var floor_line := NPC_PICTURE_CENTER.y + 185.0 * NPC_PICTURE_SCALE * 0.5
		npc_picture.texture = tex
		npc_picture.size = sz
		npc_picture.position = Vector2(NPC_PICTURE_CENTER.x - sz.x * 0.5, floor_line - sz.y).floor()
		npc_picture.visible = true
		return
	if role != "event":
		super._show_picture(npc)
		return
	var path := String(npc.picture)
	if not _trimmed_pictures.has(path):
		var src: Texture2D = load(path)
		var atlas := AtlasTexture.new()
		atlas.atlas = src
		atlas.region = Rect2(src.get_image().get_used_rect())
		_trimmed_pictures[path] = atlas
	var tex: Texture2D = _trimmed_pictures[path]
	var sz := tex.get_size() * NPC_PICTURE_SCALE
	var floor_y := NPC_PICTURE_CENTER.y + 185.0 * NPC_PICTURE_SCALE * 0.5
	npc_picture.texture = tex
	npc_picture.size = sz
	npc_picture.position = Vector2(NPC_PICTURE_CENTER.x - sz.x * 0.5, floor_y - sz.y).floor()
	npc_picture.visible = true


func close_service() -> void:
	if not service_open:
		return
	service_open = false
	service_pending = ""
	talking_npc = {}
	_up_needs_release = true
	refresh_front_picture()
	_redraw()


func move_service_cursor(delta: int) -> void:
	if not service_open:
		return
	service_pending = ""
	service_index = posmod(service_index + delta, service_options().size())
	_redraw()


func confirm_service_option() -> String:
	if not service_open:
		return ""
	var opts := service_options()
	service_index = clampi(service_index, 0, opts.size() - 1)
	var opt_id := String(opts[service_index].id)
	if opt_id in ["new_run", "daily", "descend"] and service_pending != opt_id:
		service_pending = opt_id
		match opt_id:
			"new_run": service_feedback = "RESET THE RUN? Press Z again to confirm. X cancels."
			"daily": service_feedback = "DAILY SEED? Restarts with today's layout. Z again confirms, X cancels."
			"descend": service_feedback = "DESCEND TO STRATUM %d? Demons left here stay behind. Z again confirms." % (SurvivalState.stratum() + 1)
		_redraw()
		return opt_id
	service_pending = ""
	match opt_id:
		"heal":
			var price := SurvivalState.heal_price()
			if SurvivalState.sanctuary_heal():
				_sync_party_from_state()
				service_feedback = "Party HP and EN fully restored%s!" % ("" if price == 0 else " (-%dM)" % price)
			else:
				service_feedback = "NOT ENOUGH MACCA (heal costs %dM)." % price
		"shop":
			open_shop()
		"relics":
			_open_relics()
		"hire":
			open_hire()
		"reserve":
			open_reserve()
		"descend":
			close_service()
			if SurvivalState.descend():
				_reload_world()
		"omen":
			var top := int(meta().omen_unlocked)
			var next := posmod(SurvivalState.omen() + 1, top + 1)
			set_omen(next)
			service_feedback = String(SurvivalMeta.OMEN_INFO[next])
		"daily":
			close_service()
			_start_run(SurvivalData.daily_seed())
		"new_run":
			close_service()
			_start_run(-1)
		"title":
			close_service()
			_go_title()
		"leave":
			close_service()
	_redraw()
	return opt_id


## D-075: OMEN só muda antes da primeira luta; OMEN 4 tira um continue.
func set_omen(level: int) -> void:
	var lv := clampi(level, 0, int(meta().omen_unlocked))
	SurvivalState.patch({"omen": lv})
	SurvivalState.patch({"continues": SurvivalState.max_continues()})


func _start_run(seed: int) -> void:
	SurvivalState.reset()
	if seed >= 0:
		SurvivalState.patch({"seed": seed, "relics": [SurvivalRelics.starting_relic(seed)]})
	# Run nova (NEW RUN ou diária) abre a cutscene de entrada, como a run nova pelo título.
	get_tree().change_scene_to_file(INTRO_SCENE)


func _go_title() -> void:
	var fader := get_tree().root.get_node_or_null("SceneFader")
	if fader != null:
		fader.fade_to(TITLE_SCENE)
	else:
		get_tree().change_scene_to_file(TITLE_SCENE)


# ------------------------------------------------------------ D-072: loja

func shop_rows() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var rows: Array[Dictionary] = []
	for id in SurvivalData.shop_stock(int(s.get("seed", 1)), SurvivalState.stratum()):
		var item := SurvivalData.shop_item(id)
		rows.append({"kind": "item", "id": id, "price": SurvivalState.item_price(id),
			"label": String(item.name), "info": String(item.info), "owned": int(s.get(id, 0))})
	var relic := shop_relic()
	if not relic.is_empty() and not bool(s.get("shop_relic_sold", false)):
		rows.append({"kind": "relic", "id": relic, "price": relic_price(),
			"label": SurvivalRelics.name_of(relic), "info": String(SurvivalRelics.relic(relic).info), "owned": 0})
	return rows


## Relíquia à venda no estrato (semente + estrato; evita repetir relíquias já obtidas).
func shop_relic() -> String:
	var s := SurvivalState.data()
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(int(s.get("seed", 1))) + SurvivalState.stratum() * 48_271) % 2147483647
	var pick := SurvivalRelics.roll(rng, s.get("relics", []), meta().get("unlocked", []), 1)
	if pick.is_empty():
		return ""
	return pick[0]


func relic_price() -> int:
	return SurvivalData.price(SurvivalData.RELIC_BASE_PRICE, SurvivalState.stratum(), SurvivalState.data())


func open_shop() -> void:
	close_service()
	shop_open = true
	shop_index = 0
	shop_feedback = "Up/Down: select   Z: buy   X: back"
	_redraw()


func close_shop() -> void:
	shop_open = false
	_redraw()


func move_shop_cursor(delta: int) -> void:
	if shop_open:
		shop_index = posmod(shop_index + delta, maxi(1, shop_rows().size()))
		_redraw()


func confirm_shop() -> bool:
	if not shop_open:
		return false
	var rows := shop_rows()
	if rows.is_empty():
		return false
	var row: Dictionary = rows[clampi(shop_index, 0, rows.size() - 1)]
	var ok := false
	if String(row.kind) == "item":
		ok = SurvivalState.buy_item(String(row.id))
		shop_feedback = ("Bought %s. Bag: x%d" % [String(row.label), int(SurvivalState.data().get(String(row.id), 0))]) \
				if ok else "NOT ENOUGH MACCA (need %dM)." % int(row.price)
	else:
		var s := SurvivalState.data()
		if int(s.get("macca", 0)) >= int(row.price):
			SurvivalState.patch({"macca": int(s.macca) - int(row.price), "shop_relic_sold": true})
			SurvivalState.grant_relic(String(row.id))
			ok = true
			shop_feedback = "Bought %s. Equip it at RELICS." % String(row.label)
			shop_index = 0
		else:
			shop_feedback = "NOT ENOUGH MACCA (need %dM)." % int(row.price)
	_redraw()
	return ok


# ------------------------------------------------------------ D-074: eventos

func event_options() -> Array[Dictionary]:
	if active_event.is_empty():
		return []
	if String(active_event.get("role", "")) in ["recruit", "yoch"]:
		return recruit_options(active_event)
	var max_hp := SurvivalState.fallen_max_hp()
	match String(active_event.kind):
		"altar":
			return [{"id": "offer", "label": "OFFER BLOOD: -%d HP → RELIC" % _altar_cost()}, {"id": "leave", "label": "LEAVE"}]
		"spirit":
			return [{"id": "rest", "label": "REST: party +50% HP"},
				{"id": "commune", "label": "COMMUNE: -15 HP, +2 STAT"}, {"id": "leave", "label": "LEAVE"}]
		"oracle":
			return [{"id": "secret", "label": "SECRET %dM → NEW SKILL" % _oracle_price()},
				{"id": "gamble", "label": "GAMBLE: +3 STAT or -30 HP"}, {"id": "leave", "label": "LEAVE"}]
		"merchant":
			return [{"id": "buy", "label": "BUY %s %dM" % [SurvivalRelics.name_of(_merchant_relic()), _merchant_price()]},
				{"id": "leave", "label": "LEAVE"}]
	var _unused := max_hp
	return [{"id": "leave", "label": "LEAVE"}]


func _event_rng(salt: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(int(SurvivalState.data().get("seed", 1))) + absi(String(active_event.get("id", "")).hash()) + salt) % 2147483647
	return rng


func _altar_cost() -> int:
	return int(ceil(float(SurvivalState.fallen_max_hp()) * 0.25))


func _oracle_price() -> int:
	return SurvivalData.price(40, SurvivalState.stratum(), SurvivalState.data())


func _merchant_relic() -> String:
	var pick := SurvivalRelics.roll(_event_rng(7), SurvivalState.data().get("relics", []),
			meta().get("unlocked", []), 1)
	return "" if pick.is_empty() else pick[0]


func _merchant_price() -> int:
	return int(round(float(relic_price()) * 0.8))


func move_event_cursor(delta: int) -> void:
	if event_open:
		event_index = posmod(event_index + delta, maxi(1, event_options().size()))
		_redraw()


func close_event() -> void:
	event_open = false
	active_event = {}
	talking_npc = {}
	_up_needs_release = true
	refresh_front_picture()
	_redraw()


## Resolve a escolha. Retorna o id; um evento usado some do mapa (LEAVE mantém).
func confirm_event() -> String:
	if not event_open:
		return ""
	var opts := event_options()
	var opt: Dictionary = opts[clampi(event_index, 0, opts.size() - 1)]
	var id := String(opt.id)
	var s := SurvivalState.data()
	var done := false
	if String(active_event.get("role", "")) in ["recruit", "yoch"]:
		if id == "leave":
			close_event()
			return id
		if _confirm_recruit(id):
			var gone := String(active_event.id)
			for npc in npcs.duplicate():
				if String(npc.id) == gone:
					npcs.erase(npc)
			loot_toast = event_feedback
			event_open = false
			active_event = {}
			talking_npc = {}
			_up_needs_release = true
			refresh_front_picture()
			_sync_party_from_state()
		_redraw()
		return id
	match id:
		"leave":
			close_event()
			return id
		"offer":
			var cost := _altar_cost()
			if int(s.fallen_hp) <= cost:
				event_feedback = "Too weak: the altar would kill you (need more than %d HP)." % cost
			else:
				var drop := SurvivalRelics.roll(_event_rng(1), s.get("relics", []), meta().get("unlocked", []), 1)
				SurvivalState.patch({"fallen_hp": int(s.fallen_hp) - cost})
				if not drop.is_empty():
					SurvivalState.grant_relic(drop[0])
					event_feedback = "The altar drinks. RELIC: %s." % SurvivalRelics.name_of(drop[0])
				else:
					SurvivalState.patch({"macca": int(s.macca) + 100})
					event_feedback = "No relic left to give: +100M instead."
				done = true
		"rest":
			var members := SurvivalState.party().duplicate(true)
			for member: Dictionary in members:
				if bool(member.get("down", false)):
					continue
				var top := SurvivalState.member_max_hp(member)
				member.hp = mini(top, SurvivalState.member_hp(member) + top / 2)
			SurvivalState.patch({
				"fallen_hp": mini(SurvivalState.fallen_max_hp(), int(s.fallen_hp) + SurvivalState.fallen_max_hp() / 2),
				"party": members})
			event_feedback = "The spirit's rest mends the party."
			done = true
		"commune":
			var stat := String(SurvivalAbsorb.STAT_KEYS[_event_rng(2).randi_range(0, SurvivalAbsorb.STAT_KEYS.size() - 1)])
			var gains: Dictionary = (s.gains as Dictionary).duplicate()
			gains[stat] = int(gains.get(stat, 0)) + 2
			SurvivalState.patch({"gains": gains, "fallen_hp": maxi(1, int(s.fallen_hp) - 15)})
			event_feedback = "Cold communion: -15 HP, +2 %s." % String(SurvivalAbsorb.LABELS[StringName(stat)])
			done = true
		"secret":
			var price := _oracle_price()
			var owned: Array[StringName] = []
			for sk in s.get("skills", []):
				owned.append(StringName(sk))
			var pool := SurvivalAbsorb.available_skills({}, owned)
			if int(s.macca) < price:
				event_feedback = "NOT ENOUGH MACCA (need %dM)." % price
			elif pool.is_empty():
				event_feedback = "You already know every secret."
			else:
				var skill: StringName = pool[_event_rng(3).randi_range(0, pool.size() - 1)]
				SurvivalState.patch({"macca": int(s.macca) - price})
				SurvivalState.learn_skill(skill)
				event_feedback = "Learned %s." % SkillBook.display_name(skill)
				done = true
		"gamble":
			var rng := _event_rng(4)
			if rng.randf() < 0.5:
				var stat := String(SurvivalAbsorb.STAT_KEYS[rng.randi_range(0, SurvivalAbsorb.STAT_KEYS.size() - 1)])
				var gains: Dictionary = (s.gains as Dictionary).duplicate()
				gains[stat] = int(gains.get(stat, 0)) + 3
				SurvivalState.patch({"gains": gains})
				event_feedback = "Fortune smiles: +3 %s." % String(SurvivalAbsorb.LABELS[StringName(stat)])
			else:
				SurvivalState.patch({"fallen_hp": maxi(1, int(s.fallen_hp) - 30)})
				event_feedback = "Fortune bites: -30 HP."
			done = true
		"buy":
			var relic := _merchant_relic()
			var price := _merchant_price()
			if relic.is_empty():
				event_feedback = "Hee-ho... nothing left to sell."
				done = true
			elif int(s.macca) < price:
				event_feedback = "NOT ENOUGH MACCA (need %dM)." % price
			else:
				SurvivalState.patch({"macca": int(s.macca) - price})
				SurvivalState.grant_relic(relic)
				event_feedback = "Bought %s. Hee-ho!" % SurvivalRelics.name_of(relic)
				done = true
	if done:
		var list: Array = SurvivalState.data().get("events_done", [])
		if not list.has(String(active_event.id)):
			list.append(String(active_event.id))
		SurvivalState.patch({"events_done": list})
		for npc in npcs.duplicate():
			if String(npc.id) == String(active_event.id):
				npcs.erase(npc)
		event_open = false
		active_event = {}
		talking_npc = {}
		_up_needs_release = true
		refresh_front_picture()
		loot_toast = event_feedback
		_sync_party_from_state()
	_redraw()
	return id


# ------------------------------------------------------------ relíquias

func _owned_relics() -> Array[String]:
	var out: Array[String] = []
	for id in SurvivalState.data().get("relics", []):
		out.append(String(id))
	return out


func _open_relics() -> void:
	close_service()
	relic_open = true
	relic_index = 0
	_redraw()


func _close_relics() -> void:
	relic_open = false
	_redraw()


func _equip_relic(who: String = "") -> void:
	var owned := _owned_relics()
	if owned.is_empty():
		return
	var id := owned[clampi(relic_index, 0, owned.size() - 1)]
	if who.is_empty():
		var wearers := relic_wearers()
		who = String(wearers[clampi(relic_wearer, 0, wearers.size() - 1)].who)
	SurvivalState.toggle_relic(who, id)
	_sync_party_from_state()


## D-070: escolha de 1 entre 3 relíquias do guardião (abre ao voltar ao mapa).
func move_relic_choice(delta: int) -> void:
	var offer: Array = SurvivalState.data().get("pending_relic_choice", [])
	if relic_choice_open and not offer.is_empty():
		relic_choice_index = posmod(relic_choice_index + delta, offer.size())
		_redraw()


func confirm_relic_choice() -> String:
	var offer: Array = SurvivalState.data().get("pending_relic_choice", [])
	if not relic_choice_open:
		return ""
	var picked := ""
	if not offer.is_empty():
		picked = String(offer[clampi(relic_choice_index, 0, offer.size() - 1)])
		SurvivalState.grant_relic(picked)
		loot_toast = "RELIC TAKEN: %s — equip it at RELICS" % SurvivalRelics.name_of(picked)
	SurvivalState.patch({"pending_relic_choice": []})
	relic_choice_open = false
	_check_cleared()
	_redraw()
	return picked


# ------------------------------------------------------------ overlays

func bold_font() -> Font:
	return ui_bold if ui_bold != null else ui_font


func ui_font_regular() -> Font:
	return ui_font


func _text(font: Font, text: String, x: float, y: float, px: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var dx := x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		dx = x - w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		dx = x - w
	_overlay.draw_string(font, Vector2(dx, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _panel(bounds: Rect2, border: Color) -> void:
	_overlay.draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(0.02, 0.01, 0.03, 0.86))
	_overlay.draw_rect(bounds, Color(0.06, 0.03, 0.05, 0.98))
	_overlay.draw_rect(bounds, border, false, 1.5)


func _draw_overlay() -> void:
	if _overlay == null:
		return
	if cleared_open:
		_draw_cleared()
	elif pause_open:
		_draw_pause()
	elif map_open:
		_draw_full_map()
	elif relic_choice_open:
		_draw_relic_choice()
	elif relic_open:
		_draw_relics()
	elif shop_open:
		_draw_shop()
	elif hire_open:
		_draw_hire()
	elif reserve_open:
		_draw_reserve()
	elif menu_open:
		_draw_menu()


func _ally_line(label: String, list: Array, cap: int = SurvivalRelics.MAX_PER_UNIT) -> String:
	var names: Array[String] = []
	for id in list:
		names.append(SurvivalRelics.name_of(String(id)))
	return "%s %d/%d: %s" % [label, list.size(), cap, ", ".join(names) if not names.is_empty() else "-"]


func _covenant_line(list: Array) -> String:
	var parts: Array[String] = []
	for c in SurvivalRelics.covenants(list):
		parts.append("%s (%s)" % [String(c.name), String(c.info)])
	return "COVENANT: " + ", ".join(parts) if not parts.is_empty() else ""


func _draw_relics() -> void:
	var b := PANEL_RECT
	_panel(b, GOLD_INK)
	_text(bold_font(), "ANCIENT RELICS", b.get_center().x, b.position.y + 22, 15, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	# D-111: o portador escolhido (Left/Right) e os relíquias dele; 1 por unidade, humanos 2.
	var wearers := relic_wearers()
	relic_wearer = clampi(relic_wearer, 0, wearers.size() - 1)
	var w: Dictionary = wearers[relic_wearer]
	_text(bold_font(), "< %s >  (%d/%d)" % [String(w.name), relic_wearer + 1, wearers.size()],
			b.get_center().x, b.position.y + 46, 12, GREEN_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), _ally_line(String(w.name), w.relics, int(w.cap)), b.position.x + 14, b.position.y + 68, 11, GREEN_INK)
	_text(ui_font, _covenant_line(w.relics), b.position.x + 24, b.position.y + 84, 10, GOLD_INK)
	_overlay.draw_line(Vector2(b.position.x + 10, b.position.y + 96), Vector2(b.end.x - 10, b.position.y + 96), Color(1, 1, 1, 0.25))
	var owned := _owned_relics()
	var rows := 12
	var first := clampi(relic_index - rows / 2, 0, maxi(0, owned.size() - rows))
	for i in range(first, mini(owned.size(), first + rows)):
		var row_y := b.position.y + 108 + (i - first) * 19
		var selected := i == relic_index
		var id := owned[i]
		if selected:
			_overlay.draw_rect(Rect2(b.position.x + 10, row_y - 2, b.size.x - 20, 18), Color(1, 1, 1, 0.16))
		var who := ""
		for other in wearers:
			if (other.relics as Array).has(id):
				who = String(other.name)
		var ink := Color.WHITE if selected else INK
		_text(ui_font, ("> " if selected else "  ") + SurvivalRelics.name_of(id), b.position.x + 16, row_y + 11, 11, ink)
		_text(ui_font, String(SurvivalRelics.relic(id).info), b.position.x + 220, row_y + 11, 10,
				GOLD_INK if SurvivalRelics.relic(id).has("perk") else ink)
		_text(bold_font(), who, b.end.x - 16, row_y + 11, 10, GREEN_INK if who == String(w.name) else BLUE_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	if owned.size() > rows:
		_text(ui_font, "%d/%d" % [relic_index + 1, owned.size()], b.end.x - 16, b.end.y - 34, 10, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(bold_font(), "Up/Down: relic   Left/Right: who   Z: equip / remove   X: close", b.get_center().x, b.end.y - 14, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_shop() -> void:
	var s := SurvivalState.data()
	var b := Rect2(158, 96, 500, 300)
	_panel(b, GOLD_INK)
	_text(bold_font(), "SANCTUARY SHOP — STRATUM %d" % SurvivalState.stratum(), b.get_center().x, b.position.y + 22, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "MACCA %dM" % int(s.get("macca", 0)), b.end.x - 14, b.position.y + 44, 11, GOLD_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := shop_rows()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var row_y := b.position.y + 62 + i * 36
		var selected := i == shop_index
		if selected:
			_overlay.draw_rect(Rect2(b.position.x + 10, row_y - 4, b.size.x - 20, 34), Color(1, 1, 1, 0.16))
		var ink := Color.WHITE if selected else INK
		var name := String(row.label) + ("  (RELIC)" if String(row.kind) == "relic" else "  x%d" % int(row.owned))
		_text(bold_font(), ("> " if selected else "  ") + name, b.position.x + 16, row_y + 10, 12,
				GOLD_INK if String(row.kind) == "relic" else ink)
		_text(bold_font(), "%dM" % int(row.price), b.end.x - 16, row_y + 10, 12,
				GREEN_INK if int(s.get("macca", 0)) >= int(row.price) else ENEMY_INK, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(ui_font, String(row.info), b.position.x + 30, row_y + 25, 10, INK)
	_text(ui_font, shop_feedback, b.get_center().x, b.end.y - 14, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_relic_choice() -> void:
	var offer: Array = SurvivalState.data().get("pending_relic_choice", [])
	var b := Rect2(108, 150, 600, 190)
	_panel(b, GOLD_INK)
	_text(bold_font(), "WARDEN'S HOARD — take 1 of %d" % offer.size(), b.get_center().x, b.position.y + 24, 15, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	var count := maxi(1, offer.size())
	var cell_w := (b.size.x - 20.0 - 8.0 * float(count - 1)) / float(count)
	for i in offer.size():
		var r := Rect2(b.position.x + 10 + i * (cell_w + 8.0), b.position.y + 44, cell_w, 104)
		var active := i == relic_choice_index
		var id := String(offer[i])
		_overlay.draw_rect(r, Color(1, 1, 1, 0.16) if active else Color(1, 1, 1, 0.04))
		_overlay.draw_rect(r, Color.WHITE if active else Color(1, 1, 1, 0.32), false, 1.5 if active else 1.0)
		_text(ui_font, String(SurvivalRelics.relic(id).hebrew), r.get_center().x, r.position.y + 24, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
		_text(bold_font(), ("> " if active else "") + SurvivalRelics.name_of(id), r.get_center().x, r.position.y + 52, 12, Color.WHITE if active else INK, HORIZONTAL_ALIGNMENT_CENTER)
		_text(ui_font, String(SurvivalRelics.relic(id).info), r.get_center().x, r.position.y + 76, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
	if offer.is_empty():
		_text(ui_font, "Every relic is already yours.", b.get_center().x, b.position.y + 96, 12, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "Left/Right: select   Z: take", b.get_center().x, b.end.y - 14, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _reload_world() -> void:
	# No jogo current_scene é o próprio SurvivalWorld; testes instanciam a cena
	# à mão, então não há current_scene e o reload faria nada/geraria erro.
	if get_tree().current_scene != null:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(SurvivalData.WORLD_SCENE)


## D-066: a run termina vencida ao derrotar o guardião do estrato 5.
func _check_cleared() -> void:
	if cleared_open or relic_choice_open or _overlay == null:
		return
	if not SurvivalState.run_cleared():
		return
	var s := SurvivalState.data()
	if not bool(s.get("finished", false)):
		SurvivalMeta.finish_run((s.get("defeated", []) as Array).size(), int(s.get("macca", 0)),
				int(s.get("continues", 0)), s)
		SurvivalState.patch({"finished": true})
		_meta_cache = SurvivalMeta.data()
	cleared_open = true
	_redraw()


func _draw_cleared() -> void:
	var s := SurvivalState.data()
	var box := Rect2(188, 130, 440, 236)
	_panel(box, GOLD_INK)
	var cx := box.get_center().x
	_text(bold_font(), "SURVIVAL CLEARED", cx, box.position.y + 38, 22, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "All %d wardens fell. %d/%d demons defeated." % [SurvivalStrata.COUNT,
			(s.get("defeated", []) as Array).size(), SurvivalData.DEMONS.size()], cx, box.position.y + 76, 13, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "MACCA %dM   |   CONTINUES %d/%d   |   OMEN %d" % [
			int(s.get("macca", 0)), int(s.get("continues", 0)), SurvivalState.max_continues(), SurvivalState.omen()],
			cx, box.position.y + 104, 12, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	var md := meta()
	_text(ui_font, "SCORE %d   BEST %d   CODEX %d/%d" % [int(md.last_score), int(md.best),
			(md.codex as Array).size(), SurvivalData.DEMONS.size()], cx, box.position.y + 130, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "OMEN UNLOCKED: %d/%d" % [int(md.omen_unlocked), SurvivalMeta.MAX_OMEN],
			cx, box.position.y + 152, 11, BLUE_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "Z: NEW RUN     X: TITLE", cx, box.position.y + 200, 13, GREEN_INK, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------ entrada

func _key(event: InputEvent) -> InputEventKey:
	if not (event is InputEventKey) or event.echo or not event.pressed:
		return null
	return event as InputEventKey


func _unhandled_input(event: InputEvent) -> void:
	if cleared_open:
		var k := _key(event)
		if k == null:
			return
		if k.keycode in [KEY_Z, KEY_ENTER, KEY_KP_ENTER]:
			_start_run(-1)
		elif k.keycode in [KEY_X, KEY_ESCAPE]:
			_go_title()
		get_viewport().set_input_as_handled()
		return
	if pause_open:
		var k := _key(event)
		if k == null:
			return
		if pause_controls:
			if k.keycode in [KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_X, KEY_ESCAPE]:
				pause_controls = false
				_redraw()
		else:
			match k.keycode:
				KEY_UP, KEY_LEFT:
					pause_index = posmod(pause_index - 1, _pause_options().size())
					_redraw()
				KEY_DOWN, KEY_RIGHT:
					pause_index = posmod(pause_index + 1, _pause_options().size())
					_redraw()
				KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					confirm_pause()
				KEY_X, KEY_ESCAPE:
					toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if map_open:
		var k := _key(event)
		if k == null:
			return
		var step := maxi(1, 32 / maxi(4, map_cell_px))
		match k.keycode:
			KEY_UP: map_pan += Vector2i(0, -step); _redraw()
			KEY_DOWN: map_pan += Vector2i(0, step); _redraw()
			KEY_LEFT: map_pan += Vector2i(-step, 0); _redraw()
			KEY_RIGHT: map_pan += Vector2i(step, 0); _redraw()
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_EQUAL, KEY_KP_ADD:
				map_cell_px = 16 if map_cell_px == 10 else (6 if map_cell_px == 16 else 10)
				_redraw()
			KEY_MINUS, KEY_KP_SUBTRACT:
				map_cell_px = 6 if map_cell_px == 10 else (10 if map_cell_px == 16 else 16)
				_redraw()
			KEY_X, KEY_ESCAPE, KEY_M, KEY_TAB:
				toggle_map()
		get_viewport().set_input_as_handled()
		return
	if stairs_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_LEFT, KEY_UP:
				stairs_index = posmod(stairs_index - 1, maxi(1, stairs_options().size()))
				_redraw()
			KEY_RIGHT, KEY_DOWN:
				stairs_index = posmod(stairs_index + 1, maxi(1, stairs_options().size()))
				_redraw()
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				confirm_stairs()
			KEY_X, KEY_ESCAPE:
				close_stairs()
		get_viewport().set_input_as_handled()
		return
	if waystone_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_LEFT, KEY_UP:
				waystone_index = posmod(waystone_index - 1, maxi(1, waystone_options().size()))
				_redraw()
			KEY_RIGHT, KEY_DOWN:
				waystone_index = posmod(waystone_index + 1, maxi(1, waystone_options().size()))
				_redraw()
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				confirm_waystone()
			KEY_X, KEY_ESCAPE:
				close_waystone()
		get_viewport().set_input_as_handled()
		return
	if relic_choice_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_LEFT, KEY_UP: move_relic_choice(-1)
			KEY_RIGHT, KEY_DOWN: move_relic_choice(1)
			KEY_Z, KEY_ENTER, KEY_KP_ENTER: confirm_relic_choice()
		get_viewport().set_input_as_handled()
		return
	if relic_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_UP:
				relic_index = posmod(relic_index - 1, maxi(1, _owned_relics().size()))
				_redraw()
			KEY_DOWN:
				relic_index = posmod(relic_index + 1, maxi(1, _owned_relics().size()))
				_redraw()
			KEY_LEFT, KEY_RIGHT:
				relic_wearer = posmod(relic_wearer + (1 if k.keycode == KEY_RIGHT else -1), relic_wearers().size())
				_redraw()
			KEY_Z, KEY_ENTER, KEY_KP_ENTER:
				_equip_relic()
			KEY_X, KEY_ESCAPE:
				_close_relics()
		get_viewport().set_input_as_handled()
		return
	if shop_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_UP, KEY_LEFT: move_shop_cursor(-1)
			KEY_DOWN, KEY_RIGHT: move_shop_cursor(1)
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm_shop()
			KEY_X, KEY_ESCAPE: close_shop()
		get_viewport().set_input_as_handled()
		return
	if menu_open or hire_open or reserve_open:
		var k := _key(event)
		if k == null:
			return
		if menu_open:
			match k.keycode:
				KEY_UP: move_menu(-1)
				KEY_DOWN: move_menu(1)
				KEY_LEFT:
					if menu_target < 0 and heal_target < 0:
						menu_tab = posmod(menu_tab - 1, 3)
						_redraw()
					else:
						move_menu(-1)
				KEY_RIGHT:
					if menu_target < 0 and heal_target < 0:
						menu_tab = posmod(menu_tab + 1, 3)
						_redraw()
					else:
						move_menu(1)
				KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm_menu()
				KEY_X, KEY_ESCAPE, KEY_C:
					if menu_target >= 0:
						menu_target = -1
						menu_feedback = "Left/Right: tab   Z: MANUAL/AUTO or use item   X / C: close"
						_redraw()
					elif heal_target >= 0:
						heal_target = -1
						menu_feedback = "Up/Down: spell   Z: cast   X: close"
						_redraw()
					else:
						toggle_menu()
		elif hire_open:
			match k.keycode:
				KEY_UP, KEY_LEFT:
					hire_index = posmod(hire_index - 1, maxi(1, hire_rows().size()))
					_redraw()
				KEY_DOWN, KEY_RIGHT:
					hire_index = posmod(hire_index + 1, maxi(1, hire_rows().size()))
					_redraw()
				KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm_hire()
				KEY_X, KEY_ESCAPE:
					hire_open = false
					_redraw()
		else:
			match k.keycode:
				KEY_UP, KEY_LEFT:
					reserve_index = posmod(reserve_index - 1, maxi(1, reserve_rows().size()))
					_redraw()
				KEY_DOWN, KEY_RIGHT:
					reserve_index = posmod(reserve_index + 1, maxi(1, reserve_rows().size()))
					_redraw()
				KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm_reserve()
				KEY_X, KEY_ESCAPE:
					if not reserve_pick.is_empty():
						reserve_pick = ""
						reserve_feedback = "CANCELLED."
					else:
						reserve_open = false
					_redraw()
		get_viewport().set_input_as_handled()
		return
	if event_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_LEFT, KEY_UP: move_event_cursor(-1)
			KEY_RIGHT, KEY_DOWN: move_event_cursor(1)
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm_event()
			KEY_X, KEY_ESCAPE: close_event()
		get_viewport().set_input_as_handled()
		return
	if service_open:
		var k := _key(event)
		if k == null:
			return
		match k.keycode:
			KEY_LEFT, KEY_UP:
				move_service_cursor(-1)
			KEY_RIGHT, KEY_DOWN:
				move_service_cursor(1)
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				confirm_service_option()
			KEY_X, KEY_ESCAPE:
				if service_pending != "":
					service_pending = ""
					service_feedback = "CANCELLED — run kept."
					_redraw()
				else:
					close_service()
		get_viewport().set_input_as_handled()
		return
	# D-111 + Fase 1/3: C = menu em abas, M/TAB = mapa completo, ESC = pausa.
	var kc := _key(event)
	if kc != null and not _is_modal_open() and not busy and not encounter_pending:
		if kc.keycode == KEY_C:
			toggle_menu()
			get_viewport().set_input_as_handled()
			return
		if kc.keycode in [KEY_M, KEY_TAB]:
			toggle_map()
			get_viewport().set_input_as_handled()
			return
		if kc.keycode == KEY_ESCAPE:
			toggle_pause()
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


# ------------------------------------------------------------ HUD

## Direção e distância até o demônio vivo mais próximo (labirinto é grande).
func nearest_demon_hint() -> String:
	if enemies == null or enemies.entries.is_empty():
		return "ALL CLEAR"
	var best := 1 << 30
	var best_delta := Vector2i.ZERO
	for enemy in enemies.entries:
		var delta: Vector2i = enemy.cell - cell
		var dist := absi(delta.x) + absi(delta.y)
		if dist < best:
			best = dist
			best_delta = delta
	var arrow := "N"
	if absi(best_delta.x) >= absi(best_delta.y):
		arrow = "E" if best_delta.x > 0 else "W"
	else:
		arrow = "S" if best_delta.y > 0 else "N"
	return "%s %d" % [arrow, best]


func _draw_choice_bar(title: String, right_text: String, labels: Array[String], index: int, feedback: String) -> void:
	var bar := SERVICE_BAR_RECT
	# Fundo opaco: o HUD base desenha o painel antes desta barra e o texto vazaria.
	hud.draw_rect(bar, Color(0.03, 0.03, 0.04, 1.0))
	hud.draw_rect(Rect2(bar.position + Vector2(0.5, 0.5), bar.size - Vector2.ONE), Color(1, 1, 1, 0.65), false, 1)
	_str(title, bar.position.x + 12, bar.position.y + 20, Color.WHITE, 13, true)
	_str(right_text, bar.end.x - 12, bar.position.y + 20, GOLD_INK, 12, true, HORIZONTAL_ALIGNMENT_RIGHT)
	hud.draw_line(Vector2(bar.position.x + 10, bar.position.y + 29), Vector2(bar.end.x - 10, bar.position.y + 29), Color(1, 1, 1, 0.28))
	var opt_count := maxi(1, labels.size())
	var margin_x := 12.0
	var gap := 8.0
	var cell_w := (bar.size.x - margin_x * 2.0 - gap * float(opt_count - 1)) / float(opt_count)
	var opt_y := bar.position.y + 39.0
	var opt_h := 36.0
	for i in labels.size():
		var rx := bar.position.x + margin_x + float(i) * (cell_w + gap)
		var cell_rect := Rect2(rx, opt_y, cell_w, opt_h)
		var selected := (i == index)
		hud.draw_rect(cell_rect, Color(1, 1, 1, 0.16) if selected else Color(1, 1, 1, 0.04))
		hud.draw_rect(cell_rect, Color.WHITE if selected else Color(1, 1, 1, 0.32), false, 1.5 if selected else 1.0)
		var label := ("> " if selected else "") + labels[i]
		var px := 12
		var font := ui_bold if selected and ui_bold != null else ui_font
		while px > 9 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > cell_w - 6.0:
			px -= 1
		_str(label, cell_rect.get_center().x, opt_y + 23.0, Color.WHITE if selected else INK, px, selected, HORIZONTAL_ALIGNMENT_CENTER)
	hud.draw_line(Vector2(bar.position.x + 10, bar.position.y + 84), Vector2(bar.end.x - 10, bar.position.y + 84), Color(1, 1, 1, 0.2))
	_str(feedback, bar.position.x + 12, bar.position.y + 103, INK, 11)


func _draw_extra_hud() -> void:
	var s := SurvivalState.data()
	var macca := int(s.get("macca", 0))
	if service_open:
		var labels: Array[String] = []
		for o in service_options():
			labels.append(String(o.label))
		_draw_choice_bar("SANCTUARY KEEPER  |  SEED %d" % int(s.get("seed", 0)),
				"MACCA: %dM   ITEMS x%d" % [macca, SurvivalState.total_items()], labels, service_index, service_feedback)
		return
	if event_open and not active_event.is_empty():
		var labels: Array[String] = []
		for o in event_options():
			labels.append(String(o.label))
		_draw_choice_bar(String(active_event.name), "HP %d/%d   MACCA %dM" % [int(s.get("fallen_hp", 0)),
				SurvivalState.fallen_max_hp(), macca], labels, event_index, event_feedback)
		return
	if stairs_open:
		var labels: Array[String] = []
		for o in stairs_options():
			labels.append(String(o.label))
		_draw_choice_bar("DESCENDING STAIRS — STRATUM %d/%d" % [SurvivalState.stratum(), SurvivalStrata.COUNT],
				"WARDEN DOWN" if SurvivalState.warden_down() else "SEALED", labels, stairs_index, stairs_feedback)
		return
	if waystone_open:
		var labels: Array[String] = []
		for o in waystone_options():
			labels.append(String(o.label))
		_draw_choice_bar(String(active_waystone.get("label", "WAYSTONE")), "FAST TRAVEL", labels, waystone_index, waystone_feedback)
		return
	var npc := npc_near()
	var prop := prop_near() if npc.is_empty() else {}
	if not npc.is_empty() and String(npc.get("role", "")) == "sanctuary":
		_str("Z: HEAL & SHOP", 420, LOCATION_LINE_Y + 15.5, GREEN_INK, 12, true)
	elif not npc.is_empty() and String(npc.get("role", "")) in ["event", "recruit", "yoch"]:
		_str("Z: " + String(npc.name), 420, LOCATION_LINE_Y + 15.5, GOLD_INK, 12, true)
	elif not prop.is_empty():
		var pkind := String(prop.get("kind", ""))
		var prompt := "Z: " + String(prop.get("name", "INTERACT"))
		var pcolor := GOLD_INK
		if pkind == "chest":
			var opened := (s.get("opened_chests", []) as Array).has(String(prop.id))
			prompt = "CHEST (EMPTY)" if opened else "Z: OPEN %s" % String(prop.name)
			pcolor = INK if opened else GOLD_INK
		elif pkind == "stairs":
			prompt = "Z: DESCEND STAIRS" if SurvivalState.warden_down() else "Z: SEALED STAIRS"
			pcolor = CYAN_INK if SurvivalState.warden_down() else ENEMY_INK
		elif pkind == "waystone":
			prompt = "Z: WAYSTONE TRAVEL"
			pcolor = BLUE_INK
		_str(prompt, 420, LOCATION_LINE_Y + 15.5, pcolor, 12, true)
	elif not loot_toast.is_empty():
		_str(loot_toast, 420, LOCATION_LINE_Y + 15.5, GOLD_INK, 11, true)
	_draw_growth()
	var r := SURVIVAL_PANEL_RECT
	hud.draw_line(Vector2(r.position.x, r.position.y + 0.5), Vector2(r.end.x, r.position.y + 0.5), Color(1, 1, 1, 0.35))
	var x := r.position.x + 8
	var right := r.end.x - 8
	var stratum_txt := "STRATUM %d/%d" % [SurvivalState.stratum(), SurvivalStrata.COUNT]
	if SurvivalState.omen() > 0:
		stratum_txt += "  OMEN %d" % SurvivalState.omen()
	_str(stratum_txt, x, r.position.y + 18, Color.WHITE, 13, true)
	var warden_txt := "WARDEN DOWN — DESCEND" if SurvivalState.warden_down() else "WARDEN AWAITS"
	if SurvivalState.run_cleared():
		warden_txt = "ALL WARDENS DOWN!"
	_str(warden_txt, right, r.position.y + 18, GREEN_INK if SurvivalState.warden_down() else ENEMY_INK, 12, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_str("MACCA %dM" % macca, x, r.position.y + 40, GOLD_INK, 12, true)
	_str("CONTINUES %d/%d" % [int(s.get("continues", 0)), SurvivalState.max_continues()], right, r.position.y + 40, INK, 11, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_str("ITEMS x%d   RELICS %d   M:MAP C:MENU" % [SurvivalState.total_items(), (s.get("relics", []) as Array).size()], x, r.position.y + 61, INK, 10)
	_str("NEXT: %s" % nearest_demon_hint(), right, r.position.y + 61, ENEMY_INK, 11, true, HORIZONTAL_ALIGNMENT_RIGHT)


## D-066 + Fase 1: marcadores distintos no minimapa (santuário, baús, escadas, waystones,
## guardião dourado e Floater Eyes).
func _draw_automap() -> void:
	super._draw_automap()
	var inner := automap.size
	var center := Vector2(floor(inner.x / 2.0) - CELL_PX / 2.0, floor(inner.y / 2.0) - CELL_PX / 2.0)
	var s := SurvivalState.data()
	var opened_chests: Array = s.get("opened_chests", [])
	var active_ws: Array = s.get("activated_waystones", [])
	# Santuário: cruz verde no tile inicial.
	var ent := SurvivalStrata.entrance(SurvivalState.stratum())
	if visited.has(ent) and ent != cell:
		var ep := center + Vector2((ent - cell) * CELL_PX)
		automap.draw_rect(Rect2(ep + Vector2(6, 3), Vector2(4, 10)), GREEN_INK)
		automap.draw_rect(Rect2(ep + Vector2(3, 6), Vector2(10, 4)), GREEN_INK)
	# Baús, escadas e waystones já avistados ou visitados.
	for c_prop in chests:
		var mc: Vector2i = c_prop.cell
		if mc == cell or (not props_seen.has(String(c_prop.id)) and not visited.has(mc)):
			continue
		var p := center + Vector2((mc - cell) * CELL_PX)
		if opened_chests.has(String(c_prop.id)):
			automap.draw_rect(Rect2(p + Vector2(4, 5), Vector2(8, 6)), Color(0.65, 0.65, 0.65, 0.7), false, 1.0)
		else:
			var col := GOLD_INK if String(c_prop.get("tier", "normal")) == "rare" else Color("e8b85a")
			automap.draw_rect(Rect2(p + Vector2(4, 5), Vector2(8, 6)), col)
	for ws in waystones:
		var mc: Vector2i = ws.cell
		if mc == cell or (not props_seen.has(String(ws.id)) and not visited.has(mc)):
			continue
		var p := center + Vector2((mc - cell) * CELL_PX) + Vector2(8, 8)
		var col := CYAN_INK if active_ws.has(String(ws.id)) else BLUE_INK.darkened(0.25)
		automap.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)]), col)
	if not stairs_prop.is_empty():
		var sc: Vector2i = stairs_prop.cell
		if sc != cell and (props_seen.has(String(stairs_prop.id)) or visited.has(sc)):
			var p := center + Vector2((sc - cell) * CELL_PX)
			var col := GOLD_INK if SurvivalState.warden_down() else CYAN_INK
			automap.draw_colored_polygon(PackedVector2Array([p + Vector2(3, 4), p + Vector2(13, 4), p + Vector2(8, 13)]), col)
	if not enemies_enabled or enemies == null:
		return
	var run_seed := int(s.get("seed", 1))
	for enemy in enemies.entries:
		if not enemies.seen.has(enemy.id) or enemy.cell == cell:
			continue
		var p := center + Vector2((enemy.cell - cell) * CELL_PX)
		if bool(enemy.get("warden", false)):
			automap.draw_rect(Rect2(p + Vector2(1.5, 1.5), Vector2(13, 13)), GOLD_INK, false, 1.0)
		elif SurvivalData.floater_eye_count(run_seed, String(enemy.id)) > 0:
			automap.draw_rect(Rect2(p + Vector2(11.0, 2.0), Vector2(3.0, 3.0)), FLOATER_EYE_INK)


# ------------------------------------------------------------ demônios

func _after_player_step() -> void:
	loot_toast = ""
	_pending_advantage = "normal"
	if not enemies_enabled or encounter_pending or enemies == null:
		return
	var before := {}
	for enemy in enemies.entries:
		before[String(enemy.id)] = enemy.cell
	var hit: Dictionary = enemies.at(cell)
	if not hit.is_empty():
		if int(hit.get("stun", 0)) > 0:
			# Inimigo recém-atordoado por FLEE não re-dispara combate imediatamente ao passar.
			hit = {}
		elif not bool(hit.get("alert", false)) and not bool(hit.get("warden", false)):
			_pending_advantage = "player"
	if hit.is_empty():
		hit = _step_nearby_demons()
	for enemy in enemies.entries:
		var id := String(enemy.id)
		if before.has(id) and before[id] != enemy.cell:
			_animate_enemy_sprite(id, before[id], enemy.cell)
	if not hit.is_empty():
		_begin_battle(hit)
	else:
		_update_enemy_seen()


## Perseguição com BFS curto (contorna paredes e bordas fechadas) dentro do raio 6,
## e patrulha ociosa a cada 2 passos fora do raio (até 4 tiles do home). Nunca invade o santuário.
func _step_nearby_demons() -> Dictionary:
	_step_counter += 1
	var safe := SurvivalStrata.sanctuary_zone(SurvivalState.stratum())
	var patrol_turn := (_step_counter % 2) == 0
	var prng := RandomNumberGenerator.new()
	prng.seed = absi(int(SurvivalState.data().get("seed", 1)) + _step_counter * 1009) % 2147483647
	for enemy in enemies.entries:
		var stun_left := int(enemy.get("stun", 0))
		if stun_left > 0:
			enemy["stun"] = stun_left - 1
			continue
		var delta: Vector2i = cell - enemy.cell
		if delta == Vector2i.ZERO:
			return enemy
		if bool(enemy.get("warden", false)):
			continue
		var dist := absi(delta.x) + absi(delta.y)
		if dist <= SurvivalData.CHASE_RADIUS:
			enemy["alert"] = true
			var old_cell: Vector2i = enemy.cell
			var next := SurvivalProps.bfs_next_step(
				old_cell, cell, 10,
				func(a: Vector2i, b: Vector2i) -> bool:
					return _can_step(a, b) and (b == cell or not safe.has_point(b)),
				func(c: Vector2i) -> bool:
					return not enemies.at(c).is_empty() or not npc_at(c).is_empty()
			)
			if next != Vector2i.ZERO and not safe.has_point(next):
				enemy.cell = next
				if next == cell:
					if (cell - old_cell) == DIRS[facing]:
						_pending_advantage = "enemy"
					return enemy
			elif next == Vector2i.ZERO:
				# Fallback quando o jogador está no fundo da zona segura: aproxima até a borda sem entrar.
				var horiz := Vector2i(int(signf(float(delta.x))), 0)
				var vert := Vector2i(0, int(signf(float(delta.y))))
				var opts := [horiz, vert] if absi(delta.x) >= absi(delta.y) else [vert, horiz]
				for d in opts:
					if d == Vector2i.ZERO:
						continue
					var cand: Vector2i = old_cell + d
					if _can_step(old_cell, cand) and not safe.has_point(cand) and enemies.at(cand).is_empty() and npc_at(cand).is_empty():
						enemy.cell = cand
						break
		else:
			enemy["alert"] = false
			if not patrol_turn:
				continue
			var home: Vector2i = enemy.get("home", enemy.cell)
			var moves: Array[Vector2i] = []
			for d in DIRS:
				var target: Vector2i = enemy.cell + d
				if target == cell or safe.has_point(target):
					continue
				if absi(target.x - home.x) + absi(target.y - home.y) > 4:
					continue
				if not _can_step(enemy.cell, target):
					continue
				if not enemies.at(target).is_empty() or not npc_at(target).is_empty() or not prop_at(target).is_empty():
					continue
				moves.append(target)
			if not moves.is_empty():
				enemy.cell = moves[prng.randi_range(0, moves.size() - 1)]
		if enemy.cell == cell:
			return enemy
	return {}


func _begin_battle(enemy: Dictionary) -> void:
	var id := String(enemy.get("id", ""))
	if floater_sprites.has(id):
		for eye in floater_sprites[id]:
			if eye != null and is_instance_valid(eye):
				(eye as Node).queue_free()
		floater_sprites.erase(id)
	# Salva TODOS os inimigos antes de super._begin_battle apagar a instância localmente:
	# assim FLEE conserva o inimigo no mapa (com stun), e a vitória o remove via cleared_instances.
	var full_list := enemies.serialise()
	SurvivalState.patch({
		"encounter_id": SurvivalData.species_of(id),
		"encounter_instance": id,
		"encounter_advantage": _pending_advantage,
	})
	super._begin_battle(enemy)
	SurvivalState.patch({"enemies": full_list})


func _save_state() -> void:
	var route: Array = []
	for key in visited.keys():
		var c: Vector2i = key
		route.append([c.x, c.y])
	var stuns := {}
	if enemies != null:
		for enemy in enemies.entries:
			var st_n := int(enemy.get("stun", 0))
			if st_n > 0:
				stuns[String(enemy.id)] = st_n
	SurvivalState.patch({
		"cell": [cell.x, cell.y],
		"facing": facing,
		"enemies": enemies.serialise(),
		"visited": route,
		"seen": enemies.seen.keys(),
		"stunned_enemies": stuns,
	})
	Engine.set_meta(DUNGEON_RETURN_META, SurvivalData.WORLD_SCENE)


func _restore_state() -> void:
	var saved := SurvivalState.data()
	var pos: Array = saved.get("cell", [])
	if pos.size() == 2:
		var c := Vector2i(int(pos[0]), int(pos[1]))
		if SurvivalStrata.is_floor(grid, c):
			cell = c
	facing = int(saved.get("facing", facing))
	var defeated: Array = saved.get("defeated", [])
	var cleared: Array = saved.get("cleared_instances", [])
	var saved_enemies: Array = saved.get("enemies", [])
	if not saved_enemies.is_empty():
		enemies.restore(saved_enemies)
	# Reforços e derrotados de qualquer save não voltam ao mapa.
	for entry in enemies.entries.duplicate():
		var eid := String(entry.id)
		if cleared.has(eid) or (cleared.is_empty() and defeated.has(eid)):
			enemies.entries.erase(entry)
	var stuns: Dictionary = saved.get("stunned_enemies", {})
	var safe := SurvivalStrata.sanctuary_zone(SurvivalState.stratum())
	for entry in enemies.entries:
		var eid := String(entry.id)
		if stuns.has(eid) and int(stuns[eid]) > 0:
			entry["stun"] = int(stuns[eid])
			# Se o jogador fugiu em cima da célula do inimigo, afasta 1 passo para evitar novo contato imediato.
			if entry.cell == cell:
				for d in DIRS:
					var alt: Vector2i = cell + d
					if _can_step(cell, alt) and not safe.has_point(alt) and enemies.at(alt).is_empty():
						entry.cell = alt
						break
	for item in saved.get("visited", []):
		var c: Array = item
		if c.size() == 2:
			visited[Vector2i(int(c[0]), int(c[1]))] = true
	for id in saved.get("seen", []):
		enemies.seen[String(id)] = true


# ------------------------------------------------------------ D-111: aliados no mapa

const HUD_SCRIPT := preload("res://scripts/battle/playable_hud.gd")
## D-111: com 3 membros, as 3 janelas de status dividem a largura das 2 (como na batalha).
const NARROW_STATUS_LIMIT := 150.0
const GROWTH_TOAST_MS := 3000

var hire_open := false
var hire_index := 0
var hire_feedback := ""
var reserve_open := false
var reserve_index := 0
var reserve_pick := ""
var reserve_feedback := ""
var menu_open := false
var menu_index := 0
var menu_target := -1
var menu_feedback := ""
var relic_wearer := 0
var growth_lines: Array[String] = []
var _growth_until := 0
var _cutouts := {}


func _draw_status(unit: BattleUnit, r: Rect2) -> void:
	if r.size.x >= NARROW_STATUS_LIMIT:
		super._draw_status(unit, r)
		return
	# Janela estreita: mesmas linhas, fonte um ponto menor.
	hud.draw_line(Vector2(r.position.x, r.position.y + 0.5), Vector2(r.end.x, r.position.y + 0.5), Color(1, 1, 1, 0.35))
	var x := r.position.x + 6
	var right := r.end.x - 6
	var name := unit.display_name + ("" if unit.is_alive() else " [DOWN]")
	var px := 12
	while px > 9 and ui_bold.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 12:
		px -= 1
	_str(name, x, r.position.y + 18, Color.WHITE if unit.is_alive() else INK, px, true)
	var hp_w := _str("HP ", x, r.position.y + 40, INK, 10)
	_str("%d/%d" % [unit.current_hp, unit.stats.max_hp], x + hp_w, r.position.y + 40, Color.WHITE, 10, true)
	if unit.prays:
		_str("PP %d/%d" % [unit.current_pp, PrayerBook.MAX_PP], right, r.position.y + 40, INK, 10, false, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_str("EN %d/%d" % [unit.current_en, unit.stats.max_en], right, r.position.y + 40, INK, 10, false, HORIZONTAL_ALIGNMENT_RIGHT)
	var sp_w := _str("SP ", x, r.position.y + 61, Color.WHITE, 11, true)
	_str(str(unit.current_sp), x + sp_w, r.position.y + 61, Color.WHITE, 11, true)


static func member_unit(m: Dictionary, slot: int) -> BattleUnit:
	var st := SurvivalState.member_stats(m)
	var u := BattleUnit.new(StringName("ally_%d" % slot), String(m.name), st, true)
	if SurvivalAllies.prays(m):
		u.race = &"human"
		u.start_praying(int(m.get("pp", 0)))
	else:
		u.current_en = clampi(int(m.get("en", st.max_en)), 0, st.max_en)
	u.current_hp = SurvivalState.member_hp(m)
	u.restore_sp()
	return u


## Recorte da figura de um battler do VX (sem o fundo e a moldura). `tint` pinta tudo de uma cor
## (o Yoch é a arte do Masakado completamente amarela, criador 2026-11-26).
func cutout(path: String, tint: Color = Color(0, 0, 0, 0)) -> Texture2D:
	var key := path + str(tint)
	if _cutouts.has(key):
		return _cutouts[key]
	var img := SurvivalAllies.cutout_image(path, tint)
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	_cutouts[key] = tex
	return tex


## Recrutáveis do estrato ainda não resolvidos (+ o Yoch quando ele está aqui).
func _recruit_npcs() -> Array:
	var s := SurvivalState.data()
	var seed := int(s.get("seed", 1))
	var st := SurvivalState.stratum()
	var done: Array = s.get("recruits_done", [])
	var out: Array = []
	for e in SurvivalAllies.encounters(seed, st):
		if done.has(String(e.id)):
			continue
		var def := SurvivalData.demon_by_id(String(e.candidate))
		var npc := {"id": String(e.id), "role": "recruit", "kind": String(e.kind),
			"candidate": String(e.candidate), "cell": e.cell, "picture": String(def.get("picture", "")),
			"name": String(def.get("name", "?")), "pages": [""]}
		if e.has("item"):
			npc["item"] = String(e.item)
		out.append(npc)
	if SurvivalAllies.yoch_in_stratum(seed, st) and not bool(s.get("yoch_joined", false)):
		out.append({"id": "yoch", "role": "yoch", "cell": SurvivalAllies.yoch_cell(seed, st),
			"picture": SurvivalAllies.YOCH_PICTURE, "name": "YOCH", "pages": [""]})
	return out


func recruit_stats(candidate: String) -> Dictionary:
	return SurvivalAllies.stats_like_battle(candidate, SurvivalState.fallen_sp())


## Textos dos encontros (provisórios: o criador ainda não definiu os textos exatos).
func recruit_text(npc: Dictionary) -> String:
	var name := String(npc.get("name", "?"))
	if String(npc.get("role", "")) == "yoch":
		return "YOCH waits here. He will walk with you."
	match String(npc.get("kind", "")):
		"talk": return "%s wants to join you." % name
		"item": return "%s will join for one %s." % [name, String(SurvivalData.shop_item(String(npc.get("item", ""))).get("name", "?"))]
		"money": return "%s will join for %dM." % [name, SurvivalAllies.money_price(recruit_stats(String(npc.candidate)))]
		"duel": return "%s wants to test your strength. Win and it joins." % name
	return ""


func recruit_options(npc: Dictionary) -> Array[Dictionary]:
	var leave := {"id": "leave", "label": "LEAVE"}
	if String(npc.get("role", "")) == "yoch":
		return [{"id": "join", "label": "TAKE YOCH"}, leave]
	match String(npc.get("kind", "")):
		"talk": return [{"id": "join", "label": "ACCEPT"}, leave]
		"item":
			var item := String(npc.get("item", ""))
			return [{"id": "give", "label": "GIVE %s (x%d)" % [String(SurvivalData.shop_item(item).get("name", "?")), int(SurvivalState.data().get(item, 0))]}, leave]
		"money": return [{"id": "pay", "label": "PAY %dM" % SurvivalAllies.money_price(recruit_stats(String(npc.candidate)))}, leave]
		"duel": return [{"id": "duel", "label": "FIGHT"}, leave]
	return [leave]


func _no_room_text() -> String:
	return "NO ROOM: party %d/%d and reserve %d/%d are full." % [SurvivalState.party().size(),
			SurvivalAllies.PARTY_MAX, SurvivalState.reserve().size(), SurvivalAllies.RESERVE_MAX]


## Resolve a escolha num recrutável. Devolve true quando o encontro acabou (some do mapa).
func _confirm_recruit(id: String) -> bool:
	var npc := active_event
	var s := SurvivalState.data()
	if id == "duel":
		if not SurvivalState.has_room():
			event_feedback = _no_room_text()
			return false
		var stats := recruit_stats(String(npc.candidate))
		SurvivalState.patch({"duel": {"encounter": String(npc.id), "candidate": String(npc.candidate),
			"stats": stats, "snapshot": {"fallen_hp": int(s.fallen_hp), "fallen_en": int(s.fallen_en),
				"party": (s.get("party", []) as Array).duplicate(true), "continues": int(s.continues)}}})
		event_open = false
		active_event = {}
		talking_npc = {}
		npc_picture.visible = false
		_begin_battle({"id": String(npc.candidate)})
		return false
	if not SurvivalState.has_room():
		event_feedback = _no_room_text()
		return false
	var m: Dictionary = {}
	if String(npc.get("role", "")) == "yoch":
		m = SurvivalAllies.yoch_member(SurvivalState.new_uid())
	else:
		var stats := recruit_stats(String(npc.candidate))
		match id:
			"give":
				var item := String(npc.get("item", ""))
				if not SurvivalState.consume_item(item):
					event_feedback = "You have no %s." % String(SurvivalData.shop_item(item).get("name", "?"))
					return false
			"pay":
				var price := SurvivalAllies.money_price(stats)
				if int(s.get("macca", 0)) < price:
					event_feedback = "NOT ENOUGH MACCA (need %dM)." % price
					return false
				SurvivalState.patch({"macca": int(s.macca) - price})
		m = SurvivalAllies.new_member(SurvivalState.new_uid(), String(npc.candidate), stats, int(s.get("seed", 1)))
	var where := SurvivalState.add_member(m)
	if String(npc.get("role", "")) != "yoch":
		var done: Array = (SurvivalState.data().get("recruits_done", []) as Array).duplicate()
		done.append(String(npc.id))
		SurvivalState.patch({"recruits_done": done})
	event_feedback = "%s joins the %s." % [String(m.name), where]
	return true


# ---- santuário: HIRE (2 demônios do estrato) e RESERVE (troca grupo <-> reserva)

func hire_rows() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var st := SurvivalState.stratum()
	var hired: Array = s.get("hired", [])
	var rows: Array[Dictionary] = []
	for id in SurvivalAllies.hire_stock(int(s.get("seed", 1)), st):
		if hired.has("%d:%s" % [st, id]):
			continue
		var stats := recruit_stats(id)
		rows.append({"id": id, "name": String(SurvivalData.demon_by_id(id).name), "stats": stats,
			"price": SurvivalAllies.hire_price(stats)})
	return rows


func open_hire() -> void:
	close_service()
	hire_open = true
	hire_index = 0
	hire_feedback = "Up/Down: select   Z: hire   X: back"
	_redraw()


func confirm_hire() -> bool:
	var rows := hire_rows()
	if rows.is_empty():
		return false
	var row: Dictionary = rows[clampi(hire_index, 0, rows.size() - 1)]
	var s := SurvivalState.data()
	if not SurvivalState.has_room():
		hire_feedback = _no_room_text()
	elif int(s.get("macca", 0)) < int(row.price):
		hire_feedback = "NOT ENOUGH MACCA (need %dM)." % int(row.price)
	else:
		var hired: Array = (s.get("hired", []) as Array).duplicate()
		hired.append("%d:%s" % [SurvivalState.stratum(), String(row.id)])
		SurvivalState.patch({"macca": int(s.macca) - int(row.price), "hired": hired})
		var where := SurvivalState.add_member(SurvivalAllies.new_member(SurvivalState.new_uid(), String(row.id), row.stats, int(s.get("seed", 1))))
		hire_feedback = "%s joins the %s." % [String(row.name), where]
		hire_index = 0
		_sync_party_from_state()
		_redraw()
		return true
	_redraw()
	return false


## Linhas do painel RESERVE: o grupo primeiro, depois a reserva.
func reserve_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for m in SurvivalState.party():
		rows.append({"where": "party", "member": m})
	for m in SurvivalState.reserve():
		rows.append({"where": "reserve", "member": m})
	return rows


func open_reserve() -> void:
	close_service()
	reserve_open = true
	reserve_index = 0
	reserve_pick = ""
	reserve_feedback = "Z: move between party and reserve   X: back"
	_redraw()


func confirm_reserve() -> void:
	var rows := reserve_rows()
	if rows.is_empty():
		return
	var row: Dictionary = rows[clampi(reserve_index, 0, rows.size() - 1)]
	var uid := String(row.member.uid)
	if not reserve_pick.is_empty():
		# Segundo Z: o aliado da reserva troca de lugar com este do grupo.
		if String(row.where) == "party" and SurvivalState.move_member(reserve_pick, uid):
			reserve_feedback = "Swapped."
		else:
			reserve_feedback = "Choose a party member to swap with."
			_redraw()
			return
		reserve_pick = ""
	elif String(row.where) == "reserve" and SurvivalState.party().size() >= SurvivalAllies.PARTY_MAX:
		reserve_pick = uid
		reserve_feedback = "Party full: choose who goes to the reserve (Z). X cancels."
	elif SurvivalState.move_member(uid):
		reserve_feedback = "%s moved to the %s." % [String(row.member.name), "reserve" if String(row.where) == "party" else "party"]
	else:
		reserve_feedback = "The reserve is full (%d/%d)." % [SurvivalState.reserve().size(), SurvivalAllies.RESERVE_MAX]
	reserve_index = clampi(reserve_index, 0, maxi(0, reserve_rows().size() - 1))
	_sync_party_from_state()
	_redraw()


# ---- menu C: status, bolsa (usar consumíveis) e MANUAL/AUTO

## Linhas do menu: o Fallen, os aliados do grupo e os consumíveis (BLAST STONE não se usa no mapa).
func menu_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{"type": "unit", "uid": "", "name": "FALLEN"}]
	for m in SurvivalState.party():
		rows.append({"type": "unit", "uid": String(m.uid), "name": String(m.name), "member": m})
	var s := SurvivalState.data()
	for id in ["bead", "medicine", "chakra", "soma"]:
		rows.append({"type": "item", "id": id, "name": String(SurvivalData.shop_item(id).name), "count": int(s.get(id, 0))})
	return rows


func toggle_menu() -> void:
	if menu_open:
		menu_open = false
		menu_target = -1
		heal_target = -1
	elif not _is_modal_open() and not busy:
		menu_open = true
		menu_tab = 0
		menu_index = 0
		menu_target = -1
		heal_index = 0
		heal_target = -1
		codex_index = 0
		menu_feedback = "Left/Right: tab   Z: MANUAL/AUTO or use item   X / C: close"
	_redraw()


func move_menu(delta: int) -> void:
	if menu_tab == 1:
		if heal_target >= 0:
			var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
			heal_target = posmod(heal_target + delta, maxi(1, units.size()))
		else:
			var hrows := field_heal_rows()
			heal_index = posmod(heal_index + delta, maxi(1, hrows.size()))
		_redraw()
		return
	if menu_tab == 2:
		codex_index = posmod(codex_index + delta, SurvivalData.DEMONS.size())
		_redraw()
		return
	if menu_target >= 0:
		var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
		menu_target = posmod(menu_target + delta, units.size())
	else:
		menu_index = posmod(menu_index + delta, menu_rows().size())
	_redraw()


func confirm_menu() -> void:
	if menu_tab == 1:
		_confirm_field_heal()
		return
	if menu_tab == 2:
		_redraw()
		return
	var rows := menu_rows()
	var units := rows.filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
	if menu_target >= 0:
		var item_row: Dictionary = rows[clampi(menu_index, 0, rows.size() - 1)]
		menu_feedback = use_item_on_map(String(item_row.id), String(units[menu_target].uid))
		menu_target = -1
		_sync_party_from_state()
		_redraw()
		return
	var row: Dictionary = rows[clampi(menu_index, 0, rows.size() - 1)]
	if String(row.type) == "unit":
		if String(row.uid).is_empty():
			menu_feedback = "FALLEN is always under your command."
		else:
			var on := not bool(row.member.get("auto", false))
			SurvivalState.update_member(String(row.uid), {"auto": on})
			menu_feedback = "%s: %s" % [String(row.name), "AUTO" if on else "MANUAL"]
	elif int(row.count) <= 0:
		menu_feedback = "No %s in the bag." % String(row.name)
	else:
		menu_target = 0
		menu_feedback = "Use %s on whom? Up/Down: select   Z: use   X: back" % String(row.name)
	_redraw()


## Consumível fora da batalha (D-111): mesmas quantias da batalha; não revive nem gasta em alvo cheio.
func use_item_on_map(item_id: String, uid: String) -> String:
	var def := SurvivalData.shop_item(item_id)
	var s := SurvivalState.data()
	var kind := String(def.get("kind", ""))
	var amount := int(def.get("amount", 0))
	if kind in ["hp", "en"] and SurvivalRelics.party_has(s, "item_boost"):
		amount = int(round(float(amount) * 1.5))
	var name := "FALLEN"
	var changes := {}
	if uid.is_empty():
		var hp := int(s.fallen_hp)
		var en := int(s.fallen_en)
		var top_hp := SurvivalState.fallen_max_hp()
		var top_en := SurvivalState.fallen_max_en()
		var new_hp := hp
		var new_en := en
		match kind:
			"hp": new_hp = mini(top_hp, hp + amount)
			"en": new_en = mini(top_en, en + amount)
			"full":
				new_hp = top_hp
				new_en = top_en
		if new_hp == hp and new_en == en:
			return "NO EFFECT — FALLEN is full; item kept."
		changes = {"fallen_hp": new_hp, "fallen_en": new_en}
	else:
		var m := SurvivalState.find_member(uid)
		name = String(m.get("name", "?"))
		if bool(m.get("down", false)):
			return "%s is down: only HEAL at the sanctuary revives. Item kept." % name
		var st := SurvivalState.member_stats(m)
		var hp := SurvivalState.member_hp(m)
		var en := int(m.get("en", 0))
		var pp := int(m.get("pp", 0))
		var prays := SurvivalAllies.prays(m)
		var nh := hp
		var ne := en
		var np := pp
		match kind:
			"hp": nh = mini(st.max_hp, hp + amount)
			"en":
				if prays: np = mini(PrayerBook.MAX_PP, pp + 2)
				else: ne = mini(st.max_en, en + amount)
			"full":
				nh = st.max_hp
				if prays: np = PrayerBook.MAX_PP
				else: ne = st.max_en
		if nh == hp and ne == en and np == pp:
			return "NO EFFECT — %s is full; item kept." % name
		SurvivalState.update_member(uid, {"hp": nh, "en": ne, "pp": np})
	if not SurvivalState.consume_item(item_id):
		return "No %s in the bag." % String(def.get("name", "?"))
	if not changes.is_empty():
		SurvivalState.patch(changes)
	return "%s used on %s." % [String(def.get("name", "?")), name]


func _draw_menu() -> void:
	var b := Rect2(88, 42, 640, 444)
	_panel(b, GOLD_INK)
	var tabs := ["1. STATUS & BAG", "2. FIELD HEAL", "3. CODEX"]
	var tab_w := (b.size.x - 24.0) / float(tabs.size())
	for t in tabs.size():
		var tr := Rect2(b.position.x + 12.0 + float(t) * tab_w, b.position.y + 8.0, tab_w - 4.0, 24.0)
		var active := t == menu_tab
		_overlay.draw_rect(tr, Color(1, 1, 1, 0.18) if active else Color(1, 1, 1, 0.04))
		_overlay.draw_rect(tr, GOLD_INK if active else Color(1, 1, 1, 0.25), false, 1.0)
		_text(bold_font(), tabs[t], tr.get_center().x, tr.position.y + 16, 11, GOLD_INK if active else INK, HORIZONTAL_ALIGNMENT_CENTER)
	if menu_tab == 1:
		_draw_menu_field_heal(b)
		return
	if menu_tab == 2:
		_draw_menu_codex(b)
		return
	var rows := menu_rows()
	var unit_i := -1
	var y := b.position.y + 54
	for i in rows.size():
		var row: Dictionary = rows[i]
		var selected := i == menu_index and menu_target < 0
		if String(row.type) == "unit":
			unit_i += 1
			var target_sel := menu_target == unit_i
			if selected or target_sel:
				_overlay.draw_rect(Rect2(b.position.x + 12, y - 13, b.size.x - 24, 34), Color(1, 1, 1, 0.16))
			var line := ""
			if String(row.uid).is_empty():
				var fs := SurvivalState.fallen_stats()
				var s := SurvivalState.data()
				line = "HP %d/%d  EN %d/%d  SP %d" % [int(s.fallen_hp), fs.max_hp, int(s.fallen_en), fs.max_en, fs.sp_value()]
			else:
				var m: Dictionary = row.member
				var st := SurvivalState.member_stats(m)
				line = ("DOWN — HEAL at sanctuary  " if bool(m.get("down", false)) else "") + "HP %d/%d  %s  SP %d" % [
					SurvivalState.member_hp(m), st.max_hp,
					("PP %d/%d" % [int(m.get("pp", 0)), PrayerBook.MAX_PP]) if SurvivalAllies.prays(m) else ("EN %d/%d" % [int(m.get("en", 0)), st.max_en]),
					st.sp_value()]
				var auto_on := bool(m.get("auto", false))
				_text(bold_font(), "AUTO" if auto_on else "MANUAL", b.end.x - 20, y + 1, 11, BLUE_INK if auto_on else GREEN_INK, HORIZONTAL_ALIGNMENT_RIGHT)
			_text(bold_font(), ("> " if selected or target_sel else "  ") + String(row.name), b.position.x + 18, y + 1, 12, Color.WHITE if selected or target_sel else INK)
			_text(ui_font, line, b.position.x + 36, y + 16, 10, INK)
			y += 38
		else:
			if String(rows[i - 1].type) == "unit":
				_overlay.draw_line(Vector2(b.position.x + 12, y - 12), Vector2(b.end.x - 12, y - 12), Color(1, 1, 1, 0.25))
				y += 4
			if selected:
				_overlay.draw_rect(Rect2(b.position.x + 12, y - 13, b.size.x - 24, 20), Color(1, 1, 1, 0.16))
			_text(bold_font(), ("> " if selected else "  ") + "%s  x%d" % [String(row.name), int(row.count)], b.position.x + 18, y + 1, 12,
					Color.WHITE if selected else INK)
			_text(ui_font, String(SurvivalData.shop_item(String(row.id)).info), b.position.x + 210, y + 1, 10, INK)
			y += 22
	# Painel de detalhes da unidade selecionada (stats completos, skills/rezas e relíquias).
	var detail_y := b.end.y - 118.0
	_overlay.draw_line(Vector2(b.position.x + 12, detail_y), Vector2(b.end.x - 12, detail_y), Color(1, 1, 1, 0.3))
	var sel_row: Dictionary = rows[clampi(menu_index, 0, rows.size() - 1)]
	if String(sel_row.type) == "unit":
		var st: UnitStats
		var rels: Array = []
		var sk_names: Array[String] = []
		if String(sel_row.uid).is_empty():
			st = SurvivalState.fallen_stats()
			rels = SurvivalState.data().get("fallen_relics", [])
			for sk in SurvivalState.data().get("skills", []):
				sk_names.append(SkillBook.display_name(StringName(sk)))
		else:
			var m: Dictionary = sel_row.member
			st = SurvivalState.member_stats(m)
			rels = m.get("relics", [])
			for sk in m.get("skills", []):
				sk_names.append(SkillBook.display_name(StringName(sk)))
			for sp in m.get("spells", []):
				sk_names.append(String(sp).to_upper())
		_text(bold_font(), "STATS:  ATK %d   MAK %d   DEF %d   MEF %d   AGI %d   SP %d" % [
				st.atk, st.mak, st.defense, st.mef, st.agi, st.sp_value()], b.position.x + 18, detail_y + 18, 11, GOLD_INK)
		var r_labels: Array[String] = []
		for rid in rels:
			r_labels.append(SurvivalRelics.name_of(String(rid)))
		var cov := _covenant_line(rels)
		var r_txt := "RELICS: " + (", ".join(r_labels) if not r_labels.is_empty() else "none") + (("  |  " + cov) if not cov.is_empty() else "")
		_text(ui_font, r_txt, b.position.x + 18, detail_y + 38, 10, GREEN_INK)
		var sk_txt := "SKILLS: " + (", ".join(sk_names.slice(0, 8)) + ("..." if sk_names.size() > 8 else "") if not sk_names.is_empty() else "none yet (ABSORB demons to learn)")
		_text(ui_font, sk_txt, b.position.x + 18, detail_y + 56, 10, BLUE_INK)
	else:
		_text(ui_font, String(SurvivalData.shop_item(String(sel_row.id)).info), b.position.x + 18, detail_y + 24, 11, INK)
	_text(ui_font, menu_feedback, b.get_center().x, b.end.y - 14, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_hire() -> void:
	var s := SurvivalState.data()
	var b := Rect2(158, 110, 500, 250)
	_panel(b, GOLD_INK)
	_text(bold_font(), "HIRE AN ALLY — STRATUM %d" % SurvivalState.stratum(), b.get_center().x, b.position.y + 22, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "MACCA %dM   PARTY %d/%d   RESERVE %d/%d" % [int(s.get("macca", 0)), SurvivalState.party().size(), SurvivalAllies.PARTY_MAX,
			SurvivalState.reserve().size(), SurvivalAllies.RESERVE_MAX], b.end.x - 14, b.position.y + 44, 11, GOLD_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	var rows := hire_rows()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := b.position.y + 64 + i * 50
		var selected := i == hire_index
		if selected:
			_overlay.draw_rect(Rect2(b.position.x + 10, y - 4, b.size.x - 20, 44), Color(1, 1, 1, 0.16))
		_text(bold_font(), ("> " if selected else "  ") + String(row.name), b.position.x + 16, y + 10, 12, Color.WHITE if selected else INK)
		_text(bold_font(), "%dM" % int(row.price), b.end.x - 16, y + 10, 12,
				GREEN_INK if int(s.get("macca", 0)) >= int(row.price) else ENEMY_INK, HORIZONTAL_ALIGNMENT_RIGHT)
		var st: Dictionary = row.stats
		_text(ui_font, "SP %d   HP %d  EN %d  ATK %d  MAK %d  DEF %d  MEF %d  AGI %d" % [SurvivalAllies.sp_of(st),
				int(st.max_hp), int(st.max_en), int(st.atk), int(st.mak), int(st.defense), int(st.mef), int(st.agi)],
				b.position.x + 30, y + 28, 10, INK)
	if rows.is_empty():
		_text(ui_font, "Nobody left to hire in this stratum.", b.get_center().x, b.position.y + 100, 12, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, hire_feedback, b.get_center().x, b.end.y - 14, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_reserve() -> void:
	var b := Rect2(158, 60, 500, 400)
	_panel(b, GOLD_INK)
	_text(bold_font(), "PARTY %d/%d — RESERVE %d/%d" % [SurvivalState.party().size(), SurvivalAllies.PARTY_MAX,
			SurvivalState.reserve().size(), SurvivalAllies.RESERVE_MAX], b.get_center().x, b.position.y + 22, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	var rows := reserve_rows()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var m: Dictionary = row.member
		var y := b.position.y + 46 + i * 30 + (8 if String(row.where) == "reserve" else 0)
		var selected := i == reserve_index
		var picked := String(m.uid) == reserve_pick
		if selected or picked:
			_overlay.draw_rect(Rect2(b.position.x + 10, y - 12, b.size.x - 20, 26), Color(1, 1, 1, 0.22 if picked else 0.16))
		var st := SurvivalState.member_stats(m)
		_text(bold_font(), ("> " if selected else "  ") + String(m.name), b.position.x + 16, y + 5, 12, Color.WHITE if selected else INK)
		_text(ui_font, "%s   HP %d/%d   SP %d" % ["DOWN" if bool(m.get("down", false)) else "", SurvivalState.member_hp(m), st.max_hp, st.sp_value()],
				b.position.x + 170, y + 5, 10, INK)
		_text(bold_font(), "PARTY" if String(row.where) == "party" else "RESERVE", b.end.x - 16, y + 5, 10,
				GREEN_INK if String(row.where) == "party" else BLUE_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	if rows.is_empty():
		_text(ui_font, "No allies yet.", b.get_center().x, b.position.y + 100, 12, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, reserve_feedback, b.get_center().x, b.end.y - 14, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)


## Quem pode usar relíquias no painel RELICS: o Fallen e cada aliado (grupo e reserva).
func relic_wearers() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"who": "fallen", "name": "FALLEN", "relics": SurvivalState.data().get("fallen_relics", []), "cap": SurvivalRelics.MAX_PER_UNIT}]
	for list in [SurvivalState.party(), SurvivalState.reserve()]:
		for m in list:
			out.append({"who": String(m.uid), "name": String(m.name), "relics": m.get("relics", []), "cap": SurvivalRelics.cap_of(m)})
	return out


func _show_growth() -> void:
	var s := SurvivalState.data()
	var lines: Array = s.get("growth_toast", [])
	if lines.is_empty():
		return
	growth_lines.clear()
	for l in lines:
		growth_lines.append(String(l))
	SurvivalState.patch({"growth_toast": []})
	_growth_until = Time.get_ticks_msec() + GROWTH_TOAST_MS
	if is_inside_tree():
		get_tree().create_timer(float(GROWTH_TOAST_MS) / 1000.0).timeout.connect(func() -> void:
			growth_lines.clear()
			_redraw())


## Aviso do começo do estrato (Yoch presente): faixa no alto da vista 3D por alguns segundos.
## Antes ia para a linha de dicas, que o "Z: HEAL & SHOP" do santuário escondia e o 1º passo apagava.
const NOTICE_MS := 4500
var notice_text := ""


func show_notice(text: String) -> void:
	notice_text = text
	if is_inside_tree():
		get_tree().create_timer(float(NOTICE_MS) / 1000.0).timeout.connect(func() -> void:
			notice_text = ""
			_redraw())
	_redraw()


func _draw_growth() -> void:
	if not notice_text.is_empty():
		var font: Font = ui_bold
		var w := font.get_string_size(notice_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var cx := FRAME_RECT.position.x + (AUTOMAP_RECT.position.x - FRAME_RECT.position.x) * 0.5
		var box := Rect2(cx - w * 0.5 - 14, FRAME_RECT.position.y + 14, w + 28, 30)
		hud.draw_rect(box, Color(0.03, 0.02, 0.03, 0.82))
		hud.draw_rect(Rect2(box.position + Vector2(0.5, 0.5), box.size - Vector2.ONE), Color(SurvivalAllies.YOCH_INK, 0.9), false, 1)
		_str(notice_text, cx, box.position.y + 20, SurvivalAllies.YOCH_INK, 15, true, HORIZONTAL_ALIGNMENT_CENTER)
	if growth_lines.is_empty():
		return
	# Canto superior direito da vista 3D, ao lado do automapa (que ocupa o canto).
	var x := AUTOMAP_RECT.position.x - 10
	var y := FRAME_RECT.position.y + 22
	for line in growth_lines:
		_str(line, x, y, GREEN_INK, 12, true, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 18


# ------------------------------------------------------------ Fase 1/2/3: Props SMT (baús, escadas, waystones), Mapa Completo, Pausa, Cura e Codex

func _trimmed_tex(path: String) -> Texture2D:
	if _trimmed_pictures.has(path):
		return _trimmed_pictures[path]
	var src: Texture2D = load(path)
	if src == null:
		return null
	var img := src.get_image()
	var used := img.get_used_rect() if img != null else Rect2i()
	if used.size.x > 0 and used.size.y > 0 and (used.size.x < src.get_width() or used.size.y < src.get_height()):
		var atlas := AtlasTexture.new()
		atlas.atlas = src
		atlas.region = Rect2(used)
		_trimmed_pictures[path] = atlas
		return atlas
	_trimmed_pictures[path] = src
	return src


func _chest_tex(chest: Dictionary, opened: bool) -> Texture2D:
	var rare := String(chest.get("tier", "normal")) == "rare"
	if rare:
		return _trimmed_tex(SurvivalProps.CHEST_RARE_OPEN if opened else SurvivalProps.CHEST_RARE_CLOSED)
	return _trimmed_tex(SurvivalProps.CHEST_NORMAL_OPEN if opened else SurvivalProps.CHEST_NORMAL_CLOSED)


func _build_props(world: Node3D) -> void:
	prop_sprites.clear()
	props_seen.clear()
	var s := SurvivalState.data()
	var run_seed := int(s.get("seed", 1))
	var st := SurvivalState.stratum()
	var lay := SurvivalStrata.layout(run_seed, st)
	stairs_prop = lay.get("stairs", {})
	waystones = lay.get("waystones", [])
	chests = lay.get("chests", [])
	var opened_chests: Array = s.get("opened_chests", [])
	var active_ws: Array = s.get("activated_waystones", [])

	for c_prop in chests:
		var cid := String(c_prop.id)
		var tex := _chest_tex(c_prop, opened_chests.has(cid))
		if tex == null:
			continue
		var sp := Sprite3D.new()
		sp.name = "Prop:%s" % cid
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.centered = true
		sp.shaded = false
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var fit := CHEST_HEIGHT / (float(tex.get_height()) * sp.pixel_size)
		sp.scale = Vector3(fit, fit, fit)
		var pos: Vector2i = c_prop.cell
		sp.position = Vector3(float(pos.x), CHEST_HEIGHT * 0.5, float(pos.y))
		world.add_child(sp)
		prop_sprites[cid] = sp

	if not stairs_prop.is_empty():
		var stex: Texture2D = load(SurvivalProps.STAIRS_PICTURE)
		if stex != null:
			var sp := Sprite3D.new()
			sp.name = "Prop:%s" % String(stairs_prop.id)
			sp.texture = stex
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.centered = true
			sp.shaded = false
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.modulate = Color(1.0, 0.94, 0.72, 1.0) if SurvivalState.warden_down() else Color(0.55, 0.36, 0.36, 0.92)
			var fit_h := STAIRS_HEIGHT / (float(stex.get_height()) * sp.pixel_size)
			var fit_w := 0.56 / (float(stex.get_width()) * sp.pixel_size)
			var fit := minf(fit_h, fit_w)
			var actual_h := float(stex.get_height()) * sp.pixel_size * fit
			sp.scale = Vector3(fit, fit, fit)
			var pos: Vector2i = stairs_prop.cell
			sp.position = Vector3(float(pos.x), actual_h * 0.5, float(pos.y))
			world.add_child(sp)
			prop_sprites[String(stairs_prop.id)] = sp

	for ws in waystones:
		var wsrc: Texture2D = load(SurvivalProps.WAYSTONE_PICTURE)
		if wsrc == null:
			continue
		# Recorta o obelisco central da cena SMT 902-ターミナル02.png para o billboard 3D no corredor.
		var watlas := AtlasTexture.new()
		watlas.atlas = wsrc
		var cw := int(round(float(wsrc.get_width()) * 0.34))
		var cx := (wsrc.get_width() - cw) / 2
		watlas.region = Rect2(cx, 0, cw, wsrc.get_height())
		var wid := String(ws.id)
		var sp := Sprite3D.new()
		sp.name = "Prop:%s" % wid
		sp.texture = watlas
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.centered = true
		sp.shaded = false
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.modulate = Color(0.78, 0.96, 1.0, 1.0) if active_ws.has(wid) else Color(0.58, 0.62, 0.72, 0.92)
		var fit_h := WAYSTONE_HEIGHT / (float(watlas.get_height()) * sp.pixel_size)
		var fit_w := 0.42 / (float(watlas.get_width()) * sp.pixel_size)
		var fit := minf(fit_h, fit_w)
		var actual_h := float(watlas.get_height()) * sp.pixel_size * fit
		sp.scale = Vector3(fit, fit, fit)
		var pos: Vector2i = ws.cell
		sp.position = Vector3(float(pos.x), actual_h * 0.5, float(pos.y))
		world.add_child(sp)
		prop_sprites[wid] = sp


func all_props() -> Array:
	var out: Array = []
	for c_prop in chests:
		out.append(c_prop)
	for ws in waystones:
		out.append(ws)
	if not stairs_prop.is_empty():
		out.append(stairs_prop)
	return out


func prop_at(c: Vector2i) -> Dictionary:
	for p in all_props():
		if p.cell == c:
			return p
	return {}


## Interação natural de dungeon crawler: aceita em cima OU 1 tile à frente olhando para o prop.
func prop_near() -> Dictionary:
	var here := prop_at(cell)
	if not here.is_empty():
		return here
	var front: Vector2i = cell + DIRS[facing]
	if _can_step(cell, front):
		return prop_at(front)
	return {}


func _update_props_seen() -> void:
	if camera == null:
		return
	for p in all_props():
		var pid := String(p.id)
		var pc: Vector2i = p.cell
		if not props_seen.has(pid) and (visited.has(pc) or npc_cell_in_view(pc)):
			props_seen[pid] = true


func _show_prop_picture(path: String) -> void:
	var tex: Texture2D = load(path)
	if tex == null or npc_picture == null:
		return
	var max_w := FRAME_RECT.size.x * 0.62
	var max_h := FRAME_RECT.size.y * 0.62
	var sc := minf(max_w / float(maxi(1, tex.get_width())), max_h / float(maxi(1, tex.get_height())))
	var sz := tex.get_size() * sc
	npc_picture.texture = tex
	npc_picture.size = sz
	npc_picture.position = (NPC_PICTURE_CENTER - sz * 0.5).floor()
	npc_picture.visible = true


func _interact_prop(prop: Dictionary) -> bool:
	var kind := String(prop.get("kind", ""))
	var s := SurvivalState.data()
	if kind == "chest":
		var cid := String(prop.id)
		if (s.get("opened_chests", []) as Array).has(cid):
			loot_toast = "Empty chest."
			_redraw()
			return true
		var loot := SurvivalProps.roll_chest_loot(
			int(s.get("seed", 1)), SurvivalState.stratum(), prop,
			s.get("relics", []), meta().get("unlocked", []))
		if SurvivalState.open_chest(cid, loot):
			var sp: Sprite3D = prop_sprites.get(cid)
			if sp != null and is_instance_valid(sp):
				sp.texture = _chest_tex(prop, true)
			loot_toast = "%s: %s" % [String(prop.name), String(loot.summary)]
			show_notice(loot_toast)
			_sync_party_from_state()
			_redraw()
		return true
	if kind == "stairs":
		stairs_open = true
		stairs_index = 0
		stairs_feedback = "The seal is broken. Descend to the next stratum?" if SurvivalState.warden_down() \
				else "SEALED BY THE WARDEN. Defeat %s to unlock the stairs." % SurvivalData.demon_by_id(SurvivalStrata.warden_of(SurvivalState.stratum())).name
		_show_prop_picture(SurvivalProps.STAIRS_PICTURE)
		_redraw()
		return true
	if kind == "waystone":
		var wid := String(prop.id)
		var newly := SurvivalState.activate_waystone(wid)
		var sp: Sprite3D = prop_sprites.get(wid)
		if sp != null and is_instance_valid(sp):
			sp.modulate = Color(0.78, 0.96, 1.0, 1.0)
		active_waystone = prop
		waystone_open = true
		waystone_index = 0
		waystone_feedback = ("WAYSTONE ACTIVATED! " if newly else "") + "Choose a destination or LEAVE."
		_show_prop_picture(SurvivalProps.WAYSTONE_PICTURE)
		_redraw()
		return true
	return false


func stairs_options() -> Array[Dictionary]:
	if SurvivalState.warden_down():
		if SurvivalState.stratum() < SurvivalStrata.COUNT:
			return [
				{"id": "descend", "label": "DESCEND TO STRATUM %d" % (SurvivalState.stratum() + 1)},
				{"id": "leave", "label": "LEAVE"},
			]
		return [{"id": "clear", "label": "FINISH RUN"}, {"id": "leave", "label": "LEAVE"}]
	return [{"id": "leave", "label": "LEAVE"}]


func close_stairs() -> void:
	stairs_open = false
	_up_needs_release = true
	refresh_front_picture()
	_redraw()


func confirm_stairs() -> String:
	if not stairs_open:
		return ""
	var opts := stairs_options()
	var opt: Dictionary = opts[clampi(stairs_index, 0, opts.size() - 1)]
	var id := String(opt.id)
	if id == "descend":
		close_stairs()
		if SurvivalState.descend():
			_reload_world()
	elif id == "clear":
		close_stairs()
		_check_cleared()
	else:
		close_stairs()
	return id


func waystone_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{
		"id": "sanctuary",
		"label": "SANCTUARY (ENTRANCE)",
		"cell": SurvivalStrata.entrance(SurvivalState.stratum()),
	}]
	var active_ws: Array = SurvivalState.data().get("activated_waystones", [])
	var cur_id := String(active_waystone.get("id", ""))
	for ws in waystones:
		var wid := String(ws.id)
		if wid == cur_id or not active_ws.has(wid):
			continue
		out.append({"id": wid, "label": String(ws.name), "cell": ws.cell})
	out.append({"id": "leave", "label": "LEAVE"})
	return out


func close_waystone() -> void:
	waystone_open = false
	active_waystone = {}
	_up_needs_release = true
	refresh_front_picture()
	_redraw()


func confirm_waystone() -> String:
	if not waystone_open:
		return ""
	var opts := waystone_options()
	var opt: Dictionary = opts[clampi(waystone_index, 0, opts.size() - 1)]
	var id := String(opt.id)
	if id == "leave":
		close_waystone()
		return id
	var dest: Vector2i = opt.cell
	close_waystone()
	cell = dest
	facing = 0
	_snap_to_state()
	_map_cell(cell)
	_save_state()
	loot_toast = "Traveled to %s." % String(opt.label)
	_redraw()
	return id


# ------------------------------------------------------------ Mapa Completo (M / TAB)

func toggle_map() -> void:
	if map_open:
		map_open = false
	elif not _is_modal_open() and not busy:
		map_open = true
		map_pan = Vector2i.ZERO
		map_cell_px = 10 if SurvivalState.stratum() == 1 else 16
	_redraw()


func _floor_tile_count() -> int:
	var n := 0
	for row in grid:
		for i in row.length():
			if row[i] != "#":
				n += 1
	return maxi(1, n)


func _draw_full_map() -> void:
	var b := Rect2(24, 18, 768, 466)
	_panel(b, GOLD_INK)
	var s := SurvivalState.data()
	var st := SurvivalState.stratum()
	var opened_chests: Array = s.get("opened_chests", [])
	var active_ws: Array = s.get("activated_waystones", [])
	var pct := mini(100, int(round(float(visited.size()) * 100.0 / float(_floor_tile_count()))))
	var title := "FULL MAP — %s" % _location_title()
	_text(bold_font(), title, b.position.x + 14, b.position.y + 20, 13, GOLD_INK)
	_text(bold_font(), "EXPLORED %d%%   CHESTS %d/%d   FOES %d" % [
		pct, opened_chests.size(), chests.size(), enemies.entries.size() if enemies != null else 0
	], b.end.x - 14, b.position.y + 20, 11, GREEN_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_overlay.draw_line(Vector2(b.position.x + 10, b.position.y + 28), Vector2(b.end.x - 10, b.position.y + 28), Color(1, 1, 1, 0.25))

	var view := Rect2(b.position.x + 12, b.position.y + 34, b.size.x - 24, b.size.y - 78)
	_overlay.draw_rect(view, Color(0.02, 0.02, 0.03, 1.0))
	var px := float(map_cell_px)
	var focus := cell + map_pan
	var origin := view.get_center() - Vector2(focus) * px - Vector2(px * 0.5, px * 0.5)
	var wall_ends := [
		[Vector2(0, 0.5), Vector2(px, 0.5)],
		[Vector2(px - 0.5, 0), Vector2(px - 0.5, px)],
		[Vector2(0, px - 0.5), Vector2(px, px - 0.5)],
		[Vector2(0.5, 0), Vector2(0.5, px)],
	]
	for key in visited.keys():
		var m: Vector2i = key
		var p := origin + Vector2(m) * px
		if not view.encloses(Rect2(p, Vector2(px, px))):
			continue
		_overlay.draw_rect(Rect2(p, Vector2(px, px)), Color(1, 1, 1, 0.20))
		for d in 4:
			if not _can_step(m, m + DIRS[d]):
				_overlay.draw_line(p + wall_ends[d][0], p + wall_ends[d][1], Color(1, 1, 1, 0.85), 1.0)

	# Santuário
	var ent := SurvivalStrata.entrance(st)
	var ep := origin + Vector2(ent) * px
	if visited.has(ent) and view.encloses(Rect2(ep, Vector2(px, px))):
		_overlay.draw_rect(Rect2(ep + Vector2(px * 0.2, px * 0.2), Vector2(px * 0.6, px * 0.6)), GREEN_INK)

	# Baús
	for c_prop in chests:
		var mc: Vector2i = c_prop.cell
		if not props_seen.has(String(c_prop.id)) and not visited.has(mc):
			continue
		var p := origin + Vector2(mc) * px
		if not view.encloses(Rect2(p, Vector2(px, px))):
			continue
		var r := Rect2(p + Vector2(px * 0.22, px * 0.28), Vector2(px * 0.56, px * 0.44))
		if opened_chests.has(String(c_prop.id)):
			_overlay.draw_rect(r, Color(0.65, 0.65, 0.65, 0.75), false, 1.0)
		else:
			_overlay.draw_rect(r, GOLD_INK if String(c_prop.tier) == "rare" else Color("e8b85a"))

	# Waystones
	for ws in waystones:
		var mc: Vector2i = ws.cell
		if not props_seen.has(String(ws.id)) and not visited.has(mc):
			continue
		var p := origin + Vector2(mc) * px + Vector2(px * 0.5, px * 0.5)
		if not view.has_point(p):
			continue
		var rad := maxf(2.5, px * 0.35)
		var col := CYAN_INK if active_ws.has(String(ws.id)) else BLUE_INK
		_overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -rad), p + Vector2(rad, 0), p + Vector2(0, rad), p + Vector2(-rad, 0)]), col)

	# Escadas
	if not stairs_prop.is_empty():
		var sc: Vector2i = stairs_prop.cell
		if props_seen.has(String(stairs_prop.id)) or visited.has(sc):
			var p := origin + Vector2(sc) * px
			if view.encloses(Rect2(p, Vector2(px, px))):
				var col := GOLD_INK if SurvivalState.warden_down() else CYAN_INK
				_overlay.draw_colored_polygon(PackedVector2Array([
					p + Vector2(px * 0.2, px * 0.2), p + Vector2(px * 0.8, px * 0.2), p + Vector2(px * 0.5, px * 0.85)
				]), col)

	# NPCs / Eventos / Recrutáveis
	for npc in npcs:
		if not npc_seen.has(npc.id):
			continue
		var nc: Vector2i = npc.cell
		var p := origin + Vector2(nc) * px + Vector2(px * 0.5, px * 0.5)
		if not view.has_point(p):
			continue
		var col := PURPLE_INK if String(npc.get("role", "")) == "event" else Color.WHITE
		_overlay.draw_circle(p, maxf(2.0, px * 0.28), col)

	# Inimigos vistos
	if enemies != null:
		for enemy in enemies.entries:
			if not enemies.seen.has(enemy.id):
				continue
			var ec: Vector2i = enemy.cell
			var p := origin + Vector2(ec) * px
			if not view.encloses(Rect2(p, Vector2(px, px))):
				continue
			_overlay.draw_rect(Rect2(p + Vector2(px * 0.22, px * 0.22), Vector2(px * 0.56, px * 0.56)), ENEMY_INK)
			if bool(enemy.get("warden", false)):
				_overlay.draw_rect(Rect2(p + Vector2(1, 1), Vector2(px - 2, px - 2)), GOLD_INK, false, 1.5)

	# Jogador
	var pc := origin + Vector2(cell) * px + Vector2(px * 0.5, px * 0.5)
	if view.has_point(pc):
		var fwd := Vector2(DIRS[facing])
		var side := Vector2(-fwd.y, fwd.x)
		var r := maxf(3.0, px * 0.42)
		_overlay.draw_colored_polygon(PackedVector2Array([
			pc + fwd * r, pc - fwd * (r * 0.7) + side * (r * 0.75), pc - fwd * (r * 0.25), pc - fwd * (r * 0.7) - side * (r * 0.75)
		]), Color.WHITE)

	_overlay.draw_rect(view, Color(1, 1, 1, 0.35), false, 1.0)
	_text(ui_font, "GREEN: Sanctuary   GOLD: Chest   BLUE: Waystone   TRIANGLE: Stairs   PURPLE: Event   RED: Foe",
			b.get_center().x, b.end.y - 26, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "Arrows: pan   Z / +/-: zoom (%dpx)   M / TAB / X: close" % map_cell_px,
			b.get_center().x, b.end.y - 10, 10, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------ Pausa (ESC)

func toggle_pause() -> void:
	if pause_open:
		pause_open = false
		pause_controls = false
	elif not _is_modal_open() and not busy:
		pause_open = true
		pause_index = 0
		pause_controls = false
	_redraw()


func _pause_options() -> Array[Dictionary]:
	return [
		{"id": "resume", "label": "RESUME"},
		{"id": "map", "label": "FULL MAP (M / TAB)"},
		{"id": "menu", "label": "PARTY / BAG / CODEX (C)"},
		{"id": "controls", "label": "CONTROLS"},
		{"id": "title", "label": "SAVE & RETURN TO TITLE"},
	]


func confirm_pause() -> String:
	if not pause_open:
		return ""
	var opts := _pause_options()
	var id := String(opts[clampi(pause_index, 0, opts.size() - 1)].id)
	match id:
		"resume":
			toggle_pause()
		"map":
			pause_open = false
			toggle_map()
		"menu":
			pause_open = false
			toggle_menu()
		"controls":
			pause_controls = true
			_redraw()
		"title":
			pause_open = false
			_save_state()
			_go_title()
	return id


func _draw_pause() -> void:
	var b := Rect2(208, 104, 400, 290)
	_panel(b, GOLD_INK)
	var cx := b.get_center().x
	if pause_controls:
		_text(bold_font(), "CONTROLS — SURVIVAL MODE", cx, b.position.y + 26, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
		var lines := [
			"Arrow Up: Step forward   (Hold X: Run)",
			"Arrow Left / Right: Turn 90 deg",
			"Arrow Down: Turn around (180 deg)",
			"Z / Enter: Talk, open chest, stairs, waystone",
			"M / TAB: Full navigable dungeon map",
			"C: Party stats, items, field heal & Codex",
			"ESC: Pause menu & return to title",
		]
		var y := b.position.y + 62
		for line in lines:
			_text(ui_font, line, b.position.x + 24, y, 11, INK)
			y += 26
		_text(bold_font(), "Z / X / ESC: back", cx, b.end.y - 16, 11, GREEN_INK, HORIZONTAL_ALIGNMENT_CENTER)
		return
	_text(bold_font(), "PAUSED", cx, b.position.y + 28, 16, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	var opts := _pause_options()
	for i in opts.size():
		var y := b.position.y + 64 + i * 38
		var sel := i == pause_index
		if sel:
			_overlay.draw_rect(Rect2(b.position.x + 18, y - 16, b.size.x - 36, 30), Color(1, 1, 1, 0.16))
		_text(bold_font(), ("> " if sel else "  ") + String(opts[i].label), cx, y + 4, 13, Color.WHITE if sel else INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "Up/Down: select   Z: confirm   ESC: resume", cx, b.end.y - 14, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------ Aba 2 (FIELD HEAL) e Aba 3 (CODEX)

const FIELD_HEAL_DEFS := {
	"mend": {"name": "MEND", "cost": 4, "res": "en", "amount": 20, "info": "+20 HP (4 EN)"},
	"renew": {"name": "RENEW", "cost": 6, "res": "en", "amount": 30, "info": "+30 HP (6 EN)"},
	"refuah": {"name": "REFUAH", "cost": 1, "res": "pp", "amount": 25, "info": "+25 HP (1 PP)"},
}


func field_heal_rows() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var rows: Array[Dictionary] = []
	for sk in s.get("skills", []):
		var k := String(sk)
		if FIELD_HEAL_DEFS.has(k):
			rows.append({"caster_uid": "", "caster_name": "FALLEN", "spell": k, "def": FIELD_HEAL_DEFS[k]})
	for m in SurvivalState.party():
		if bool(m.get("down", false)):
			continue
		for sk in m.get("skills", []):
			var k := String(sk)
			if FIELD_HEAL_DEFS.has(k):
				rows.append({"caster_uid": String(m.uid), "caster_name": String(m.name), "spell": k, "def": FIELD_HEAL_DEFS[k]})
		for sp in m.get("spells", []):
			var k := String(sp)
			if FIELD_HEAL_DEFS.has(k):
				rows.append({"caster_uid": String(m.uid), "caster_name": String(m.name), "spell": k, "def": FIELD_HEAL_DEFS[k]})
	return rows


func _confirm_field_heal() -> void:
	var hrows := field_heal_rows()
	if hrows.is_empty():
		menu_feedback = "No healing skills or prayers learned."
		_redraw()
		return
	var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
	if heal_target < 0:
		heal_target = 0
		menu_feedback = "Heal whom? Up/Down: select   Z: cast   X: back"
		_redraw()
		return
	var entry: Dictionary = hrows[clampi(heal_index, 0, hrows.size() - 1)]
	var target_uid := String(units[clampi(heal_target, 0, units.size() - 1)].uid)
	menu_feedback = cast_field_heal(entry, target_uid)
	heal_target = -1
	_sync_party_from_state()
	_redraw()


func cast_field_heal(entry: Dictionary, target_uid: String) -> String:
	var def: Dictionary = entry.def
	var cost := int(def.cost)
	var res := String(def.res)
	var amount := int(def.amount)
	var caster_uid := String(entry.caster_uid)
	var s := SurvivalState.data()
	# Verifica recurso do conjurador.
	if caster_uid.is_empty():
		if int(s.fallen_en) < cost:
			return "NOT ENOUGH EN (need %d EN)." % cost
	else:
		var cm := SurvivalState.find_member(caster_uid)
		if cm.is_empty() or bool(cm.get("down", false)):
			return "Caster is unavailable."
		var have := int(cm.get("pp", 0)) if res == "pp" else int(cm.get("en", 0))
		if have < cost:
			return "NOT ENOUGH %s (need %d)." % [res.to_upper(), cost]
	# Verifica alvo vivo e ferido.
	var target_name := "FALLEN"
	if target_uid.is_empty():
		var hp := int(s.fallen_hp)
		var top := SurvivalState.fallen_max_hp()
		if hp >= top:
			return "FALLEN is already at full HP."
		var nh := mini(top, hp + amount)
		if caster_uid.is_empty():
			SurvivalState.patch({"fallen_hp": nh, "fallen_en": int(s.fallen_en) - cost})
		else:
			SurvivalState.patch({"fallen_hp": nh})
			var cm := SurvivalState.find_member(caster_uid)
			if res == "pp":
				SurvivalState.update_member(caster_uid, {"pp": int(cm.get("pp", 0)) - cost})
			else:
				SurvivalState.update_member(caster_uid, {"en": int(cm.get("en", 0)) - cost})
		return "%s cast %s on FALLEN (+%d HP)." % [String(entry.caster_name), String(def.name), nh - hp]
	var tm := SurvivalState.find_member(target_uid)
	if tm.is_empty():
		return "Target not found."
	target_name = String(tm.name)
	if bool(tm.get("down", false)):
		return "%s is DOWN — revive at the Sanctuary." % target_name
	var thp := SurvivalState.member_hp(tm)
	var ttop := SurvivalState.member_max_hp(tm)
	if thp >= ttop:
		return "%s is already at full HP." % target_name
	var tnh := mini(ttop, thp + amount)
	if caster_uid.is_empty():
		SurvivalState.patch({"fallen_en": int(s.fallen_en) - cost})
		SurvivalState.update_member(target_uid, {"hp": tnh})
	elif caster_uid == target_uid:
		if res == "pp":
			SurvivalState.update_member(target_uid, {"hp": tnh, "pp": int(tm.get("pp", 0)) - cost})
		else:
			SurvivalState.update_member(target_uid, {"hp": tnh, "en": int(tm.get("en", 0)) - cost})
	else:
		var cm := SurvivalState.find_member(caster_uid)
		if res == "pp":
			SurvivalState.update_member(caster_uid, {"pp": int(cm.get("pp", 0)) - cost})
		else:
			SurvivalState.update_member(caster_uid, {"en": int(cm.get("en", 0)) - cost})
		SurvivalState.update_member(target_uid, {"hp": tnh})
	return "%s cast %s on %s (+%d HP)." % [String(entry.caster_name), String(def.name), target_name, tnh - thp]


func _draw_menu_field_heal(b: Rect2) -> void:
	var hrows := field_heal_rows()
	var y := b.position.y + 56
	if hrows.is_empty():
		_text(ui_font, "No healing skills (MEND, RENEW) or prayers (REFUAH) in the party yet.", b.get_center().x, y + 40, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		for i in hrows.size():
			var hr: Dictionary = hrows[i]
			var sel := i == heal_index and heal_target < 0
			if sel:
				_overlay.draw_rect(Rect2(b.position.x + 12, y - 14, b.size.x - 24, 24), Color(1, 1, 1, 0.16))
			_text(bold_font(), ("> " if sel else "  ") + "%s — %s" % [String(hr.caster_name), String(hr.def.name)], b.position.x + 18, y + 2, 12, Color.WHITE if sel else INK)
			_text(ui_font, String(hr.def.info), b.end.x - 20, y + 2, 11, GREEN_INK, HORIZONTAL_ALIGNMENT_RIGHT)
			y += 28
	# Mostra alvos quando escolhendo quem curar.
	var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
	var ty := b.end.y - 145.0
	_overlay.draw_line(Vector2(b.position.x + 12, ty), Vector2(b.end.x - 12, ty), Color(1, 1, 1, 0.28))
	_text(bold_font(), "PARTY HP:", b.position.x + 18, ty + 18, 11, GOLD_INK)
	var uy := ty + 38
	for ui in units.size():
		var urow: Dictionary = units[ui]
		var tsel := heal_target == ui
		if tsel:
			_overlay.draw_rect(Rect2(b.position.x + 12, uy - 13, b.size.x - 24, 22), Color(0.4, 1.0, 0.6, 0.22))
		var hp_txt := ""
		if String(urow.uid).is_empty():
			var fs := SurvivalState.fallen_stats()
			hp_txt = "HP %d/%d   EN %d/%d" % [int(SurvivalState.data().fallen_hp), fs.max_hp, int(SurvivalState.data().fallen_en), fs.max_en]
		else:
			var m: Dictionary = urow.member
			var st := SurvivalState.member_stats(m)
			hp_txt = "DOWN" if bool(m.get("down", false)) else "HP %d/%d   %s" % [
				SurvivalState.member_hp(m), st.max_hp,
				("PP %d/%d" % [int(m.get("pp", 0)), PrayerBook.MAX_PP]) if SurvivalAllies.prays(m) else ("EN %d/%d" % [int(m.get("en", 0)), st.max_en])]
		_text(bold_font(), ("> " if tsel else "  ") + String(urow.name), b.position.x + 18, uy + 1, 11, Color.WHITE if tsel else INK)
		_text(ui_font, hp_txt, b.end.x - 20, uy + 1, 11, GREEN_INK if tsel else INK, HORIZONTAL_ALIGNMENT_RIGHT)
		uy += 24
	_text(ui_font, menu_feedback, b.get_center().x, b.end.y - 14, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_menu_codex(b: Rect2) -> void:
	var seen_list: Array = meta().get("codex", []).duplicate()
	for id in SurvivalState.data().get("defeated", []):
		if not seen_list.has(String(id)):
			seen_list.append(String(id))
	var total := SurvivalData.DEMONS.size()
	var discovered := 0
	for d in SurvivalData.DEMONS:
		if seen_list.has(String(d.id)):
			discovered += 1
	_text(bold_font(), "DEMON CODEX — %d/%d DISCOVERED" % [discovered, total], b.position.x + 18, b.position.y + 52, 12, GOLD_INK)
	var rows_vis := 15
	var first := clampi(codex_index - rows_vis / 2, 0, maxi(0, total - rows_vis))
	for i in range(first, mini(total, first + rows_vis)):
		var d: Dictionary = SurvivalData.DEMONS[i]
		var known := seen_list.has(String(d.id))
		var sel := i == codex_index
		var ry := b.position.y + 72 + (i - first) * 21
		if sel:
			_overlay.draw_rect(Rect2(b.position.x + 12, ry - 13, 250, 20), Color(1, 1, 1, 0.16))
		var label := "%02d. %s" % [i + 1, String(d.name) if known else "???"]
		_text(bold_font() if sel else ui_font, ("> " if sel else "  ") + label, b.position.x + 16, ry + 1, 11,
				Color.WHITE if sel else (INK if known else Color(0.55, 0.55, 0.6)))
	# Painel de detalhe à direita.
	var dx := b.position.x + 280
	_overlay.draw_line(Vector2(dx - 10, b.position.y + 42), Vector2(dx - 10, b.end.y - 30), Color(1, 1, 1, 0.22))
	var entry: Dictionary = SurvivalData.DEMONS[clampi(codex_index, 0, total - 1)]
	if seen_list.has(String(entry.id)):
		var tex := cutout(String(entry.picture))
		if tex != null:
			var sc := minf(160.0 / float(maxi(1, tex.get_width())), 160.0 / float(maxi(1, tex.get_height())))
			var sz := tex.get_size() * sc
			_overlay.draw_texture_rect(tex, Rect2(Vector2(dx + 170.0 - sz.x * 0.5, b.position.y + 52.0), sz), false)
		var st_n := SurvivalStrata.stratum_of(String(entry.id))
		var temp := String(SurvivalStrata.TEMPERAMENT_LABELS.get(SurvivalStrata.temperament(String(entry.id)), "?"))
		var wtag := "  [WARDEN]" if SurvivalStrata.is_warden(String(entry.id)) else ""
		_text(bold_font(), String(entry.name) + wtag, dx + 10, b.position.y + 234, 14, GOLD_INK)
		_text(ui_font, "STRATUM %d   |   %s   |   %dM" % [st_n, temp, int(entry.macca)], dx + 10, b.position.y + 256, 11, BLUE_INK)
		var ds: Dictionary = entry.stats
		_text(ui_font, "HP %d  EN %d  ATK %d  MAK %d" % [int(ds.max_hp), int(ds.max_en), int(ds.atk), int(ds.mak)], dx + 10, b.position.y + 282, 11, INK)
		_text(ui_font, "DEF %d  MEF %d  AGI %d  SP %d" % [int(ds.defense), int(ds.mef), int(ds.agi), SurvivalStrata.power(entry)], dx + 10, b.position.y + 302, 11, INK)
		var sks: Array[String] = []
		for sk in entry.skills:
			sks.append(SkillBook.display_name(StringName(sk)))
		_text(ui_font, "SKILLS: " + ", ".join(sks), dx + 10, b.position.y + 328, 10, GREEN_INK)
	else:
		_text(bold_font(), "UNDISCOVERED DEMON", dx + 170, b.position.y + 180, 13, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER)
		_text(ui_font, "Defeat this demon in Survival to record it.", dx + 170, b.position.y + 206, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "Up/Down: browse   Left/Right: switch tab   X / C: close", b.get_center().x, b.end.y - 14, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
