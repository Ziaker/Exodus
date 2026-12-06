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
const CHEST_NORMAL_MODEL := preload("res://assets/generated/survival/props/chest_normal.glb")
const CHEST_RARE_MODEL := preload("res://assets/generated/survival/props/chest_rare.glb")
const STAIRS_MODEL := preload("res://assets/generated/survival/props/stairs_descend.glb")
const WAYSTONE_MODEL := preload("res://assets/generated/survival/props/waystone.glb")
const CHEST_OPEN_DEGREES := -75.0
const CHEST_GLINT_SIZE := 64
## D-192: coluna de luz dos baús fechados (largura, altura em tiles e força no pé).
const CHEST_BEAM_SIZE := Vector2(0.34, 2.4)
const CHEST_BEAM_ALPHA := 0.55
const CHEST_LIGHT_LAYER := 1 << 19

const TITLE_SCENE := "res://scenes/title/Title.tscn"
const NECROPOLE_VISUAL := preload("res://scripts/survival/necropole_visual.gd")
const SANCTUARY_VISUAL := preload("res://scripts/survival/sanctuary_of_the_other/visual.gd")
const GILDED_MAW_MAP := preload("res://scripts/survival/the_gilded_maw_map.gd")
const GILDED_MAW_VISUAL := preload("res://scripts/survival/the_gilded_maw/visual.gd")
var _sanctuary_visual: SANCTUARY_VISUAL
var _gilded_visual: GILDED_MAW_VISUAL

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
var return_stairs_prop: Dictionary = {}
var waystones: Array = []
var chests: Array = []
var prop_models: Dictionary[String, Node3D] = {}
var _stairs_seal: Node3D
var props_seen: Dictionary = {}
var stairs_open := false
var stairs_index := 0
var stairs_feedback := ""
var active_stairs: Dictionary = {}
var waystone_open := false
var waystone_index := 0
var waystone_feedback := ""
var active_waystone: Dictionary = {}
## D-241: true enquanto o menu aberto é o destino do Waystone Scarab (consome só ao viajar).
var waystone_scarab := false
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
## Criador 2026-12-04: a aba CODEX troca entre DEMONS e SPELLS (Z). SPELLS lista só as magias já vistas.
var codex_mode := "demons"
## Codex de magias: aba de origem (Tab) e filtro de função (F).
var spell_origin: StringName = &"prayer"
var spell_function: StringName = &"all"
var _step_counter := 0
## D-143 (5): passos para a lua (persistidos a cada troca de fase e ao salvar).
var _moon_steps := 0
## D-143 (3.2 / 3.6): sala especial e armadilhas do estrato.
var special_room: Dictionary = {}
var traps: Array = []
var door_models: Array = []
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
## D-181: as Pictures do VX têm muita transparência ao redor (o Jack Frost do mercador
## ocupa só as linhas 76..122 de 216). Escalar a textura inteira deixava a figura pequena
## e "cortada" no piso. Cache por caminho para não refazer o scan a cada visita ao mapa.
static var _npc_alpha_regions: Dictionary = {}


## Retângulo dos pixels realmente desenhados na imagem do NPC.
static func _npc_alpha_region(tex: Texture2D) -> Rect2:
	# As figuras recortadas são texturas geradas, sem caminho: com a chave vazia uma pegava o
	# recorte da outra e saía cortada (D-195: NPC sempre de figura inteira).
	var key: Variant = tex.resource_path if not tex.resource_path.is_empty() else tex.get_instance_id()
	if _npc_alpha_regions.has(key):
		return _npc_alpha_regions[key]
	var full := Rect2(Vector2.ZERO, Vector2(tex.get_width(), tex.get_height()))
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var min_x := img.get_width()
	var min_y := img.get_height()
	var max_x := 0
	var max_y := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.02:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x + 1)
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y + 1)
	var region := full
	if max_x > min_x and max_y > min_y:
		region = Rect2(min_x, min_y, max_x - min_x, max_y - min_y)
	_npc_alpha_regions[key] = region
	return region


func _init() -> void:
	battle_scene = SurvivalData.BATTLE_SCENE


func _maze_rows() -> Array:
	var rows: Array = SurvivalState.maze_rows()
	# D-190: parede falsa fechada é parede (para andar, ver e no mapa).
	if SurvivalState.stratum() == WALLS.STRATUM:
		for wall: Dictionary in WALLS.for_seed(int(SurvivalState.data().get("seed", 1))):
			if not bool(_wall_state(String(wall.id)).open):
				var at: Vector2i = wall.cell
				var row := String(rows[at.y])
				rows[at.y] = row.substr(0, at.x) + "#" + row.substr(at.x + 1)
	return rows


func _build_world() -> void:
	if SurvivalState.stratum() == 2 and SurvivalState.uses_authored_second():
		_build_sanctuary()
		return
	if SurvivalState.stratum() == 3 and SurvivalState.uses_authored_second():
		_build_gilded_maw()
		return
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


func _build_gilded_maw() -> void:
	# Conserva a geometria, colisão visual e sprites do dungeon crawler; o nó temático
	# substitui somente materiais, fundo e marcos deste estrato.
	super._build_world()
	if viewport.get_child_count() <= 0:
		return
	var world := viewport.get_child(viewport.get_child_count() - 1) as Node3D
	if world == null:
		return
	_gilded_visual = GILDED_MAW_VISUAL.new()
	world.add_child(_gilded_visual)
	if not _gilded_visual.install(world, camera, parallax, cell):
		push_error("Could not install The Gilded Maw visual layer; exploration remains available.")
		_gilded_visual.queue_free()
		_gilded_visual = null


func _build_sanctuary() -> void:
	var world := Node3D.new()
	viewport.add_child(world)
	_build_camera(world)
	camera.position.z = 0.0
	for child in parallax.get_children():
		(child as CanvasItem).hide()
	var background := TextureRect.new()
	background.position = VIEW_POS - parallax.position
	background.size = Vector2(VIEW_SIZE)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parallax.add_child(background)
	_sanctuary_visual = SANCTUARY_VISUAL.new()
	world.add_child(_sanctuary_visual)
	if not _sanctuary_visual.install(camera, background, cell, SurvivalState.data()):
		push_error("Could not install the Sanctuary of the Other.")
		_sanctuary_visual.queue_free()
		_sanctuary_visual = null
	_build_enemy_sprites(world)


## D-129: além da silhueta do inimigo principal, cria 1 ou 2 sprites 2D verdes de Floater Eyes
## voando ao lado do humano ou Mazik que eles acompanham.
func _build_enemy_sprites(world: Node3D) -> void:
	_enemy_world = world
	super._build_enemy_sprites(world)
	_gild_treasure_sprites()
	_build_props(world)
	npc_sprites.clear()
	for npc in npcs:
		# D-193: quem pode entrar no grupo anda no mapa recortado (sem o quadrado do fundo do VX),
		# o Yoch amarelo e o Anúbis com a cor normal.
		var tex: Texture2D = _companion_texture(npc) if _is_cut_out(npc) else load(String(npc.picture))
		if tex == null:
			continue
		var sprite := Sprite3D.new()
		sprite.name = "Npc:%s" % _npc_key(npc)
		sprite.texture = tex
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.centered = true
		sprite.shaded = false
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# D-181: recorta a transparência e escala o personagem, não a folha inteira.
		var region := _npc_alpha_region(tex)
		sprite.region_enabled = true
		sprite.region_rect = region
		var fit := NPC_HEIGHT / (region.size.y * sprite.pixel_size)
		sprite.scale = Vector3(fit, fit, fit)
		sprite.position = Vector3(float(npc.cell.x), NPC_HEIGHT * 0.5, float(npc.cell.y))
		world.add_child(sprite)
		npc_sprites[_npc_key(npc)] = sprite
	floater_sprites.clear()
	for enemy in enemies.entries:
		_add_floater_eyes(world, String(enemy.id))
	_update_floater_sprites()


func _add_floater_eyes(world: Node3D, id: String) -> void:
	var count := SurvivalData.floater_eye_count(int(SurvivalState.data().get("seed", 1)), id, SurvivalState.stratum())
	var eye_tex: Texture2D = load(SurvivalData.FLOATER_EYE_PICTURE)
	if count <= 0 or eye_tex == null:
		return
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


## D-143 (7.5): o demônio tesouro tem contorno dourado em vez de vermelho (recolor do contorno).
func _gild_treasure_sprites(only: Array = []) -> void:
	var run_seed := int(SurvivalState.data().get("seed", 1))
	for enemy in (enemies.entries if only.is_empty() else only):
		var id := String(enemy.id)
		if not SurvivalFortune.is_treasure(run_seed, id):
			continue
		var sprite: Sprite3D = enemy_sprites.get(id)
		if sprite == null or sprite.texture == null:
			continue
		var img := sprite.texture.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.05 and c.r > 0.25 and c.r > c.g * 1.6 and c.r > c.b * 1.6:
					var gold := Color(GOLD_INK.r * c.r / maxf(c.r, 0.001), GOLD_INK.g * c.r / maxf(c.r, 0.001), GOLD_INK.b * c.r / maxf(c.r, 0.001), c.a)
					img.set_pixel(x, y, Color(GOLD_INK.r, GOLD_INK.g, GOLD_INK.b, c.a) if c.r > 0.6 else gold.darkened(0.4))
		sprite.texture = ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	super._process(delta)
	if _sanctuary_visual != null:
		_sanctuary_visual.advance(cell, delta)
	if _gilded_visual != null:
		_gilded_visual.advance(cell, delta)
	_pull_camera_from_rock(delta)
	_tick_world_fx(delta)
	_update_npc_sprites()
	_update_stairs_seal()
	_floater_time += delta
	_update_floater_sprites()
	_hide_props_underfoot()
	_tick_spawn(delta)
	_tick_fights(delta)
	_tick_crypt(delta)
	_tick_walls()


## D-188: o relógio corre só durante a exploração (menus, conversas, mapa e combate param).
func _tick_spawn(delta: float) -> void:
	# D-227 (criador 2026-12-02): o relógio NUNCA pausa (nem menus, conversas, mapa ou luta aberta).
	if not enemies_enabled or enemies == null:
		return
	_spawn_clock += delta
	if _spawn_clock >= SPAWN.interval(SurvivalFortune.moon_index(_moon_steps)):
		_spawn_clock = 0.0
		for _i in SPAWN.batch(SurvivalFortune.moon_index(_moon_steps)):
			spawn_enemy()
		# D-189: na Necrópole um ghoul surge no mesmo ritmo.
		if SurvivalState.stratum() == SurvivalData.GHOUL_STRATUM:
			spawn_ghoul()


# ------------------------------------------------------------------ D-198 a D-201: salas

var glyphs: Array = []
var crypts: Array = []
var crypt_models := {}
## Prova em andamento: {id, phase ("light" ou "choose"), order, t, left}.
var crypt_trial := {}
var after_talk := Callable()
var _calm_steps := 0
var _answer: Array[String] = []


func _remove_npc(npc: Dictionary) -> void:
	var figure: Node = npc_sprites.get(_npc_key(npc))
	if figure != null and is_instance_valid(figure):
		figure.queue_free()
	npc_sprites.erase(_npc_key(npc))
	for other in npcs.duplicate():
		if String(other.id) == String(npc.id):
			npcs.erase(other)


## `count` relíquias sorteadas; sem relíquia disponível vem Macca. Devolve o texto do prêmio.
func _grant_relics(count: int, salt: int) -> String:
	var got: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(int(SurvivalState.data().get("seed", 1))) + salt * 7907) % 2147483647
	for i in count:
		var drop := SurvivalRelics.roll(rng, SurvivalState.data().get("relics", []), meta().get("unlocked", []), 1)
		if drop.is_empty():
			SurvivalState.patch({"macca": int(SurvivalState.data().get("macca", 0)) + 50})
			got.append("+50M")
		else:
			SurvivalState.grant_relic(drop[0])
			SurvivalState.patch({"last_loot": drop[0]})
			got.append("RELIC %s" % SurvivalRelics.name_of(drop[0]))
	return ", ".join(got)


# --- D-198: Caderno do Peregrino

func notebook_state() -> Dictionary:
	var nb: Dictionary = SurvivalState.data().get("notebook", {})
	return {"told": bool(nb.get("told", false)), "found": (nb.get("found", []) as Array).duplicate(), "done": bool(nb.get("done", false))}


func use_notebook(npc: Dictionary) -> bool:
	var nb := notebook_state()
	if bool(nb.done):
		npc["pages"] = ["You kept the order. Walk in peace."]
	elif not bool(nb.told):
		nb.told = true
		SurvivalState.patch({"notebook": nb})
		npc["pages"] = NOTEBOOK.telling(int(SurvivalState.data().get("seed", 1)))
	elif (nb.found as Array).size() < glyphs.size():
		npc["pages"] = ["You have found %d of the %d marks. Come back with all of them." % [(nb.found as Array).size(), glyphs.size()]]
	else:
		_answer.clear()
		active_event = npc
		talking_npc = npc
		event_open = true
		event_index = 0
		event_feedback = "Tell me the order. First mark?"
		_show_picture(npc)
		_redraw()
		return true
	return super.talk()


func answer_notebook(symbol: String) -> void:
	_answer.append(symbol)
	var order := NOTEBOOK.order(int(SurvivalState.data().get("seed", 1)))
	if _answer.size() < order.size():
		event_feedback = "%s mark?  So far: %s" % [NOTEBOOK.ORDINALS[_answer.size()], ", ".join(_answer)]
		event_index = 0
		_redraw()
		return
	if Array(_answer) != order:
		_answer.clear()
		event_feedback = "That is not the order. Again: first mark?"
		event_index = 0
		_redraw()
		return
	var nb := notebook_state()
	nb.done = true
	SurvivalState.patch({"notebook": nb})
	var helped := bool(SurvivalState.data().get("pilgrim_helped", false))
	var prize := _grant_relics(1 + (NOTEBOOK.PILGRIM_BONUS if helped else 0), 161)
	close_event()
	show_notice("THE NOTEBOOK IS COMPLETE: %s." % prize, [], "chest")
	_sync_party_from_state()
	_autosave()
	_redraw()


## O glifo da parede que o jogador encara.
func glyph_here() -> Dictionary:
	for glyph: Dictionary in glyphs:
		if glyph.cell == cell and DIRS[facing] == glyph.dir:
			return glyph
	return {}


func examine_glyph(glyph: Dictionary) -> void:
	var nb := notebook_state()
	if not (nb.found as Array).has(String(glyph.id)):
		(nb.found as Array).append(String(glyph.id))
		SurvivalState.patch({"notebook": nb})
	show_notice("A mark on the wall: %s." % String(glyph.symbol))
	_autosave()


# --- D-199: Espelho de Cinzas

func open_mirror(npc: Dictionary) -> void:
	active_event = npc
	talking_npc = npc
	event_open = true
	event_index = 0
	event_feedback = "Who is superior?   Z: answer   X: leave"
	_show_picture(npc)
	_redraw()


## "I": +1 ATK e -1 em outro; "YOU": -1 ATK e +1 em outro. O SP total não muda. Uma vez por run.
func answer_mirror(npc: Dictionary, answer: String) -> bool:
	if bool(SurvivalState.data().get("mirror_done", false)) or not answer in ["i", "you"]:
		return false
	var other := MIRROR.other(int(SurvivalState.data().get("seed", 1)), answer)
	var gain := "atk" if answer == "i" else other
	var loss := other if answer == "i" else "atk"
	_trade(gain, loss)
	SurvivalState.patch({"mirror_done": true})
	_remove_npc(npc)
	close_event()
	show_notice("+1 %s  /  -1 %s" % [CONFESSION.label(gain), CONFESSION.label(loss)])
	_autosave()
	_redraw()
	return true


## +1 num atributo do Fallen e -1 noutro, pela run.
func _trade(gain: String, loss: String) -> void:
	var s := SurvivalState.data()
	var gains: Dictionary = (s.get("gains", {}) as Dictionary).duplicate()
	gains[gain] = int(gains.get(gain, 0)) + 1
	gains[loss] = int(gains.get(loss, 0)) - 1
	var hp := int(s.fallen_hp) + int(gain == "max_hp")
	var en := int(s.fallen_en) + int(gain == "max_en")
	SurvivalState.patch({"gains": gains})
	SurvivalState.patch({"fallen_hp": clampi(hp, 1, SurvivalState.fallen_max_hp()),
		"fallen_en": clampi(en, 0, SurvivalState.fallen_max_en())})
	_sync_party_from_state()


# --- D-200: Sarcófagos Sussurrantes

func crypt_done(id: String) -> bool:
	return (SurvivalState.data().get("sarcophagi_done", []) as Array).has(id)


## O sarcófago na própria casa ou na da frente: {id, index}.
func crypt_near() -> Dictionary:
	for at: Vector2i in [cell + DIRS[facing], cell]:
		if at != cell and not _can_reach_adjacent(cell, at):
			continue
		for crypt: Dictionary in crypts:
			var index: int = (crypt.cells as Array).find(at)
			if index >= 0:
				return {"id": String(crypt.id), "index": index}
	return {}


func _crypt_by_id(id: String) -> Dictionary:
	for crypt: Dictionary in crypts:
		if String(crypt.id) == id:
			return crypt
	return {}


func touch_crypt() -> void:
	var near := crypt_near()
	if near.is_empty():
		return
	if not crypt_trial.is_empty():
		if String(crypt_trial.phase) == "choose" and String(crypt_trial.id) == String(near.id):
			_end_crypt(int(near.index) == int(_crypt_by_id(near.id).truth))
		else:
			show_notice("Watch the light.", [], "risk")
		return
	if crypt_done(String(near.id)):
		show_notice("The sarcophagi are silent.")
		return
	# Uma tentativa por conjunto: gasta já ao começar.
	var done: Array = (SurvivalState.data().get("sarcophagi_done", []) as Array).duplicate()
	done.append(String(near.id))
	SurvivalState.patch({"sarcophagi_done": done})
	var crypt := _crypt_by_id(near.id)
	crypt_trial = {"id": String(near.id), "phase": "light", "t": 0.0, "left": CRYPT.CHOOSE_SECONDS,
		"order": CRYPT.light_order(int(SurvivalState.data().get("seed", 1)), crypt)}
	show_notice("One of them speaks. Watch where the light goes FIRST.", [], "risk")
	_light_crypt(int(crypt_trial.order[0]))
	_autosave()


func _light_crypt(index: int) -> void:
	var tombs: Array = crypt_models.get(String(crypt_trial.get("id", "")), [])
	for i in tombs.size():
		CRYPT.light(tombs[i], i == index)


func _tick_crypt(delta: float) -> void:
	if crypt_trial.is_empty() or encounter_pending or _is_modal_open():
		return
	if String(crypt_trial.phase) == "light":
		crypt_trial.t = float(crypt_trial.t) + delta
		var step := int(float(crypt_trial.t) / CRYPT.LIGHT_STEP)
		if step < (crypt_trial.order as Array).size():
			_light_crypt(int(crypt_trial.order[step]))
		else:
			_light_crypt(-1)
			crypt_trial.phase = "choose"
			show_notice("CHOOSE THE ONE THAT SPOKE.", [], "risk")
			_redraw()
		return
	var shown := int(ceil(float(crypt_trial.left)))
	crypt_trial.left = float(crypt_trial.left) - delta
	if float(crypt_trial.left) <= 0.0:
		_end_crypt(false)
	elif int(ceil(float(crypt_trial.left))) != shown:
		_redraw()


## Certo: uma relíquia. Errado ou sem tempo: um demônio elite ataca.
func _end_crypt(right: bool) -> void:
	var id := String(crypt_trial.id)
	_light_crypt(-1)
	crypt_trial = {}
	if right:
		show_notice("The voice thanks you: %s." % _grant_relics(1, 163 + absi(id.hash()) % 1000), [], "chest")
		_sync_party_from_state()
		_autosave()
		_redraw()
		return
	trigger_world_fx("trap")
	show_notice("The wrong tomb opens!", [], "trap")
	_redraw()
	_begin_battle({"id": CRYPT.foe_id(int(SurvivalState.data().get("seed", 1)), id)})


# --- D-201: Sacerdote Silencioso

func priest_listens() -> bool:
	return SurvivalFortune.moon_index(_moon_steps) == SurvivalFortune.MOON_NEW or _calm_steps >= PRIEST.CALM_STEPS


## Humanos do grupo (o Yoch conta) que ainda podem aprender alguma reza.
func priest_pupils() -> Array:
	return SurvivalState.party().filter(func(m: Dictionary) -> bool:
			return SurvivalAllies.prays(m) and not PRIEST.unknown(m).is_empty())


func priest_teaches(npc: Dictionary) -> void:
	var pupils := priest_pupils()
	if pupils.size() > 1:
		active_event = npc
		talking_npc = npc
		event_open = true
		event_index = 0
		event_feedback = "Who will receive the prayer?   Z: choose   X: leave"
		_show_picture(npc)
		_redraw()
	elif pupils.size() == 1:
		teach_pupil(npc, String(pupils[0].uid))
	else:
		var prayer := PRIEST.scroll_prayer(int(SurvivalState.data().get("seed", 1)), String(npc.id))
		var scrolls: Array = (SurvivalState.data().get("papyri", []) as Array).duplicate()
		scrolls.append(prayer)
		SurvivalState.patch({"papyri": scrolls})
		_priest_leaves(npc, "The priest gives you the %s." % PRIEST.scroll_name(prayer))


func teach_pupil(npc: Dictionary, uid: String) -> bool:
	var m := SurvivalState.find_member(uid)
	if m.is_empty() or not SurvivalAllies.prays(m) or PRIEST.unknown(m).is_empty() \
			or (SurvivalState.data().get("priests_done", []) as Array).has(String(npc.id)):
		return false
	var prayer := PRIEST.lesson(int(SurvivalState.data().get("seed", 1)), String(npc.id), m)
	_learn(m, prayer)
	_priest_leaves(npc, "%s learns %s." % [String(m.name), prayer.to_upper()])
	return true


func _learn(m: Dictionary, prayer: String) -> void:
	var spells: Array = (m.get("spells", []) as Array).duplicate()
	spells.append(prayer)
	SurvivalState.update_member(String(m.uid), {"spells": spells})
	_sync_party_from_state()


func _priest_leaves(npc: Dictionary, text: String) -> void:
	var done: Array = (SurvivalState.data().get("priests_done", []) as Array).duplicate()
	done.append(String(npc.id))
	SurvivalState.patch({"priests_done": done})
	_remove_npc(npc)
	close_event()
	show_notice(text)
	_autosave()
	_redraw()


## Posição, entre as unidades do menu, do primeiro humano que pode aprender `prayer` (-1 = nenhum).
func _first_learner(prayer: String) -> int:
	var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
	for i in units.size():
		var m: Dictionary = units[i].get("member", {})
		if not m.is_empty() and SurvivalAllies.prays(m) and PRIEST.unknown(m).has(prayer):
			return i
	return -1


## O papiro só serve em humano; consumido, ensina a reza.
func use_papyrus(prayer: String, uid: String) -> String:
	var scrolls: Array = (SurvivalState.data().get("papyri", []) as Array).duplicate()
	var m: Dictionary = {} if uid.is_empty() else SurvivalState.find_member(uid)
	if not scrolls.has(prayer):
		return "No %s in the bag." % PRIEST.scroll_name(prayer)
	if m.is_empty() or not SurvivalAllies.prays(m):
		return "NO EFFECT — only a human can read it; papyrus kept."
	if not PRIEST.unknown(m).has(prayer):
		return "NO EFFECT — %s cannot learn it; papyrus kept." % String(m.name)
	scrolls.erase(prayer)
	SurvivalState.patch({"papyri": scrolls})
	_learn(m, prayer)
	menu_index = clampi(menu_index, 0, menu_rows().size() - 1)
	return "%s learns %s." % [String(m.name), prayer.to_upper()]


func _menu_info(id: String) -> String:
	if id.begins_with("papyrus:"):
		return "Teaches %s to a human. Consumed." % id.get_slice(":", 1).to_upper()
	return String(SurvivalData.shop_item(id).info)


# ------------------------------------------------------------------ D-197: o sino

var bells: Array = []
var bell_models := {}
var bell_open := false
var bell_hits := 0
var bell_bar: Control
var _bell := {}
var _bell_message := ""


func bell_rung(id: String) -> bool:
	return (SurvivalState.data().get("bells_rung", []) as Array).has(id)


## O sino na própria casa ou na casa à frente.
func bell_near() -> Dictionary:
	for bell: Dictionary in bells:
		if bell.cell == cell:
			return bell
	for bell: Dictionary in bells:
		if bell.cell == cell + DIRS[facing] and _can_reach_adjacent(cell, bell.cell):
			return bell
	return {}


func start_bell(bell: Dictionary) -> void:
	if bell_rung(String(bell.id)):
		show_notice("The bell is silent.")
		return
	_bell = bell
	bell_open = true
	bell_hits = 0
	_bell_message = "Stop the marker at the center, %d times in a row." % BELL.STRIKES
	if bell_bar == null or not is_instance_valid(bell_bar):
		bell_bar = BELL.BAR.new()
		_overlay_layer.add_child(bell_bar)
		bell_bar.finished.connect(_on_bell_bar)
		# O mundo recebe o Z e repassa à barra.
		bell_bar.set_process_unhandled_input(false)
	bell_bar.place(BELL.BAR_RECT, "attack")
	_swing_bar()
	_redraw()


func _swing_bar() -> void:
	if not bell_open:
		return
	bell_bar.configure(BattleMath.POINT_HALF_WIDTH)
	bell_bar.start(BattleMath.RHYTHM_FIXED_SECONDS)


func strike_bell() -> void:
	if bell_open and bell_bar != null:
		bell_bar.press()


## Só o centro conta; qualquer outra coisa zera a contagem e a barra recomeça na hora.
func _on_bell_bar(result: int) -> void:
	if not bell_open:
		return
	if result == BattleMath.RhythmResult.POINT:
		bell_hits += 1
		BELL.swing(bell_models.get(String(_bell.id)))
		_bell_message = "The bell tolls."
	else:
		bell_hits = 0
		_bell_message = "Off the beat. Start again."
	if bell_hits >= BELL.STRIKES:
		_finish_bell()
		return
	_redraw()
	_swing_bar.call_deferred()


func close_bell() -> void:
	if not bell_open:
		return
	bell_open = false
	bell_hits = 0
	bell_bar.stop_chain()
	_up_needs_release = true
	_redraw()


## A zona inteira do sino (salas e passagens) é desenhada no mapa.
func _finish_bell() -> void:
	var zone := String(_bell.zone)
	var rung: Array = (SurvivalState.data().get("bells_rung", []) as Array).duplicate()
	rung.append(String(_bell.id))
	SurvivalState.patch({"bells_rung": rung})
	for y in grid.size():
		for x in String(grid[y]).length():
			var c := Vector2i(x, y)
			if not is_wall(c) and String(SurvivalProps.necropole_zone_of(c).code) == zone:
				map_seen[c] = true
	close_bell()
	feedback("THE BELL TOLLS: zone %s is drawn on your map." % zone, [], "bell")
	_autosave()
	automap.queue_redraw()
	_redraw()


func _draw_bell_panel() -> void:
	_panel(BELL.PANEL_RECT, GOLD_INK)
	var cx := BELL.PANEL_RECT.get_center().x
	_text(bold_font(), "%s   %d/%d" % [BELL.NAME, bell_hits, BELL.STRIKES], cx, BELL.PANEL_RECT.position.y + 20, 13, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, _bell_message, cx, BELL.PANEL_RECT.position.y + 40, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "Z: strike   X: let go", cx, BELL.PANEL_RECT.end.y - 10, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)


## Marcador de sino nos mapas.
func _draw_bell_mark(canvas: CanvasItem, at: Rect2, bell: Dictionary) -> void:
	var s := at.size.x
	var o := at.position
	var ink := _map_ink(BELL.MAP_INK, bell_rung(String(bell.id)))
	canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.38, 0.16) * s, o + Vector2(0.62, 0.16) * s,
			o + Vector2(0.72, 0.62) * s, o + Vector2(0.88, 0.76) * s, o + Vector2(0.12, 0.76) * s, o + Vector2(0.28, 0.62) * s]), ink)
	canvas.draw_rect(Rect2(o + Vector2(0.42, 0.78) * s, Vector2(0.16, 0.12) * s), ink)
	if bell_rung(String(bell.id)):
		_draw_used_mark(canvas, at)


# ------------------------------------------------------------------ D-196: confessionário

var confession_pending := false


func _confession(npc: Dictionary) -> Dictionary:
	return CONFESSION.offer(int(SurvivalState.data().get("seed", 1)), String(npc.id))


## A perda é sorteada e avisada antes de o jogador escolher.
func open_confession(npc: Dictionary) -> void:
	active_event = npc
	talking_npc = npc
	event_open = true
	event_index = 0
	event_feedback = "I will take 1 %s from you. Choose what you receive.  Z: confirm  X: leave" % CONFESSION.label(String(_confession(npc).loss))
	_show_picture(npc)
	_redraw()


## +1 no atributo escolhido, -1 no sorteado, pela run; o confessor atende uma só vez.
func confess(npc: Dictionary, gain: String) -> bool:
	var offer := _confession(npc)
	var s := SurvivalState.data()
	var used: Array = (s.get("confessions", []) as Array).duplicate()
	if used.has(String(npc.id)) or not (offer.gains as Array).has(gain):
		return false
	var loss := String(offer.loss)
	var gains: Dictionary = (s.get("gains", {}) as Dictionary).duplicate()
	gains[gain] = int(gains.get(gain, 0)) + 1
	gains[loss] = int(gains.get(loss, 0)) - 1
	used.append(String(npc.id))
	var hp := int(s.fallen_hp) + int(gain == "max_hp")
	var en := int(s.fallen_en) + int(gain == "max_en")
	SurvivalState.patch({"gains": gains, "confessions": used})
	SurvivalState.patch({"fallen_hp": clampi(hp, 1, SurvivalState.fallen_max_hp()),
		"fallen_en": clampi(en, 0, SurvivalState.fallen_max_en())})
	for other in npcs.duplicate():
		if String(other.id) == String(npc.id):
			npcs.erase(other)
	var figure: Node = npc_sprites.get(_npc_key(npc))
	if figure != null and is_instance_valid(figure):
		figure.queue_free()
	npc_sprites.erase(_npc_key(npc))
	close_event()
	show_notice("+1 %s  /  -1 %s" % [CONFESSION.label(gain), CONFESSION.label(loss)])
	_sync_party_from_state()
	_autosave()
	_redraw()
	return true


# ------------------------------------------------------------------ D-190: paredes falsas

## Paredes falsas do estrato: {id, cell, kind}.
var false_walls: Array = []
var wall_models := {}
var _pendulums: Array[Node] = []


func _wall_state(id: String) -> Dictionary:
	var all: Dictionary = SurvivalState.data().get("false_walls", {})
	var state: Dictionary = all.get(id, {})
	return {"bumps": int(state.get("bumps", 0)), "revealed": bool(state.get("revealed", false)),
		"open": bool(state.get("open", false))}


func _set_wall_state(id: String, state: Dictionary) -> void:
	var all: Dictionary = (SurvivalState.data().get("false_walls", {}) as Dictionary).duplicate(true)
	all[id] = state
	SurvivalState.patch({"false_walls": all})


## A parede falsa fechada logo à frente do jogador.
func wall_ahead() -> Dictionary:
	var at: Vector2i = cell + DIRS[facing]
	for wall: Dictionary in false_walls:
		if wall.cell == at and not bool(_wall_state(String(wall.id)).open):
			return wall
	return {}


## Bater: na terceira vez a parede se mostra falsa.
func _clash() -> void:
	super._clash()
	var wall := wall_ahead()
	if wall.is_empty():
		return
	var state := _wall_state(String(wall.id))
	if bool(state.revealed):
		return
	state.bumps = mini(WALLS.BUMPS, int(state.bumps) + 1)
	_set_wall_state(String(wall.id), state)
	if int(state.bumps) >= WALLS.BUMPS:
		reveal_wall(wall)


