class_name SurvivalStrata
extends RefCounted
## D-066/D-067/D-069/D-074: estrutura roguelike do Survival.
## 5 estratos de 7 demônios (ordenados por tier e SP), um GUARDIÃO por estrato,
## labirinto do estrato (1 = Necrópole Saturnina, 2..5 = gerado pela semente), posições
## dos demônios e eventos, e o temperamento de cada demônio. Tudo puro e
## determinístico pela semente da run: testável headless.

const COUNT := 5
const PER_STRATUM := 7
## D-143 (12.1): 4 eventos por estrato (OMEN PATH: 5, ver SurvivalFortune.event_count).
const EVENTS_PER_STRATUM := 4
const START := Vector2i(12, 10)
## Demônios e eventos não nascem colados ao santuário (emboscada na saída).
const MIN_START_DISTANCE := 5
## Fração dos becos sem saída abertos em laço nos labirintos gerados.
const BRAID := 0.35
const NECROPOLE := preload("res://scripts/survival/necropole_map.gd")
const SANCTUARY := preload("res://scripts/survival/sanctuary_of_the_other_map.gd")
const GILDED_MAW := preload("res://scripts/survival/the_gilded_maw_map.gd")
const ROOMS := preload("res://scripts/survival/survival_rooms.gd")

## D-143 (12.1): os 4 eventos novos entram no sorteio junto dos 4 antigos.
const EVENT_KINDS := ["altar", "spirit", "oracle", "merchant", "sarcophagus", "dice", "statue", "pilgrim"]

## D-069: temperamentos. Explícitos por demônio para que cada estrato misture estilos.
const TEMPERAMENTS := {
	"pixie": "support", "jack_frost": "caster", "pyro_jack": "caster", "cerberus": "brute",
	"oni": "brute", "garuda": "hunter", "anubis": "support", "chimera": "brute",
	"andras": "hunter", "succubus": "caster", "ganesha": "brute", "vritra": "caster",
	"wyvern": "hunter", "lich": "caster", "matador": "hunter", "mara": "brute",
	"loki": "trickster", "zouchouten": "brute", "lakshmi": "support", "hel": "caster",
	"high_pixie": "support", "nekomata": "hunter", "shuten_douji": "brute",
	"phoenix": "support", "barong": "brute", "orobas": "trickster", "incubus": "caster",
	"quetzalcoatl": "caster", "leviathan": "brute", "vampire": "hunter",
	"white_rider": "hunter", "beelzebub": "trickster", "pazuzu": "trickster",
	"isis": "support", "izanami": "caster",
}
const TEMPERAMENT_LABELS := {
	"brute": "BRUTE", "caster": "CASTER", "support": "SUPPORT",
	"hunter": "HUNTER", "trickster": "TRICKSTER",
}


const NECROPOLE_EXTRA_DEMONS := 12
const MAZE_EXTRA_DEMONS := 4

static func temperament(id: String) -> String:
	return String(TEMPERAMENTS.get(SurvivalData.species_of(id), "trickster"))


static func power(demon: Dictionary) -> int:
	var total := 0
	for v in (demon.get("stats", {}) as Dictionary).values():
		total += int(v)
	return total


## Ordem fixa dos 35 por (tier, SP, id): a partição não depende da semente.
## D-193: os retirados continuam na ordem para ninguém mudar de estrato.
static func ranked_ids() -> Array[String]:
	var list: Array = SurvivalData.DEMONS + SurvivalData.RETIRED_DEMONS
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.tier) != int(b.tier):
			return int(a.tier) < int(b.tier)
		if power(a) != power(b):
			return power(a) < power(b)
		return String(a.id) < String(b.id))
	var out: Array[String] = []
	for d in list:
		out.append(String(d.id))
	return out


## Demônios que aparecem no estrato (sem os retirados).
static func ids_for(stratum: int) -> Array[String]:
	var out := _slice_for(stratum)
	for entry in SurvivalData.RETIRED_DEMONS:
		out.erase(String(entry.id))
	return out


## D-193: patrulhas extras do estrato; uma a mais por demônio retirado (a densidade não muda).
static func _extra_demons(stratum: int) -> int:
	var base := NECROPOLE_EXTRA_DEMONS if stratum == 1 else MAZE_EXTRA_DEMONS
	return base + _slice_for(stratum).size() - ids_for(stratum).size()


## Fatia fixa de 7 do estrato (base do SP esperado, D-101).
static func _slice_for(stratum: int) -> Array[String]:
	var ranked := ranked_ids()
	var s := clampi(stratum, 1, COUNT)
	var out: Array[String] = []
	for i in range((s - 1) * PER_STRATUM, s * PER_STRATUM):
		out.append(ranked[i])
	return out


static func stratum_of(id: String) -> int:
	var sp := SurvivalData.species_of(id)
	# D-107: humans_sN (group) and human_sN_x (unit) belong to stratum N.
	if sp.begins_with("humans_s"):
		return int(sp.substr(8, 1))
	if sp.begins_with("human_s"):
		return int(sp.substr(7, 1))
	var idx := ranked_ids().find(sp)
	return 0 if idx < 0 else idx / PER_STRATUM + 1


## SP médio dos demônios do estrato: o SP que o Fallen deve ter ao entrar nele (D-101).
static func par_sp(stratum: int) -> int:
	var ids := _slice_for(stratum)
	var total := 0
	for id in ids:
		total += power(SurvivalData.demon_by_id(id))
	return int(round(float(total) / float(maxi(1, ids.size()))))


## O mais forte do grupo guarda o estrato.
static func warden_of(stratum: int) -> String:
	var ids := ids_for(stratum)
	return ids[ids.size() - 1]


static func is_warden(id: String) -> bool:
	var sp := SurvivalData.species_of(id)
	# D-114: stratum 1 fights the Archangel in place of its listed warden; it is the warden too.
	if sp == SurvivalData.NECROPOLE_WARDEN_ID:
		return true
	var s := stratum_of(sp)
	return s > 0 and warden_of(s) == sp


static func warden_defeated(stratum: int, defeated: Array, authored_second: bool) -> bool:
	# A vitória de saves anteriores à troca do guardião continua valendo.
	return defeated.has(warden_of(stratum)) \
			or (stratum == 1 and defeated.has(SurvivalData.NECROPOLE_WARDEN_ID)) \
			or (stratum == 2 and authored_second and defeated.has(SurvivalData.SANCTUARY_TWINS))


static func _rng(seed: int, stratum: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(seed) + stratum * 7_368_787 + salt * 104_729) % 2147483647
	return rng


# ------------------------------------------------------------------ labirintos

static func maze(seed: int, stratum: int, authored_second := false) -> Array[String]:
	if stratum == 1:
		# D-143 (4.2): a planta é fixa, mas 2 a 3 portas de corredor fecham por semente.
		return SurvivalFortune.necropole_rows(seed)
	if stratum == 2 and authored_second:
		return SANCTUARY.rows()
	if stratum == 3 and authored_second:
		return GILDED_MAW.rows()
	return generate_maze(seed, stratum)


static func entrance(stratum: int, authored_second := false) -> Vector2i:
	if stratum == 2 and authored_second:
		return SANCTUARY.entrance()
	if stratum == 3 and authored_second:
		return GILDED_MAW.entrance()
	return NECROPOLE.entrance() if stratum == 1 else START


static func sanctuary_zone(stratum: int, authored_second := false) -> Rect2i:
	var safe := SurvivalData.SAFE_ZONE
	safe.position += entrance(stratum, authored_second) - START
	return safe