func reveal_wall(wall: Dictionary) -> bool:
	var id := String(wall.id)
	var state := _wall_state(id)
	if bool(state.revealed) or bool(state.open):
		return false
	state.revealed = true
	_set_wall_state(id, state)
	_show_wall_cracks(id, true)
	show_notice("A FALSE WALL! Face it and press Z to open it.", [], "wall")
	automap.queue_redraw()
	_redraw()
	return true


## Z numa parede já revelada: o bloco some; atrás há a passagem ou o baú.
func open_wall(wall: Dictionary) -> void:
	var id := String(wall.id)
	var state := _wall_state(id)
	state.open = true
	_set_wall_state(id, state)
	var model: Node3D = wall_models.get(id)
	if model != null and is_instance_valid(model):
		if is_inside_tree():
			var tw := create_tween()
			tw.tween_property(model, "position:y", model.position.y - 1.4, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void:
				if is_instance_valid(model):
					model.queue_free())
		else:
			model.queue_free()
	wall_models.erase(id)
	var at: Vector2i = wall.cell
	var row := String(grid[at.y])
	grid[at.y] = row.substr(0, at.x) + "." + row.substr(at.x + 1)
	if String(wall.kind) == "reward":
		var chest := WALLS.chest(wall)
		chests.append(chest)
		if _enemy_world != null and is_instance_valid(_enemy_world):
			var stone := ShaderMaterial.new()
			stone.shader = NECROPOLE_VISUAL.STONE_SHADER
			stone.set_shader_parameter("azul_chumbo", 0.88)
			_add_chest_beam(_spawn_prop(_enemy_world, chest, CHEST_RARE_MODEL, stone))
		feedback("Behind the false wall: a golden chest.", [], "wall")
	else:
		feedback("The false wall opens a passage.", [], "wall")
	_map_cell(cell)
	_autosave()
	automap.queue_redraw()
	_redraw()


## A luz pendular revela a parede quando passa nela com o jogador a até 3 casas.
func _tick_walls() -> void:
	if false_walls.is_empty() or encounter_pending or _is_modal_open():
		return
	for wall: Dictionary in false_walls:
		var state := _wall_state(String(wall.id))
		if bool(state.revealed) or bool(state.open):
			continue
		var gap: Vector2i = wall.cell - cell
		if absi(gap.x) + absi(gap.y) > WALLS.LIGHT_REACH:
			continue
		if _pendulums.is_empty() or not is_instance_valid(_pendulums[0]):
			_pendulums.assign(viewport.find_children("*", "SpotLight3D", true, false))
		for lamp: SpotLight3D in _pendulums:
			if WALLS.lamp_hits(lamp, wall.cell):
				reveal_wall(wall)
				break


## O jogador já passou ao lado da parede?
func wall_passed(wall: Dictionary) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if visited.has(wall.cell + Vector2i(dx, dy)):
				return true
	return false


## O NPC marca a parede dele, se o jogador já passou por lá. Devolve a fala.
func use_hint(npc: Dictionary) -> String:
	for wall: Dictionary in false_walls:
		if String(wall.id) != String(npc.get("wall", "")):
			continue
		var state := _wall_state(String(wall.id))
		if bool(state.revealed) or bool(state.open):
			return "You already found the false wall I know of."
		if wall_passed(wall):
			reveal_wall(wall)
			return "You walked past a wall that is no wall. I marked it on your map."
		return "I know a wall that is no wall, where you have not walked yet. Come back after."
	return "..."


## Bloco de rocha que fecha a casa, com a mesma pedra e o mesmo tom das paredes da maquete.
func _spawn_false_wall(world: Node3D, at: Vector2i, stone: ShaderMaterial) -> Node3D:
	# O grão segue a origem da maquete, como nas paredes dela, para o bloco não se entregar.
	var wall_stone := stone.duplicate() as ShaderMaterial
	wall_stone.set_shader_parameter("offset_world", Vector3(SurvivalStrata.NECROPOLE.ORIGIN.x, 0.0, SurvivalStrata.NECROPOLE.ORIGIN.y))
	var block := MODELS.spawn(world, "false_wall", Vector3(at.x, 0.0, at.y), wall_stone)
	block.name = "FalseWall_%d_%d" % [at.x, at.y]
	(block.find_child("Cracks", true, false) as Node3D).visible = false
	return block


func _show_wall_cracks(id: String, on: bool) -> void:
	var model: Node3D = wall_models.get(id)
	if model != null and is_instance_valid(model):
		(model.find_child("Cracks", true, false) as Node3D).visible = on


## Marcador de rachadura nos mapas.
func _draw_wall_mark(canvas: CanvasItem, at: Rect2, used := false) -> void:
	var s := at.size.x
	var o := at.position
	var ink := _map_ink(WALL_MAP_INK, used)
	canvas.draw_rect(at.grow(-s * 0.06), Color(ink, 0.28))
	canvas.draw_polyline(PackedVector2Array([o + Vector2(0.62, 0.08) * s, o + Vector2(0.36, 0.40) * s,
			o + Vector2(0.62, 0.60) * s, o + Vector2(0.38, 0.92) * s]), ink, maxf(1.0, s * 0.13))


# ------------------------------------------------------------------ D-194: postos

## O posto à frente do jogador (parado diante dele, olhando para o vão).
func post_ahead() -> Dictionary:
	if SurvivalState.stratum() != 1:
		return {}
	return POSTS.facing_post(cell, DIRS[facing])


## PROTÓTIPO 3D (criador 2026-12-02): animação e efeito 3D no vão do túmulo (luz, coluna de luz, partículas, tremor).
func _post_fx(post: Dictionary, kind: String) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var pivot := camera.get_parent()
	var world := (pivot.get_parent() if pivot != null else null) as Node3D
	if world != null:
		SurvivalPostFx.play(world, camera, Vector3(float(post.cell.x), 0.0, float(post.cell.y)), kind)


## Z de frente: 50% recompensa, 50% armadilha; cada posto só uma vez por run.
func use_post(post: Dictionary) -> Dictionary:
	var s := SurvivalState.data()
	var id := String(post.id)
	var used: Array = (s.get("posts_used", []) as Array).duplicate()
	if used.has(id):
		_post_fx(post, "empty")
		show_notice("THE TOMB is empty.")
		return {}
	used.append(id)
	SurvivalState.patch({"posts_used": used})
	var seed := int(s.get("seed", 1))
	var result: Dictionary = POSTS.roll(seed, id)
	if result.kind == "relic":
		var rng := RandomNumberGenerator.new()
		rng.seed = (absi(seed) + absi(id.hash()) + 157) % 2147483647
		var drop := SurvivalRelics.roll(rng, s.get("relics", []), meta().get("unlocked", []), 1)
		if drop.is_empty():
			result.kind = "macca"
		else:
			SurvivalState.grant_relic(drop[0])
			SurvivalState.patch({"last_loot": drop[0]})
			show_notice("THE TOMB: relic %s." % SurvivalRelics.name_of(drop[0]), [], "chest")
	_post_fx(post, String(result.kind))
	match String(result.kind):
		"heal":
			_post_heal()
			trigger_world_fx("heal")
			show_notice("THE TOMB: the party recovers %d HP and %d EN." % [POSTS.HEAL, POSTS.HEAL], [], "heal")
		"macca":
			SurvivalState.patch({"macca": int(SurvivalState.data().get("macca", 0)) + POSTS.MACCA})
			show_notice("THE TOMB: you find %dM." % POSTS.MACCA, [], "chest")
		"first":
			SurvivalState.patch({"foes_first_next": true})
			trigger_world_fx("trap")
			show_notice("TRAP! The foes will move first in your next battle.", [], "trap")
		"wound":
			_cut_party_hp(POSTS.DAMAGE)
			trigger_world_fx("trap")
			show_notice("TRAP! The party loses 10% HP.", [], "trap")
		"foe":
			trigger_world_fx("trap")
			show_notice("TRAP! A demon was waiting inside.", [], "trap")
			_redraw()
			_begin_battle({"id": POSTS.foe_id(seed, id)})
			return result
	_sync_party_from_state()
	_redraw()
	return result


## +20 HP e +20 EN em todos os que estão de pé.
func _post_heal() -> void:
	var s := SurvivalState.data()
	var members := SurvivalState.party().duplicate(true)
	for m: Dictionary in members:
		if bool(m.get("down", false)):
			continue
		m.hp = mini(SurvivalState.member_max_hp(m), SurvivalState.member_hp(m) + POSTS.HEAL)
		var top := SurvivalState.member_stats(m).max_en
		if top > 0:
			m.en = mini(top, maxi(0, int(m.get("en", 0))) + POSTS.HEAL)
	SurvivalState.patch({"party": members,
		"fallen_hp": mini(SurvivalState.fallen_max_hp(), int(s.fallen_hp) + POSTS.HEAL),
		"fallen_en": mini(SurvivalState.fallen_max_en(), int(s.fallen_en) + POSTS.HEAL)})
	_sync_party_from_state()


## Tira `share` do HP máximo de todos os que estão de pé, sem derrubar ninguém.
func _cut_party_hp(share: float) -> void:
	var s := SurvivalState.data()
	var cut := func(top: int) -> int: return maxi(1, int(ceil(float(top) * share)))
	var members := SurvivalState.party().duplicate(true)
	for m: Dictionary in members:
		if not bool(m.get("down", false)):
			m.hp = maxi(1, SurvivalState.member_hp(m) - int(cut.call(SurvivalState.member_max_hp(m))))
	SurvivalState.patch({"party": members,
		"fallen_hp": maxi(1, int(s.fallen_hp) - int(cut.call(SurvivalState.fallen_max_hp())))})
	_sync_party_from_state()


## Posto já visto (a frente dele apareceu na tela).
func post_seen(post: Dictionary) -> bool:
	var front: Vector2i = post.cell + Vector2i.DOWN
	return map_seen.has(front) or visited.has(front) or map_seen.has(post.cell) or visited.has(post.cell)


## Marcador de arco (dois pilares e a verga).
func _draw_post_mark(canvas: CanvasItem, at: Rect2, post: Dictionary) -> void:
	var ink := _map_ink(POST_INK, (SurvivalState.data().get("posts_used", []) as Array).has(String(post.id)))
	var box := at.grow(-at.size.x * 0.18)
	var thick := maxf(1.0, at.size.x * 0.14)
	canvas.draw_rect(Rect2(box.position, Vector2(box.size.x, thick)), ink)
	canvas.draw_rect(Rect2(box.position, Vector2(thick, box.size.y)), ink)
	canvas.draw_rect(Rect2(Vector2(box.end.x - thick, box.position.y), Vector2(thick, box.size.y)), ink)
	if (SurvivalState.data().get("posts_used", []) as Array).has(String(post.id)):
		_draw_used_mark(canvas, at)


## Sarcófago já visto (ou já usado, que implica visto).
func crypt_seen(crypt: Dictionary, at: Vector2i) -> bool:
	return map_seen.has(at) or visited.has(at) or crypt_done(String(crypt.id))


## Criador 2026-11-30: um caixão de seis lados em cada sarcófago, na cor do túmulo.
func _draw_crypt_mark(canvas: CanvasItem, at: Rect2, crypt: Dictionary) -> void:
	var s := at.size.x
	var o := at.position
	var used := crypt_done(String(crypt.id))
	canvas.draw_colored_polygon(PackedVector2Array([o + Vector2(0.38, 0.10) * s, o + Vector2(0.62, 0.10) * s,
			o + Vector2(0.76, 0.34) * s, o + Vector2(0.64, 0.90) * s, o + Vector2(0.36, 0.90) * s,
			o + Vector2(0.24, 0.34) * s]), _map_ink(POST_INK, used))
	if used:
		_draw_used_mark(canvas, at)


func glyph_examined(glyph: Dictionary) -> bool:
	return (notebook_state().found as Array).has(String(glyph.id))


## Marca de parede já vista (ou já examinada, que implica vista).
func glyph_seen(glyph: Dictionary) -> bool:
	return map_seen.has(glyph.cell) or visited.has(glyph.cell) or glyph_examined(glyph)


## Criador 2026-11-30: um olho em cada marca de parede do caderno, na cor do túmulo.
func _draw_glyph_mark(canvas: CanvasItem, at: Rect2, glyph: Dictionary) -> void:
	var s := at.size.x
	var o := at.position
	var used := glyph_examined(glyph)
	var ink := _map_ink(POST_INK, used)
	var lids := PackedVector2Array()
	for lid: Array in [[Vector2(0.12, 0.5), Vector2(0.5, 0.1), Vector2(0.88, 0.5)],
			[Vector2(0.88, 0.5), Vector2(0.5, 0.9), Vector2(0.12, 0.5)]]:
		for i in 9:
			var k := float(i) / 8.0
			var a: Vector2 = (lid[0] as Vector2).lerp(lid[1], k)
			var b: Vector2 = (lid[1] as Vector2).lerp(lid[2], k)
			lids.append(o + a.lerp(b, k) * s)
	canvas.draw_polyline(lids, ink, maxf(1.0, s * 0.12))
	canvas.draw_rect(Rect2(o + Vector2(0.4, 0.4) * s, Vector2(0.2, 0.2) * s), ink)
	if used:
		_draw_used_mark(canvas, at)


## Criador 2026-11-30: os reutilizáveis (escadas, curandeiro, NPCs de pista) ganham a marca depois
## da primeira interação. A lista só é criada no save quando há o que guardar (saves antigos valem).
func _touch_id(id: String) -> String:
	return "s%d_touch_%s" % [SurvivalState.stratum(), id]


func touched(id: String) -> bool:
	return (SurvivalState.data().get("map_touched", []) as Array).has(_touch_id(id))


func _touch(id: String) -> void:
	if touched(id):
		return
	var list: Array = (SurvivalState.data().get("map_touched", []) as Array).duplicate()
	list.append(_touch_id(id))
	SurvivalState.patch({"map_touched": list})


## Cor do ícone no mapa: escurecida quando o local já foi usado.
func _map_ink(col: Color, used: bool) -> Color:
	return col.darkened(USED_DIM) if used else col


## Criador 2026-11-30: marca de "já usado" nos dois mapas: o ícone mantém a cor e ganha um ✓ verde.
func _draw_used_mark(canvas: CanvasItem, at: Rect2) -> void:
	var s := at.size.x
	var o := at.position
	var line := PackedVector2Array([o + Vector2(0.42, 0.68) * s, o + Vector2(0.60, 0.86) * s,
			o + Vector2(0.94, 0.44) * s])
	canvas.draw_polyline(line, USED_OUTLINE_INK, maxf(2.0, s * 0.28))
	canvas.draw_polyline(line, GREEN_INK, maxf(1.0, s * 0.13))


## NPCs já resolvidos neste estrato (saem de `npcs`, mas o ícone fica no mapa com a marca).
## Quem foi usado já foi visto: não depende de `npc_seen`, que não vai para o save.
func used_npc_marks() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var st := SurvivalState.stratum()
	var run_seed := int(s.get("seed", 1))
	var authored := SurvivalState.uses_authored_second()
	var lay := SurvivalStrata.layout(run_seed, st, authored)
	var events_done: Array = s.get("events_done", [])
	var recruits_done: Array = s.get("recruits_done", [])
	var out: Array[Dictionary] = []
	for ev: Dictionary in lay.events:
		if events_done.has(String(ev.id)):
			out.append({"id": String(ev.id), "cell": ev.cell, "event": true})
	var wanderer: Dictionary = lay.get("wanderer", {})
	if not wanderer.is_empty() and ((s.get("wanderers_done", []) as Array).has(String(wanderer.id))
			or events_done.has(String(wanderer.id))):
		out.append({"id": String(wanderer.id), "cell": wanderer.cell, "event": true})
	var pid := "s%d_pilgrim" % st
	var pcell: Vector2i = lay.get("pilgrim_cell", Vector2i(-1, -1))
	if events_done.has(pid) and pcell != Vector2i(-1, -1):
		out.append({"id": pid, "cell": pcell, "event": true})
	for stone_npc: Dictionary in lay.get("stone_npcs", []):
		var rec := SurvivalState.stone_record(String(stone_npc.id))
		if not rec.is_empty() and bool(rec.get("done", false)):
			out.append({"id": String(stone_npc.id), "cell": stone_npc.cell, "event": true})
	if st == 1:
		if bool(notebook_state().done):
			out.append({"id": "s1_oldpilgrim", "cell": NOTEBOOK.sanctuary_cell(lay), "event": false})
		if not (lay.get("mirror", {}) as Dictionary).is_empty() and bool(s.get("mirror_done", false)):
			out.append({"id": String(lay.mirror.id), "cell": lay.mirror.cell, "event": false})
		for priest: Dictionary in lay.get("priests", []):
			if (s.get("priests_done", []) as Array).has(String(priest.id)):
				out.append({"id": String(priest.id), "cell": priest.cell, "event": false})
	for confessor: Dictionary in lay.get("confessors", []):
		if (s.get("confessions", []) as Array).has(String(confessor.id)):
			out.append({"id": String(confessor.id), "cell": confessor.cell, "event": false})
	for e: Dictionary in SurvivalAllies.encounters(run_seed, st, authored):
		if recruits_done.has(String(e.id)):
			out.append({"id": String(e.id), "cell": e.cell, "event": false})
	for role: String in ["yoch", "anubis", "fallen"]:
		if not recruits_done.has("s%d_%s" % [st, role]):
			continue
		var spot: Vector2i = SurvivalAllies.yoch_cell(run_seed, st, authored) if role == "yoch" \
				else SurvivalAllies.anubis_cell(run_seed, st, authored)
		out.append({"id": role, "cell": spot, "event": false})
	for npc: Dictionary in npcs:
		if String(npc.get("role", "")) in ["sanctuary", "hint"] and touched(String(npc.id)):
			out.append({"id": String(npc.id), "cell": npc.cell, "event": false})
	return out


# ------------------------------------------------------------------ D-189: ghouls

## Registros dos surgidos que continuam no estrato, com a briga em andamento de cada um.
func _live_records() -> Array:
	var cleared: Array = SurvivalState.data().get("cleared_instances", [])
	var out: Array = []
	for record: Dictionary in SurvivalState.data().get("spawned", []):
		if cleared.has(String(record.id)):
			continue
		var kept := record.duplicate()
		kept.erase("fight")
		kept.erase("left")
		var entry := _enemy_by_id(String(record.id))
		if entry.is_empty() and record.has("fight"):
			# Fora do mapa só por instantes (a batalha abriu): a briga continua como estava.
			kept = record.duplicate()
		elif entry.has("fight"):
			kept["fight"] = String(entry.fight)
			if entry.has("fight_left"):
				kept["left"] = float(entry.fight_left)
		out.append(kept)
	return out


func _enemy_by_id(id: String) -> Dictionary:
	if enemies != null:
		for enemy in enemies.entries:
			if String(enemy.id) == id:
				return enemy
	return {}


## Um inimigo surgido que ainda pode ser caçado ou entrar numa briga.
func _is_prey(enemy: Dictionary) -> bool:
	return not enemy.is_empty() and not bool(enemy.get("ghoul", false)) and not bool(enemy.get("warden", false)) \
			and not enemy.has("fight") and int(enemy.get("stun", 0)) <= 0


## Ghoul encostado num inimigo surgido: o inimigo para de caçar o jogador e os dois brigam.
func _engage_ghouls() -> void:
	if enemies == null:
		return
	for ghoul in enemies.entries:
		if not bool(ghoul.get("ghoul", false)) or ghoul.has("fight") or int(ghoul.get("stun", 0)) > 0:
			continue
		for d in DIRS:
			var other: Dictionary = enemies.at(ghoul.cell + d)
			if _is_prey(other) and _can_step(ghoul.cell, other.cell):
				ghoul["fight"] = String(other.id)
				ghoul["fight_left"] = GHOUL_FIGHT_SECONDS
				other["fight"] = String(ghoul.id)
				other["alert"] = false
				break


## Cada ghoul livre dá uma casa na direção do alvo mais próximo a pé (o jogador ou um inimigo
## surgido), em qualquer distância. Devolve o ghoul que alcançou o jogador.
func _move_ghouls() -> Dictionary:
	var hunters: Array = enemies.entries.filter(func(e: Dictionary) -> bool:
			return bool(e.get("ghoul", false)) and not e.has("fight") and int(e.get("stun", 0)) <= 0)
	if hunters.is_empty():
		return {}
	var safe := SurvivalStrata.sanctuary_zone(SurvivalState.stratum(), SurvivalState.uses_authored_second())
	# Distância a pé até o alvo mais próximo, calculada uma vez para todos os ghouls.
	var dist := {}
	var queue: Array[Vector2i] = []
	if not safe.has_point(cell):
		dist[cell] = 0
		queue.append(cell)
	for enemy in enemies.entries:
		if _is_prey(enemy):
			dist[enemy.cell] = 0
			queue.append(enemy.cell)
	var head := 0
	while head < queue.size():
		var at := queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = at + d
			if not dist.has(n) and _can_step(at, n) and not safe.has_point(n) and npc_at(n).is_empty():
				dist[n] = int(dist[at]) + 1
				queue.append(n)
	for ghoul in hunters:
		var from: Vector2i = ghoul.cell
		if not dist.has(from):
			continue
		for d in DIRS:
			var n: Vector2i = from + d
			if not dist.has(n) or int(dist[n]) >= int(dist[from]) or not _can_step(from, n) \
					or not enemies.at(n).is_empty():
				continue
			ghoul.cell = n
			if n == cell:
				return ghoul
			break
	return {}


## A briga corre no mesmo relógio do surgimento; ao fim dos 4 s o ghoul morre.
func _tick_fights(delta: float) -> void:
	if enemies == null:
		return
	var fighting := false
	var over: Array = []
	var running := enemies_enabled and not encounter_pending and not _is_modal_open()
	for ghoul in enemies.entries:
		if not bool(ghoul.get("ghoul", false)) or not ghoul.has("fight"):
			continue
		fighting = true
		if running:
			ghoul["fight_left"] = float(ghoul.get("fight_left", GHOUL_FIGHT_SECONDS)) - delta
			if float(ghoul.fight_left) <= 0.0:
				over.append(ghoul)
	for ghoul: Dictionary in over:
		_kill_ghoul(ghoul)
	# As ondas pulsam.
	if fighting:
		automap.queue_redraw()
		if map_open:
			_overlay.queue_redraw()


func _kill_ghoul(ghoul: Dictionary) -> void:
	var other := _enemy_by_id(String(ghoul.get("fight", "")))
	other.erase("fight")
	var id := String(ghoul.id)
	enemies.entries.erase(ghoul)
	var sprite: Sprite3D = enemy_sprites.get(id)
	if sprite != null and is_instance_valid(sprite):
		sprite.queue_free()
	enemy_sprites.erase(id)
	SurvivalState.record_victory("", 0, id)
	SurvivalState.patch({"spawned": _live_records()})
	_autosave()
	_redraw()


## Depois de carregar: a briga vale se os dois ainda estão no mapa.
func _restore_fights() -> void:
	for ghoul in enemies.entries:
		if not bool(ghoul.get("ghoul", false)) or not ghoul.has("fight"):
			continue
		var other := _enemy_by_id(String(ghoul.fight))
		if other.is_empty():
			ghoul.erase("fight")
			ghoul.erase("fight_left")
		else:
			other["fight"] = String(ghoul.id)


## Onde há briga: um ponto no meio do caminho entre os dois.
func fight_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if enemies != null:
		for ghoul in enemies.entries:
			if bool(ghoul.get("ghoul", false)) and ghoul.has("fight"):
				var other := _enemy_by_id(String(ghoul.fight))
				if not other.is_empty():
					out.append((Vector2(ghoul.cell) + Vector2(other.cell)) * 0.5)
	return out


## Duas ondas que crescem e somem em volta de `center` (coordenadas do desenho).
func _draw_waves(canvas: CanvasItem, center: Vector2, px: float, bounds: Rect2) -> void:
	var t := fmod(float(Time.get_ticks_msec()) / 900.0, 1.0)
	for k in 2:
		var phase := fmod(t + 0.5 * float(k), 1.0)
		var radius := px * (0.7 + 2.0 * phase)
		if bounds.grow(-radius).has_point(center):
			canvas.draw_arc(center, radius, 0.0, TAU, 24, Color(GHOUL_MAP_INK, 1.0 - phase), 1.5)
		elif bounds.has_point(center):
			canvas.draw_arc(center, minf(radius, px), 0.0, TAU, 24, Color(GHOUL_MAP_INK, 1.0 - phase), 1.5)


## Faz surgir o próximo inimigo do estrato num lugar sorteado pela semente.
func spawn_enemy() -> Dictionary:
	var s := SurvivalState.data()
	var used: Array = (s.get("defeated", []) as Array) + (s.get("cleared_instances", []) as Array)
	for record: Dictionary in s.get("spawned", []):
		used.append(String(record.id))
	return _place_spawn(SPAWN.next(int(s.get("seed", 1)), SurvivalState.stratum(), SurvivalState.uses_authored_second(),
			int(s.get("spawn_count", 0)), used, _taken_cells()))


## D-189: faz surgir o próximo ghoul.
func spawn_ghoul() -> Dictionary:
	var s := SurvivalState.data()
	return _place_spawn(SPAWN.next_ghoul(int(s.get("seed", 1)), SurvivalState.stratum(),
			SurvivalState.uses_authored_second(), int(s.get("spawn_count", 0)), _taken_cells()))


func _taken_cells() -> Dictionary:
	var taken := {cell: true}
	for c in enemies.cells():
		taken[c] = true
	for npc in npcs:
		taken[npc.cell] = true
	for prop in all_props():
		taken[prop.cell] = true
	for wall: Dictionary in false_walls:
		taken[wall.cell] = true
	for bell: Dictionary in bells:
		taken[bell.cell] = true
	for glyph: Dictionary in glyphs:
		taken[glyph.cell] = true
	for crypt: Dictionary in crypts:
		for at: Vector2i in crypt.cells:
			taken[at] = true
	return taken


## Põe no mapa o inimigo do registro e grava no save.
func _place_spawn(record: Dictionary) -> Dictionary:
	if record.is_empty():
		return {}
	var s := SurvivalState.data()
	var entry: Dictionary = SPAWN.definition(int(s.get("seed", 1)), SurvivalState.stratum(), record)
	entry["home"] = entry.cell
	enemies.entries.append(entry)
	var records := _live_records()
	records.append(record)
	SurvivalState.patch({"spawned": records, "spawn_count": int(s.get("spawn_count", 0)) + 1})
	if _enemy_world != null and is_instance_valid(_enemy_world):
		_add_enemy_sprite(_enemy_world, entry)
		_gild_treasure_sprites([entry])
		_add_floater_eyes(_enemy_world, String(entry.id))
		_update_floater_sprites()
	_engage_ghouls()
	_update_enemy_seen()
	_autosave()
	_redraw()
	return entry


## D-185: a câmera fica na borda de trás da célula; um baú ou waystone na própria célula
## enchia a vista. A menos desta distância (em tiles) o modelo some; de 1 tile continua visível.
const UNDERFOOT_HIDE := 0.75


func _hide_props_underfoot() -> void:
	if camera == null or not camera.is_inside_tree():
		return
	if not _shown_chest.is_empty() and (cell != _shown_chest.home or facing != int(_shown_chest.facing)):
		_put_chest_back()
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var walk_on: Array = chests + waystones + ([] if special_room.is_empty() else [special_room])
	for bell: Dictionary in bells:
		var tower: Node3D = bell_models.get(String(bell.id))
		if tower != null and is_instance_valid(tower):
			tower.visible = camera.global_position.distance_to(Vector3(bell.cell.x, camera.global_position.y, bell.cell.y)) >= UNDERFOOT_HIDE
	for crypt: Dictionary in crypts:
		var tombs: Array = crypt_models.get(String(crypt.id), [])
		for i in tombs.size():
			var tomb: Node3D = tombs[i]
			if is_instance_valid(tomb):
				tomb.visible = eye.distance_to(Vector2(tomb.position.x, tomb.position.z)) >= UNDERFOOT_HIDE
	for prop: Dictionary in walk_on:
		var model: Node3D = prop_models.get(String(prop.id))
		if model != null and is_instance_valid(model):
			model.visible = String(prop.id) == String(_shown_chest.get("id", "")) \
					or eye.distance_to(Vector2(model.position.x, model.position.z)) >= UNDERFOOT_HIDE


## Baú aberto com o jogador em cima: {id, home, facing} enquanto o modelo está à frente.
var _shown_chest := {}


## D-185: ao abrir um baú estando em cima, ele é mostrado um tile à frente para a tampa ser vista
## e volta ao lugar no primeiro passo ou giro. De frente para uma parede a tampa ficaria dentro
## dela: a vista gira antes para um lado aberto.
func _show_opened_underfoot(prop: Dictionary) -> void:
	_put_chest_back()
	var model: Node3D = prop_models.get(String(prop.id))
	if model == null:
		return
	for turn in [0, 1, 3, 2]:
		var side := posmod(facing + turn, DIRS.size())
		if _can_reach_adjacent(cell, cell + DIRS[side]):
			if side != facing:
				facing = side
				_snap_to_state()
				_map_cell(cell)
			break
	var spot := Vector2(cell + DIRS[facing])
	model.position = Vector3(spot.x, 0.0, spot.y)
	model.rotation.y = yaw_for(facing)
	model.visible = true
	_shown_chest = {"id": String(prop.id), "facing": facing, "home": prop.cell}


func _put_chest_back() -> void:
	if _shown_chest.is_empty():
		return
	var model: Node3D = prop_models.get(String(_shown_chest.id))
	if model != null and is_instance_valid(model):
		var home: Vector2i = _shown_chest.home
		model.position = Vector3(home.x, 0.0, home.y)
		model.rotation.y = 0.0
	_shown_chest = {}


## Criador 2026-11-27 ("virar pra frente quando perto de uma parede quebra o visual, não é pra não conseguir ver nada"):
## a câmera fica na borda de trás da célula; na Necrópole, quando a célula de TRÁS é parede, a rocha entra nessa borda e,
## ao virar para a frente, a tela enche de rocha (preto). Nesse caso a câmera recua para o centro da célula (suave).
func _pull_camera_from_rock(_delta: float) -> void:
	# Criador 2026-12-03: a câmera NUNCA se mexe com o jogador parado (o recuo animado de 0,5 tile fazia NPCs e cenário
	# mudarem de tamanho e de lugar). Na Necrópole ela fica sempre no centro da célula, onde nunca há rocha (era o que o
	# recuo conseguia só quando havia parede atrás).
	if camera == null or SurvivalState.stratum() != 1:
		return
	camera.position.z = 0.0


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
	return _can_reach_adjacent(from, to) and not _is_stair_cell(to)


func _can_reach_adjacent(from: Vector2i, to: Vector2i) -> bool:
	return super._can_step(from, to) and SurvivalStrata.edge_is_open(from, to, SurvivalState.stratum(), SurvivalState.uses_authored_second())


func _is_stair_cell(target: Vector2i) -> bool:
	return ((not stairs_prop.is_empty() and stairs_prop.cell == target)
		or (not return_stairs_prop.is_empty() and return_stairs_prop.cell == target))


## Criador 2026-12-02 (revoga a ordem de 27/11): a figura do NPC tem o MESMO tamanho no bloco da frente e no próprio
## bloco, e se fala com ele dos dois. Só conta se não há parede fina (aresta fechada) entre o jogador e ele.
func npc_near() -> Dictionary:
	var here := npc_at(cell)
	if not here.is_empty():
		return here
	var front: Vector2i = cell + DIRS[facing]
	if not SurvivalStrata.edge_is_open(cell, front, SurvivalState.stratum()):
		return {}
	return npc_at(front)


## Atendente + eventos ainda não resolvidos do estrato.
func _npc_defs() -> Array:
	var out: Array = SurvivalData.NPCS.duplicate(true)
	out[0].cell = SurvivalStrata.entrance(SurvivalState.stratum(), SurvivalState.uses_authored_second()) + Vector2i.UP
	var s := SurvivalState.data()
	var done: Array = s.get("events_done", [])
	for ev in SurvivalStrata.layout(int(s.get("seed", 1)), SurvivalState.stratum(), SurvivalState.uses_authored_second()).events:
		if done.has(String(ev.id)):
			continue
		var def: Dictionary = SurvivalData.EVENT_DEFS[String(ev.kind)]
		out.append({"id": String(ev.id), "role": "event", "kind": String(ev.kind),
			"cell": ev.cell, "picture": SurvivalData.event_picture(int(s.get("seed", 1)), String(ev.kind)), "name": String(def.name),
			"pages": [String(def.text)]})
	# D-143 (13.1): mercador errante; (12.5) volta do peregrino no estrato seguinte.
	var lay := SurvivalStrata.layout(int(s.get("seed", 1)), SurvivalState.stratum(), SurvivalState.uses_authored_second())
	var wanderer: Dictionary = lay.get("wanderer", {})
	if not wanderer.is_empty() and not (s.get("wanderers_done", []) as Array).has(String(wanderer.id)):
		var wdef: Dictionary = SurvivalData.EVENT_DEFS["wanderer"]
		out.append({"id": String(wanderer.id), "role": "event", "kind": "wanderer", "cell": wanderer.cell,
			"picture": SurvivalData.event_picture(int(s.get("seed", 1)), "wanderer"), "name": String(wdef.name), "pages": [String(wdef.text)]})
	var pilgrim: Dictionary = s.get("pilgrim", {})
	var pcell: Vector2i = lay.get("pilgrim_cell", Vector2i(-1, -1))
	var pid := "s%d_pilgrim" % SurvivalState.stratum()
	if not pilgrim.is_empty() and bool(pilgrim.get("paid", false)) \
			and int(pilgrim.get("from", 0)) + 1 == SurvivalState.stratum() and pcell != Vector2i(-1, -1) and not done.has(pid):
		var pdef: Dictionary = SurvivalData.EVENT_DEFS["pilgrim_return"]
		out.append({"id": pid, "role": "event", "kind": "pilgrim_return", "cell": pcell,
			"picture": SurvivalData.event_picture(int(s.get("seed", 1)), "pilgrim_return"), "name": String(pdef.name), "pages": [String(pdef.text)]})
	# D-255: os quatro NPCs de Casting Stones do estrato (ofertas persistidas no ledger).
	for stone_npc: Dictionary in lay.get("stone_npcs", []):
		var sid := String(stone_npc.id)
		var rec := SurvivalState.stone_record(sid)
		if not rec.is_empty() and bool(rec.get("done", false)):
			continue
		var skind := String(stone_npc.kind)
		out.append({"id": sid, "role": "event", "kind": skind, "cell": stone_npc.cell,
			"picture": SurvivalCastingStones.npc_picture(skind),
			"name": SurvivalCastingStones.npc_name(skind),
			"pages": [SurvivalCastingStones.npc_text(skind)]})
	# D-198: o peregrino do santuário; D-199: o espelho; D-201: os sacerdotes.
	if SurvivalState.stratum() == 1:
		out.append({"id": "s1_oldpilgrim", "role": "notebook", "cell": NOTEBOOK.sanctuary_cell(lay),
			"picture": NOTEBOOK.PICTURE, "name": NOTEBOOK.NAME, "pages": [""]})
		if not (lay.get("mirror", {}) as Dictionary).is_empty() and not bool(s.get("mirror_done", false)):
			out.append({"id": String(lay.mirror.id), "role": "mirror", "cell": lay.mirror.cell,
				"picture": MIRROR.PICTURE, "name": MIRROR.NAME, "pages": MIRROR.PAGES.duplicate()})
		for priest: Dictionary in lay.get("priests", []):
			if not (s.get("priests_done", []) as Array).has(String(priest.id)):
				out.append({"id": String(priest.id), "role": "priest", "cell": priest.cell,
					"picture": PRIEST.PICTURE, "name": PRIEST.NAME, "pages": PRIEST.PAGES.duplicate()})
	# D-196: os confessores que ainda não atenderam.
	for confessor: Dictionary in lay.get("confessors", []):
		if not (s.get("confessions", []) as Array).has(String(confessor.id)):
			out.append({"id": String(confessor.id), "role": "confessor", "cell": confessor.cell,
				"picture": CONFESSION.PICTURE, "name": CONFESSION.NAME, "pages": CONFESSION.PAGES.duplicate()})
	# D-190: os NPCs de pista das paredes falsas.
	for hint: Dictionary in lay.get("hints", []):
		out.append({"id": String(hint.id), "role": "hint", "wall": String(hint.wall), "cell": hint.cell,
			"picture": WALLS.hint_picture(int(s.get("seed", 1)), String(hint.id)), "name": WALLS.HINT_NAME,
			"pages": [""]})
	# D-111: recrutáveis do estrato (encontros e, às vezes, o Yoch).
	out.append_array(_recruit_npcs())
	return out


func _enemy_defs() -> Array:
	var s := SurvivalState.data()
	var defeated: Array = s.get("defeated", [])
	var cleared: Array = s.get("cleared_instances", [])
	var out: Array = []
	# D-188: só o guardião (inimigo próprio da dungeon) já está no estrato; os demais surgem.
	var seed := int(s.get("seed", 1))
	var stratum := SurvivalState.stratum()
	var authored := SurvivalState.uses_authored_second()
	if not SurvivalStrata.warden_defeated(stratum, defeated, authored):
		for e in SurvivalData.stratum_enemy_defs(seed, stratum, authored):
			if bool(e.get("warden", false)) and not cleared.has(String(e.id)):
				out.append(e)
	for record: Dictionary in s.get("spawned", []):
		if not cleared.has(String(record.id)):
			out.append(SPAWN.definition(seed, stratum, record))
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
	if stratum == 2 and SurvivalState.uses_authored_second():
		return "THE SANCTUARY OF THE OTHER"
	if stratum == 3 and SurvivalState.uses_authored_second():
		return "THE GILDED MAW · ZONE %s" % GILDED_MAW_MAP.zone_of(cell)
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
const SPAWN := preload("res://scripts/survival/survival_spawn.gd")
const POSTS := preload("res://scripts/survival/survival_posts.gd")
const WALLS := preload("res://scripts/survival/survival_walls.gd")
const MODELS := preload("res://scripts/survival/survival_models.gd")
const CONFESSION := preload("res://scripts/survival/survival_confession.gd")
const BELL := preload("res://scripts/survival/survival_bell.gd")
const NOTEBOOK := preload("res://scripts/survival/survival_notebook.gd")
const MIRROR := preload("res://scripts/survival/survival_mirror.gd")
const CRYPT := preload("res://scripts/survival/survival_sarcophagi.gd")
const PRIEST := preload("res://scripts/survival/survival_priest.gd")
const WALL_MAP_INK := Color("ff9a3c")
const POST_INK := Color("ece6cf")
const USED_OUTLINE_INK := Color("05050a")
## Criador 2026-11-30: o ícone usado escurece 45%; o ✓ não muda.
const USED_DIM := 0.45
## D-189: ghouls andam 1 casa a cada 2 passos do jogador; a briga deles no mapa dura 4 s.
const GHOUL_STEPS := 2
const GHOUL_FIGHT_SECONDS := 4.0
## Marcador do ghoul nos mapas e das ondas que mostram onde há briga.
const GHOUL_MAP_FILL := Color("1d2f78")
const GHOUL_MAP_INK := Color("6f8dff")

## D-188: tempo de exploração acumulado para o próximo inimigo.
var _spawn_clock := 0.0
var _enemy_world: Node3D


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
		var blink: Control = preload("res://scripts/survival/survival_wake_blink.gd").new()
		blink_layer.add_child(blink)
		# SKIP também durante a piscada; o card some junto com ela.
		var card := preload("res://scripts/survival/survival_skip_card.gd").new()
		add_child(card)
		card.pressed.connect(blink_layer.queue_free)
		card.pressed.connect(card.queue_free)
		blink.tree_exited.connect(card.queue_free)
		add_child(blink_layer)
	var s := SurvivalState.data()
	_moon_steps = int(s.get("moon_steps", 0))
	# D-143 (3.3 / 3.5): no mapa não há desafio nem mímico em curso (a batalha já os consumiu;
	# um desafio largado no meio, por fechar o jogo, recomeça do zero).
	if not (s.get("challenge", {}) as Dictionary).is_empty() or not (s.get("encounter_extra", {}) as Dictionary).is_empty():
		SurvivalState.patch({"challenge": {}, "encounter_extra": {}})
		s = SurvivalState.data()
	if not String(s.get("last_loot", "")).is_empty():
		feedback("RELIC FOUND: %s — equip it at RELICS" % SurvivalRelics.name_of(String(s.last_loot)), [], "chest")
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
			"continues": int(snap.get("continues", s.get("continues", 0))),
			"gains": (snap.get("gains", s.get("gains", {})) as Dictionary).duplicate(true),
			"hero_souls": (snap.get("hero_souls", s.get("hero_souls", [])) as Array).duplicate(true)})
		_sync_party_from_state()
		s = SurvivalState.data()
	# D-111: aviso do Yoch no começo do estrato em que ele está, e crescimento dos aliados.
	var st := SurvivalState.stratum()
	var arrivals: Array[String] = []
	if SurvivalAllies.yoch_in_stratum(int(s.get("seed", 1)), st) and not bool(s.get("yoch_joined", false)) \
			and int(s.get("yoch_notice", 0)) != st:
		arrivals.append(SurvivalAllies.YOCH_NOTICE)
		SurvivalState.patch({"yoch_notice": st})
	# D-193 / D-205: o mesmo aviso para o outro personagem (com o Yoch, um depois do outro).
	if _anubis_here(s, st) and int(s.get("anubis_notice", 0)) != st:
		arrivals.append(SurvivalAllies.ANUBIS_NOTICE)
		SurvivalState.patch({"anubis_notice": st})
	if _fallen_here(s, st) and int(s.get("fallen_notice", 0)) != st:
		arrivals.append(SurvivalAllies.FALLEN_NOTICE)
		SurvivalState.patch({"fallen_notice": st})
	if not arrivals.is_empty():
		show_notice(arrivals[0], arrivals.slice(1))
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


## Cura por sala (criador 2026-12-03): ver TODOS os tiles de uma sala do mapa autoral (Necrópole e
## Boca Dourada) cura HP e EN completos do Fallen e de todo o grupo e da reserva, uma vez por sala
## por run; quem caiu continua caído. A sala fica azul no mapa. Sala = tiles andáveis a até 2 casas
## (5x5) do centro; as salas que tocam o santuário ficam de fora (ele já cura). "Visto" = em
## `map_seen` ou `visited` (o sino também desenha a zona no mapa).
const ROOM_HEAL_RADIUS := 2
const NECROPOLE_MAP := preload("res://scripts/survival/necropole_map.gd")
var _heal_rooms_cache: Dictionary = {}
var _room_done_cells: Dictionary = {}
var _room_done_count := -1


func heal_rooms() -> Array:
	var st := SurvivalState.stratum()
	if _heal_rooms_cache.has(st):
		return _heal_rooms_cache[st]
	var centers := {}
	if st == 1:
		for name: String in NECROPOLE_MAP.DATA.data.centers.keys():
			centers[name] = NECROPOLE_MAP.center(name)
	elif st == 3 and SurvivalState.uses_authored_second():
		var defs: Dictionary = GILDED_MAW_MAP.rooms()
		for name: String in defs.keys():
			var pair: Array = defs[name].center
			centers[name] = Vector2i(int(pair[0]), int(pair[1]))
	var safe := SurvivalStrata.sanctuary_zone(st, SurvivalState.uses_authored_second())
	var names: Array = centers.keys()
	names.sort()
	var out: Array = []
	for name: String in names:
		var cells: Array[Vector2i] = []
		var touches_safe := false
		for dy in range(-ROOM_HEAL_RADIUS, ROOM_HEAL_RADIUS + 1):
			for dx in range(-ROOM_HEAL_RADIUS, ROOM_HEAL_RADIUS + 1):
				var c: Vector2i = centers[name] + Vector2i(dx, dy)
				if is_wall(c):
					continue
				cells.append(c)
				if safe.has_point(c):
					touches_safe = true
		if not cells.is_empty() and not touches_safe:
			out.append({"id": "%d:%s" % [st, name], "name": name, "cells": cells})
	_heal_rooms_cache[st] = out
	return out


func room_healed(room_id: String) -> bool:
	return (SurvivalState.data().get("rooms_healed", []) as Array).has(room_id)


## Salas ainda não curadas cujos tiles todos já foram vistos.
func _rooms_ready_to_heal() -> Array:
	var out: Array = []
	for room: Dictionary in heal_rooms():
		if room_healed(String(room.id)):
			continue
		var all_seen := true
		for c: Vector2i in room.cells:
			if not (map_seen.has(c) or visited.has(c)):
				all_seen = false
				break
		if all_seen:
			out.append(room)
	return out


func _check_room_heal() -> void:
	var ready := _rooms_ready_to_heal()
	if ready.is_empty():
		return
	var done: Array = (SurvivalState.data().get("rooms_healed", []) as Array).duplicate()
	for room: Dictionary in ready:
		done.append(String(room.id))
	var gained := SurvivalState.needs_heal(false) # quem caiu continua caído: não conta como cura
	SurvivalState.heal_party_full(false)
	SurvivalState.patch({"rooms_healed": done})
	_sync_party_from_state()
	if gained:
		feedback("ROOM EXPLORED · HP and EN restored", [], "heal")
	else:
		show_notice("ROOM EXPLORED · nothing to restore")
	_autosave()
	_redraw()


func _room_tint_cells() -> Dictionary:
	var done: Array = SurvivalState.data().get("rooms_healed", [])
	var stamp := done.size() * 100 + SurvivalState.stratum()
	if _room_done_count != stamp:
		_room_done_count = stamp
		_room_done_cells.clear()
		for room: Dictionary in heal_rooms():
			if done.has(String(room.id)):
				for c: Vector2i in room.cells:
					_room_done_cells[c] = true
	return _room_done_cells


func _map_cell(c: Vector2i) -> void:
	super._map_cell(c)
	_update_props_seen()
	_check_room_heal()
	if SurvivalState.stratum() == 1:
		var z := SurvivalProps.necropole_zone_of(c)
		var zcode := String(z.code)
		if _current_zone_code.is_empty():
			_current_zone_code = zcode
		elif zcode != _current_zone_code:
			_current_zone_code = zcode
			show_notice("ZONE %s · %s" % [zcode, String(z.name)])
	elif SurvivalState.stratum() == 3 and SurvivalState.uses_authored_second():
		var zcode := GILDED_MAW_MAP.zone_of(c)
		if _current_zone_code.is_empty():
			_current_zone_code = zcode
		elif zcode != _current_zone_code:
			_current_zone_code = zcode
			show_notice("THE GILDED MAW · ZONE %s" % zcode)
	_check_cleared()


func _is_modal_open() -> bool:
	return super._is_modal_open() or service_open or relic_open or cleared_open \
			or shop_open or event_open or relic_choice_open or hire_open or reserve_open or menu_open \
			or stairs_open or waystone_open or map_open or pause_open or bell_open


func _build_party() -> void:
	var s := SurvivalState.data()
	var fallen := BattleUnit.new(&"fallen", SurvivalState.hero_name(), SurvivalState.fallen_stats(), true, true)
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
		{"id": "shop", "label": "CLOSED" if SurvivalFortune.current_rule(s) == "closed" else "SHOP"},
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
	var wall := wall_ahead()
	if not wall.is_empty() and bool(_wall_state(String(wall.id)).revealed):
		open_wall(wall)
		return true
	var bell := bell_near()
	if not bell.is_empty():
		start_bell(bell)
		return true
	var glyph := glyph_here()
	if not glyph.is_empty():
		examine_glyph(glyph)
		return true
	if not crypt_near().is_empty():
		touch_crypt()
		return true
	var post := post_ahead()
	if not post.is_empty():
		use_post(post)
		return true
	var npc := npc_near()
	if npc.is_empty():
		var prop := prop_near()
		if not prop.is_empty():
			return _interact_prop(prop)
		return false
	var role := String(npc.get("role", ""))
	if role in ["sanctuary", "hint"]:
		_touch(String(npc.id))
	if role == "sanctuary" and not bool(meta().get("keeper_intro", false)):
		# 1ª conversa (no perfil): o curandeiro ensina o modo; a barra abre quando a fala acaba.
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		keeper_intro_active = true
		var pages: Array[String] = []
		pages.assign(keeper_pages())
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
	if role in SurvivalAllies.COMPANION_ROLES:
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		active_event = npc
		event_open = true
		event_index = 0
		event_feedback = recruit_text(npc)
		_redraw()
		return true
	if role == "hint":
		npc["pages"] = [use_hint(npc)]
		return super.talk()
	if role == "confessor":
		confession_pending = true
		return super.talk()
	if role == "notebook":
		return use_notebook(npc)
	if role == "mirror":
		after_talk = open_mirror
		return super.talk()
	if role == "priest":
		if not priest_listens():
			show_notice("The priest does not answer.")
			return true
		after_talk = priest_teaches
		return super.talk()
	if role == "event":
		talk_count += 1
		talking_npc = npc
		_show_picture(npc)
		active_event = npc
		event_open = true
		event_index = 0
		if SurvivalCastingStones.is_npc_kind(String(npc.get("kind", ""))):
			var rec := SurvivalState.ensure_stone_encounter(String(npc.id), String(npc.kind))
			event_feedback = _stone_intro(String(npc.kind), rec)
		else:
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
## D-205: na run do Anpu a saudação perde o nome e a página do ABSORB vira a do DUAT.
const KEEPER_ANPU_PAGES := {
	0: "Welcome. This is the SANCTUARY: no demon can enter it. Rest here whenever you need.",
	3: "In battle, DUAT takes weakened souls: consume them to grow or raise them to fight.",
}


func keeper_pages() -> Array[String]:
	var pages: Array[String] = []
	pages.assign(KEEPER_INTRO)
	if SurvivalState.anpu_run():
		for i: int in KEEPER_ANPU_PAGES:
			pages[i] = KEEPER_ANPU_PAGES[i]
	return pages


## Fecha o tutorial: grava no perfil e abre a barra do santuário normalmente.
func _on_dialogue_toggled() -> void:
	# D-199 / D-201: o que vem depois das falas.
	if not dialogue.is_open and after_talk.is_valid():
		var next := after_talk
		after_talk = Callable()
		var speaker := talking_npc
		super._on_dialogue_toggled()
		if not speaker.is_empty() and npc_near() == speaker:
			next.call(speaker)
		return
	# D-196: terminadas as 3 falas do confessor, vêm as escolhas.
	if not dialogue.is_open and confession_pending:
		confession_pending = false
		var confessor := talking_npc
		super._on_dialogue_toggled()
		if not confessor.is_empty() and npc_near() == confessor:
			open_confession(confessor)
		return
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
## Criador 2026-12-03: a figura 2D ao chegar ao tile ao lado tem de ter o MESMO tamanho e lugar que o sprite 3D tinha
## (antes mudava de 96 a 278 px conforme o NPC e descia ~90 px). Mesma região recortada, mesmo retângulo projetado.
func _show_picture(npc: Dictionary) -> void:
	_place_picture(npc)
	_fit_picture_to_sprite(npc)


func _fit_picture_to_sprite(npc: Dictionary) -> void:
	var sprite: Sprite3D = npc_sprites.get(_npc_key(npc))
	if sprite == null or not is_instance_valid(sprite) or sprite.texture == null or camera == null:
		return
	var atlas := AtlasTexture.new()
	atlas.atlas = sprite.texture
	atlas.region = sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, sprite.texture.get_size())
	var up: Vector3 = camera.global_transform.basis.y
	var right: Vector3 = camera.global_transform.basis.x
	var half_h: float = atlas.region.size.y * sprite.pixel_size * sprite.scale.y * 0.5
	var half_w: float = atlas.region.size.x * sprite.pixel_size * sprite.scale.x * 0.5
	var mid: Vector3 = sprite.global_position + up * (sprite.offset.y * sprite.pixel_size * sprite.scale.y) + right * (sprite.offset.x * sprite.pixel_size * sprite.scale.x)
	var corner_a: Vector3 = mid + up * half_h - right * half_w
	var corner_b: Vector3 = mid - up * half_h + right * half_w
	if not camera.is_inside_tree() or camera.is_position_behind(corner_a) or camera.is_position_behind(corner_b):
		return  # câmera ainda fora da árvore ou NPC atrás dela: fica a figura original
	var top_left: Vector2 = camera.unproject_position(corner_a)
	var bottom_right: Vector2 = camera.unproject_position(corner_b)
	npc_picture.texture = atlas
	npc_picture.position = top_left.floor()
	npc_picture.size = (bottom_right - top_left).round()


func _place_picture(npc: Dictionary) -> void:
	var role := String(npc.get("role", ""))
	if _is_cut_out(npc):
		# D-111: o candidato aparece de frente como os eventos (figura recortada, pés no chão);
		# o Yoch é a arte do Masakado completamente amarela.
		var tex: Texture2D = _companion_texture(npc)
		var sz := tex.get_size() * NPC_PICTURE_SCALE
		var floor_line := NPC_PICTURE_CENTER.y + 185.0 * NPC_PICTURE_SCALE * 0.5
		npc_picture.texture = tex
		npc_picture.size = sz
		npc_picture.position = Vector2(NPC_PICTURE_CENTER.x - sz.x * 0.5, floor_line - sz.y).floor()
		npc_picture.visible = true
		return
	if not role in ["event", "hint", "confessor", "notebook", "mirror", "priest"]:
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
			"descend":
				var left := descent_leftovers()
				service_feedback = "DESCEND TO STRATUM %d? %sZ again confirms." % [SurvivalState.stratum() + 1,
						"Demons left here stay behind. " if left.is_empty() else "Left behind: %s. " % left.to_lower()]
		_redraw()
		return opt_id
	service_pending = ""
	match opt_id:
		"heal":
			var price := SurvivalState.heal_price()
			# D-185: ninguém precisa = nada é gasto (nem a cura grátis do estrato, nem Macca).
			if not SurvivalState.needs_heal():
				service_feedback = "Everyone is already at full HP and EN. Nothing spent."
			elif SurvivalState.sanctuary_heal():
				_sync_party_from_state()
				service_feedback = "Party HP and EN fully restored%s!" % ("" if price == 0 else " (-%dM)" % price)
				feedback(service_feedback, [], "heal")
			else:
				service_feedback = "NOT ENOUGH MACCA (heal costs %dM)." % price
		"shop":
			if SurvivalFortune.current_rule() == "closed":
				service_feedback = "CURSE OF THIS STRATUM: the shop is closed."
			else:
				open_shop()
		"relics":
			_open_relics()
		"hire":
			open_hire()
		"reserve":
			open_reserve()
		"descend":
			close_service()
			# D-143 (1.1): a primeira descida para um estrato pede a escolha do caminho.
			if not _descent_offers().is_empty():
				_open_stairs_bar(stairs_prop if not stairs_prop.is_empty() else {"id": "sanctuary", "name": "DESCEND"})
			else:
				_save_state()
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
			_choose_new_run()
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


## D-205: o NEW RUN passa pela escolha de personagem; X lá volta sem apagar a run.
func _choose_new_run() -> void:
	_autosave()
	Engine.set_meta(SurvivalSelect.FROM_META, SurvivalData.WORLD_SCENE)
	get_tree().change_scene_to_file(SurvivalSelect.SCENE)


## DAILY: recomeça com a semente do dia e o personagem da run (D-205).
func _start_run(seed: int) -> void:
	SurvivalState.reset(true, SurvivalState.hero())
	if seed >= 0:
		SurvivalState.patch({"seed": seed, "relics": [SurvivalRelics.starting_relic(seed)]})
	# A diária abre a cutscene de entrada, como a run nova pelo título.
	get_tree().change_scene_to_file(INTRO_SCENE)


func _go_title() -> void:
	# D-185: o TITLE do santuário também salva; e uma batalha fora do Survival não pode
	# "voltar" para este mapa por causa do retorno gravado pelo save.
	_autosave()
	if Engine.has_meta(DUNGEON_RETURN_META):
		Engine.remove_meta(DUNGEON_RETURN_META)
	var fader := get_tree().root.get_node_or_null("SceneFader")
	if fader != null:
		fader.fade_to(TITLE_SCENE)
	else:
		get_tree().change_scene_to_file(TITLE_SCENE)


# ------------------------------------------------------------ D-072: loja

func shop_rows() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var rows: Array[Dictionary] = []
	var rerolls := shop_rerolls()
	for id in SurvivalData.shop_stock(int(s.get("seed", 1)) + shop_reroll_index() * 7_919, SurvivalState.stratum()):
		var item := SurvivalData.shop_item(id)
		rows.append({"kind": "item", "id": id, "price": SurvivalState.item_price(id),
			"label": String(item.name), "info": String(item.info), "owned": int(s.get(id, 0))})
	var relic := shop_relic()
	if not relic.is_empty() and not bool(s.get("shop_relic_sold", false)):
		rows.append({"kind": "relic", "id": relic, "price": relic_price(),
			"label": SurvivalRelics.name_of(relic), "info": String(SurvivalRelics.relic(relic).info), "owned": 0})
	# D-143 (1.2 MARKET PATH): +1 relíquia na loja do estrato.
	var relic2 := shop_relic(1)
	if SurvivalFortune.current_path(s) == "market" and not relic2.is_empty() \
			and not (s.get("market_relic_sold", []) as Array).has(SurvivalState.stratum()):
		rows.append({"kind": "relic2", "id": relic2, "price": relic_price(),
			"label": SurvivalRelics.name_of(relic2), "info": String(SurvivalRelics.relic(relic2).info), "owned": 0})
	# D-143 (13.3): troca paga das ofertas.
	rows.append({"kind": "reroll", "id": "reroll", "price": SurvivalFortune.reroll_price(SurvivalState.stratum(), rerolls),
		"label": "REROLL OFFERS", "info": "New stock and relics. The price doubles each time in this stratum.", "owned": 0})
	# D-241 Merchant's Weight: um reroll grátis, sem tocar no contador pago.
	if int(s.get("merchants_weight", 0)) > 0:
		rows.append({"kind": "free_reroll", "id": "merchants_weight", "price": 0,
			"label": "FREE REROLL (MERCHANT'S WEIGHT x%d)" % int(s.get("merchants_weight", 0)),
			"info": "New stock and relics. Free; the paid reroll counter and price do not change.", "owned": int(s.get("merchants_weight", 0))})
	return rows


func shop_rerolls() -> int:
	return int((SurvivalState.data().get("shop_rerolls", {}) as Dictionary).get(str(SurvivalState.stratum()), 0))


## D-241: rerolls grátis por estrato, separados do contador pago (preço).
func shop_free_rerolls() -> int:
	return int((SurvivalState.data().get("shop_free_rerolls", {}) as Dictionary).get(str(SurvivalState.stratum()), 0))


## Índice de estoque: pagos + grátis. Sem reroll grátis (saves antigos) é o mesmo de antes.
func shop_reroll_index() -> int:
	return shop_rerolls() + shop_free_rerolls()


## Relíquia à venda no estrato (semente + estrato; evita repetir relíquias já obtidas).
func shop_relic(slot: int = 0) -> String:
	var s := SurvivalState.data()
	# D-143: as 2 relíquias da prateleira são sorteadas uma vez por "estrato:rerolls" e guardadas;
	# antes, comprar a primeira mudava o sorteio e trocava a segunda na frente do jogador.
	var key := "%d:%d" % [SurvivalState.stratum(), shop_reroll_index()]
	var offers: Dictionary = s.get("shop_offers", {})
	var pick: Array = offers.get(key, [])
	if not offers.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = (absi(int(s.get("seed", 1))) + SurvivalState.stratum() * 48_271 + shop_reroll_index() * 104_729) % 2147483647
		pick = SurvivalRelics.roll(rng, s.get("relics", []), meta().get("unlocked", []), 2)
		var saved := offers.duplicate()
		saved[key] = pick
		SurvivalState.patch({"shop_offers": saved})
	if pick.size() <= slot or (s.get("relics", []) as Array).has(String(pick[slot])):
		return ""
	return String(pick[slot])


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
	if String(row.kind) == "free_reroll":
		var sf := SurvivalState.data()
		var weight := int(sf.get("merchants_weight", 0))
		if weight <= 0:
			shop_feedback = "No MERCHANT'S WEIGHT in the bag."
		else:
			var free: Dictionary = (sf.get("shop_free_rerolls", {}) as Dictionary).duplicate()
			free[str(SurvivalState.stratum())] = shop_free_rerolls() + 1
			var sold_free: Array = (sf.get("market_relic_sold", []) as Array).duplicate()
			sold_free.erase(SurvivalState.stratum())
			# Atômico: gasta o item, gira o estoque e NÃO toca em shop_rerolls (preço/contador pago).
			SurvivalState.patch({"merchants_weight": weight - 1, "shop_free_rerolls": free,
				"shop_relic_sold": false, "market_relic_sold": sold_free})
			shop_feedback = "The weight tips the shelves: free reroll (paid rerolls unchanged)."
			ok = true
		_redraw()
		return ok
	if String(row.kind) == "reroll":
		var s0 := SurvivalState.data()
		if int(s0.get("macca", 0)) < int(row.price):
			shop_feedback = "NOT ENOUGH MACCA (need %dM)." % int(row.price)
		else:
			var counts: Dictionary = (s0.get("shop_rerolls", {}) as Dictionary).duplicate()
			counts[str(SurvivalState.stratum())] = shop_rerolls() + 1
			var sold: Array = (s0.get("market_relic_sold", []) as Array).duplicate()
			sold.erase(SurvivalState.stratum())
			SurvivalState.patch({"macca": int(s0.macca) - int(row.price), "shop_rerolls": counts,
				"shop_relic_sold": false, "market_relic_sold": sold})
			shop_feedback = "The keeper reshuffles the shelves (-%dM)." % int(row.price)
			ok = true
		_redraw()
		return ok
	if String(row.kind) == "relic2":
		var s2 := SurvivalState.data()
		if int(s2.get("macca", 0)) >= int(row.price):
			var sold2: Array = (s2.get("market_relic_sold", []) as Array).duplicate()
			sold2.append(SurvivalState.stratum())
			SurvivalState.patch({"macca": int(s2.macca) - int(row.price), "market_relic_sold": sold2})
			SurvivalState.grant_relic(String(row.id))
			shop_feedback = "Bought %s. Equip it at RELICS." % String(row.label)
			shop_index = 0
			ok = true
		else:
			shop_feedback = "NOT ENOUGH MACCA (need %dM)." % int(row.price)
		_redraw()
		return ok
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
	if String(active_event.get("role", "")) in SurvivalAllies.COMPANION_ROLES:
		return recruit_options(active_event)
	if SurvivalCastingStones.is_npc_kind(String(active_event.get("kind", ""))):
		return _stone_event_options(active_event)
	var max_hp := SurvivalState.fallen_max_hp()
	if String(active_event.get("role", "")) == "room":
		return _room_options()
	if String(active_event.get("role", "")) == "notebook":
		var marks: Array[Dictionary] = []
		for symbol: String in NOTEBOOK.SYMBOLS:
			marks.append({"id": "mark:" + symbol, "label": symbol})
		marks.append({"id": "leave", "label": "LEAVE"})
		return marks
	if String(active_event.get("role", "")) == "mirror":
		return [{"id": "i", "label": "I"}, {"id": "you", "label": "YOU"}, {"id": "leave", "label": "LEAVE"}]
	if String(active_event.get("role", "")) == "priest":
		var pupils: Array[Dictionary] = []
		for m: Dictionary in priest_pupils():
			pupils.append({"id": "pupil:" + String(m.uid), "label": String(m.name)})
		pupils.append({"id": "leave", "label": "LEAVE"})
		return pupils
	if String(active_event.get("role", "")) == "confessor":
		var choices: Array[Dictionary] = []
		for key: String in _confession(active_event).gains:
			choices.append({"id": "gain:" + key, "label": "+1 " + CONFESSION.label(key)})
		choices.append({"id": "leave", "label": "LEAVE"})
		return choices
	match String(active_event.kind):
		"sarcophagus":
			return [{"id": "open", "label": "OPEN (50% RELIC / 50% ELITE)"}, {"id": "leave", "label": "LEAVE"}]
		"dice":
			return [{"id": "bet", "label": "BET %dM (50%% +%dM / 50%% LOSE)" % [SurvivalFortune.DICE_BET, SurvivalFortune.DICE_WIN]},
				{"id": "leave", "label": "LEAVE"}]
		"statue":
			return [{"id": "bleed", "label": "OFFER %d HP (70%% +%d STAT / 30%% NOTHING)" % [_statue_cost(), SurvivalFortune.STATUE_GAIN]},
				{"id": "leave", "label": "LEAVE"}]
		"pilgrim":
			var gifts: Array[Dictionary] = []
			var st := SurvivalState.data()
			# Uma dívida por vez: um segundo pagamento apagaria o peregrino que ainda vai voltar.
			if not (st.get("pilgrim", {}) as Dictionary).is_empty():
				return [{"id": "leave", "label": "LEAVE (ANOTHER PILGRIM OWES YOU)"}]
			for item_id in SurvivalAllies.ITEM_REQUESTS:
				if int(st.get(item_id, 0)) > 0 and gifts.size() < 3:
					gifts.append({"id": "give:" + item_id, "label": "GIVE %s" % String(SurvivalData.shop_item(item_id).get("name", item_id.to_upper()))})
			gifts.append({"id": "leave", "label": "LEAVE"})
			return gifts
		"pilgrim_return":
			return [{"id": "take", "label": "ACCEPT HIS GIFT (RELIC)"}, {"id": "leave", "label": "LEAVE"}]
		"wanderer":
			var stock: Array[Dictionary] = []
			for item_id in SurvivalFortune.wanderer_items(int(SurvivalState.data().get("seed", 1)), SurvivalState.stratum()):
				stock.append({"id": "w:" + item_id, "label": "%s %dM" % [String(SurvivalData.shop_item(item_id).name), SurvivalState.item_price(item_id)]})
			var wr := _wanderer_relic()
			if not wr.is_empty():
				stock.append({"id": "w:relic", "label": "%s %dM" % [SurvivalRelics.name_of(wr), relic_price()]})
			stock.append({"id": "leave", "label": "LEAVE"})
			return stock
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