## 25x21, backtracker nas células ímpares + laços; santuário 5x3 e início fixos.
static func generate_maze(seed: int, stratum: int) -> Array[String]:
	var h := SurvivalData.MAZE.size()
	var w := SurvivalData.MAZE[0].length()
	var g: Array = []
	for y in h:
		var row: Array = []
		row.resize(w)
		row.fill("#")
		g.append(row)
	var rng := _rng(seed, stratum, 1)
	var stack: Array[Vector2i] = [Vector2i(1, 1)]
	g[1][1] = "."
	var dirs := [Vector2i(0, -2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0)]
	while not stack.is_empty():
		var c: Vector2i = stack[stack.size() - 1]
		var open: Array[Vector2i] = []
		for d in dirs:
			var n: Vector2i = c + d
			if n.x > 0 and n.y > 0 and n.x < w - 1 and n.y < h - 1 and g[n.y][n.x] == "#":
				open.append(n)
		if open.is_empty():
			stack.pop_back()
			continue
		var n: Vector2i = open[rng.randi_range(0, open.size() - 1)]
		var mid: Vector2i = (c + n) / 2
		g[mid.y][mid.x] = "."
		g[n.y][n.x] = "."
		stack.append(n)
	# Laços: abre parte dos becos para a perseguição não virar fila indiana.
	for y in range(1, h - 1, 2):
		for x in range(1, w - 1, 2):
			var walls: Array[Vector2i] = []
			var exits := 0
			for d in dirs:
				var mid: Vector2i = Vector2i(x, y) + d / 2
				var far: Vector2i = Vector2i(x, y) + d
				if g[mid.y][mid.x] == ".":
					exits += 1
				elif far.x > 0 and far.y > 0 and far.x < w - 1 and far.y < h - 1:
					walls.append(mid)
			if exits == 1 and not walls.is_empty() and rng.randf() < BRAID:
				var pick: Vector2i = walls[rng.randi_range(0, walls.size() - 1)]
				g[pick.y][pick.x] = "."
	# Santuário: mesmo retângulo seguro e mesma célula inicial do estrato 1.
	var safe := SurvivalData.SAFE_ZONE
	for y in range(safe.position.y, safe.end.y):
		for x in range(safe.position.x, safe.end.x):
			g[y][x] = "."
	g[START.y][START.x] = "S"
	var out: Array[String] = []
	for row in g:
		out.append("".join(row))
	return out


static func is_floor(rows: Array, c: Vector2i) -> bool:
	return c.y >= 0 and c.y < rows.size() and c.x >= 0 and c.x < String(rows[c.y]).length() \
			and String(rows[c.y])[c.x] != "#"


## Distância a pé (BFS) do início a cada célula de chão.
static func distances(rows: Array, from: Vector2i = START, stratum: int = 0, authored_second := false) -> Dictionary:
	var dist := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n: Vector2i = c + d
			if is_floor(rows, n) and not dist.has(n) and edge_is_open(c, n, stratum, authored_second):
				dist[n] = int(dist[c]) + 1
				queue.append(n)
	return dist


static func edge_is_open(a: Vector2i, b: Vector2i, stratum: int, authored_second := false) -> bool:
	if stratum == 2 and authored_second:
		return SANCTUARY.edge_is_open(a, b)
	if stratum == 3 and authored_second:
		return GILDED_MAW.edge_is_open(a, b)
	return stratum != 1 or NECROPOLE.edge_is_open(a, b)


# ------------------------------------------------------------------ posições

## Células do estrato: o guardião no ponto mais fundo (maior distância a pé),
## os demais demônios e os eventos espalhados pela semente.
## Cada cálculo custa ~0,6 s e o mapa pede o mesmo estrato várias vezes ao montar (a volta de uma
## batalha levava segundos). O resultado só depende da semente, do estrato, do mapa autoral e do
## caminho escolhido na descida; quem pede recebe uma cópia, para poder alterar à vontade.
const LAYOUT_CACHE_LIMIT := 8
static var _layout_cache := {}


static func layout(seed: int, stratum: int, authored_second := false) -> Dictionary:
	var key := "%d|%d|%d|%s" % [seed, stratum, int(authored_second), str(SurvivalFortune.choice_of(stratum))]
	if not _layout_cache.has(key):
		if _layout_cache.size() >= LAYOUT_CACHE_LIMIT:
			_layout_cache.clear()
		_layout_cache[key] = _compute_layout(seed, stratum, authored_second)
	return (_layout_cache[key] as Dictionary).duplicate(true)