func _statue_cost() -> int:
	return int(ceil(float(SurvivalState.fallen_max_hp()) * SurvivalFortune.STATUE_HP_SHARE))


func _wanderer_relic() -> String:
	var pick := SurvivalRelics.roll(_event_rng(11), SurvivalState.data().get("relics", []),
			meta().get("unlocked", []), 1)
	return "" if pick.is_empty() else pick[0]


## D-143 (3.3 / 3.4): barra da sala especial.
func _room_options() -> Array[Dictionary]:
	if String(active_event.kind) == "challenge":
		return [{"id": "enter", "label": "ENTER: %d FIGHTS, NO ESCAPE" % SurvivalFortune.CHALLENGE_WAVES},
			{"id": "leave", "label": "LEAVE"}]
	if (SurvivalState.data().get("vault_keys", []) as Array).has(_vault_key_id()):
		return [{"id": "unlock", "label": "UNLOCK WITH THE KEY"}, {"id": "leave", "label": "LEAVE"}]
	return [{"id": "leave", "label": "LEAVE"}]


func _vault_key_id() -> String:
	return "s%d_key" % SurvivalState.stratum()


## D-143: fecha a barra do evento e marca o evento como usado.
func _finish_event(feedback_text: String) -> void:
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
	feedback(feedback_text)
	_sync_party_from_state()


## D-143: resolve as escolhas dos eventos, mercador e salas novos. Devolve true se tratou o id.
func _confirm_fortune_event(id: String) -> bool:
	var s := SurvivalState.data()
	var kind := String(active_event.get("kind", ""))
	var stratum := SurvivalState.stratum()
	var run_seed := int(s.get("seed", 1))
	if SurvivalCastingStones.is_npc_kind(kind):
		return _confirm_stone_event(id)
	match id:
		"open":
			var rng := _event_rng(21)
			if rng.randf() < SurvivalFortune.SARCOPHAGUS_RELIC:
				var drop := SurvivalRelics.roll(_event_rng(22), s.get("relics", []), meta().get("unlocked", []), 1)
				if drop.is_empty():
					SurvivalState.patch({"macca": int(s.macca) + 100})
					_finish_event("The sarcophagus is empty of relics: +100M instead.")
				else:
					SurvivalState.grant_relic(drop[0])
					_finish_event("The seal breaks. RELIC: %s." % SurvivalRelics.name_of(drop[0]))
			else:
				var foe := SurvivalFortune.stratum_foe(run_seed, stratum, String(active_event.id)) + SurvivalFortune.ELITE_TAG
				_finish_event("Its guardian wakes!")
				_begin_battle({"id": foe})
			return true
		"bet":
			if int(s.macca) < SurvivalFortune.DICE_BET:
				event_feedback = "NOT ENOUGH MACCA (the bet is %dM)." % SurvivalFortune.DICE_BET
			elif _event_rng(23).randf() < 0.5:
				SurvivalState.patch({"macca": int(s.macca) + SurvivalFortune.DICE_WIN})
				_finish_event("The bones favor you: +%dM." % SurvivalFortune.DICE_WIN)
			else:
				SurvivalState.patch({"macca": int(s.macca) - SurvivalFortune.DICE_BET})
				_finish_event("The bones betray you: -%dM." % SurvivalFortune.DICE_BET)
			return true
		"bleed":
			var cost := _statue_cost()
			if int(s.fallen_hp) <= cost:
				event_feedback = "Too weak: the statue would kill you (need more than %d HP)." % cost
				return true
			var rng := _event_rng(24)
			SurvivalState.patch({"fallen_hp": int(s.fallen_hp) - cost})
			if rng.randf() < SurvivalFortune.STATUE_CHANCE:
				var stat := String(SurvivalAbsorb.STAT_KEYS[rng.randi_range(0, SurvivalAbsorb.STAT_KEYS.size() - 1)])
				var gains: Dictionary = (SurvivalState.data().gains as Dictionary).duplicate()
				gains[stat] = int(gains.get(stat, 0)) + SurvivalFortune.STATUE_GAIN
				SurvivalState.patch({"gains": gains})
				_finish_event("The statue drinks: -%d HP, +%d %s." % [cost, SurvivalFortune.STATUE_GAIN, String(SurvivalAbsorb.LABELS[StringName(stat)])])
			else:
				_finish_event("The statue drinks: -%d HP. Nothing happens." % cost)
			return true
		"take":
			var drop := SurvivalRelics.roll(_event_rng(25), s.get("relics", []), meta().get("unlocked", []), 1)
			SurvivalState.patch({"pilgrim": {}})
			if drop.is_empty():
				SurvivalState.patch({"macca": int(s.macca) + 100})
				_finish_event("The pilgrim has no relic left: +100M instead.")
			else:
				SurvivalState.grant_relic(drop[0])
				_finish_event("The pilgrim repays you. RELIC: %s." % SurvivalRelics.name_of(drop[0]))
			return true
		"enter":
			var waves := SurvivalFortune.challenge_waves(run_seed, stratum)
			var room_id := String(active_event.id)
			close_event()
			SurvivalState.patch({"challenge": {"id": room_id, "wave": 0, "waves": waves}})
			_begin_battle({"id": "%s@challenge0" % waves[0]})
			return true
		"unlock":
			var keys: Array = (s.get("vault_keys", []) as Array).duplicate()
			keys.erase(_vault_key_id())
			var room_id := String(active_event.id)
			var loot := SurvivalProps.roll_chest_loot(run_seed, stratum, {"id": room_id, "tier": "rare"},
					s.get("relics", []), meta().get("unlocked", []))
			var done: Array = (s.get("rooms_done", []) as Array).duplicate()
			done.append(room_id)
			SurvivalState.patch({"vault_keys": keys, "rooms_done": done})
			SurvivalState.open_chest(room_id, loot)
			var offer := SurvivalRelics.roll(_event_rng(26), SurvivalState.data().get("relics", []),
					meta().get("unlocked", []), SurvivalFortune.VAULT_RELIC_CHOICES)
			close_event()
			loot_toast = "VAULT: %s" % String(loot.summary)
			show_notice(loot_toast, [], "chest")
			if not offer.is_empty():
				SurvivalState.patch({"pending_relic_choice": offer})
				relic_choice_open = true
				relic_choice_index = 0
			_sync_party_from_state()
			return true
	if id.begins_with("give:"):
		var item_id := id.substr(5)
		if SurvivalState.consume_item(item_id):
			SurvivalState.patch({"pilgrim": {"from": stratum, "paid": true}, "pilgrim_helped": true})
			_finish_event("The pilgrim eats and blesses you. \"I will find you below.\"")
		return true
	if id.begins_with("w:"):
		var what := id.substr(2)
		var ok := false
		if what == "relic":
			var relic := _wanderer_relic()
			var price := relic_price()
			if not relic.is_empty() and int(s.macca) >= price:
				SurvivalState.patch({"macca": int(s.macca) - price})
				SurvivalState.grant_relic(relic)
				ok = true
				event_feedback = "Bought %s." % SurvivalRelics.name_of(relic)
			else:
				event_feedback = "NOT ENOUGH MACCA (need %dM)." % price
		else:
			ok = SurvivalState.buy_item(what)
			event_feedback = "Bought %s." % String(SurvivalData.shop_item(what).name) if ok \
					else "NOT ENOUGH MACCA (need %dM)." % SurvivalState.item_price(what)
		if ok:
			# 13.2: some depois da compra.
			var gone: Array = (SurvivalState.data().get("wanderers_done", []) as Array).duplicate()
			gone.append(String(active_event.id))
			SurvivalState.patch({"wanderers_done": gone})
			_finish_event(event_feedback + " The merchant is gone.")
		return true
	var _unused := kind
	return false


# ------------------------------------------------------------ D-255: NPCs das pedras

func _stone_intro(kind: String, rec: Dictionary) -> String:
	var base := SurvivalCastingStones.npc_text(kind)
	if rec.is_empty():
		return base
	match kind:
		"stonekeeper":
			return base + "  Macca: %dM." % int(SurvivalState.data().get("macca", 0))
		"engraver":
			var names: Array[String] = []
			for sid: String in rec.get("offers", []):
				names.append(SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(sid)))
			return base + "  Offers: %s." % ", ".join(names)
		"magus":
			if bool(rec.get("reward_pending", false)):
				return "You won the duel. Choose 2 units of one of the three stones."
			if bool(rec.get("duel_done", false)) and not bool(rec.get("duel_won", false)):
				return "You lost the duel. The stones are gone."
			return base + "  Win and take 2 units of one of three stones."
		"scribe":
			if (rec.get("offers", []) as Array).is_empty():
				return "No unknown stone remains in your active party's knowledge."
			return base + "  Choose one stone you do not know."
	return base


func _stone_event_options(npc: Dictionary) -> Array[Dictionary]:
	var enc := String(npc.get("id", ""))
	var kind := String(npc.get("kind", ""))
	var rec := SurvivalState.stone_record(enc)
	if rec.is_empty():
		rec = SurvivalState.ensure_stone_encounter(enc, kind)
	var opts: Array[Dictionary] = []
	var leave := {"id": "leave", "label": "LEAVE"}
	match kind:
		"stonekeeper":
			for sid: String in rec.get("offers", []):
				var sold := int((rec.get("sold", {}) as Dictionary).get(sid, 0))
				var nm := SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(sid))
				if sold >= 3:
					opts.append({"id": "stone:buy:" + sid, "label": "%s SOLD OUT" % nm,
						"info": SurvivalCastingStones.short_info(sid)})
				else:
					opts.append({"id": "stone:buy:" + sid, "label": "%s %dM (%d/3)" % [nm,
						SurvivalCastingStones.price(sid), sold], "info": SurvivalCastingStones.short_info(sid)})
		"engraver":
			opts = _stone_engraver_options(rec)
		"magus":
			opts = _stone_magus_options(rec)
		"scribe":
			opts = _stone_scribe_options(rec)
	opts.append(leave)
	return opts


func _stone_engraver_options(rec: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var trade: Dictionary = rec.get("trade", {})
	var stage := String(trade.get("stage", ""))
	if stage.is_empty():
		for sid: String in rec.get("offers", []):
			opts.append({"id": "stone:output:" + sid, "label": "OUT: %s" % SurvivalCastingStones.spell_name(
				SurvivalCastingStones.spell_of(sid)), "info": SurvivalCastingStones.short_info(sid)})
		return opts
	if stage in ["first", "second"]:
		var first := String(trade.get("first", ""))
		var owned := _stone_owned_list(first if stage == "second" else "")
		var page := int(trade.get("page", 0))
		var per := 3
		var start := page * per
		for i in range(start, mini(start + per, owned.size())):
			var sid := owned[i]
			var have := int(SurvivalState.data().get(sid, 0))
			if stage == "second" and sid == first:
				have -= 1
			opts.append({"id": "stone:%s:%s" % [stage, sid], "label": "%s x%d" % [
				SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(sid)), have],
				"info": SurvivalCastingStones.short_info(sid)})
		if start + per < owned.size():
			opts.append({"id": "stone:page:%d" % (page + 1), "label": "MORE >"})
		if page > 0:
			opts.append({"id": "stone:page:%d" % (page - 1), "label": "< BACK"})
		if owned.is_empty():
			opts.append({"id": "stone:back", "label": "NO STONES"})
		else:
			opts.append({"id": "stone:back", "label": "BACK"})
		return opts
	if stage == "confirm":
		opts.append({"id": "stone:confirm", "label": "CONFIRM 2 FOR 1"})
		opts.append({"id": "stone:back", "label": "BACK"})
	return opts


func _stone_magus_options(rec: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	if bool(rec.get("reward_pending", false)):
		var s := SurvivalState.data()
		for sid: String in rec.get("offers", []):
			var nm := SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(sid))
			var full := int(s.get(sid, 0)) + 2 > 99
			opts.append({"id": "stone:claim:" + sid, "label": ("TAKE 2x " + nm) if not full else (nm + " NEEDS ROOM"),
				"info": SurvivalCastingStones.short_info(sid)})
	elif not bool(rec.get("duel_done", false)):
		opts.append({"id": "stone:duel", "label": "DUEL FOR STONES"})
	return opts


func _stone_scribe_options(rec: Dictionary) -> Array[Dictionary]:
	var opts: Array[Dictionary] = []
	var s := SurvivalState.data()
	for sid: String in rec.get("offers", []):
		var nm := SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(sid))
		opts.append({"id": "stone:gift:" + sid, "label": ("TAKE " + nm) if int(s.get(sid, 0)) < 99 else (nm + " FULL"),
			"info": SurvivalCastingStones.short_info(sid)})
	if opts.is_empty():
		opts.append({"id": "stone:none", "label": "NO UNKNOWN STONE"})
	return opts


func _stone_owned_list(exclude: String) -> Array[String]:
	var s := SurvivalState.data()
	var out: Array[String] = []
	for sid in SurvivalCastingStones.all_ids():
		var n := int(s.get(sid, 0))
		if sid == exclude:
			n -= 1
		if n > 0:
			out.append(sid)
	return out


func _confirm_stone_event(id: String) -> bool:
	var npc := active_event
	var enc := String(npc.get("id", ""))
	var kind := String(npc.get("kind", ""))
	var rec := SurvivalState.stone_record(enc)
	if rec.is_empty():
		rec = SurvivalState.ensure_stone_encounter(enc, kind)
	if not id.begins_with("stone:"):
		return false
	var parts := id.split(":", false, 2)
	var action := String(parts[1]) if parts.size() > 1 else ""
	var arg := String(parts[2]) if parts.size() > 2 else ""
	match action:
		"buy":
			var buy_res := SurvivalState.buy_stone(enc, arg)
			event_feedback = String(buy_res.msg)
			event_index = 0
			return true
		"output":
			rec["trade"] = {"stage": "first", "output": arg, "first": "", "second": "", "page": 0}
			SurvivalState.patch_stone_record(enc, {"trade": rec.trade})
			event_feedback = "Choose the first of the two stones to give."
			event_index = 0
			return true
		"page":
			var trade: Dictionary = (rec.get("trade", {}) as Dictionary).duplicate()
			trade["page"] = maxi(0, int(arg))
			SurvivalState.patch_stone_record(enc, {"trade": trade})
			event_index = 0
			return true
		"first":
			var trade2: Dictionary = (rec.get("trade", {}) as Dictionary).duplicate()
			trade2["first"] = arg
			trade2["stage"] = "second"
			trade2["page"] = 0
			SurvivalState.patch_stone_record(enc, {"trade": trade2})
			event_feedback = "Choose the second stone to give."
			event_index = 0
			return true
		"second":
			var trade3: Dictionary = (rec.get("trade", {}) as Dictionary).duplicate()
			trade3["second"] = arg
			trade3["stage"] = "confirm"
			SurvivalState.patch_stone_record(enc, {"trade": trade3})
			event_feedback = "Give %s + %s for %s? Z: confirm, X: cancel." % [
				SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(String(trade3.first))),
				SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(String(trade3.second))),
				SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(String(trade3.output)))]
			event_index = 0
			return true
		"back":
			SurvivalState.patch_stone_record(enc, {"trade": {}})
			event_feedback = SurvivalCastingStones.npc_text(kind)
			event_index = 0
			return true
		"confirm":
			var trade4: Dictionary = rec.get("trade", {})
			var trade_res := SurvivalState.trade_stones(enc, String(trade4.get("first", "")),
				String(trade4.get("second", "")), String(trade4.get("output", "")))
			if bool(trade_res.get("ok", false)):
				_finish_stone_event(enc, String(trade_res.msg))
			else:
				event_feedback = String(trade_res.msg)
			return true
		"duel":
			_start_magus_duel(enc)
			return true
		"claim":
			var claim_res := SurvivalState.claim_stone_reward(enc, arg)
			if bool(claim_res.get("ok", false)):
				_finish_stone_event(enc, String(claim_res.msg))
			else:
				event_feedback = String(claim_res.msg)
			return true
		"gift":
			var gift_res := SurvivalState.claim_stone_gift(enc, arg)
			if bool(gift_res.get("ok", false)):
				_finish_stone_event(enc, String(gift_res.msg))
			else:
				event_feedback = String(gift_res.msg)
			return true
		"none":
			event_feedback = "No unknown stone remains. The Scribe has nothing to give."
			return true
	return false


func _start_magus_duel(enc: String) -> void:
	var st := SurvivalState.stratum()
	var candidate := "human_s%d_cantor" % st
	if SurvivalData.demon_by_id(candidate).is_empty():
		candidate = "human_s%d_a" % st
	if SurvivalData.demon_by_id(candidate).is_empty():
		event_feedback = "The Magus has no challenger body on this stratum."
		return
	var stats := recruit_stats(candidate)
	var s := SurvivalState.data()
	SurvivalState.patch({"duel": {
		"encounter": enc,
		"candidate": candidate,
		"stats": stats,
		"replace": "",
		"purpose": "stone",
		"stone_encounter": enc,
		"label": "NAMELESS MAGUS",
		"snapshot": {
			"fallen_hp": int(s.fallen_hp), "fallen_en": int(s.fallen_en),
			"party": (s.get("party", []) as Array).duplicate(true),
			"continues": int(s.continues),
			"gains": (s.get("gains", {}) as Dictionary).duplicate(true),
			"hero_souls": (s.get("hero_souls", []) as Array).duplicate(true),
		},
	}})
	event_open = false
	active_event = {}
	talking_npc = {}
	npc_picture.visible = false
	_begin_battle({"id": candidate})


func _finish_stone_event(enc: String, msg: String) -> void:
	SurvivalState.mark_stone_done(enc)
	for npc in npcs.duplicate():
		if String(npc.id) == enc:
			npcs.erase(npc)
	event_open = false
	active_event = {}
	talking_npc = {}
	_up_needs_release = true
	refresh_front_picture()
	feedback(msg)
	_sync_party_from_state()
	_redraw()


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
	if String(active_event.get("role", "")) in SurvivalAllies.COMPANION_ROLES:
		if id == "leave":
			close_event()
			return id
		if _confirm_recruit(id):
			var gone := String(active_event.id)
			for npc in npcs.duplicate():
				if String(npc.id) == gone:
					npcs.erase(npc)
			feedback(event_feedback)
			event_open = false
			active_event = {}
			talking_npc = {}
			_up_needs_release = true
			refresh_front_picture()
			_sync_party_from_state()
		_redraw()
		return id
	if String(active_event.get("role", "")) in ["notebook", "mirror", "priest"]:
		if id == "leave":
			close_event()
		elif id.begins_with("mark:"):
			answer_notebook(id.get_slice(":", 1))
		elif id.begins_with("pupil:"):
			teach_pupil(active_event, id.get_slice(":", 1))
		else:
			answer_mirror(active_event, id)
		return id
	if String(active_event.get("role", "")) == "confessor":
		if id == "leave":
			close_event()
		else:
			confess(active_event, id.get_slice(":", 1))
		return id
	if id != "leave" and _confirm_fortune_event(id):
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
		feedback(event_feedback)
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
		feedback("RELIC TAKEN: %s — equip it at RELICS" % SurvivalRelics.name_of(picked), [], "chest")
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
	# Rede de segurança: texto que passaria da borda da tela é reduzido/cortado com "..." (TextFit).
	var room := SCREEN.x - x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		room = 2.0 * minf(x, SCREEN.x - x)
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		room = x
	var fitted := TextFit.fit_line(font, text, px, maxf(8.0, room - 4.0))
	text = fitted.text
	px = fitted.px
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
	if bell_open:
		_draw_bell_panel()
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
	elif menu_open and map_duat.view != "playing":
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
	var rows_n := shop_rows().size()
	# D-143: a loja ganhou relíquia extra (MARKET) e REROLL; o painel cresce com as linhas.
	var h := maxf(300.0, 62.0 + rows_n * 36.0 + 34.0)
	var b := Rect2(158, maxf(8.0, 246.0 - h / 2.0), 500, h)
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
		var is_relic := String(row.kind) in ["relic", "relic2"]
		var name := String(row.label)
		if is_relic:
			name += "  (RELIC)"
		elif String(row.kind) == "item":
			name += "  x%d" % int(row.owned)
		_text(bold_font(), ("> " if selected else "  ") + name, b.position.x + 16, row_y + 10, 12,
				GOLD_INK if is_relic else (PURPLE_INK if String(row.kind) == "reroll" else ink))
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
			(md.codex as Array).filter(func(id: Variant) -> bool:
				return SurvivalData.RETIRED_DEMONS.all(func(d: Dictionary) -> bool: return String(d.id) != String(id))).size(),
			SurvivalData.DEMONS.size()], cx, box.position.y + 130, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "OMEN UNLOCKED: %d/%d" % [int(md.omen_unlocked), SurvivalMeta.MAX_OMEN],
			cx, box.position.y + 152, 11, BLUE_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "Z: NEW RUN     X: TITLE", cx, box.position.y + 200, 13, GREEN_INK, HORIZONTAL_ALIGNMENT_CENTER)


# ------------------------------------------------------------ entrada

func _key(event: InputEvent) -> InputEventKey:
	if not (event is InputEventKey) or not event.pressed:
		return null
	var key := event as InputEventKey
	# D-185: segurar uma seta repete nos menus e no mapa; confirmar e fechar não repetem.
	if key.echo and not key.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return null
	return key


func _uses_base_pause() -> bool:
	return false


func _unhandled_input(event: InputEvent) -> void:
	if settings_overlay != null and is_instance_valid(settings_overlay) and settings_overlay.visible:
		return
	# D-197: tocando o sino, Z bate e X larga a corda.
	if bell_open:
		var strike := _key(event)
		if strike == null:
			return
		match strike.keycode:
			KEY_Z, KEY_ENTER, KEY_KP_ENTER:
				if not strike.echo:
					strike_bell()
			KEY_X, KEY_ESCAPE: close_bell()
		get_viewport().set_input_as_handled()
		return
	if cleared_open:
		var k := _key(event)
		if k == null:
			return
		if k.keycode in [KEY_Z, KEY_ENTER, KEY_KP_ENTER]:
			_choose_new_run()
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
					if map_duat.active():
						move_menu(-1)
					elif menu_target < 0 and heal_target < 0 and menu_sub == "":
						menu_tab = posmod(menu_tab - 1, 3)
						menu_feedback = _menu_hint()
						_redraw()
					else:
						move_menu(-1)
				KEY_RIGHT:
					if map_duat.active():
						move_menu(1)
					elif menu_target < 0 and heal_target < 0 and menu_sub == "":
						menu_tab = posmod(menu_tab + 1, 3)
						menu_feedback = _menu_hint()
						_redraw()
					else:
						move_menu(1)
				KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: confirm_menu()
				KEY_R:
					if map_duat.active() and map_duat.view == "reward":
						map_duat.reroll()
				KEY_TAB:
					if menu_tab == 2 and codex_mode == "spells":
						cycle_spell_origin(1)
				KEY_F:
					if menu_tab == 2 and codex_mode == "spells":
						cycle_spell_function()
				KEY_N:
					if menu_tab == 0 and menu_target < 0 and menu_sub == "" and not map_duat.active():
						SurvivalState.set_ai_no_kill(not SurvivalState.ai_no_kill())
						menu_feedback = "Global NO KILL lock: %s" % ("ON (AUTO allies never kill foes)" if SurvivalState.ai_no_kill() else "OFF")
						_redraw()
				KEY_X, KEY_ESCAPE, KEY_C:
					if map_duat.active():
						map_duat.back()
					elif menu_sub != "":
						back_menu_sub()
					elif menu_target >= 0:
						menu_target = -1
						menu_feedback = _menu_hint()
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
						reserve_feedback = "Roster full: choose who leaves for the newcomer (Z). X cancels." if replace_mode else "CANCELLED."
					elif replace_mode:
						_cancel_replace()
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
	# Título à esquerda e dados à direita dividem a faixa sem se tocar (TextFit).
	var half := (bar.size.x - 36.0) * 0.5
	var bold_f := ui_bold if ui_bold != null else ui_font
	TextFit.draw(hud, bold_f, title, Rect2(bar.position.x + 12, bar.position.y + 4, half, 20), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 8, false)
	TextFit.draw(hud, bold_f, right_text, Rect2(bar.end.x - 12 - half, bar.position.y + 4, half, 20), 12, GOLD_INK, HORIZONTAL_ALIGNMENT_RIGHT, 8, false)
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
		var font := ui_bold if selected and ui_bold != null else ui_font
		TextFit.draw(hud, font, label, cell_rect.grow(-4.0), 12, Color.WHITE if selected else INK, HORIZONTAL_ALIGNMENT_CENTER, 8, true, null, "", true)
	hud.draw_line(Vector2(bar.position.x + 10, bar.position.y + 84), Vector2(bar.end.x - 10, bar.position.y + 84), Color(1, 1, 1, 0.2))
	TextFit.draw(hud, ui_font, feedback, Rect2(bar.position.x + 12, bar.position.y + 88, bar.size.x - 24, 26), 11, INK, HORIZONTAL_ALIGNMENT_LEFT, 8, true)


## D-185: relíquias paradas que ainda cabem em alguém do grupo (0 = nada a fazer no RELICS).
func unequipped_relics() -> int:
	var worn := {}
	var free_slots := 0
	for w in relic_wearers():
		for id in w.relics:
			worn[String(id)] = true
		free_slots += maxi(0, int(w.cap) - (w.relics as Array).size())
	var idle := 0
	for id in _owned_relics():
		if not worn.has(id):
			idle += 1
	return mini(idle, free_slots)


## D-185: direção e distância das escadas já vistas ("" enquanto não foram vistas).
func stairs_hint() -> String:
	if stairs_prop.is_empty() or not (props_seen.has(String(stairs_prop.id)) or visited.has(stairs_prop.cell)):
		return ""
	return _direction_to(stairs_prop.cell)


func _direction_to(target: Vector2i) -> String:
	var delta := target - cell
	var arrow := "N"
	if absi(delta.x) >= absi(delta.y):
		arrow = "E" if delta.x > 0 else "W"
	else:
		arrow = "S" if delta.y > 0 else "N"
	return "%s %d" % [arrow, absi(delta.x) + absi(delta.y)]


## D-185: o estrato (esquerda) e o guardião (direita) dividem uma linha sem se sobrepor: o
## aviso do guardião encurta e, se ainda não couber, o texto do estrato diminui.
func fit_top_line(stratum_txt: String, warden_txt: String, warden_short: String, room: float) -> Dictionary:
	var font: Font = bold_font()
	var width := func(text: String, size_px: int) -> float:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var px := 13 if stratum_txt.length() <= 24 else 11
	var left: float = width.call(stratum_txt, px)
	var warden := warden_txt if left + 10.0 + float(width.call(warden_txt, 12)) <= room else warden_short
	while px > 8 and float(width.call(stratum_txt, px)) + 10.0 + float(width.call(warden, 12)) > room:
		px -= 1
	return {"px": px, "warden": warden}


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
		var eopts := event_options()
		var labels: Array[String] = []
		for o in eopts:
			labels.append(String(o.label))
		var efeed := String(event_feedback)
		# Decisão do criador (2026-12-05): a oferta de pedra mostra o que a magia faz,
		# quantos ACT custa e quantos alvos atinge, sem repetir o nome da magia.
		if SurvivalCastingStones.is_npc_kind(String(active_event.get("kind", ""))) and not eopts.is_empty():
			var sel_info := String((eopts[clampi(event_index, 0, eopts.size() - 1)] as Dictionary).get("info", ""))
			if not sel_info.is_empty():
				efeed = sel_info if efeed.is_empty() else efeed + "   |   " + sel_info
		_draw_choice_bar(String(active_event.name), "HP %d/%d   MACCA %dM" % [int(s.get("fallen_hp", 0)),
				SurvivalState.fallen_max_hp(), macca], labels, event_index, efeed)
		return
	if stairs_open:
		var labels: Array[String] = []
		for o in stairs_options():
			labels.append(String(o.label))
		var ascending := bool(active_stairs.get("ascending", false))
		var status := "ASCEND" if ascending else ("WARDEN DOWN" if SurvivalState.warden_down() else "SEALED")
		if not ascending and SurvivalState.warden_down() and SurvivalState.stratum() < SurvivalStrata.COUNT \
				and not descent_leftovers().is_empty():
			status = "LEFT BEHIND: " + descent_leftovers()
		var sopts := stairs_options()
		var sfeed := String(sopts[clampi(stairs_index, 0, sopts.size() - 1)].get("info", stairs_feedback)) if not sopts.is_empty() else stairs_feedback
		_draw_choice_bar("%s — STRATUM %d/%d" % [String(active_stairs.name), SurvivalState.stratum(), SurvivalStrata.COUNT],
				status, labels, stairs_index, sfeed)
		return
	if waystone_open:
		var labels: Array[String] = []
		for o in waystone_options():
			labels.append(String(o.label))
		_draw_choice_bar(String(active_waystone.get("label", "WAYSTONE")), "FAST TRAVEL", labels, waystone_index, waystone_feedback)
		return
	var npc := npc_near()
	var prop := prop_near() if npc.is_empty() else {}
	var post := post_ahead()
	var wall := wall_ahead()
	var bell := bell_near()
	var glyph := glyph_here()
	var crypt := crypt_near()
	if String(crypt_trial.get("phase", "")) == "choose":
		_str("CHOOSE THE VOICE: %ds%s" % [int(ceil(float(crypt_trial.left))), "  Z: THIS ONE" if not crypt.is_empty() else ""],
				420, LOCATION_LINE_Y + 15.5, ENEMY_INK, 12, true)
	elif not glyph.is_empty():
		_str("Z: EXAMINE THE MARK", 420, LOCATION_LINE_Y + 15.5, GOLD_INK, 12, true)
	elif not crypt.is_empty():
		var spent := crypt_done(String(crypt.id)) and crypt_trial.is_empty()
		_str("SARCOPHAGI (SILENT)" if spent else ("WATCH THE LIGHT" if not crypt_trial.is_empty() else "Z: WAKE THE SARCOPHAGI"),
				420, LOCATION_LINE_Y + 15.5, INK if spent else GOLD_INK, 12, true)
	elif not wall.is_empty() and bool(_wall_state(String(wall.id)).revealed):
		_str("Z: OPEN FALSE WALL", 420, LOCATION_LINE_Y + 15.5, WALL_MAP_INK, 12, true)
	elif not bell.is_empty():
		var silent := bell_rung(String(bell.id))
		_str("BELL (SILENT)" if silent else "Z: RING THE BELL", 420, LOCATION_LINE_Y + 15.5,
				INK if silent else GOLD_INK, 12, true)
	elif not post.is_empty():
		var spent := (s.get("posts_used", []) as Array).has(String(post.id))
		_str("TOMB (EMPTY)" if spent else "Z: SEARCH THE TOMB", 420, LOCATION_LINE_Y + 15.5,
				INK if spent else GOLD_INK, 12, true)
	elif not npc.is_empty() and String(npc.get("role", "")) == "sanctuary":
		_str("Z: HEAL & SHOP", 420, LOCATION_LINE_Y + 15.5, GREEN_INK, 12, true)
	elif not npc.is_empty() and String(npc.get("role", "")) in ["event", "recruit", "yoch", "anubis", "fallen", "hint", "confessor", "notebook", "mirror", "priest"]:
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
			if prop.get("ascending", false):
				prompt = "Z: RETURN STAIRS"
				pcolor = CYAN_INK
			else:
				prompt = "Z: DESCEND STAIRS" if SurvivalState.warden_down() else "Z: SEALED STAIRS"
				pcolor = CYAN_INK if SurvivalState.warden_down() else ENEMY_INK
		elif pkind == "waystone":
			prompt = "Z: WAYSTONE TRAVEL"
			pcolor = BLUE_INK
		_str(prompt, 420, LOCATION_LINE_Y + 15.5, pcolor, 12, true)
	elif not loot_toast.is_empty():
		_str(loot_toast, 420, LOCATION_LINE_Y + 15.5, _notice_color, 11, true)
	_draw_growth()
	var r := SURVIVAL_PANEL_RECT
	hud.draw_line(Vector2(r.position.x, r.position.y + 0.5), Vector2(r.end.x, r.position.y + 0.5), Color(1, 1, 1, 0.35))
	var x := r.position.x + 8
	var right := r.end.x - 8
	var stratum_txt := "STRATUM %d/%d" % [SurvivalState.stratum(), SurvivalStrata.COUNT]
	if SurvivalState.omen() > 0:
		stratum_txt += "  OMEN %d" % SurvivalState.omen()
	# D-143 (1/2): caminho e regra do estrato.
	var choice := SurvivalFortune.choice_of(SurvivalState.stratum(), s)
	if not choice.is_empty():
		stratum_txt += " · %s · %s" % [String(SurvivalFortune.PATH_INFO[choice.path].name).replace(" PATH", ""),
			String(SurvivalFortune.RULE_INFO[choice.rule].name)]
	var warden_txt := "WARDEN DOWN — DESCEND" if SurvivalState.warden_down() else "WARDEN AWAITS"
	var warden_short := "DESCEND" if SurvivalState.warden_down() else warden_txt
	if SurvivalState.warden_down() and SurvivalState.stratum() < SurvivalStrata.COUNT and not stairs_hint().is_empty():
		warden_txt = "WARDEN DOWN — STAIRS " + stairs_hint()
		warden_short = "STAIRS " + stairs_hint()
	if SurvivalState.run_cleared():
		warden_txt = "ALL WARDENS DOWN!"
		warden_short = warden_txt
	var line := fit_top_line(stratum_txt, warden_txt, warden_short, right - x)
	_str(stratum_txt, x, r.position.y + 18, Color.WHITE, int(line.px), true)
	_str(String(line.warden), right, r.position.y + 18, GREEN_INK if SurvivalState.warden_down() else ENEMY_INK, 12, true, HORIZONTAL_ALIGNMENT_RIGHT)
	_str("MACCA %dM" % macca, x, r.position.y + 40, GOLD_INK, 12, true)
	# D-181: a lua sai do painel de baixo e vai para o topo esquerdo da HUD.
	_draw_moon(Vector2(FRAME_RECT.position.x + 14, FRAME_RECT.position.y + 20), SurvivalFortune.moon_index(_moon_steps))
	_str("CONTINUES %d/%d" % [int(s.get("continues", 0)), SurvivalState.max_continues()], right, r.position.y + 40, INK, 11, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var idle := unequipped_relics()
	_str("ITEMS x%d   RELICS %d%s   M:MAP C:MENU" % [SurvivalState.total_items(), (s.get("relics", []) as Array).size(),
			"" if idle == 0 else " (%d UNEQUIPPED)" % idle], x, r.position.y + 61, INK, 10)
	_str("NEXT: %s" % nearest_demon_hint(), right, r.position.y + 61, ENEMY_INK, 11, true, HORIZONTAL_ALIGNMENT_RIGHT)


const MOON_PAINT := preload("res://scripts/survival/survival_moon_art.gd")
var _moon_art := MOON_PAINT.new()


## D-184 (criador 2026-11-28): "Órbita" — as 8 fases em círculo no topo esquerdo, a atual grande
## no centro e um trilho que enche até a próxima. Só FULL e NEW têm efeito (D-181).
func _draw_moon(_at: Vector2, index: int) -> void:
	var progress := float(posmod(_moon_steps, SurvivalFortune.MOON_STEPS)) / float(SurvivalFortune.MOON_STEPS)
	var c := Vector2(FRAME_RECT.position.x + 58, FRAME_RECT.position.y + 58)
	hud.draw_circle(c, 52.0, Color(MOON_PAINT.PLUM, 0.78))
	hud.draw_arc(c, 40.0, 0.0, TAU, 64, MOON_PAINT.WINE, 1.0)
	var gap := 0.27 # folga angular em volta de cada lua pequena
	var from := -PI * 0.5 + TAU * index / 8.0 + gap
	var span := TAU / 8.0 - gap * 2.0
	hud.draw_arc(c, 40.0, from, from + span, 12, MOON_PAINT.CRIMSON, 3.0)
	hud.draw_arc(c, 40.0, from, from + span * progress, 12, MOON_PAINT.BONE, 3.0)
	for i in 8:
		var p := (c + Vector2.from_angle(-PI * 0.5 + TAU * i / 8.0) * 40.0).round()
		if i == index:
			hud.draw_circle(p, 10.0, MOON_PAINT.OCHRE)
		hud.draw_texture(_moon_art.texture(i, 14, 1, i != index), p - Vector2(7, 7))
	hud.draw_texture(_moon_art.texture(index, 22, 2), c - Vector2(22, 22))
	var col := moon_title_color(index)
	var x := FRAME_RECT.position.x + 10
	# Placa atrás do texto da lua: nunca texto solto sobre a arte da parede.
	var lines: Array[String] = ["%s MOON" % SurvivalFortune.moon_name(index), moon_steps_text(_moon_steps), moon_effect_text(index)]
	var plate_w := 0.0
	for i in lines.size():
		if not lines[i].is_empty():
			plate_w = maxf(plate_w, ui_bold.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, [12, 9, 10][i]).x)
	var plate_h := 44.0 if not lines[2].is_empty() else 30.0
	hud.draw_rect(Rect2(x - 4, c.y + 56, plate_w + 10, plate_h), Color(MOON_PAINT.PLUM, 0.78))
	_moon_text("%s MOON" % SurvivalFortune.moon_name(index), x, c.y + 68, col, 12)
	_moon_text(moon_steps_text(_moon_steps), x, c.y + 82, MOON_PAINT.FOG, 9)
	if not moon_effect_text(index).is_empty():
		_moon_text(moon_effect_text(index), x, c.y + 96, col, 10)


static func moon_steps_text(steps: int) -> String:
	var left := SurvivalFortune.MOON_STEPS - posmod(steps, SurvivalFortune.MOON_STEPS)
	return "%d STEP%s LEFT" % [left, "" if left == 1 else "S"]


static func moon_effect_text(index: int) -> String:
	if index == SurvivalFortune.MOON_FULL:
		return "DEMONS GROW STRONGER"
	if index == SurvivalFortune.MOON_NEW:
		return "DEMONS GROW WEAKER"
	return ""


static func moon_title_color(index: int) -> Color:
	if index == SurvivalFortune.MOON_FULL:
		return MOON_PAINT.RED.lightened(0.25)
	if index == SurvivalFortune.MOON_NEW:
		return Color("9a8f8f")
	return MOON_PAINT.BONE


func _moon_text(text: String, x: float, y: float, col: Color, size_px: int) -> void:
	_str(text, x + 1, y + 1, Color(0, 0, 0, 0.9), size_px, true)
	_str(text, x, y, col, size_px, true)


## D-187: linha em volta de cada tile explorado e a grade do fundo no mapa completo.
const MAP_TILE_LINE := Color(1, 1, 1, 0.16)
const MAP_GRID_LINE := Color(1, 1, 1, 0.06)


## D-187 (criador): os tiles do santuário (onde nenhum demônio entra) ficam esverdeados nos dois
## mapas; mais fortes nos pisados que nos só vistos.
func _tile_tint(m: Vector2i) -> Color:
	if not SurvivalStrata.sanctuary_zone(SurvivalState.stratum(), SurvivalState.uses_authored_second()).has_point(m):
		# Sala explorada e curada (criador 2026-12-03): azul.
		if _room_tint_cells().has(m):
			return Color(BLUE_INK, 0.42 if visited.has(m) else 0.26)
		return Color(0, 0, 0, 0)
	return Color(GREEN_INK, 0.42 if visited.has(m) else 0.24)


func _draw_map_grid(view: Rect2, origin: Vector2, px: float) -> void:
	var x := view.position.x + fposmod(origin.x - view.position.x, px)
	while x < view.end.x:
		_overlay.draw_line(Vector2(x + 0.5, view.position.y), Vector2(x + 0.5, view.end.y), MAP_GRID_LINE, 1.0)
		x += px
	var y := view.position.y + fposmod(origin.y - view.position.y, px)
	while y < view.end.y:
		_overlay.draw_line(Vector2(view.position.x, y + 0.5), Vector2(view.end.x, y + 0.5), MAP_GRID_LINE, 1.0)
		y += px


## D-066 + Fase 1: marcadores distintos no minimapa (santuário, baús, escadas, waystones,
## guardião dourado e Floater Eyes).
func _draw_automap() -> void:
	# D-143 (2.5 DARKNESS): sem automapa no estrato.
	if SurvivalFortune.current_rule() == "darkness":
		automap.draw_rect(Rect2(Vector2.ZERO, automap.size), Color(0.02, 0.02, 0.03, 1.0))
		automap.draw_string(ui_font, Vector2(0, automap.size.y * 0.5 + 4), "DARKNESS", HORIZONTAL_ALIGNMENT_CENTER,
				automap.size.x, 11, ENEMY_INK)
		return
	super._draw_automap()
	var inner := automap.size
	var center := Vector2(floor(inner.x / 2.0) - CELL_PX / 2.0, floor(inner.y / 2.0) - CELL_PX / 2.0)
	# D-197: sinos já vistos.
	for bell: Dictionary in bells:
		if map_seen.has(bell.cell) or visited.has(bell.cell):
			_draw_bell_mark(automap, Rect2(center + Vector2((bell.cell - cell) * CELL_PX), Vector2(CELL_PX, CELL_PX)), bell)
	for crypt: Dictionary in crypts:
		for at_cell: Vector2i in crypt.cells:
			if at_cell != cell and crypt_seen(crypt, at_cell):
				_draw_crypt_mark(automap, Rect2(center + Vector2((at_cell - cell) * CELL_PX),
						Vector2(CELL_PX, CELL_PX)), crypt)
	for glyph: Dictionary in glyphs:
		if glyph.cell != cell and glyph_seen(glyph):
			_draw_glyph_mark(automap, Rect2(center + Vector2((glyph.cell - cell) * CELL_PX),
					Vector2(CELL_PX, CELL_PX)), glyph)
	# D-190: paredes falsas conhecidas.
	for wall: Dictionary in false_walls:
		var state := _wall_state(String(wall.id))
		if bool(state.revealed) and not (bool(state.open) and wall.cell == cell):
			var at := Rect2(center + Vector2((wall.cell - cell) * CELL_PX), Vector2(CELL_PX, CELL_PX))
			_draw_wall_mark(automap, at, bool(state.open))
			if bool(state.open):
				_draw_used_mark(automap, at)
	# D-194: postos já vistos.
	if SurvivalState.stratum() == 1:
		for post: Dictionary in POSTS.all():
			if post_seen(post) and post.cell != cell:
				_draw_post_mark(automap,Rect2(center + Vector2((post.cell - cell) * CELL_PX),
						Vector2(CELL_PX, CELL_PX)), post)
	# D-189: ghouls em azul e as ondas das brigas (mesmo em casas ainda não vistas).
	if enemies != null:
		for enemy in enemies.entries:
			if bool(enemy.get("ghoul", false)) and enemies.seen.has(enemy.id):
				var at := Rect2(center + Vector2((enemy.cell - cell) * CELL_PX) + Vector2(4, 4), Vector2(8, 8))
				automap.draw_rect(at, GHOUL_MAP_FILL)
				automap.draw_rect(at, GHOUL_MAP_INK, false, 1.0)
	for spot in fight_spots():
		_draw_waves(automap, center + (spot - Vector2(cell)) * CELL_PX + Vector2(CELL_PX, CELL_PX) * 0.5,
				CELL_PX * 0.6, Rect2(Vector2.ZERO, inner))
	var s := SurvivalState.data()
	var opened_chests: Array = s.get("opened_chests", [])
	var active_ws: Array = s.get("activated_waystones", [])
	# Santuário: cruz verde no tile inicial.
	var ent := SurvivalStrata.entrance(SurvivalState.stratum(), SurvivalState.uses_authored_second())
	if visited.has(ent) and ent != cell:
		var ep := center + Vector2((ent - cell) * CELL_PX)
		automap.draw_rect(Rect2(ep + Vector2(6, 3), Vector2(4, 10)), GREEN_INK)
		automap.draw_rect(Rect2(ep + Vector2(3, 6), Vector2(10, 4)), GREEN_INK)
	# D-143 (2.4 KEEN EYES): baús e eventos aparecem sem ser vistos.
	var keen := SurvivalFortune.current_rule(s) == "keen_eyes"
	if keen:
		for npc in npcs:
			if String(npc.get("role", "")) != "event" or npc.cell == cell:
				continue
			automap.draw_circle(center + Vector2((npc.cell - cell) * CELL_PX) + Vector2(8, 8), 3.0, PURPLE_INK)
	# D-143 (3.6): armadilhas já disparadas.
	for trap in traps:
		if not (s.get("traps_hit", []) as Array).has(String(trap.id)) or trap.cell == cell:
			continue
		var tp := center + Vector2((trap.cell - cell) * CELL_PX)
		automap.draw_line(tp + Vector2(4, 4), tp + Vector2(12, 12), ENEMY_INK, 1.5)
		automap.draw_line(tp + Vector2(12, 4), tp + Vector2(4, 12), ENEMY_INK, 1.5)
	var rooms_done: Array = s.get("rooms_done", [])
	if not special_room.is_empty() and special_room.cell != cell and (props_seen.has(String(special_room.id))
			or visited.has(special_room.cell) or rooms_done.has(String(special_room.id))):
		var rp := center + Vector2((special_room.cell - cell) * CELL_PX)
		var room_ink: Color = ENEMY_INK if String(special_room.room) == "challenge" else GOLD_INK
		automap.draw_rect(Rect2(rp + Vector2(3, 3), Vector2(10, 10)),
				_map_ink(room_ink, rooms_done.has(String(special_room.id))), false, 1.5)
		if rooms_done.has(String(special_room.id)):
			_draw_used_mark(automap, Rect2(rp, Vector2(CELL_PX, CELL_PX)))
	# Baús, escadas e waystones já avistados ou visitados.
	for c_prop in chests:
		var mc: Vector2i = c_prop.cell
		var opened := opened_chests.has(String(c_prop.id))
		if mc == cell or (not keen and not opened and not props_seen.has(String(c_prop.id)) and not visited.has(mc)):
			continue
		var p := center + Vector2((mc - cell) * CELL_PX)
		var col := GOLD_INK if String(c_prop.get("tier", "normal")) == "rare" else Color("e8b85a")
		automap.draw_rect(Rect2(p + Vector2(4, 5), Vector2(8, 6)), _map_ink(col, opened))
		if opened:
			_draw_used_mark(automap, Rect2(p, Vector2(CELL_PX, CELL_PX)))
	for ws in waystones:
		var mc: Vector2i = ws.cell
		var lit := active_ws.has(String(ws.id))
		if mc == cell or (not lit and not props_seen.has(String(ws.id)) and not visited.has(mc)):
			continue
		var p := center + Vector2((mc - cell) * CELL_PX) + Vector2(8, 8)
		var col := _map_ink(CYAN_INK, true) if lit else BLUE_INK.darkened(0.25)
		automap.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)]), col)
		if lit:
			_draw_used_mark(automap, Rect2(p - Vector2(8, 8), Vector2(CELL_PX, CELL_PX)))
	var live := {}
	for npc in npcs:
		live[npc.cell] = String(npc.id)
	for mark: Dictionary in used_npc_marks():
		var mc: Vector2i = mark.cell
		if mc == cell or String(live.get(mc, mark.id)) != String(mark.id):
			continue
		var p := center + Vector2((mc - cell) * CELL_PX)
		automap.draw_texture(marker_tex, p, _map_ink(Color.WHITE, true))
		_draw_used_mark(automap, Rect2(p, Vector2(CELL_PX, CELL_PX)))
	for stairs in [stairs_prop, return_stairs_prop]:
		if stairs.is_empty():
			continue
		var sc: Vector2i = stairs.cell
		var used := touched(String(stairs.id))
		if sc != cell and (used or props_seen.has(String(stairs.id)) or visited.has(sc)):
			var p := center + Vector2((sc - cell) * CELL_PX)
			var col := GOLD_INK if SurvivalState.warden_down() or stairs.get("ascending", false) else CYAN_INK
			automap.draw_colored_polygon(PackedVector2Array([p + Vector2(3, 4), p + Vector2(13, 4), p + Vector2(8, 13)]),
					_map_ink(col, used))
			if used:
				_draw_used_mark(automap, Rect2(p, Vector2(CELL_PX, CELL_PX)))
	if not enemies_enabled or enemies == null:
		return
	var run_seed := int(s.get("seed", 1))
	for enemy in enemies.entries:
		if not enemies.seen.has(enemy.id) or enemy.cell == cell:
			continue
		var p := center + Vector2((enemy.cell - cell) * CELL_PX)
		if bool(enemy.get("warden", false)):
			automap.draw_rect(Rect2(p + Vector2(1.5, 1.5), Vector2(13, 13)), GOLD_INK, false, 1.0)
		elif SurvivalFortune.is_treasure(run_seed, String(enemy.id)):
			# D-143 (7.5): o tesouro também é dourado no automapa.
			automap.draw_rect(Rect2(p + Vector2(1.5, 1.5), Vector2(13, 13)), GOLD_INK, false, 1.0)
		elif SurvivalData.floater_eye_count(run_seed, String(enemy.id)) > 0:
			automap.draw_rect(Rect2(p + Vector2(11.0, 2.0), Vector2(3.0, 3.0)), FLOATER_EYE_INK)


# ------------------------------------------------------------ demônios

## D-185: cada passo é salvo (fechar o jogo no meio da exploração perdia posição, mapa e
## inimigos desde a última luta). Com luta marcada, o _begin_battle já salvou a lista completa.
func _after_player_step() -> void:
	_resolve_player_step()
	_autosave()


func _autosave() -> void:
	if not encounter_pending and enemies != null:
		_save_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_autosave()


func _resolve_player_step() -> void:
	# D-201: passos sem lutar.
	_calm_steps += 1
	loot_toast = ""
	# D-143 (5.2): a lua muda a cada 16 passos.
	var moon_before := SurvivalFortune.moon_index(_moon_steps)
	_moon_steps += 1
	var moon_after := SurvivalFortune.moon_index(_moon_steps)
	if moon_after != moon_before:
		SurvivalState.patch({"moon_steps": _moon_steps})
		if moon_after in [SurvivalFortune.MOON_FULL, SurvivalFortune.MOON_NEW]:
			show_notice("%s MOON: %s" % ["FULL" if moon_after == SurvivalFortune.MOON_FULL else "NEW",
				"demons grow stronger and bolder" if moon_after == SurvivalFortune.MOON_FULL else "demons grow weaker and calmer"], [], "risk")
	# D-143 (3.6): armadilha escondida (vale mesmo sem inimigos ativos no mapa).
	if not encounter_pending and _spring_trap():
		return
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


## D-143 (3.6): pisa numa armadilha ainda não disparada. Devolve true se começou uma luta.
func _spring_trap() -> bool:
	var s := SurvivalState.data()
	for trap in traps:
		if trap.cell != cell:
			continue
		var trap_id := String(trap.id)
		var ambush_id := ""
		if String(trap.trap) == "ambush":
			ambush_id = SurvivalFortune.stratum_foe(int(s.get("seed", 1)), SurvivalState.stratum(), trap_id) + "@trap"
		var hit: Array = (s.get("traps_hit", []) as Array).duplicate()
		if hit.has(trap_id):
			# Um único disparo, com direito a reencontrar o ladrão da emboscada interrompida.
			var key := SurvivalState.gilded_theft_key(ambush_id, "", trap_id)
			if SurvivalState.stratum() != 3 or ambush_id.is_empty() or SurvivalState.gilded_theft_at(key).is_empty():
				continue
		else:
			hit.append(trap_id)
			SurvivalState.patch({"traps_hit": hit})
		match String(trap.trap):
			"wound":
				_cut_party_hp(SurvivalFortune.TRAP_HP_CUT)
				feedback("TRAP! Blades from the floor: the party loses 10% HP.", [], "trap")
			"toll":
				var lost := mini(SurvivalFortune.TRAP_MACCA, int(s.get("macca", 0)))
				SurvivalState.patch({"macca": int(s.get("macca", 0)) - lost})
				feedback("TRAP! A cursed toll: -%dM." % lost, [], "trap")
			"ambush":
				feedback("TRAP! A demon was waiting in the dark.", [], "trap")
				_begin_battle({"id": ambush_id, "trap_id": trap_id})
				return true
		_redraw()
		return false
	return false


## Perseguição com BFS curto (contorna paredes e bordas fechadas) dentro do raio 6,
## e patrulha ociosa a cada 2 passos fora do raio (até 4 tiles do home). Nunca invade o santuário.
func _step_nearby_demons() -> Dictionary:
	_step_counter += 1
	var safe := SurvivalStrata.sanctuary_zone(SurvivalState.stratum(), SurvivalState.uses_authored_second())
	var patrol_turn := (_step_counter % 2) == 0
	var prng := RandomNumberGenerator.new()
	prng.seed = absi(int(SurvivalState.data().get("seed", 1)) + _step_counter * 1009) % 2147483647
	for enemy in enemies.entries:
		var stun_left := int(enemy.get("stun", 0))
		if stun_left > 0:
			enemy["stun"] = stun_left - 1
			continue
		if enemy.has("fight"):
			continue
		var delta: Vector2i = cell - enemy.cell
		if delta == Vector2i.ZERO:
			return enemy
		# D-189: o ghoul anda no ritmo dele, depois dos demônios.
		if bool(enemy.get("warden", false)) or bool(enemy.get("ghoul", false)):
			continue
		var dist := absi(delta.x) + absi(delta.y)
		if dist <= SurvivalFortune.chase_radius(SurvivalFortune.moon_index(_moon_steps), SurvivalData.CHASE_RADIUS):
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
	var ghoul := _move_ghouls() if _step_counter % GHOUL_STEPS == 0 else {}
	_engage_ghouls()
	return ghoul


func _begin_battle(enemy: Dictionary) -> void:
	# D-189: tocar quem briga abre a luta com os dois (o inimigo na frente).
	var ghoul_id := ""
	if enemy.has("fight"):
		var partner := _enemy_by_id(String(enemy.fight))
		if not partner.is_empty():
			if bool(enemy.get("ghoul", false)):
				ghoul_id = String(enemy.id)
				enemy = partner
			else:
				ghoul_id = String(partner.id)
	_calm_steps = 0
	SurvivalState.patch({"spawned": _live_records(), "calm_steps": 0})
	var id := String(enemy.get("id", ""))
	if floater_sprites.has(id):
		for eye in floater_sprites[id]:
			if eye != null and is_instance_valid(eye):
				(eye as Node).queue_free()
		floater_sprites.erase(id)
	# Salva TODOS os inimigos antes de super._begin_battle apagar a instância localmente:
	# assim FLEE conserva o inimigo no mapa (com stun), e a vitória o remove via cleared_instances.
	var full_list := enemies.serialise()
	var battle_patch := {
		"encounter_id": SurvivalData.species_of(id),
		"encounter_instance": id,
		"encounter_trap": String(enemy.get("trap_id", "")),
		"encounter_ghoul": ghoul_id,
	}
	# D-241 Tyet Knot: arma a aplicação na abertura desta batalha e desarma o mapa no mesmo
	# patch; recarregar o save antes da luta não repete o efeito.
	if bool(SurvivalState.data().get("tyet_armed", false)):
		battle_patch["tyet_armed"] = false
		battle_patch["tyet_battle"] = true
	SurvivalState.patch(battle_patch)
	super._begin_battle(enemy)
	SurvivalState.patch({"enemies": full_list})