static func _compute_layout(seed: int, stratum: int, authored_second := false) -> Dictionary:
	var rows := maze(seed, stratum, authored_second)
	var start := entrance(stratum, authored_second)
	var safe := sanctuary_zone(stratum, authored_second)
	var dist := distances(rows, start, stratum, authored_second)
	var candidates: Array[Vector2i] = []
	for key in dist.keys():
		var c: Vector2i = key
		if safe.has_point(c):
			continue
		if absi(c.x - start.x) + absi(c.y - start.y) < MIN_START_DISTANCE:
			continue
		candidates.append(c)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x)
	var ids := ids_for(stratum)
	var warden := ids[ids.size() - 1]
	var deepest := candidates[0]
	if stratum == 1:
		deepest = NECROPOLE.sepulchre()
	elif stratum == 2 and authored_second:
		deepest = SANCTUARY.arena()
	elif stratum == 3 and authored_second:
		deepest = GILDED_MAW.arena()
	else:
		for c in candidates:
			if int(dist[c]) > int(dist[deepest]):
				deepest = c
	candidates.erase(deepest)
	var rng := _rng(seed, stratum, 2)
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	var demons := {warden: deepest}
	var occupied := {deepest: true}
	var extra_demons: Array = []
	var non_warden: Array[String] = []
	for id in ids:
		if id != warden:
			non_warden.append(id)

	var mob_cells: Array[Vector2i] = []
	if stratum == 1:
		# Estrato 1 (Necrópole, 55 salas): distribui 19 encontros móveis pelas 5 zonas I..V
		# com espaçamento mínimo para que nenhuma zona fique vazia.
		var by_zone := {}
		for z in SurvivalProps.ZONE_ORDER:
			by_zone[z] = []
		for c in candidates:
			var zcode := String(SurvivalProps.necropole_zone_of(c).code)
			(by_zone[zcode] as Array).append(c)
		var wanted := non_warden.size() + 1 + _extra_demons(stratum)
		var z_idx := 0
		var guard := 0
		while mob_cells.size() < wanted and guard < 600:
			guard += 1
			var z: String = SurvivalProps.ZONE_ORDER[z_idx % SurvivalProps.ZONE_ORDER.size()]
			z_idx += 1
			var pool: Array = by_zone[z]
			while not pool.is_empty():
				var cand: Vector2i = pool.pop_back()
				if occupied.has(cand):
					continue
				var spaced := true
				for prev in mob_cells:
					if absi(prev.x - cand.x) + absi(prev.y - cand.y) < 5:
						spaced = false
						break
				if spaced:
					mob_cells.append(cand)
					occupied[cand] = true
					break
		# Fallback caso alguma zona esgote o espaçamento de 5 tiles.
		for c in candidates:
			if mob_cells.size() >= wanted:
				break
			if not occupied.has(c):
				mob_cells.append(c)
				occupied[c] = true
	else:
		var wanted := non_warden.size() + 1 + _extra_demons(stratum)
		for c in candidates:
			if mob_cells.size() >= wanted:
				break
			if occupied.has(c):
				continue
			var spaced := true
			for prev in mob_cells:
				if absi(prev.x - cand_vec(c).x) + absi(prev.y - cand_vec(c).y) < 3:
					spaced = false
					break
			if spaced:
				mob_cells.append(c)
				occupied[c] = true
		for c in candidates:
			if mob_cells.size() >= wanted:
				break
			if not occupied.has(c):
				mob_cells.append(c)
				occupied[c] = true

	var m_i := 0
	for id in non_warden:
		demons[id] = mob_cells[m_i]
		m_i += 1
	# D-107: o grupo de humanos do estrato ocupa mais uma célula.
	var hgroup := SurvivalData.human_group_id(stratum)
	demons[hgroup] = mob_cells[m_i]
	m_i += 1
	# Patrulhas extras do estrato (espécies repetidas com instance_id species#N).
	var extra_count := _extra_demons(stratum)
	# D-143 (1.2 QUIET PATH): 30% menos encontros no estrato, cortados das patrulhas extras.
	extra_count = SurvivalFortune.extra_patrols(stratum, non_warden.size() + 1, extra_count)
	var counts := {}
	for id in non_warden:
		counts[id] = 1
	counts[hgroup] = 1
	var animal_rng := _rng(seed, stratum, 9)
	for e_i in extra_count:
		if m_i >= mob_cells.size():
			break
		var sp: String = hgroup if (stratum == 1 and e_i == extra_count - 1) else non_warden[e_i % non_warden.size()]
		# D-230: cada patrulha extra sorteia entre os demônios do estrato e os 8 Animais elite (peso
		# igual por espécie); o gerador próprio não mexe nas demais sementes do layout.
		if sp != hgroup:
			var animal_ids := SurvivalData.animal_ids()
			# Balanceamento: os 8 Animais pesam juntos como UMA espécie (1 chance em n+1 por patrulha).
			var pick := animal_rng.randi_range(0, non_warden.size())
			var which := animal_rng.randi_range(0, animal_ids.size() - 1)
			if pick == non_warden.size():
				sp = animal_ids[which]
		var n_inst := int(counts.get(sp, 1)) + 1
		counts[sp] = n_inst
		extra_demons.append({"id": "%s#%d" % [sp, n_inst], "species": sp, "cell": mob_cells[m_i]})
		m_i += 1

	var kinds: Array = EVENT_KINDS.duplicate()
	# D-143 (12.5): o peregrino volta no estrato seguinte; no último não há seguinte.
	if stratum >= COUNT:
		kinds.erase("pilgrim")
	var krng := _rng(seed, stratum, 3)
	for i in range(kinds.size() - 1, 0, -1):
		var j := krng.randi_range(0, i)
		var tmp: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	# D-186: nos mapas com salas, cada objeto usável reserva um 3x3 só dele (nulo = labirinto).
	var rooms: RefCounted = null
	if ROOMS.has_rooms(stratum, authored_second):
		rooms = ROOMS.new(rows, stratum, authored_second)
	# D-190: as paredes falsas vêm antes dos objetos e guardam o lugar delas.
	var false_walls: Array = []
	if stratum == 1:
		false_walls = preload("res://scripts/survival/survival_walls.gd").for_seed(seed)
		for wall: Dictionary in false_walls:
			if String(wall.kind) == "reward":
				rooms.claim(wall.cell)
			else:
				rooms.block(wall.cell)
	# D-200: os dois conjuntos de sarcófagos pedem salas grandes, então vêm primeiro.
	var sarcophagi: Array = []
	if stratum == 1:
		sarcophagi = preload("res://scripts/survival/survival_sarcophagi.gd").place(seed, rows, rooms)
		for crypt: Dictionary in sarcophagi:
			for c: Vector2i in crypt.cells:
				occupied[c] = true
	# D-196: um confessionário por zona da Necrópole, numa sala.
	var confessors: Array = []
	if stratum == 1:
		for zone: String in SurvivalProps.ZONE_ORDER:
			for c: Vector2i in candidates:
				if occupied.has(c) or not rooms.fits(c) or String(SurvivalProps.necropole_zone_of(c).code) != zone:
					continue
				rooms.claim(c)
				occupied[c] = true
				confessors.append({"id": "s1_conf_%s" % zone, "zone": zone, "cell": c})
				break
	# D-197: um sino por zona da Necrópole, numa sala.
	var bells: Array = []
	if stratum == 1:
		for zone: String in SurvivalProps.ZONE_ORDER:
			for c: Vector2i in candidates:
				if occupied.has(c) or not rooms.fits(c) or String(SurvivalProps.necropole_zone_of(c).code) != zone:
					continue
				rooms.claim(c)
				occupied[c] = true
				bells.append({"id": "s1_bell_%s" % zone, "zone": zone, "cell": c})
				break
	# D-198 / D-199 / D-201: os 4 glifos do Caderno, o Espelho de Cinzas e os 2 Sacerdotes.
	var glyphs: Array = []
	var mirror: Dictionary = {}
	var priests: Array = []
	if stratum == 1:
		glyphs = preload("res://scripts/survival/survival_notebook.gd").place(seed, rows, rooms, candidates, occupied)
		mirror = preload("res://scripts/survival/survival_mirror.gd").place(rooms, candidates, occupied)
		priests = preload("res://scripts/survival/survival_priest.gd").place(seed, rooms, candidates, occupied)
	var events: Array = []
	var c_idx := 0
	var events_wanted := SurvivalFortune.event_count(stratum)
	while events.size() < events_wanted and c_idx < candidates.size():
		var ev_cell: Vector2i = candidates[c_idx]
		c_idx += 1
		if occupied.has(ev_cell) or (rooms != null and not rooms.fits(ev_cell)):
			continue
		if rooms != null:
			rooms.claim(ev_cell)
		occupied[ev_cell] = true
		events.append({"id": "s%d_e%d" % [stratum, events.size()],
			"kind": String(kinds[events.size() % kinds.size()]), "cell": ev_cell})

	# Fase 1: escada de descida, waystones/checkpoints e baús (normais e raros).
	var props := SurvivalProps.layout_props(seed, stratum, rows, dist, occupied, deepest, authored_second, rooms)
	# D-143 (3.5 / 3.4): mímicos entre os baús comuns e o baú que guarda a chave do cofre.
	var room_kind := SurvivalFortune.special_room_kind(seed, stratum)
	var key_set := false
	for chest in props.chests:
		var normal := String(chest.get("tier", "normal")) == "normal"
		chest["mimic"] = normal and SurvivalFortune.is_mimic(seed, stratum, String(chest.id), authored_second)
		chest["key"] = false
		if room_kind == "vault" and normal and not key_set and not bool(chest.mimic):
			chest["key"] = true
			key_set = true
	var free_cells: Array = []
	for c in candidates:
		if not occupied.has(c):
			free_cells.append(c)
	# D-143 (3.2 / 3.6 / 13.1 / 12.5): sala especial, armadilhas, mercador errante e o peregrino.
	var specials := SurvivalFortune.place_specials(seed, stratum, rows, dist, free_cells, occupied, authored_second, rooms)
	if room_kind == "vault" and not key_set:
		specials.room = {}

	# D-190: um NPC de pista para cada parede falsa, numa sala.
	var hints: Array = []
	for c in candidates:
		if hints.size() >= false_walls.size():
			break
		if occupied.has(c) or not rooms.fits(c):
			continue
		rooms.claim(c)
		occupied[c] = true
		hints.append({"id": "s1_hint%d" % hints.size(), "cell": c, "wall": String(false_walls[hints.size()].id)})
	# D-111: células que sobram (embaralhadas e não ocupadas) para os recrutáveis do mapa e o Yoch.
	var spare: Array = []
	for c in candidates:
		if occupied.has(c) or (rooms != null and not rooms.fits(c)):
			continue
		if rooms != null:
			rooms.claim(c)
		spare.append(c)
	return {
		"maze": rows, "demons": demons, "extra_demons": extra_demons,
		"events": events, "warden": warden, "spare": spare,
		"stairs": props.stairs, "return_stairs": props.return_stairs,
		"waystones": props.waystones, "chests": props.chests,
		"special_room": specials.room, "traps": specials.traps, "wanderer": specials.wanderer,
		"false_walls": false_walls, "hints": hints, "confessors": confessors, "bells": bells,
		"sarcophagi": sarcophagi, "glyphs": glyphs, "mirror": mirror, "priests": priests,
		"pilgrim_cell": specials.pilgrim_cell, "stone_npcs": specials.get("stone_npcs", []),
	}


static func cand_vec(v: Vector2i) -> Vector2i:
	return v