func _save_state() -> void:
	var route: Array = []
	for key in visited.keys():
		var c: Vector2i = key
		route.append([c.x, c.y])
	var seen_route: Array = []
	for key in map_seen.keys():
		var c: Vector2i = key
		seen_route.append([c.x, c.y])
	var stuns := {}
	if enemies != null:
		for enemy in enemies.entries:
			var st_n := int(enemy.get("stun", 0))
			if st_n > 0:
				stuns[String(enemy.id)] = st_n
	SurvivalState.patch({
		"spawned": _live_records(),
		"cell": [cell.x, cell.y],
		"facing": facing,
		"enemies": enemies.serialise(),
		"visited": route,
		"seen": enemies.seen.keys(),
		"map_seen": seen_route,
		"stunned_enemies": stuns,
		"moon_steps": _moon_steps,
		"spawn_clock": _spawn_clock,
		"calm_steps": _calm_steps,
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
	_spawn_clock = float(saved.get("spawn_clock", 0.0))
	_calm_steps = int(saved.get("calm_steps", 0))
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
	var safe := SurvivalStrata.sanctuary_zone(SurvivalState.stratum(), SurvivalState.uses_authored_second())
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
	# D-181: save antigo sem `map_seen` trata o que foi pisado como visto.
	var seen_source: Array = saved.get("map_seen", [])
	if seen_source.is_empty() and not saved.has("map_seen"):
		seen_source = saved.get("visited", [])
	for item in seen_source:
		var c: Array = item
		if c.size() == 2:
			map_seen[Vector2i(int(c[0]), int(c[1]))] = true
	for id in saved.get("seen", []):
		enemies.seen[String(id)] = true
	_restore_fights()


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
## Troca por um novato: o painel RESERVE vira "escolha quem sai". `replace_job` = "event" (recrutável do
## mapa; repete a opção do evento) ou "hire" (santuário); `_swap_uid` = quem sai, consumido pela ação.
var replace_mode := false
var replace_job := ""
var _swap_uid := ""
var menu_open := false
var menu_index := 0
var menu_target := -1
var menu_feedback := ""
## Submenu de um aliado (aba 1): "" = lista, "choice" = AI / INSPECT, "inspect" = o que cada skill faz.
var menu_sub := ""
var menu_sub_index := 0
var inspect_index := 0
var inspect_uid := ""
var relic_wearer := 0
var growth_lines: Array[String] = []
var _growth_until := 0
var _cutouts := {}


func _draw_status(unit: BattleUnit, r: Rect2) -> void:
	var held := SurvivalState.find_member(SurvivalState.HERO_UID if unit.id == &"fallen" else String(unit.id))
	if String(held.get("kind", "")) == "anubis":
		map_duat.draw_spheres(hud, (held.get("souls", []) as Array).size(), r)  # D-204: almas guardadas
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


## Precisa tirar o fundo e a moldura do VX (recrutáveis e personagens desenhados como battler).
func _is_cut_out(npc: Dictionary) -> bool:
	# Criador 2026-12-03: NENHUM NPC aparece com o quadrado de fundo do VX (verde); toda figura é recortada.
	return not String(npc.get("picture", "")).is_empty()


## Figura recortada de um recrutável (a do Yoch é pintada de amarelo).
func _companion_texture(npc: Dictionary) -> Texture2D:
	var yoch := String(npc.get("role", "")) == "yoch"
	return cutout(String(npc.picture), SurvivalAllies.YOCH_INK if yoch else Color(0, 0, 0, 0))


## D-193: o Anúbis está neste estrato e ainda não entrou na run (nunca numa run dele, D-205).
func _anubis_here(s: Dictionary, st: int) -> bool:
	return String(s.get("hero", "fallen")) == "fallen" and not bool(s.get("anubis_joined", false)) \
			and _partner_slot(s, st)


## D-205: o Fallen, só numa run do Anpu, no lugar e com a chance que o Anpu tem na outra.
func _fallen_here(s: Dictionary, st: int) -> bool:
	return String(s.get("hero", "fallen")) == "anpu" and not bool(s.get("fallen_joined", false)) \
			and _partner_slot(s, st)


func _partner_slot(s: Dictionary, st: int) -> bool:
	return SurvivalAllies.anubis_in_stratum(int(s.get("seed", 1)), st) \
			and SurvivalAllies.anubis_cell(int(s.get("seed", 1)), st, SurvivalState.uses_authored_second()).x >= 0


## Recrutáveis do estrato ainda não resolvidos (+ Yoch e Anúbis quando estão aqui).
func _recruit_npcs() -> Array:
	var s := SurvivalState.data()
	var seed := int(s.get("seed", 1))
	var st := SurvivalState.stratum()
	var done: Array = s.get("recruits_done", [])
	var out: Array = []
	for e in SurvivalAllies.encounters(seed, st, SurvivalState.uses_authored_second()):
		if done.has(String(e.id)):
			continue
		var def := SurvivalData.demon_by_id(String(e.candidate))
		var npc := {"id": String(e.id), "role": "recruit", "kind": String(e.kind),
			"candidate": String(e.candidate), "cell": e.cell,
			# D-195: o recrutável humano aparece com figura de cultista.
			"picture": SurvivalData.cultist_picture(seed, String(e.candidate)) if SurvivalData.is_human_id(String(e.candidate)) \
					else String(def.get("picture", "")),
			"name": String(def.get("name", "?")), "pages": [""]}
		if e.has("item"):
			npc["item"] = String(e.item)
		out.append(npc)
	if SurvivalAllies.yoch_in_stratum(seed, st) and not bool(s.get("yoch_joined", false)):
		out.append({"id": "yoch", "role": "yoch", "cell": SurvivalAllies.yoch_cell(seed, st, SurvivalState.uses_authored_second()),
			"picture": SurvivalAllies.YOCH_PICTURE, "name": "YOCH", "pages": [""]})
	if _anubis_here(s, st):
		out.append({"id": "anubis", "role": "anubis",
			"cell": SurvivalAllies.anubis_cell(seed, st, SurvivalState.uses_authored_second()),
			"picture": SurvivalAllies.ANUBIS_PICTURE, "name": "ANPU", "pages": [""]})
	if _fallen_here(s, st):
		out.append({"id": "fallen", "role": "fallen",
			"cell": SurvivalAllies.anubis_cell(seed, st, SurvivalState.uses_authored_second()),
			"picture": SurvivalData.FALLEN_PICTURE, "name": "FALLEN", "pages": [""]})
	return out


func recruit_stats(candidate: String) -> Dictionary:
	return SurvivalAllies.stats_like_battle(candidate, SurvivalState.fallen_sp())


## Textos dos encontros (provisórios: o criador ainda não definiu os textos exatos).
func recruit_text(npc: Dictionary) -> String:
	var name := String(npc.get("name", "?"))
	if String(npc.get("role", "")) == "yoch":
		return "YOCH waits here. He will walk with you."
	if String(npc.get("role", "")) == "anubis":
		return "ANPU waits here. He will walk with you."
	if String(npc.get("role", "")) == "fallen":
		return "FALLEN waits here. He will walk with you."
	match String(npc.get("kind", "")):
		"talk": return "%s wants to join you." % name
		"item": return "%s will join for one %s." % [name, String(SurvivalData.shop_item(String(npc.get("item", ""))).get("name", "?"))]
		"money": return "%s will join for %dM." % [name, SurvivalAllies.money_price(recruit_stats(String(npc.candidate)))]
		"duel": return "%s wants to test your strength. Win and it joins." % name
	return ""


func recruit_options(npc: Dictionary) -> Array[Dictionary]:
	var opts := _recruit_options_base(npc)
	# Grupo e reserva cheios: a ação principal passa a TROCAR por alguém (nunca bloqueia).
	if not SurvivalState.has_room():
		for o in opts:
			if String(o.id) != "leave":
				o["label"] = "SWAP: " + String(o.label)
	return opts


func _recruit_options_base(npc: Dictionary) -> Array[Dictionary]:
	var leave := {"id": "leave", "label": "LEAVE"}
	if String(npc.get("role", "")) == "yoch":
		return [{"id": "join", "label": "TAKE YOCH"}, leave]
	if String(npc.get("role", "")) == "anubis":
		return [{"id": "join", "label": "TAKE ANPU"}, leave]
	if String(npc.get("role", "")) == "fallen":
		return [{"id": "join", "label": "TAKE FALLEN"}, leave]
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
	var swap_uid := _swap_uid
	_swap_uid = ""
	if not SurvivalState.has_room() and swap_uid.is_empty():
		open_replace("event")
		return false
	if id == "duel":
		var stats := recruit_stats(String(npc.candidate))
		SurvivalState.patch({"duel": {"encounter": String(npc.id), "candidate": String(npc.candidate),
			"stats": stats, "replace": swap_uid, "snapshot": {"fallen_hp": int(s.fallen_hp), "fallen_en": int(s.fallen_en),
				"party": (s.get("party", []) as Array).duplicate(true), "continues": int(s.continues),
				"gains": (s.get("gains", {}) as Dictionary).duplicate(true),
				"hero_souls": (s.get("hero_souls", []) as Array).duplicate(true)}}})
		event_open = false
		active_event = {}
		talking_npc = {}
		npc_picture.visible = false
		_begin_battle({"id": String(npc.candidate)})
		return false
	var m: Dictionary = {}
	if String(npc.get("role", "")) == "yoch":
		m = SurvivalAllies.yoch_member(SurvivalState.new_uid())
	elif String(npc.get("role", "")) == "anubis":
		m = SurvivalAllies.anubis_member(SurvivalState.new_uid())
	elif String(npc.get("role", "")) == "fallen":
		m = SurvivalAllies.fallen_member(SurvivalState.new_uid())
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
	var gone_name := String(SurvivalState.find_member(swap_uid).get("name", ""))
	var where := SurvivalState.replace_member(swap_uid, m) if not swap_uid.is_empty() else SurvivalState.add_member(m)
	if where.is_empty():
		event_feedback = _no_room_text()
		return false
	if String(npc.get("role", "")) == "recruit":
		var done: Array = (SurvivalState.data().get("recruits_done", []) as Array).duplicate()
		done.append(String(npc.id))
		SurvivalState.patch({"recruits_done": done})
	elif String(npc.get("role", "")) in ["yoch", "anubis", "fallen"]:
		# O id deles não tem estrato: guarda onde entraram, para a marca no mapa.
		var joined: Array = (SurvivalState.data().get("recruits_done", []) as Array).duplicate()
		joined.append("s%d_%s" % [SurvivalState.stratum(), String(npc.role)])
		SurvivalState.patch({"recruits_done": joined})
	event_feedback = "%s joins the %s." % [String(m.name), where] if gone_name.is_empty() else "%s takes the place of %s in the %s." % [String(m.name), gone_name, where]
	return true


# ---- santuário: HIRE (2 demônios do estrato) e RESERVE (troca grupo <-> reserva)

func hire_rows() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var st := SurvivalState.stratum()
	var hired: Array = s.get("hired", [])
	var rows: Array[Dictionary] = []
	# D-183: nunca oferece quem já foi contratado (em qualquer estrato) ou já está no grupo/reserva.
	var taken := {}
	for h in hired:
		taken[String(h).get_slice(":", 1)] = true
	for m in SurvivalState.party() + SurvivalState.reserve():
		taken[String(m.get("id", ""))] = true
	for id in SurvivalAllies.hire_stock(int(s.get("seed", 1)), st):
		if taken.has(id):
			continue
		var stats := recruit_stats(id)
		var names: Array[String] = []
		for sk in SurvivalAllies.demon_kit(id, int(s.get("seed", 1))):
			names.append(SkillBook.display_name(StringName(sk)))
		rows.append({"id": id, "name": String(SurvivalData.demon_by_id(id).name), "stats": stats,
			"price": SurvivalAllies.hire_price(stats), "skills": names})
	# D-230: 30% de chance de um Animal por santuário, por 3x o preço de um recruta comum.
	var common_prices: Array = rows.map(func(r: Dictionary) -> int: return int(r.price))
	var animal := SurvivalAllies.hire_animal(int(s.get("seed", 1)), st)
	if not animal.is_empty() and not taken.has(animal):
		var profile := SurvivalAllies.hire_animal_profile(animal, int(s.get("seed", 1)), st)
		var a_names: Array[String] = []
		for sk in profile.skills:
			a_names.append(SkillBook.display_name(StringName(sk)))
		rows.append({"id": animal, "name": String(SurvivalData.demon_by_id(animal).name), "stats": profile.stats,
			"price": SurvivalAllies.hire_animal_price(common_prices), "skills": a_names, "animal": true})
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
	var swap_uid := _swap_uid
	_swap_uid = ""
	if int(s.get("macca", 0)) < int(row.price):
		hire_feedback = "NOT ENOUGH MACCA (need %dM)." % int(row.price)
	elif not SurvivalState.has_room() and swap_uid.is_empty():
		hire_open = false
		open_replace("hire")
		return false
	else:
		var hired: Array = (s.get("hired", []) as Array).duplicate()
		hired.append("%d:%s" % [SurvivalState.stratum(), String(row.id)])
		SurvivalState.patch({"macca": int(s.macca) - int(row.price), "hired": hired})
		var hired_m := SurvivalAllies.new_member(SurvivalState.new_uid(), String(row.id), row.stats, int(s.get("seed", 1)))
		var where := SurvivalState.replace_member(swap_uid, hired_m) if not swap_uid.is_empty() else SurvivalState.add_member(hired_m)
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


## Abre o painel RESERVE em modo troca: Z escolhe quem sai (2º Z confirma), X volta.
func open_replace(job: String) -> void:
	replace_mode = true
	replace_job = job
	reserve_open = true
	reserve_index = 0
	reserve_pick = ""
	reserve_feedback = "Roster full: choose who leaves for the newcomer (Z). X cancels."
	_redraw()


func _cancel_replace() -> void:
	var job := replace_job
	replace_mode = false
	replace_job = ""
	reserve_pick = ""
	reserve_open = false
	if job == "hire":
		hire_open = true
	_redraw()


func _confirm_replace(row: Dictionary) -> void:
	var uid := String(row.member.uid)
	if reserve_pick != uid:
		reserve_pick = uid
		reserve_feedback = "%s leaves for good. Z: confirm   X: back." % String(row.member.name)
		_redraw()
		return
	var job := replace_job
	_swap_uid = uid
	replace_mode = false
	replace_job = ""
	reserve_pick = ""
	reserve_open = false
	if job == "hire":
		hire_open = true
		confirm_hire()
	else:
		confirm_event()
		_sync_party_from_state()
	_redraw()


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
	if replace_mode:
		_confirm_replace(row)
		return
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
	var rows: Array[Dictionary] = [{"type": "unit", "uid": "", "name": SurvivalState.hero_name()}]
	if SurvivalState.anpu_run():
		rows.append({"type": "duat", "uid": SurvivalState.HERO_UID, "name": "DUAT",
				"souls": (SurvivalState.data().get("hero_souls", []) as Array).size()})
	for m in SurvivalState.party():
		rows.append({"type": "unit", "uid": String(m.uid), "name": String(m.name), "member": m})
		# D-204: o DUAT abre numa linha própria logo abaixo do Anpu.
		if String(m.kind) == "anubis":
			rows.append({"type": "duat", "uid": String(m.uid), "name": "DUAT", "souls": (m.get("souls", []) as Array).size()})
	var s := SurvivalState.data()
	for id in ["bead", "medicine", "chakra", "soma"]:
		rows.append({"type": "item", "id": id, "name": String(SurvivalData.shop_item(id).name), "count": int(s.get(id, 0))})
	# D-241: os consumíveis de exploração/preparação só aparecem quando há algum na bolsa.
	for id in SurvivalData.MAP_BAG_ITEMS:
		if int(s.get(id, 0)) > 0:
			rows.append({"type": "item", "id": id, "name": String(SurvivalData.shop_item(id).name), "count": int(s.get(id, 0))})
	# D-201: os papiros de reza na bolsa.
	var scrolls: Array = s.get("papyri", [])
	var listed := {}
	for prayer: String in scrolls:
		if not listed.has(prayer):
			listed[prayer] = true
			rows.append({"type": "item", "id": "papyrus:" + prayer, "name": PRIEST.scroll_name(prayer), "count": scrolls.count(prayer)})
	return rows


var map_duat := SurvivalMapDuat.new(self)


func toggle_menu() -> void:
	if menu_open and map_duat.view == "playing":
		return
	if menu_open and map_duat.view == "reward":
		return  # a recompensa do HETEM SEK precisa ser escolhida
	map_duat.close()
	if menu_open:
		_menu_memory = {"tab": menu_tab, "item": menu_index, "heal": heal_index, "codex": codex_index}
		menu_open = false
		menu_sub = ""
		menu_target = -1
		heal_target = -1
	elif not _is_modal_open() and not busy:
		menu_open = true
		# D-185: o menu reabre na aba e nas linhas onde foi fechado.
		menu_tab = int(_menu_memory.get("tab", 0))
		menu_index = clampi(int(_menu_memory.get("item", 0)), 0, menu_rows().size() - 1)
		menu_target = -1
		heal_index = clampi(int(_menu_memory.get("heal", 0)), 0, maxi(0, field_heal_rows().size() - 1))
		heal_target = -1
		codex_index = clampi(int(_menu_memory.get("codex", 0)), 0, SurvivalData.DEMONS.size() - 1)
		menu_feedback = _menu_hint()
	_redraw()


static var _menu_memory := {}


func _menu_hint() -> String:
	if menu_sub == "choice":
		return "Up/Down: AI or INSPECT   Z: choose   X: back"
	if menu_sub == "inspect":
		return "Up/Down: skill   X: back"
	if menu_tab == 1:
		return "Up/Down: spell   Z: cast   X: close"
	return "Left/Right: tab   Z: AI / INSPECT or use item   N: NO KILL   X / C: close"


## D-185: posição (entre as unidades do menu) de quem mais precisa de "hp", "en" ou "full":
## a menor fração; caídos não contam. -1 = ninguém precisa.
func neediest_unit(kind: String) -> int:
	var best := -1
	var best_share := 1.0
	var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
	for i in units.size():
		var share := _need_share(String(units[i].uid), kind)
		if share < best_share:
			best = i
			best_share = share
	return best


## Fração que resta do que o item recupera (1 = nada a recuperar).
func _need_share(uid: String, kind: String) -> float:
	var s := SurvivalState.data()
	var hp := 1.0
	var en := 1.0
	if uid.is_empty():
		hp = float(s.fallen_hp) / float(maxi(1, SurvivalState.fallen_max_hp()))
		en = float(s.fallen_en) / float(maxi(1, SurvivalState.fallen_max_en()))
	else:
		var m := SurvivalState.find_member(uid)
		if m.is_empty() or bool(m.get("down", false)):
			return 1.0
		var st := SurvivalState.member_stats(m)
		hp = float(SurvivalState.member_hp(m)) / float(maxi(1, st.max_hp))
		if SurvivalAllies.prays(m):
			en = float(m.get("pp", 0)) / float(PrayerBook.MAX_PP)
		else:
			en = float(m.get("en", 0)) / float(maxi(1, st.max_en))
	match kind:
		"hp": return minf(1.0, hp)
		"en": return minf(1.0, en)
	return minf(1.0, minf(hp, en))


func move_menu(delta: int) -> void:
	if map_duat.active():
		map_duat.move(delta)
		return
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
		var codex_size: int = SurvivalData.DEMONS.size() if codex_mode == "demons" else maxi(1, spell_codex_view().size())
		codex_index = posmod(codex_index + delta, codex_size)
		_redraw()
		return
	if menu_sub == "choice":
		menu_sub_index = posmod(menu_sub_index + delta, 2)
		_redraw()
		return
	if menu_sub == "inspect":
		inspect_index = posmod(inspect_index + delta, maxi(1, inspect_entries(inspect_uid).size()))
		_redraw()
		return
	if menu_target >= 0:
		var units := menu_rows().filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
		menu_target = posmod(menu_target + delta, units.size())
	else:
		menu_index = posmod(menu_index + delta, menu_rows().size())
	_redraw()


func confirm_menu() -> void:
	if map_duat.active():
		map_duat.confirm()
		return
	if menu_tab == 1:
		_confirm_field_heal()
		return
	if menu_tab == 2:
		codex_mode = "spells" if codex_mode == "demons" else "demons"
		codex_index = 0
		_redraw()
		return
	if menu_sub == "choice":
		_confirm_sub_choice()
		return
	if menu_sub == "inspect":
		return
	var rows := menu_rows()
	var units := rows.filter(func(r: Dictionary) -> bool: return String(r.type) == "unit")
	if menu_target >= 0:
		var item_row: Dictionary = rows[clampi(menu_index, 0, rows.size() - 1)]
		var item_id := String(item_row.id)
		var used_on := String(units[menu_target].uid)
		menu_feedback = use_item_on_map(item_id, used_on)
		# D-185: o alvo só continua aberto se outra dose ainda couber inteira nele; assim insistir
		# no Z nunca gasta item em quem perdeu pouco, nem pula para outra pessoa.
		if int(SurvivalState.data().get(item_id, 0)) <= 0 or not _full_dose_fits(item_id, used_on):
			menu_target = -1
		if menu_target >= 0:
			menu_feedback += "   Z: again   X: back"
		_sync_party_from_state()
		_redraw()
		return
	var row: Dictionary = rows[clampi(menu_index, 0, rows.size() - 1)]
	if String(row.type) == "duat":
		map_duat.open(String(row.uid))
	elif String(row.type) == "unit":
		# O Fallen só tem INSPECT (a IA dele é o jogador); aliado escolhe entre AI e INSPECT.
		inspect_uid = String(row.uid)
		inspect_index = 0
		if inspect_uid.is_empty():
			menu_sub = "inspect"
		else:
			menu_sub = "choice"
			menu_sub_index = 0
		menu_feedback = _menu_hint()
	elif String(row.id).begins_with("papyrus:"):
		var learner := _first_learner(String(row.id).get_slice(":", 1))
		if learner < 0:
			menu_feedback = "No human in the group can learn it."
			_redraw()
			return
		menu_target = learner
		menu_feedback = "Use %s on whom? Up/Down: select   Z: use   X: back" % String(row.name)
	elif int(row.count) <= 0:
		menu_feedback = "No %s in the bag." % String(row.name)
	elif SurvivalData.item_target(String(row.id)) == "none":
		# D-241: itens de exploração/preparação resolvem sem alvo de aliado.
		var def := SurvivalData.shop_item(String(row.id))
		if String(def.get("kind", "")) == "waystone":
			open_waystone_scarab()
		else:
			menu_feedback = use_item_on_map(String(row.id), "")
			_sync_party_from_state()
			_redraw()
		return
	else:
		menu_target = maxi(0, neediest_unit(String(SurvivalData.shop_item(String(row.id)).get("kind", ""))))
		menu_feedback = "Use %s on whom? Up/Down: select   Z: use   X: back" % String(row.name)
	_redraw()


## Consumível fora da batalha (D-111): mesmas quantias da batalha; não revive nem gasta em alvo cheio.
func use_item_on_map(item_id: String, uid: String) -> String:
	if item_id.begins_with("papyrus:"):
		return use_papyrus(item_id.get_slice(":", 1), uid)
	var def := SurvivalData.shop_item(item_id)
	var s := SurvivalState.data()
	var kind := String(def.get("kind", ""))
	# D-241: itens de exploração/preparação resolvem por si, sem alvo de aliado.
	match kind:
		"blood_scarab":
			return _use_blood_scarab()
		"lunar":
			return _use_lunar_shard()
		"pomegranate":
			return _use_pomegranate()
		"tyet":
			return _use_tyet()
		"debtor_seal":
			return _use_debtor_seal()
		"waystone":
			return "Choose an activated Waystone destination."
		"merchants_weight":
			return "Use MERCHANT'S WEIGHT at the shop."
		"heart_scarab":
			return "Use HEART SCARAB when a reward is offered."
		"casting_stone":
			var spell := SurvivalCastingStones.spell_of(item_id)
			if not spell in [&"mend", &"refuah"]:
				return "This stone can only be used in battle."
			var entry := {"caster_uid": "", "caster_name": "C. STONE", "spell": String(spell),
				"stone": item_id, "def": FIELD_HEAL_DEFS[String(spell)]}
			return cast_field_heal(entry, uid)
	var amount := int(def.get("amount", 0))
	if kind in ["hp", "en"] and SurvivalRelics.party_has(s, "item_boost"):
		amount = int(round(float(amount) * 1.5))
	var name := SurvivalState.hero_name()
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
			return "NO EFFECT — %s is full; item kept." % name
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


## D-241 Blood Scarab: atordoa inimigos comuns no raio por passos do jogador, sem tocar no
## guardião/ghoul nem no relógio de surgimento. Sem alvo no raio, o item não é gasto.
func _use_blood_scarab() -> String:
	var def := SurvivalData.shop_item("blood_scarab")
	if enemies == null:
		return "There are no enemies on this map."
	var radius := int(def.get("amount", 3))
	var steps := int(def.get("steps", 8))
	var ids := SurvivalData.blood_scarab_targets(enemies.entries, cell, radius)
	if ids.is_empty():
		return "No common enemy within %d cells; %s kept." % [radius, String(def.name)]
	if not SurvivalState.consume_item("blood_scarab"):
		return "No %s in the bag." % String(def.name)
	var affected := 0
	for entry in enemies.entries:
		if ids.has(String(entry.get("id", ""))):
			entry["stun"] = maxi(int(entry.get("stun", 0)), steps)
			affected += 1
	_save_state()
	return "%s: %d common enemy(ies) stunned for %d player steps." % [String(def.name), affected, steps]


## D-241 Lunar Shard: pula para o começo da próxima fase sem mexer no relógio de surgimento.
func _use_lunar_shard() -> String:
	if not SurvivalState.consume_item("lunar_shard"):
		return "No LUNAR SHARD in the bag."
	_moon_steps = SurvivalData.next_moon_steps(_moon_steps)
	SurvivalState.patch({"moon_steps": _moon_steps})
	var moon := SurvivalFortune.moon_index(_moon_steps)
	if moon in [SurvivalFortune.MOON_FULL, SurvivalFortune.MOON_NEW]:
		show_notice("%s MOON: %s" % ["FULL" if moon == SurvivalFortune.MOON_FULL else "NEW",
			"demons grow stronger and bolder" if moon == SurvivalFortune.MOON_FULL else "demons grow weaker and calmer"], [], "risk")
	_redraw()
	return "LUNAR SHARD: the moon turns to %s." % SurvivalFortune.moon_name(moon)


## D-241 Pomegranate Offering: arma +20 p.p. na próxima vitória elegível (nunca na lua cheia).
func _use_pomegranate() -> String:
	var s := SurvivalState.data()
	if bool(s.get("pomegranate_armed", false)):
		return "POMEGRANATE OFFERING is already prepared."
	if not SurvivalState.consume_item("pomegranate_offering"):
		return "No POMEGRANATE OFFERING in the bag."
	SurvivalState.patch({"pomegranate_armed": true})
	return "POMEGRANATE OFFERING prepared: +20 percentage points on the next eligible victory (a FULL MOON does not consume it)."


## D-241 Tyet Knot: consome antes do combate e arma o STURDY da primeira rodada.
func _use_tyet() -> String:
	var s := SurvivalState.data()
	if bool(s.get("tyet_armed", false)) or bool(s.get("tyet_battle", false)):
		return "TYET KNOT is already prepared for the next battle."
	if not SurvivalState.consume_item("tyet_knot"):
		return "No TYET KNOT in the bag."
	SurvivalState.patch({"tyet_armed": true})
	return "TYET KNOT tied: the party will open the next battle with STURDY (no ACT is spent in battle)."


## D-241 Debtor's Seal: armar não consome; o selo só sai quando impede um roubo de verdade.
func _use_debtor_seal() -> String:
	var s := SurvivalState.data()
	if bool(s.get("debtor_seal_armed", false)):
		return "DEBTOR'S SEAL is already armed."
	if int(s.get("debtors_seal", 0)) <= 0:
		return "No DEBTOR'S SEAL in the bag."
	SurvivalState.patch({"debtor_seal_armed": true})
	return "DEBTOR'S SEAL armed: the next enemy theft of Macca will be blocked (the seal is consumed then)."


## AI: passa para o próximo perfil do aliado selecionado. INSPECT: abre a lista do que cada skill faz.
func _confirm_sub_choice() -> void:
	var m := SurvivalState.find_member(inspect_uid)
	if m.is_empty():
		menu_sub = ""
		_redraw()
		return
	if menu_sub_index == 1:
		menu_sub = "inspect"
		inspect_index = 0
		menu_feedback = _menu_hint()
		_redraw()
		return
	var next_p := AllyAI.next_profile(AllyAI.profile_of(m), 1)
	var on := AllyAI.is_auto(next_p)
	var changes := {"auto": on, "ai_profile": next_p}
	if on:
		changes["last_auto_profile"] = next_p
	SurvivalState.update_member(inspect_uid, changes)
	menu_feedback = "%s: %s — %s" % [String(m.get("name", "?")), AllyAI.label(next_p), AllyAI.description(next_p)]
	_redraw()


## X no submenu: INSPECT volta à escolha (ou à lista, no Fallen); a escolha volta à lista.
func back_menu_sub() -> void:
	if menu_sub == "inspect" and not inspect_uid.is_empty():
		menu_sub = "choice"
	else:
		menu_sub = ""
	menu_feedback = _menu_hint()
	_redraw()


## Skills e rezas de quem está no submenu, cada uma com o texto que explica o que faz.
func inspect_entries(uid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var skills: Array = []
	var spells: Array = []
	if uid.is_empty():
		skills = SurvivalState.data().get("skills", [])
	else:
		var m := SurvivalState.find_member(uid)
		skills = m.get("skills", [])
		spells = m.get("spells", [])
	for sk in skills:
		var d := SkillBook.def(StringName(sk))
		out.append({"name": SkillBook.display_name(StringName(sk)), "text": String(d.get("info", "")), "id": StringName(sk)})
	for sp in spells:
		out.append({"name": PrayerBook.spell_name(StringName(sp)), "text": String(PrayerBook.spell(StringName(sp)).get("info", "")), "id": StringName(sp)})
	return out


const INFO_LAYOUT := preload("res://scripts/core/skill_info_layout.gd")
const KEYWORD_INK := preload("res://scripts/ui/keyword_ink.gd")
const SPELL_TYPES := preload("res://scripts/core/spell_codex_types.gd")
const SkillPreview := preload("res://scripts/ui/skill_preview.gd")
const INSPECT_PREVIEW_MIN := 0.3
const INSPECT_PREVIEW_MAX := 0.62
var _inspect_preview: Control = null


## Palco ao vivo do INSPECT: nasce na primeira vez e só mostra/renderiza com o submenu aberto.
func _inspect_preview_node() -> Control:
	if _inspect_preview == null:
		_inspect_preview = SkillPreview.new()
		_inspect_preview.is_wanted = func() -> bool: return menu_open and (menu_sub == "inspect" or (menu_tab == 2 and codex_mode == "spells"))
		_inspect_preview.playing_changed.connect(_redraw)
		_overlay.add_child(_inspect_preview)
	return _inspect_preview


## Criador 2026-12-04: paleta B (poucas cores por categoria) escolhida para as palavras de mecânica.
var inspect_palette: StringName = KEYWORD_INK.PALETTE_B


## Desenha `text` com quebra de linha por palavra e cada palavra-chave na cor da paleta; devolve a altura usada.
func _draw_rich(text: String, x: float, baseline: float, width: float, size: int, base: Color) -> float:
	var line_h := ui_font.get_height(size)
	var space_w := ui_font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# Átomos: pedaços coloridos sem espaço; os espaços separam as palavras (que não se partem ao quebrar a linha).
	var words: Array = [[]]
	for piece in KEYWORD_INK.runs(text, inspect_palette, base):
		var parts: PackedStringArray = String(piece.text).split(" ")
		for k in parts.size():
			if k > 0:
				words.append([])
			if not parts[k].is_empty():
				words[words.size() - 1].append({"t": parts[k], "c": piece.color})
	var cx := x
	var cy := baseline
	for w in words:
		if w.is_empty():
			continue
		var ww := 0.0
		for atom in w:
			ww += ui_font.get_string_size(String(atom.t), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if cx > x and cx + ww > x + width:
			cx = x
			cy += line_h
		for atom in w:
			_overlay.draw_string(ui_font, Vector2(cx, cy), String(atom.t), HORIZONTAL_ALIGNMENT_LEFT, -1, size, atom.c)
			cx += ui_font.get_string_size(String(atom.t), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		cx += space_w
	return cy - baseline + line_h


func _draw_menu_sub(b: Rect2) -> void:
	var m := SurvivalState.find_member(inspect_uid)
	var who := SurvivalState.hero_name() if inspect_uid.is_empty() else String(m.get("name", "?"))
	if menu_sub == "choice":
		var box := Rect2(b.position.x + 150, b.position.y + 110, 340, 170)
		_overlay.draw_rect(box, Color(0.04, 0.02, 0.04, 1.0))
		_overlay.draw_rect(box, GOLD_INK, false, 1.5)
		_text(bold_font(), who, box.get_center().x, box.position.y + 26, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
		var prof := AllyAI.profile_of(m)
		var options := [["AI", AllyAI.label(prof), AllyAI.color(prof)], ["INSPECT", "what each skill does", BLUE_INK]]
		for i in 2:
			var oy := box.position.y + 56 + i * 44
			var sel := i == menu_sub_index
			if sel:
				_overlay.draw_rect(Rect2(box.position.x + 10, oy - 16, box.size.x - 20, 38), Color(1, 1, 1, 0.16))
			_text(bold_font(), ("> " if sel else "  ") + String(options[i][0]), box.position.x + 22, oy, 13, Color.WHITE if sel else INK)
			_text(ui_font, String(options[i][1]), box.position.x + 36, oy + 16, 10, options[i][2])
		return
	var entries := inspect_entries(inspect_uid)
	_overlay.draw_rect(b.grow(-8.0), Color(0.04, 0.02, 0.04, 1.0))
	_overlay.draw_rect(b.grow(-8.0), GOLD_INK, false, 1.5)
	_text(bold_font(), "INSPECT — %s" % who, b.position.x + 20, b.position.y + 34, 14, GOLD_INK)
	if entries.is_empty():
		_text(ui_font, "No skills yet (ABSORB demons to learn).", b.position.x + 22, b.position.y + 70, 11, INK)
		return
	inspect_index = clampi(inspect_index, 0, entries.size() - 1)
	var rows_visible := 16
	var first := clampi(inspect_index - rows_visible / 2, 0, maxi(0, entries.size() - rows_visible))
	for k in mini(rows_visible, entries.size() - first):
		var idx := first + k
		var ry := b.position.y + 62 + k * 22
		var sel := idx == inspect_index
		if sel:
			_overlay.draw_rect(Rect2(b.position.x + 14, ry - 14, 232, 20), Color(1, 1, 1, 0.16))
		_text(bold_font(), ("> " if sel else "  ") + String(entries[idx].name), b.position.x + 20, ry, 11, Color.WHITE if sel else BLUE_INK)
	if entries.size() > rows_visible:
		_text(ui_font, "%d/%d" % [inspect_index + 1, entries.size()], b.position.x + 232, b.position.y + 34, 10, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_spell_detail(entries[inspect_index], b.position.x + 270.0, b.size.x - 300.0, b.position.y + 62.0, b.end.y - 34.0)


## Nome, custo, efeito em linhas e o VFX ao vivo de uma skill/reza: o mesmo painel no INSPECT e no codex de magias.
## `cur`: {name, text, id}. A coluna vai de `top` (linha do nome) até `bottom`.
func _draw_spell_detail(cur: Dictionary, rx: float, rw: float, top: float, bottom: float) -> void:
	_text(bold_font(), String(cur.name), rx, top, 13, GOLD_INK)
	# Criador 2026-12-04: custo numa linha e o efeito em linhas curtas (mesmo texto, só reorganizado).
	var lay: Dictionary = INFO_LAYOUT.split(String(cur.text), String(cur.name))
	var ly := top + 20.0
	if String(cur.text).is_empty():
		_text(ui_font, "No description yet.", rx, ly + 4.0, 11, INK)
	else:
		if not String(lay.cost).is_empty():
			ly += _draw_rich(String(lay.cost), rx, ly + 8.0, rw, 10, BLUE_INK) + 6.0
		for ln in lay.lines:
			ly += _draw_rich("- " + String(ln), rx, ly + 8.0, rw, 11, INK) + 3.0
	# VFX ao vivo da skill, no canto inferior da coluna (o mesmo código do combate).
	var pv := _inspect_preview_node()
	# O quadro ocupa todo o espaço que o texto deixa livre (no máximo a largura da coluna).
	var pv_scale := clampf(minf((bottom - ly - 14.0) / SkillPreview.SCREEN.y, rw / SkillPreview.SCREEN.x), INSPECT_PREVIEW_MIN, INSPECT_PREVIEW_MAX)
	var pv_size := SkillPreview.SCREEN * pv_scale
	var pv_rect := Rect2(Vector2(rx, bottom - pv_size.y), pv_size)
	pv.position = pv_rect.position
	pv.scale = Vector2.ONE * pv_scale
	pv.show_skill(StringName(cur.get("id", &"")))
	_overlay.draw_rect(pv_rect.grow(2.0), GOLD_INK, false, 1.0)
	if not pv.playing:
		_overlay.draw_rect(pv_rect, Color(0.04, 0.02, 0.04, 1.0))
		_text(ui_font, "No VFX of its own", pv_rect.get_center().x, pv_rect.get_center().y + 4.0, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_menu() -> void:
	var b := Rect2(88, 42, 640, 444)
	_panel(b, GOLD_INK)
	var tabs := ["1. STATUS & BAG", "2. FIELD HEAL", "3. CODEX"]
	if map_duat.view == "reward" or map_duat.view == "souls":
		map_duat.draw(b)
		return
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
				var nk := SurvivalState.ai_no_kill()
				_text(bold_font(), "NO KILL [N]: %s" % ("ON" if nk else "OFF"), b.end.x - 20, y + 1, 11,
						GOLD_INK if nk else Color("9a96a0"), HORIZONTAL_ALIGNMENT_RIGHT)
			else:
				var m: Dictionary = row.member
				var st := SurvivalState.member_stats(m)
				line = ("DOWN — HEAL at sanctuary  " if bool(m.get("down", false)) else "") + "HP %d/%d  %s  SP %d" % [
					SurvivalState.member_hp(m), st.max_hp,
					("PP %d/%d" % [int(m.get("pp", 0)), PrayerBook.MAX_PP]) if SurvivalAllies.prays(m) else ("EN %d/%d" % [int(m.get("en", 0)), st.max_en]),
					st.sp_value()]
				var prof := AllyAI.profile_of(m)
				_text(bold_font(), AllyAI.label(prof), b.end.x - 20, y + 1, 11, AllyAI.color(prof), HORIZONTAL_ALIGNMENT_RIGHT)
			_text(bold_font(), ("> " if selected or target_sel else "  ") + String(row.name), b.position.x + 18, y + 1, 12, Color.WHITE if selected or target_sel else INK)
			_text(ui_font, line, b.position.x + 36, y + 16, 10, INK)
			y += 38
		elif String(row.type) == "duat":
			if selected:
				_overlay.draw_rect(Rect2(b.position.x + 12, y - 15, b.size.x - 24, 20), Color(1, 1, 1, 0.16))
			_text(bold_font(), ("> " if selected else "  ") + "DUAT  %d/%d souls" % [int(row.souls), SurvivalDuat.MAX_SOULS],
					b.position.x + 36, y - 1, 11, Color.WHITE if selected else GOLD_INK)
			y += 20
		else:
			if String(rows[i - 1].type) in ["unit", "duat"]:
				_overlay.draw_line(Vector2(b.position.x + 12, y - 12), Vector2(b.end.x - 12, y - 12), Color(1, 1, 1, 0.25))
				y += 4
			if selected:
				_overlay.draw_rect(Rect2(b.position.x + 12, y - 13, b.size.x - 24, 20), Color(1, 1, 1, 0.16))
			_text(bold_font(), ("> " if selected else "  ") + "%s  x%d" % [String(row.name), int(row.count)], b.position.x + 18, y + 1, 12,
					Color.WHITE if selected else INK)
			_text(ui_font, _menu_info(String(row.id)), b.position.x + 210, y + 1, 10, INK)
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
	elif String(sel_row.type) == "duat":
		_text(ui_font, "HETEM SEK: destroy a soul for a stat reward, +15 HP and +10 EN.", b.position.x + 18, detail_y + 24, 11, INK)
	else:
		_text(ui_font, _menu_info(String(sel_row.id)), b.position.x + 18, detail_y + 24, 11, INK)
	if menu_sub != "":
		_draw_menu_sub(b)
	_text(ui_font, menu_feedback, b.get_center().x, b.end.y - 14, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_hire() -> void:
	var s := SurvivalState.data()
	var rows := hire_rows()
	# D-230: a linha do Animal tem kit de até 10 magias (duas linhas) e o painel cresce com ela.
	var b := Rect2(158, 96, 500, 250 + (80 if rows.size() > 2 else 0))
	_panel(b, GOLD_INK)
	_text(bold_font(), "HIRE AN ALLY", b.get_center().x, b.position.y + 22, 14, GOLD_INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold_font(), "MACCA %dM   PARTY %d/%d   RESERVE %d/%d" % [int(s.get("macca", 0)), SurvivalState.party().size(), SurvivalAllies.PARTY_MAX,
			SurvivalState.reserve().size(), SurvivalAllies.RESERVE_MAX], b.end.x - 14, b.position.y + 44, 11, GOLD_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := b.position.y + 64 + i * 64
		var selected := i == hire_index
		if selected:
			_overlay.draw_rect(Rect2(b.position.x + 10, y - 4, b.size.x - 20, 70 if bool(row.get("animal", false)) else 58), Color(1, 1, 1, 0.16))
		_text(bold_font(), ("> " if selected else "  ") + String(row.name), b.position.x + 16, y + 10, 12, Color.WHITE if selected else INK)
		_text(bold_font(), "%dM" % int(row.price), b.end.x - 16, y + 10, 12,
				GREEN_INK if int(s.get("macca", 0)) >= int(row.price) else ENEMY_INK, HORIZONTAL_ALIGNMENT_RIGHT)
		var st: Dictionary = row.stats
		_text(ui_font, "SP %d   HP %d  EN %d  ATK %d  MAK %d  DEF %d  MEF %d  AGI %d" % [SurvivalAllies.sp_of(st),
				int(st.max_hp), int(st.max_en), int(st.atk), int(st.mak), int(st.defense), int(st.mef), int(st.agi)],
				b.position.x + 30, y + 28, 10, INK)
		# D-183: as magias/habilidades de cada candidato.
		var kit: Array = row.get("skills", [])
		_text(ui_font, "SKILLS: " + ", ".join(kit.slice(0, 5)), b.position.x + 30, y + 43, 10, BLUE_INK)
		if kit.size() > 5:
			_text(ui_font, ", ".join(kit.slice(5)), b.position.x + 30, y + 55, 10, BLUE_INK)
	if rows.is_empty():
		_text(ui_font, "Nobody left to hire.", b.get_center().x, b.position.y + 100, 12, INK, HORIZONTAL_ALIGNMENT_CENTER)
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
		TextFit.draw(_overlay, bold_font(), ("> " if selected else "  ") + String(m.name), Rect2(b.position.x + 16, y - 8, 206, 20), 12,
				Color.WHITE if selected else INK, HORIZONTAL_ALIGNMENT_LEFT, 8, false, null, "", true)
		TextFit.draw(_overlay, ui_font, "%s   HP %d/%d   SP %d" % ["DOWN" if bool(m.get("down", false)) else "", SurvivalState.member_hp(m), st.max_hp, st.sp_value()],
				Rect2(b.position.x + 228, y - 8, 170, 20), 10, INK, HORIZONTAL_ALIGNMENT_LEFT, 8, false, null, "", true)
		TextFit.draw(_overlay, bold_font(), "PARTY" if String(row.where) == "party" else "RESERVE", Rect2(b.end.x - 96, y - 8, 80, 20), 10,
				GREEN_INK if String(row.where) == "party" else BLUE_INK, HORIZONTAL_ALIGNMENT_RIGHT, 8, false, null, "", true)
	if rows.is_empty():
		_text(ui_font, "No allies yet.", b.get_center().x, b.position.y + 100, 12, INK, HORIZONTAL_ALIGNMENT_CENTER)
	TextFit.draw(_overlay, ui_font, reserve_feedback, Rect2(b.position.x + 12, b.end.y - 34, b.size.x - 24, 28), 11, INK,
			HORIZONTAL_ALIGNMENT_CENTER, 8, true)


## Quem pode usar relíquias no painel RELICS (D-182): o Fallen e os aliados do grupo; a reserva não.
func relic_wearers() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"who": "fallen", "name": SurvivalState.hero_name(), "relics": SurvivalState.data().get("fallen_relics", []), "cap": SurvivalRelics.MAX_PER_UNIT}]
	# D-182: só os 3 do grupo principal podem equipar; a reserva não aparece no painel.
	for m in SurvivalState.party():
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
const WORLD_FX_COLORS := {
	"trap": Color("e85662"),
	"chest": Color("e6be5a"),
	"waystone": Color("7fb4ff"),
	"wall": Color("7fb4ff"),
	"heal": Color("81e6a8"),
	"bell": Color("7fb4ff"),
	"risk": Color("7fb4ff"),
	"info": Color("f4f1ea"),
}
var notice_text := ""
var _notice_token := 0
var _fx_color: Color = Color("f4f1ea")
var _notice_color: Color = Color("f4f1ea")
var _heal_pulse_age: float = 99.0
const HEAL_PULSE_DUR := 1.2
var _fx_age: float = 99.0
var _fx_dur: float = 0.55
var _fx_shake: float = 0.0
var _fx_zoom: float = 0.0
var _fx_clock: float = 0.0
var _fx_qt: float = -1.0
var _base_fov: float = -1.0


func trigger_world_fx(kind: String) -> void:
	_fx_color = WORLD_FX_COLORS.get(kind, WORLD_FX_COLORS["info"])
	_heal_pulse_age = 0.0 if kind == "heal" else 99.0
	_fx_age = 0.0
	_fx_dur = 0.55
	match kind:
		"trap":
			_fx_shake = 0.14
			_fx_zoom = 0.0
		"bell":
			_fx_shake = 0.08
			_fx_zoom = 0.0
		"wall":
			_fx_shake = 0.06
			_fx_zoom = 0.0
		"heal", "waystone":
			_fx_shake = 0.0
			_fx_zoom = 3.5
		_:
			_fx_shake = 0.0
			_fx_zoom = 0.0
	_redraw()


func _tick_world_fx(delta: float) -> void:
	_fx_clock += delta
	if _heal_pulse_age < HEAL_PULSE_DUR:
		_heal_pulse_age += delta
		_redraw()
	if _fx_age < _fx_dur:
		_fx_age += delta
		var rem := maxf(0.0, 1.0 - _fx_age / _fx_dur)
		if camera != null and is_instance_valid(camera):
			if _base_fov < 0.0:
				_base_fov = camera.fov
			camera.h_offset = sin(_fx_clock * 55.0) * _fx_shake * rem
			camera.v_offset = cos(_fx_clock * 67.0) * _fx_shake * 0.7 * rem
			camera.fov = _base_fov - sin((1.0 - rem) * PI) * _fx_zoom
		_redraw()
	else:
		if camera != null and is_instance_valid(camera) and _base_fov > 0.0:
			if camera.h_offset != 0.0 or camera.v_offset != 0.0 or not is_equal_approx(camera.fov, _base_fov):
				camera.h_offset = 0.0
				camera.v_offset = 0.0
				camera.fov = _base_fov
		if not notice_text.is_empty():
			var qt := floorf(_fx_clock * 10.0) / 10.0
			if not is_equal_approx(qt, _fx_qt):
				_fx_qt = qt
				_redraw()


## Canal único de feedback visual no overworld (item 8): alimenta vinheta reativa, reação
## de câmera, faixa rabiscada 10 FPS no alto da vista 3D e `loot_toast`.
func feedback(text: String, queue: Array = [], kind: String = "info") -> void:
	loot_toast = text
	trigger_world_fx(kind)
	if not text.is_empty():
		show_notice(text, queue, kind)
	else:
		_redraw()


## `queue`: avisos que entram, um por vez, quando este some.
func show_notice(text: String, queue: Array = [], kind: String = "info") -> void:
	notice_text = text
	_notice_color = WORLD_FX_COLORS.get(kind, WORLD_FX_COLORS["info"])
	_notice_token += 1
	var token := _notice_token
	if is_inside_tree():
		get_tree().create_timer(float(NOTICE_MS) / 1000.0).timeout.connect(func() -> void:
			if _notice_token != token:
				return
			notice_text = ""
			if not queue.is_empty():
				show_notice(String(queue[0]), queue.slice(1))
			_redraw())
	_redraw()


## Pulso de cura: o painel do grupo acende em verde e cruzes verdes sobem pela vista 3D.
func _draw_heal_pulse() -> void:
	var t := clampf(_heal_pulse_age / HEAL_PULSE_DUR, 0.0, 1.0)
	var fade := 1.0 - t
	var flash := Color(GREEN_INK.r, GREEN_INK.g, GREEN_INK.b, 0.30 * fade)
	hud.draw_rect(Rect2(6, 538, 352, 80), flash)
	hud.draw_rect(Rect2(6, 538, 352, 80), Color(GREEN_INK.r, GREEN_INK.g, GREEN_INK.b, 0.85 * fade), false, 2.0)
	var fr := FRAME_RECT
	for i in 14:
		var seed_x := fposmod(float(i) * 0.6180339, 1.0)
		var lag := fposmod(float(i) * 0.37, 0.4)
		var k := clampf((t - lag * 0.5) / 0.7, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var cx := fr.position.x + 30.0 + seed_x * (fr.size.x - 60.0)
		var cy := fr.end.y - 20.0 - k * (fr.size.y - 40.0)
		var a := (1.0 - k) * 0.9
		var col := Color(GREEN_INK.r, GREEN_INK.g, GREEN_INK.b, a)
		var arm := 5.0 + float(i % 3) * 2.0
		hud.draw_rect(Rect2(cx - arm, cy - 1.5, arm * 2.0, 3.0), col)
		hud.draw_rect(Rect2(cx - 1.5, cy - arm, 3.0, arm * 2.0), col)


func _draw_growth() -> void:
	if _fx_age < _fx_dur:
		var v_alpha := maxf(0.0, 1.0 - _fx_age / _fx_dur) * 0.42
		var vc := Color(_fx_color.r, _fx_color.g, _fx_color.b, v_alpha)
		var vc_in := Color(_fx_color.r, _fx_color.g, _fx_color.b, v_alpha * 0.45)
		var fr := FRAME_RECT
		# Vinheta reativa nas 4 bordas do viewport 3D (centro e automapa permanecem livres).
		for band in [[fr.position.x, fr.position.y, fr.size.x, 12.0],
				[fr.position.x, fr.end.y - 12.0, fr.size.x, 12.0],
				[fr.position.x, fr.position.y + 12.0, 12.0, fr.size.y - 24.0],
				[fr.end.x - 12.0, fr.position.y + 12.0, 12.0, fr.size.y - 24.0]]:
			hud.draw_rect(Rect2(float(band[0]), float(band[1]), float(band[2]), float(band[3])), vc)
		for inner in [[fr.position.x + 12.0, fr.position.y + 12.0, fr.size.x - 24.0, 10.0],
				[fr.position.x + 12.0, fr.end.y - 22.0, fr.size.x - 24.0, 10.0],
				[fr.position.x + 12.0, fr.position.y + 22.0, 10.0, fr.size.y - 44.0],
				[fr.end.x - 22.0, fr.position.y + 22.0, 10.0, fr.size.y - 44.0]]:
			hud.draw_rect(Rect2(float(inner[0]), float(inner[1]), float(inner[2]), float(inner[3])), vc_in)
	if _heal_pulse_age < HEAL_PULSE_DUR:
		_draw_heal_pulse()
	if not notice_text.is_empty():
		var font: Font = ui_bold
		var max_w := maxf(120.0, AUTOMAP_RECT.position.x - FRAME_RECT.position.x - 20.0)
		var sz := 15
		var w := font.get_string_size(notice_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		if w + 28.0 > max_w:
			sz = 12
			w = font.get_string_size(notice_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var box_w := minf(max_w, w + 28.0)
		var cx := FRAME_RECT.position.x + (AUTOMAP_RECT.position.x - FRAME_RECT.position.x) * 0.5
		var box_x := clampf(cx - box_w * 0.5, FRAME_RECT.position.x + 8.0, AUTOMAP_RECT.position.x - box_w - 8.0)
		var box := Rect2(box_x, FRAME_RECT.position.y + 14, box_w, 30)
		hud.draw_rect(box, Color(0.03, 0.02, 0.03, 0.88))
		hud.draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), _notice_color)
		# Faixa rabiscada 10 FPS em 2 passadas (sub-traço escuro + cor do evento).
		var qt := floorf(_fx_clock * 10.0) / 10.0
		var j := func(s: float) -> float: return sin(qt * 17.0 + s * 2.7) * 1.1
		var loop := PackedVector2Array([
			Vector2(box.position.x + j.call(1.0), box.position.y + j.call(2.0)),
			Vector2(box.end.x + j.call(3.0), box.position.y + j.call(4.0)),
			Vector2(box.end.x + j.call(5.0), box.end.y + j.call(6.0)),
			Vector2(box.position.x + j.call(7.0), box.end.y + j.call(8.0)),
			Vector2(box.position.x + j.call(1.0), box.position.y + j.call(2.0)),
		])
		hud.draw_polyline(loop, Color("1b1512"), 2.6)
		hud.draw_polyline(loop, _notice_color, 1.5)
		_str(notice_text, box.get_center().x + 2.0, box.position.y + 20, _notice_color, sz, true, HORIZONTAL_ALIGNMENT_CENTER)
	if growth_lines.is_empty():
		return
	# Canto superior direito da vista 3D, ao lado do automapa (que ocupa o canto).
	var x := AUTOMAP_RECT.position.x - 10
	var y := FRAME_RECT.position.y + 22
	for line in growth_lines:
		_str(line, x, y, GREEN_INK, 12, true, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 18


# ------------------------------------------------------------ Props 3D, Mapa Completo, Pausa, Cura e Codex

func _build_props(world: Node3D) -> void:
	prop_models.clear()
	_shown_chest = {}
	_stairs_seal = null
	props_seen.clear()
	var s := SurvivalState.data()
	var stratum := SurvivalState.stratum()
	var layout := SurvivalStrata.layout(int(s.get("seed", 1)), stratum, SurvivalState.uses_authored_second())
	stairs_prop = layout.get("stairs", {})
	return_stairs_prop = layout.get("return_stairs", {}) if SurvivalState.can_ascend() else {}
	waystones = layout.get("waystones", [])
	chests = (layout.get("chests", []) as Array).duplicate()
	false_walls = layout.get("false_walls", [])
	# D-190: o baú de uma parede já aberta continua no nicho.
	for wall: Dictionary in false_walls:
		if String(wall.kind) == "reward" and bool(_wall_state(String(wall.id)).open):
			chests.append(WALLS.chest(wall))
	special_room = layout.get("special_room", {})
	traps = layout.get("traps", [])
	var opened_chests: Array = s.get("opened_chests", [])
	var active_waystones: Array = s.get("activated_waystones", [])

	var stone := ShaderMaterial.new()
	stone.shader = NECROPOLE_VISUAL.STONE_SHADER
	if stratum == 1:
		stone.set_shader_parameter("azul_chumbo", 0.88)

	for chest in chests:
		var rare := String(chest.get("tier", "normal")) == "rare"
		var scene := CHEST_RARE_MODEL if rare else CHEST_NORMAL_MODEL
		var model := _spawn_prop(world, chest, scene, stone)
		_add_chest_beam(model)
		if not rare:
			_add_chest_glint(model, bool(chest.get("mimic", false)))
		_set_chest_open(model, opened_chests.has(String(chest.id)))

	if not stairs_prop.is_empty():
		var stairs := _spawn_stairs(world, stairs_prop, stone)
		_stairs_seal = stairs.find_child("Seal", true, false) as Node3D
		_update_stairs_seal()

	if not return_stairs_prop.is_empty():
		var stairs := _spawn_stairs(world, return_stairs_prop, stone)
		var entrance := SurvivalStrata.entrance(stratum, SurvivalState.uses_authored_second())
		stairs.rotation.y = yaw_for(DIRS.find(return_stairs_prop.cell - entrance))
		(stairs.find_child("Seal", true, false) as Node3D).hide()

	# Saves anteriores podiam colocar o jogador dentro da escada decorativa.
	if _is_stair_cell(cell):
		for turn in DIRS.size():
			var direction := posmod(facing + turn, DIRS.size())
			var approach: Vector2i = cell - DIRS[direction]
			if _can_step(cell, approach):
				cell = approach
				facing = direction
				break

	for waystone in waystones:
		var model := _spawn_prop(world, waystone, WAYSTONE_MODEL, stone)
		_set_waystone_active(model, active_waystones.has(String(waystone.id)) or bool(waystone.get("sanctuary", false)))
	# D-143 (3.3 / 3.4): portão do desafio (marco vermelho) e cofre (baú dourado maior). Placeholders.
	if not special_room.is_empty():
		var challenge := String(special_room.room) == "challenge"
		var model := _spawn_prop(world, special_room, WAYSTONE_MODEL if challenge else CHEST_RARE_MODEL, stone)
		if challenge:
			_set_waystone_active(model, true)
			var core := model.find_child("Core", true, false) as MeshInstance3D
			var mat := core.get_surface_override_material(0) as StandardMaterial3D
			if mat != null:
				mat.emission = ENEMY_INK
		else:
			model.scale *= 1.3
			_add_chest_beam(model)
			_set_chest_open(model, (s.get("rooms_done", []) as Array).has(String(special_room.id)))
	# D-198: os glifos nas paredes; D-200: os sarcófagos.
	glyphs = layout.get("glyphs", [])
	for glyph: Dictionary in glyphs:
		NOTEBOOK.build(world, glyph, stone)
	crypts = layout.get("sarcophagi", [])
	crypt_models.clear()
	crypt_trial = {}
	for crypt: Dictionary in crypts:
		var tombs: Array = []
		for at: Vector2i in crypt.cells:
			tombs.append(CRYPT.build(world, at, stone))
		crypt_models[String(crypt.id)] = tombs
	# D-197: os sinos.
	bells = layout.get("bells", [])
	bell_models.clear()
	for bell: Dictionary in bells:
		bell_models[String(bell.id)] = BELL.build(world, bell.cell, stone)
	# D-190: blocos das paredes falsas ainda fechadas.
	wall_models.clear()
	for wall: Dictionary in false_walls:
		var state := _wall_state(String(wall.id))
		if not bool(state.open):
			wall_models[String(wall.id)] = _spawn_false_wall(world, wall.cell, stone)
			_show_wall_cracks(String(wall.id), bool(state.revealed))
	# D-143 (4.2): portas fechadas da Necrópole (laje de pedra no corredor). Placeholder.
	door_models.clear()
	if stratum == 1:
		for door in SurvivalFortune.necropole_doors(int(s.get("seed", 1))):
			door_models.append(_spawn_door(world, door, stone))


## D-143 (4.2): tom da laje das portas fechadas (placeholder; o visual é do criador).
const DOOR_STONE := Color(0.30, 0.31, 0.35)


func _spawn_door(world: Node3D, at: Vector2i, stone: ShaderMaterial) -> Node3D:
	var horizontal := SurvivalStrata.is_floor(grid, at + Vector2i.LEFT) or SurvivalStrata.is_floor(grid, at + Vector2i.RIGHT)
	var size := Vector3(0.22 if horizontal else 1.0, 1.6, 1.0 if horizontal else 0.22)
	var slab := _stone_box(size, Vector3(at.x, 0.8, at.y), stone, DOOR_STONE)
	slab.name = "Door_%d_%d" % [at.x, at.y]
	world.add_child(slab)
	return slab


func _stone_box(size: Vector3, at: Vector3, stone: ShaderMaterial, tone: Color) -> MeshInstance3D:
	var slab := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	# O shader de pedra tinge pela cor de vértice (a caixa gerada viria branca e estourada na luz).
	var arrays := box.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(tone)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	slab.mesh = mesh
	slab.material_override = stone
	slab.position = at
	return slab


func _spawn_stairs(world: Node3D, prop: Dictionary, stone: ShaderMaterial) -> Node3D:
	var model := _spawn_prop(world, prop, STAIRS_MODEL, stone)
	var masonry := model.find_child("Stonework", true, false) as MeshInstance3D
	var size := masonry.get_aabb().size
	model.scale.y = maxf(size.x, size.y) / size.y
	return model


func _spawn_prop(world: Node3D, prop: Dictionary, scene: PackedScene, stone: ShaderMaterial) -> Node3D:
	var model := scene.instantiate() as Node3D
	var id := String(prop.id)
	var pos: Vector2i = prop.cell
	model.name = "Prop_%s" % id.validate_node_name()
	model.position = Vector3(pos.x, 0.0, pos.y)
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material != null and String(material.resource_name).begins_with("Stone_"):
				mesh.set_surface_override_material(surface, stone)
	world.add_child(model)
	prop_models[id] = model
	return model


func _set_chest_open(model: Node3D, opened: bool, animate: bool = false) -> void:
	if model != null:
		var lid := model.find_child("Lid", true, false) as Node3D
		if lid != null:
			if opened and animate and is_inside_tree():
				lid.rotation_degrees.x = 0.0
				create_tween().tween_property(lid, "rotation_degrees:x", CHEST_OPEN_DEGREES, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else:
				lid.rotation_degrees.x = CHEST_OPEN_DEGREES if opened else 0.0
		# A coluna e a estrela só existem no baú fechado (D-192).
		for mark in ["ChestBeam", "ChestGlint"]:
			var node := model.get_node_or_null(mark) as Node3D
			if node != null:
				node.visible = not opened


static var _beam_texture: ImageTexture


## Brilhos dos baús: somados à cena (BLEND_MODE_ADD). A forma e a força vão na COR (preto não soma
## nada) e o alfa fica 1: no jogo do criador a soma ignorava o alfa e o quadrado saía inteiro e
## chapado (2026-11-29 e 2026-11-30). Assim o desenho não depende de o alfa ser aplicado.
static func _light_pixel(strength: float) -> Color:
	return Color(strength, strength, strength, 1.0)


## Faixa que some para os lados e para cima.
static func _chest_beam_texture() -> ImageTexture:
	if _beam_texture != null:
		return _beam_texture
	var image := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var up := float(y) / 63.0
		for x in 32:
			var side := absf((float(x) + 0.5) / 16.0 - 1.0)
			image.set_pixel(x, y, _light_pixel(pow(1.0 - side, 1.6) * pow(up, 1.3) * CHEST_BEAM_ALPHA))
	_beam_texture = ImageTexture.create_from_image(image)
	return _beam_texture


## D-192 (criador 2026-11-29): coluna de luz dourada sobre o baú fechado, para achá-lo de longe.
## Gira só no eixo vertical para ficar sempre de frente para a câmera.
func _add_chest_beam(model: Node3D) -> void:
	var quad := QuadMesh.new()
	quad.size = CHEST_BEAM_SIZE
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	material.billboard_keep_scale = true
	material.albedo_color = GOLD_INK
	material.albedo_texture = _chest_beam_texture()
	var beam := MeshInstance3D.new()
	beam.name = "ChestBeam"
	beam.mesh = quad
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0.0, CHEST_BEAM_SIZE.y * 0.5, 0.0)
	model.add_child(beam)


static var _glint_textures := {}


## Estrela de `points` pontas (centro e halo), desenhada em tons de cinza sobre preto.
static func _glint_texture(points: int) -> ImageTexture:
	if _glint_textures.has(points):
		return _glint_textures[points]
	var image := Image.create(CHEST_GLINT_SIZE, CHEST_GLINT_SIZE, false, Image.FORMAT_RGBA8)
	var sector := TAU / float(points)
	for y in CHEST_GLINT_SIZE:
		for x in CHEST_GLINT_SIZE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(CHEST_GLINT_SIZE) * 2.0 - Vector2.ONE
			var radius := p.length()
			var angle := fposmod(atan2(p.y, p.x) + sector * 0.5, sector) - sector * 0.5
			var axis := radius * cos(angle)
			var cross_axis := absf(radius * sin(angle))
			var taper := maxf(1.0 - axis, 0.0)
			var ray := (1.0 - smoothstep(0.025, 0.16 * taper + 0.026, cross_axis)) * smoothstep(0.0, 0.38, taper)
			var core := exp(-radius * radius * 62.0)
			var halo := exp(-radius * radius * 8.0) * 0.08
			var alpha := clampf(maxf(ray, core) + halo, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, radius))
			image.set_pixel(x, y, _light_pixel(alpha))
	_glint_textures[points] = ImageTexture.create_from_image(image)
	return _glint_textures[points]


func _add_chest_glint(model: Node3D, mimic: bool) -> void:
	var base := model.find_child("Base", true, false) as MeshInstance3D
	var bounds := base.get_aabb()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (bounds.size.x / 4.0)
	# Textura pronta em vez de shader próprio: na máquina do criador o shader pintava o quadrado
	# inteiro (2026-11-29).
	var points := 8 if mimic else 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.albedo_color = GOLD_INK
	material.albedo_texture = _glint_texture(points)
	var glint := MeshInstance3D.new()
	glint.name = "ChestGlint"
	glint.set_meta("points", points)
	glint.mesh = quad
	glint.material_override = material
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Centro do fecho na malha, com folga à frente para o plano do brilho.
	glint.position = Vector3(0.0, 0.1385, bounds.end.z + quad.size.x / 4.0)
	model.add_child(glint)

	for part in [base, model.find_child("Lid", true, false) as MeshInstance3D]:
		part.layers |= CHEST_LIGHT_LAYER
	var light := OmniLight3D.new()
	light.position = glint.position + Vector3(0.0, quad.size.y, quad.size.x) / 2.0
	light.light_color = GOLD_INK
	light.light_energy = NECROPOLE_VISUAL.LAMP_ENERGY
	light.light_cull_mask = CHEST_LIGHT_LAYER
	light.omni_range = bounds.size.length()
	model.add_child(light)


func _update_stairs_seal() -> void:
	if is_instance_valid(_stairs_seal):
		_stairs_seal.visible = not SurvivalState.warden_down()


func _set_waystone_active(model: Node3D, active: bool, animate: bool = false) -> void:
	if model == null:
		return
	var core := model.find_child("Core", true, false) as MeshInstance3D
	if core == null:
		return
	var material := core.get_surface_override_material(0) as StandardMaterial3D
	if material == null:
		material = core.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		material.emission = Color(0.43, 0.85, 1.0)
		material.emission_energy_multiplier = 1.55
		core.set_surface_override_material(0, material)
	material.emission_enabled = active
	if active and animate and is_inside_tree():
		material.emission_energy_multiplier = 4.2
		var tw := create_tween()
		tw.tween_property(material, "emission_energy_multiplier", 1.55, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var base_y := core.position.y
		var bob := create_tween()
		bob.tween_property(core, "position:y", base_y + 0.12, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		bob.tween_property(core, "position:y", base_y, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func all_props() -> Array:
	var out: Array = []
	for c_prop in chests:
		out.append(c_prop)
	for ws in waystones:
		out.append(ws)
	if not stairs_prop.is_empty():
		out.append(stairs_prop)
	if not return_stairs_prop.is_empty():
		out.append(return_stairs_prop)
	if not special_room.is_empty():
		out.append(special_room)
	return out


func prop_at(c: Vector2i) -> Dictionary:
	for p in all_props():
		if p.cell == c:
			return p
	return {}


## A escada ocupa a célula, mas aceita interação de frente pela borda aberta.
func prop_near() -> Dictionary:
	var here := prop_at(cell)
	if not here.is_empty():
		return here
	var front: Vector2i = cell + DIRS[facing]
	if _can_reach_adjacent(cell, front):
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


func _interact_prop(prop: Dictionary) -> bool:
	var kind := String(prop.get("kind", ""))
	var s := SurvivalState.data()
	if kind == "room":
		var rid := String(prop.id)
		if (s.get("rooms_done", []) as Array).has(rid):
			feedback("The challenge is over." if String(prop.room) == "challenge" else "The vault is empty.")
			return true
		active_event = {"id": rid, "role": "room", "kind": String(prop.room), "name": String(prop.name)}
		event_open = true
		event_index = 0
		if String(prop.room) == "challenge":
			event_feedback = "The gate locks behind you: %d fights in a row, no rest, no escape. Prize: 1 relic." % SurvivalFortune.CHALLENGE_WAVES
		elif (s.get("vault_keys", []) as Array).has(_vault_key_id()):
			event_feedback = "Your VAULT KEY fits. Inside: a golden chest and a choice of 2 relics."
		else:
			event_feedback = "LOCKED. The key is hidden in a chest of this stratum."
		npc_picture.hide()
		_redraw()
		return true
	if kind == "chest":
		var cid := String(prop.id)
		if (s.get("opened_chests", []) as Array).has(cid):
			feedback("Empty chest.")
			return true
		# D-143 (3.5): o mímico acorda e luta como elite; o prêmio é o de um baú dourado.
		if bool(prop.get("mimic", false)):
			feedback("MIMIC! The chest bares its teeth.", [], "trap")
			SurvivalState.patch({"encounter_extra": {"mimic_chest": cid}})
			_begin_battle({"id": SurvivalFortune.stratum_foe(int(s.get("seed", 1)), SurvivalState.stratum(), cid) + SurvivalFortune.MIMIC_TAG})
			return true
		var loot := SurvivalProps.roll_chest_loot(
			int(s.get("seed", 1)), SurvivalState.stratum(), prop,
			s.get("relics", []), meta().get("unlocked", []))
		# D-143 (2.4 GILDED): Macca x1,5 também nos baús do estrato.
		if SurvivalFortune.current_rule(s) == "gilded" and int(loot.macca) > 0:
			var old := int(loot.macca)
			loot.macca = int(round(float(old) * SurvivalFortune.GILDED_MULT))
			loot.summary = String(loot.summary).replace("+%dM" % old, "+%dM" % int(loot.macca))
		# D-143 (3.4): a chave do cofre está num baú comum.
		if bool(prop.get("key", false)):
			var keys: Array = (s.get("vault_keys", []) as Array).duplicate()
			if not keys.has(_vault_key_id()):
				keys.append(_vault_key_id())
				SurvivalState.patch({"vault_keys": keys})
			loot.summary = String(loot.summary) + (", " if not String(loot.summary).is_empty() else "") + "VAULT KEY"
		if SurvivalState.open_chest(cid, loot):
			_set_chest_open(prop_models.get(cid), true, true)
			if prop.cell == cell:
				_show_opened_underfoot(prop)
			feedback("%s: %s" % [String(prop.name), String(loot.summary)], [], "chest")
			_sync_party_from_state()
			_redraw()
		return true
	if kind == "stairs":
		_touch(String(prop.id))
		active_stairs = prop
		stairs_open = true
		stairs_index = 0
		if prop.get("ascending", false):
			stairs_feedback = "Return to the previous stratum?"
		else:
			var stratum := SurvivalState.stratum()
			var warden_name := SurvivalData.SANCTUARY_TWINS_NAME if stratum == 2 and SurvivalState.uses_authored_second() \
					else String(SurvivalData.demon_by_id(SurvivalStrata.warden_of(stratum)).name)
			stairs_feedback = "The seal is broken. Descend to the next stratum?" if SurvivalState.warden_down() \
					else "SEALED BY THE WARDEN. Defeat %s to unlock the stairs." % warden_name
		npc_picture.hide()
		_redraw()
		return true
	if kind == "waystone":
		var wid := String(prop.id)
		var newly := SurvivalState.activate_waystone(wid)
		_set_waystone_active(prop_models.get(wid), true, newly)
		active_waystone = prop
		waystone_open = true
		waystone_index = 0
		waystone_feedback = ("WAYSTONE ACTIVATED! " if newly else "") + "Choose a destination or LEAVE."
		if newly:
			feedback("WAYSTONE ACTIVATED!", [], "waystone")
		npc_picture.hide()
		_redraw()
		return true
	return false


func stairs_options() -> Array[Dictionary]:
	if active_stairs.get("ascending", false):
		return [
			{"id": "ascend", "label": "RETURN TO STRATUM %d" % (SurvivalState.stratum() - 1)},
			{"id": "leave", "label": "LEAVE"},
		]
	if SurvivalState.warden_down():
		if SurvivalState.stratum() < SurvivalStrata.COUNT:
			# D-143 (1.1 / 2.2): 2 caminhos, cada um com a sua regra, na primeira descida.
			var offers := _descent_offers()
			if not offers.is_empty():
				var out: Array[Dictionary] = []
				for i in offers.size():
					out.append({"id": "descend%d" % i, "label": SurvivalFortune.offer_label(offers[i]),
						"info": SurvivalFortune.offer_info(offers[i]), "offer": offers[i]})
				out.append({"id": "leave", "label": "LEAVE"})
				return out
			return [
				{"id": "descend", "label": "DESCEND TO STRATUM %d" % (SurvivalState.stratum() + 1)},
				{"id": "leave", "label": "LEAVE"},
			]
		return [{"id": "clear", "label": "FINISH RUN"}, {"id": "leave", "label": "LEAVE"}]
	return [{"id": "leave", "label": "LEAVE"}]


## D-185: o que a descida deixa para trás neste estrato ("" = nada). Baús fechados e a cura
## grátis ainda sem uso (só conta se alguém precisa dela).
func descent_leftovers() -> String:
	var opened: Array = SurvivalState.data().get("opened_chests", [])
	var closed := 0
	for c_prop in chests:
		if not opened.has(String(c_prop.id)):
			closed += 1
	var parts: Array[String] = []
	if closed > 0:
		parts.append("%d CHEST%s" % [closed, "" if closed == 1 else "S"])
	if SurvivalState.heal_price() == 0 and SurvivalState.needs_heal():
		parts.append("A FREE HEAL")
	return ", ".join(parts)


## D-143: ofertas da descida ainda não escolhidas (vazio se o próximo estrato já tem caminho).
func _descent_offers() -> Array[Dictionary]:
	var st := SurvivalState.stratum()
	var none: Array[Dictionary] = []
	if st >= SurvivalStrata.COUNT or not SurvivalState.warden_down() \
			or (SurvivalState.data().get("fortune_paths", {}) as Dictionary).has(str(st + 1)):
		return none
	return SurvivalFortune.descent_offers(int(SurvivalState.data().get("seed", 1)), st + 1)


func _open_stairs_bar(prop: Dictionary) -> void:
	active_stairs = prop
	stairs_open = true
	stairs_index = 0
	stairs_feedback = "Choose the way down."
	npc_picture.hide()
	_redraw()


func close_stairs() -> void:
	stairs_open = false
	active_stairs = {}
	_up_needs_release = true
	refresh_front_picture()
	_redraw()


func confirm_stairs() -> String:
	if not stairs_open:
		return ""
	var opts := stairs_options()
	var opt: Dictionary = opts[clampi(stairs_index, 0, opts.size() - 1)]
	var id := String(opt.id)
	if id.begins_with("descend") or id == "ascend":
		close_stairs()
		_save_state()
		var moved := SurvivalState.ascend() if id == "ascend" else SurvivalState.descend(opt.get("offer", {}))
		if moved:
			_reload_world()
	elif id == "clear":
		close_stairs()
		_check_cleared()
	else:
		close_stairs()
	return id


func waystone_options() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# D-183: o waystone do santuário é o destino "SANCTUARY" (sempre ativo); não aparece duas vezes.
	if not bool(active_waystone.get("sanctuary", false)):
		out.append({"id": "sanctuary", "label": "SANCTUARY (ENTRANCE)",
			"cell": SurvivalStrata.entrance(SurvivalState.stratum(), SurvivalState.uses_authored_second())})
	var active_ws: Array = SurvivalState.data().get("activated_waystones", [])
	var cur_id := String(active_waystone.get("id", ""))
	for ws in waystones:
		var wid := String(ws.id)
		if wid == cur_id or bool(ws.get("sanctuary", false)) or not active_ws.has(wid):
			continue
		out.append({"id": wid, "label": String(ws.name), "cell": ws.cell})
	out.append({"id": "leave", "label": "LEAVE"})
	return out


func close_waystone() -> void:
	waystone_open = false
	waystone_scarab = false
	active_waystone = {}
	_up_needs_release = true
	refresh_front_picture()
	_redraw()


## D-241: abre o destino do Waystone Scarab numa posição válida do mapa, sem ativar nada novo.
func open_waystone_scarab() -> void:
	if encounter_pending or busy:
		menu_feedback = "Not during a battle."
		_redraw()
		return
	if int(SurvivalState.data().get("waystone_scarab", 0)) <= 0:
		menu_feedback = "No WAYSTONE SCARAB in the bag."
		_redraw()
		return
	waystone_scarab = true
	# O menu da bolsa cobria a barra de destinos; fecha a bolsa para mostrar o Waystone.
	if menu_open:
		menu_open = false
		menu_sub = ""
		menu_target = -1
	active_waystone = {"id": "", "label": "WAYSTONE SCARAB", "sanctuary": false}
	waystone_open = true
	waystone_index = 0
	waystone_feedback = "Choose an activated Waystone of this stratum, the sanctuary or LEAVE."
	_up_needs_release = true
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
	# D-241: o scarab só é consumido quando um destino válido é confirmado.
	if waystone_scarab and not SurvivalState.consume_item("waystone_scarab"):
		waystone_feedback = "No WAYSTONE SCARAB in the bag."
		close_waystone()
		return ""
	var dest: Vector2i = opt.cell
	close_waystone()
	# D-183: o clarão ciano cobre a tela no instante da troca e se desfaz ondulando.
	_play_warp()
	cell = dest
	facing = 0
	_snap_to_state()
	_map_cell(cell)
	_save_state()
	feedback("Traveled to %s." % String(opt.label))
	return id


const WARP_SHADER := preload("res://assets/generated/survival/props/waystone_warp.gdshader")
const WARP_SECONDS := 0.75
var _warp_rect: ColorRect
var _warp_tween: Tween


## D-183 (criador 2026-11-28): flash ciano + distorção ao viajar pelo waystone.
func _play_warp() -> void:
	if _warp_rect == null or not is_instance_valid(_warp_rect):
		var layer := CanvasLayer.new()
		layer.layer = 90
		layer.name = "WaystoneWarp"
		add_child(layer)
		_warp_rect = ColorRect.new()
		_warp_rect.size = SCREEN
		_warp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = WARP_SHADER
		_warp_rect.material = mat
		layer.add_child(_warp_rect)
	var m := _warp_rect.material as ShaderMaterial
	_warp_rect.show()
	if _warp_tween != null:
		_warp_tween.kill()
	_warp_tween = create_tween()
	var tw := _warp_tween
	tw.tween_method(func(t: float) -> void:
		m.set_shader_parameter("strength", 1.0 - t)
		m.set_shader_parameter("time_s", t * WARP_SECONDS), 0.0, 1.0, WARP_SECONDS)
	tw.tween_callback(_warp_rect.hide)


# ------------------------------------------------------------ Mapa Completo (M / TAB)

func toggle_map() -> void:
	if map_open:
		map_open = false
	elif SurvivalFortune.current_rule() == "darkness":
		# D-143 (2.5 DARKNESS): sem mapa no estrato.
		feedback("DARKNESS: there is no map in this stratum.")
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
	# D-181: o percentual inclui o que foi visto, não só o que foi pisado.
	var explored := visited.keys()
	for key in map_seen.keys():
		if not explored.has(key):
			explored.append(key)
	var pct := mini(100, int(round(float(explored.size()) * 100.0 / float(_floor_tile_count()))))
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
	# D-187: o mapa é quadriculado (como o automapa), um quadrado por tile.
	_draw_map_grid(view, origin, px)
	for key in explored:
		var m: Vector2i = key
		var p := origin + Vector2(m) * px
		if not view.encloses(Rect2(p, Vector2(px, px))):
			continue
		var got := visited.has(m)
		_overlay.draw_rect(Rect2(p, Vector2(px, px)), Color(1, 1, 1, 0.20 if got else 0.09))
		var tint := _tile_tint(m)
		if tint.a > 0.0:
			_overlay.draw_rect(Rect2(p, Vector2(px, px)), tint)
		_overlay.draw_rect(Rect2(p + Vector2(0.5, 0.5), Vector2(px - 1.0, px - 1.0)), MAP_TILE_LINE, false, 1.0)
		for d in 4:
			if not _can_step(m, m + DIRS[d]):
				_overlay.draw_line(p + wall_ends[d][0], p + wall_ends[d][1], Color(1, 1, 1, 0.85 if got else 0.40), 1.0)

	# Santuário
	var ent := SurvivalStrata.entrance(st, SurvivalState.uses_authored_second())
	var ep := origin + Vector2(ent) * px
	if visited.has(ent) and view.encloses(Rect2(ep, Vector2(px, px))):
		_overlay.draw_rect(Rect2(ep + Vector2(px * 0.2, px * 0.2), Vector2(px * 0.6, px * 0.6)), GREEN_INK)

	# Baús (D-143 2.4 KEEN EYES: todos)
	var keen := SurvivalFortune.current_rule(s) == "keen_eyes"
	for c_prop in chests:
		var mc: Vector2i = c_prop.cell
		var opened := opened_chests.has(String(c_prop.id))
		if not keen and not opened and not props_seen.has(String(c_prop.id)) and not visited.has(mc):
			continue
		var p := origin + Vector2(mc) * px
		if not view.encloses(Rect2(p, Vector2(px, px))):
			continue
		var r := Rect2(p + Vector2(px * 0.22, px * 0.28), Vector2(px * 0.56, px * 0.44))
		_overlay.draw_rect(r, _map_ink(GOLD_INK if String(c_prop.tier) == "rare" else Color("e8b85a"), opened))
		if opened:
			_draw_used_mark(_overlay, Rect2(p, Vector2(px, px)))

	# Waystones
	for ws in waystones:
		var mc: Vector2i = ws.cell
		var lit := active_ws.has(String(ws.id))
		if not lit and not props_seen.has(String(ws.id)) and not visited.has(mc):
			continue
		var p := origin + Vector2(mc) * px + Vector2(px * 0.5, px * 0.5)
		if not view.has_point(p):
			continue
		var rad := maxf(2.5, px * 0.35)
		var col := _map_ink(CYAN_INK, true) if lit else BLUE_INK
		_overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -rad), p + Vector2(rad, 0), p + Vector2(0, rad), p + Vector2(-rad, 0)]), col)
		if lit:
			_draw_used_mark(_overlay, Rect2(p - Vector2(px, px) * 0.5, Vector2(px, px)))

	# Escadas
	for stairs in [stairs_prop, return_stairs_prop]:
		if stairs.is_empty():
			continue
		var sc: Vector2i = stairs.cell
		var used := touched(String(stairs.id))
		if used or props_seen.has(String(stairs.id)) or visited.has(sc):
			var p := origin + Vector2(sc) * px
			if view.encloses(Rect2(p, Vector2(px, px))):
				var col := GOLD_INK if SurvivalState.warden_down() or stairs.get("ascending", false) else CYAN_INK
				_overlay.draw_colored_polygon(PackedVector2Array([
					p + Vector2(px * 0.2, px * 0.2), p + Vector2(px * 0.8, px * 0.2), p + Vector2(px * 0.5, px * 0.85)
				]), _map_ink(col, used))
				if used:
					_draw_used_mark(_overlay, Rect2(p, Vector2(px, px)))

	# D-143 (3.6): armadilhas disparadas e sala especial vista.
	for trap in traps:
		if not (s.get("traps_hit", []) as Array).has(String(trap.id)):
			continue
		var tp := origin + Vector2(trap.cell) * px
		if view.encloses(Rect2(tp, Vector2(px, px))):
			_overlay.draw_line(tp + Vector2(px * 0.2, px * 0.2), tp + Vector2(px * 0.8, px * 0.8), ENEMY_INK, 1.5)
			_overlay.draw_line(tp + Vector2(px * 0.8, px * 0.2), tp + Vector2(px * 0.2, px * 0.8), ENEMY_INK, 1.5)
	var rooms_done: Array = s.get("rooms_done", [])
	if not special_room.is_empty() and (props_seen.has(String(special_room.id)) or visited.has(special_room.cell)
			or rooms_done.has(String(special_room.id))):
		var rp := origin + Vector2(special_room.cell) * px
		if view.encloses(Rect2(rp, Vector2(px, px))):
			var room_ink: Color = ENEMY_INK if String(special_room.room) == "challenge" else GOLD_INK
			_overlay.draw_rect(Rect2(rp + Vector2(px * 0.15, px * 0.15), Vector2(px * 0.7, px * 0.7)),
					_map_ink(room_ink, rooms_done.has(String(special_room.id))), false, 1.5)
			if rooms_done.has(String(special_room.id)):
				_draw_used_mark(_overlay, Rect2(rp, Vector2(px, px)))
	# NPCs / Eventos / Recrutáveis
	for npc in npcs:
		if not npc_seen.has(npc.id) and not (keen and String(npc.get("role", "")) == "event"):
			continue
		var nc: Vector2i = npc.cell
		var p := origin + Vector2(nc) * px + Vector2(px * 0.5, px * 0.5)
		if not view.has_point(p):
			continue
		var col := PURPLE_INK if String(npc.get("role", "")) == "event" else Color.WHITE
		_overlay.draw_circle(p, maxf(2.0, px * 0.28), col)
	var live := {}
	for npc in npcs:
		live[npc.cell] = String(npc.id)
	for mark: Dictionary in used_npc_marks():
		var mc: Vector2i = mark.cell
		if String(live.get(mc, mark.id)) != String(mark.id):
			continue
		var at := Rect2(origin + Vector2(mc) * px, Vector2(px, px))
		if not view.encloses(at):
			continue
		_overlay.draw_circle(at.get_center(), maxf(2.0, px * 0.28),
				_map_ink(PURPLE_INK if bool(mark.event) else Color.WHITE, true))
		_draw_used_mark(_overlay, at)

	# Inimigos vistos
	if enemies != null:
		for enemy in enemies.entries:
			if not enemies.seen.has(enemy.id):
				continue
			var ec: Vector2i = enemy.cell
			var p := origin + Vector2(ec) * px
			if not view.encloses(Rect2(p, Vector2(px, px))):
				continue
			var mark := Rect2(p + Vector2(px * 0.22, px * 0.22), Vector2(px * 0.56, px * 0.56))
			if bool(enemy.get("ghoul", false)):
				_overlay.draw_rect(mark, GHOUL_MAP_FILL)
				_overlay.draw_rect(mark, GHOUL_MAP_INK, false, 1.0)
			else:
				_overlay.draw_rect(mark, ENEMY_INK)
			if bool(enemy.get("warden", false)):
				_overlay.draw_rect(Rect2(p + Vector2(1, 1), Vector2(px - 2, px - 2)), GOLD_INK, false, 1.5)

	# D-197: sinos já vistos.
	for bell: Dictionary in bells:
		var spot := Rect2(origin + Vector2(bell.cell) * px, Vector2(px, px))
		if (map_seen.has(bell.cell) or visited.has(bell.cell)) and view.encloses(spot):
			_draw_bell_mark(_overlay, spot, bell)

	for crypt: Dictionary in crypts:
		for at_cell: Vector2i in crypt.cells:
			var spot := Rect2(origin + Vector2(at_cell) * px, Vector2(px, px))
			if crypt_seen(crypt, at_cell) and view.encloses(spot):
				_draw_crypt_mark(_overlay, spot, crypt)

	for glyph: Dictionary in glyphs:
		var spot := Rect2(origin + Vector2(glyph.cell) * px, Vector2(px, px))
		if glyph_seen(glyph) and view.encloses(spot):
			_draw_glyph_mark(_overlay, spot, glyph)

	# D-190: paredes falsas conhecidas (mesmo em casas não exploradas).
	for wall: Dictionary in false_walls:
		var state := _wall_state(String(wall.id))
		var at := Rect2(origin + Vector2(wall.cell) * px, Vector2(px, px))
		if bool(state.revealed) and view.encloses(at):
			_draw_wall_mark(_overlay, at, bool(state.open))
			if bool(state.open):
				_draw_used_mark(_overlay, at)

	# D-194: postos já vistos.
	if st == 1:
		for post: Dictionary in POSTS.all():
			var at := Rect2(origin + Vector2(post.cell) * px, Vector2(px, px))
			if post_seen(post) and view.encloses(at):
				_draw_post_mark(_overlay, at, post)

	# D-189: brigas aparecem em ondas, exploradas ou não.
	for spot in fight_spots():
		_draw_waves(_overlay, origin + spot * px + Vector2(px, px) * 0.5, maxf(px, 8.0), view)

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
	_text(ui_font, "GREEN: Sanctuary  GOLD: Chest  BLUE: Waystone  TRIANGLE: Stairs  PURPLE: Event  ARCH: Tomb  BELL: Bell  ORANGE: False wall  RED: Foe",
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
		{"id": "settings", "label": "SETTINGS"},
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
		"settings":
			open_settings_overlay()
		"controls":
			pause_controls = true
			_redraw()
		"title":
			pause_open = false
			_go_title()
	return id


func _draw_pause() -> void:
	var b := Rect2(208, 86, 400, 332)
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
			"Battle: R repeat turn   L log   Hold Shift: faster",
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
	"refuah": {"name": "REFUAH", "cost": 1, "res": "pp", "amount": 25, "info": "+25 HP (1 PP)"},
}


func field_heal_rows() -> Array[Dictionary]:
	var s := SurvivalState.data()
	var rows: Array[Dictionary] = []
	# D-255: as duas pedras de cura de campo não exigem magia aprendida.
	for stone_id in ["casting_stone_mend", "casting_stone_refuah"]:
		if int(s.get(stone_id, 0)) <= 0:
			continue
		var spell := String(SurvivalCastingStones.spell_of(stone_id))
		rows.append({"caster_uid": "", "caster_name": "C. STONE", "spell": spell,
			"stone": stone_id, "def": FIELD_HEAL_DEFS[spell]})
	for sk in s.get("skills", []):
		var k := String(sk)
		if FIELD_HEAL_DEFS.has(k):
			rows.append({"caster_uid": "", "caster_name": SurvivalState.hero_name(), "spell": k, "def": FIELD_HEAL_DEFS[k]})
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
		heal_target = maxi(0, neediest_unit("hp"))
		menu_feedback = "Heal whom? Up/Down: select   Z: cast   X: back"
		_redraw()
		return
	var entry: Dictionary = hrows[clampi(heal_index, 0, hrows.size() - 1)]
	var target_uid := String(units[clampi(heal_target, 0, units.size() - 1)].uid)
	menu_feedback = cast_field_heal(entry, target_uid)
	# D-185: o alvo só continua aberto se há recurso e outra cura inteira ainda cabe nele.
	if not _can_pay_heal(entry) or _missing(target_uid, "hp") < int(entry.def.amount):
		heal_target = -1
	if heal_target >= 0:
		menu_feedback += "   Z: again   X: back"
	_sync_party_from_state()
	_redraw()


## Quanto falta de "hp" ou "en" (PP para quem reza); 0 para caído ou desconhecido.
func _missing(uid: String, kind: String) -> int:
	var s := SurvivalState.data()
	if uid.is_empty():
		if kind == "hp":
			return SurvivalState.fallen_max_hp() - int(s.fallen_hp)
		return SurvivalState.fallen_max_en() - int(s.fallen_en)
	var m := SurvivalState.find_member(uid)
	if m.is_empty() or bool(m.get("down", false)):
		return 0
	var st := SurvivalState.member_stats(m)
	if kind == "hp":
		return st.max_hp - SurvivalState.member_hp(m)
	if SurvivalAllies.prays(m):
		return PrayerBook.MAX_PP - int(m.get("pp", 0))
	return st.max_en - int(m.get("en", 0))


## Outra dose do item seria aproveitada por inteiro? (SOMA enche tudo: nunca há segunda.)
func _full_dose_fits(item_id: String, uid: String) -> bool:
	var def := SurvivalData.shop_item(item_id)
	var kind := String(def.get("kind", ""))
	if kind == "casting_stone":
		var amount_stone := SurvivalCastingStones.field_amount(item_id)
		return amount_stone > 0 and _missing(uid, "hp") >= amount_stone
	if not kind in ["hp", "en"]:
		return false
	var amount := int(def.get("amount", 0))
	if SurvivalRelics.party_has(SurvivalState.data(), "item_boost"):
		amount = int(round(float(amount) * 1.5))
	if kind == "en" and not uid.is_empty() and SurvivalAllies.prays(SurvivalState.find_member(uid)):
		amount = 2 # no mapa, o item de EN devolve 2 PP a quem reza
	return _missing(uid, kind) >= amount


func _can_pay_heal(entry: Dictionary) -> bool:
	var def: Dictionary = entry.def
	if entry.has("stone"):
		return int(SurvivalState.data().get(String(entry.stone), 0)) > 0
	var uid := String(entry.caster_uid)
	if uid.is_empty():
		return int(SurvivalState.data().fallen_en) >= int(def.cost)
	return int(SurvivalState.find_member(uid).get(String(def.res), 0)) >= int(def.cost)


func cast_field_heal(entry: Dictionary, target_uid: String) -> String:
	var def: Dictionary = entry.def
	var cost := int(def.cost)
	var res := String(def.res)
	var amount := int(def.amount)
	var caster_uid := String(entry.caster_uid)
	var stone_id := String(entry.get("stone", ""))
	var s := SurvivalState.data()
	# Verifica recurso do conjurador (a pedra não cobra EN/PP/HP/SP/ACT).
	if not stone_id.is_empty():
		if int(s.get(stone_id, 0)) <= 0:
			return "No %s in the bag." % String(def.name)
	elif caster_uid.is_empty():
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
	var target_name := SurvivalState.hero_name()
	if target_uid.is_empty():
		var hp := int(s.fallen_hp)
		var top := SurvivalState.fallen_max_hp()
		if hp >= top:
			return "%s is already at full HP." % target_name
		var nh := mini(top, hp + amount)
		if not stone_id.is_empty():
			if not SurvivalState.consume_item(stone_id):
				return "No %s in the bag." % String(def.name)
			SurvivalState.patch({"fallen_hp": nh})
		elif caster_uid.is_empty():
			SurvivalState.patch({"fallen_hp": nh, "fallen_en": int(s.fallen_en) - cost})
		else:
			SurvivalState.patch({"fallen_hp": nh})
			var cm := SurvivalState.find_member(caster_uid)
			if res == "pp":
				SurvivalState.update_member(caster_uid, {"pp": int(cm.get("pp", 0)) - cost})
			else:
				SurvivalState.update_member(caster_uid, {"en": int(cm.get("en", 0)) - cost})
		return "%s cast %s on %s (+%d HP)." % [String(entry.caster_name), String(def.name), target_name, nh - hp]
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
	if not stone_id.is_empty():
		if not SurvivalState.consume_item(stone_id):
			return "No %s in the bag." % String(def.name)
		SurvivalState.update_member(target_uid, {"hp": tnh})
	elif caster_uid.is_empty():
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
		_text(ui_font, "No healing skills (MEND) or prayers (REFUAH) in the party yet.", b.get_center().x, y + 40, 11, INK, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		for i in hrows.size():
			var hr: Dictionary = hrows[i]
			var sel := i == heal_index and heal_target < 0
			if sel:
				_overlay.draw_rect(Rect2(b.position.x + 12, y - 14, b.size.x - 24, 24), Color(1, 1, 1, 0.16))
			var row_name := "%s — %s" % [String(hr.caster_name), String(hr.def.name)]
			var row_info := String(hr.def.info)
			if hr.has("stone"):
				row_name = "C. STONE — %s" % String(hr.def.name)
				row_info = "+%d HP (no cost)" % int(hr.def.amount)
			_text(bold_font(), ("> " if sel else "  ") + row_name, b.position.x + 18, y + 2, 12, Color.WHITE if sel else INK)
			_text(ui_font, row_info, b.end.x - 20, y + 2, 11, GREEN_INK, HORIZONTAL_ALIGNMENT_RIGHT)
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


## Todas as magias do jogo (skills e rezas), cada uma `known` só se já foi vista: está no kit do Fallen ou de um
## aliado, ou é de um demônio já descoberto no codex. Magia não vista fica como "???".
func spell_codex_entries() -> Array[Dictionary]:
	var seen := {}
	var data := SurvivalState.data()
	for sk in data.get("skills", []):
		seen[String(sk)] = true
	for m in data.get("party", []):
		for sk in m.get("skills", []):
			seen[String(sk)] = true
		for sp in m.get("spells", []):
			seen[String(sp)] = true
	var met: Array = meta().get("codex", []).duplicate()
	for id in data.get("defeated", []):
		if not met.has(String(id)):
			met.append(String(id))
	for d in SurvivalData.DEMONS:
		if met.has(String(d.id)):
			for sk in d.get("skills", []):
				seen[String(sk)] = true
	var out: Array[Dictionary] = []
	for id in SkillBook.DEFS:
		var known := seen.has(String(id))
		out.append({"id": id, "origin": SPELL_TYPES.origin_of(id), "function": SPELL_TYPES.function_of(id),
				"name": SkillBook.display_name(id) if known else "???", "known": known,
				"text": String(SkillBook.def(id).get("info", "")) if known else ""})
	for id in PrayerBook.SPELLS:
		var known := seen.has(String(id))
		out.append({"id": id, "origin": SPELL_TYPES.origin_of(id), "function": SPELL_TYPES.function_of(id),
				"name": PrayerBook.spell_name(id) if known else "???", "known": known,
				"text": String(PrayerBook.spell(id).get("info", "")) if known else ""})
	return out


## A lista que o codex mostra: só a aba de origem escolhida, e só a função do filtro (ALL = todas).
func spell_codex_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in spell_codex_entries():
		if e.origin == spell_origin and (spell_function == &"all" or e.function == spell_function):
			out.append(e)
	return out


func cycle_spell_origin(delta: int) -> void:
	spell_origin = SPELL_TYPES.ORIGINS[posmod(SPELL_TYPES.ORIGINS.find(spell_origin) + delta, SPELL_TYPES.ORIGINS.size())]
	codex_index = 0
	_redraw()


func cycle_spell_function() -> void:
	var order: Array[StringName] = [&"all", SPELL_TYPES.ATTACK, SPELL_TYPES.SUPPORT, SPELL_TYPES.UTILITY]
	spell_function = order[posmod(order.find(spell_function) + 1, order.size())]
	codex_index = 0
	_redraw()


func _draw_menu_spell_codex(b: Rect2) -> void:
	var entries := spell_codex_view()
	var known_n := 0
	for e in entries:
		if bool(e.known):
			known_n += 1
	_text(bold_font(), "SPELL CODEX — %d/%d SEEN" % [known_n, entries.size()], b.position.x + 18, b.position.y + 52, 12, GOLD_INK)
	# Abas de origem (Tab) e filtro de função (F).
	var tab_w := 82.0
	for t in SPELL_TYPES.ORIGINS.size():
		var o: StringName = SPELL_TYPES.ORIGINS[t]
		var tr := Rect2(b.position.x + 14.0 + float(t) * (tab_w + 3.0), b.position.y + 60.0, tab_w, 20.0)
		var active := o == spell_origin
		_overlay.draw_rect(tr, Color(1, 1, 1, 0.18) if active else Color(1, 1, 1, 0.04))
		_overlay.draw_rect(tr, GOLD_INK if active else Color(1, 1, 1, 0.25), false, 1.0)
		_text(bold_font(), String(SPELL_TYPES.ORIGIN_LABELS[o]), tr.get_center().x, tr.position.y + 14.0, 10, GOLD_INK if active else INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "FILTER [F]: %s" % String(SPELL_TYPES.FUNCTION_LABELS[spell_function]), b.position.x + 16.0, b.position.y + 96.0, 10, BLUE_INK)
	if entries.is_empty():
		_text(ui_font, "No spell here with this filter.", b.position.x + 16.0, b.position.y + 124.0, 10, INK)
		codex_index = 0
		_inspect_preview_node().show_skill(&"")
		_text(ui_font, "Up/Down: browse   Tab: ORIGIN   F: FILTER   Z: DEMONS   Left/Right: tab   X / C: close", b.get_center().x, b.end.y - 14, 9, INK, HORIZONTAL_ALIGNMENT_CENTER)
		return
	codex_index = clampi(codex_index, 0, entries.size() - 1)
	var rows_vis := 13
	var first := clampi(codex_index - rows_vis / 2, 0, maxi(0, entries.size() - rows_vis))
	for i in range(first, mini(entries.size(), first + rows_vis)):
		var sel := i == codex_index
		var ry := b.position.y + 124 + (i - first) * 21
		if sel:
			_overlay.draw_rect(Rect2(b.position.x + 12, ry - 13, 250, 20), Color(1, 1, 1, 0.16))
		var known := bool(entries[i].known)
		_text(bold_font() if sel else ui_font, ("> " if sel else "  ") + "%02d. %s" % [i + 1, String(entries[i].name)], b.position.x + 16, ry + 1, 11,
				Color.WHITE if sel else (BLUE_INK if known else Color(0.55, 0.55, 0.6)))
	var dx := b.position.x + 280
	_overlay.draw_line(Vector2(dx - 10, b.position.y + 42), Vector2(dx - 10, b.end.y - 30), Color(1, 1, 1, 0.22))
	var cur: Dictionary = entries[codex_index]
	if bool(cur.known):
		_draw_spell_detail(cur, dx + 10.0, b.size.x - 300.0, b.position.y + 62.0, b.end.y - 34.0)
	else:
		_inspect_preview_node().show_skill(&"")
		_text(bold_font(), "UNSEEN SPELL", dx + 170, b.position.y + 180, 13, Color(0.6, 0.6, 0.65), HORIZONTAL_ALIGNMENT_CENTER)
		_text(ui_font, "Learn it, or defeat a demon that casts it.", dx + 170, b.position.y + 206, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_text(ui_font, "Up/Down: browse   Tab: ORIGIN   F: FILTER   Z: DEMONS   Left/Right: tab   X / C: close", b.get_center().x, b.end.y - 14, 9, INK, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_menu_codex(b: Rect2) -> void:
	if codex_mode == "spells":
		_draw_menu_spell_codex(b)
		return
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
	_text(ui_font, "Up/Down: browse   Z: SPELLS   Left/Right: switch tab   X / C: close", b.get_center().x, b.end.y - 14, 10, INK, HORIZONTAL_ALIGNMENT_CENTER)
