class_name SurvivalFortune
extends RefCounted
## D-143 (criador 2026-11-28): mais aleatoriedade roguelike no Survival.
## Regras puras e determinísticas pela semente da run (texto aprovado linha a linha em
## docs/plans/2026-11-28-survival-aleatoriedade-D143.md). O que depende da escolha do jogador
## (caminho/regra da descida, passos da lua, peregrino) é lido do estado da run.

const GILDED_RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")

# ------------------------------------------------------------------ 1 + 2: descida

## 1.2: os 4 caminhos.
const PATHS := ["elite", "market", "omen", "quiet"]
const PATH_INFO := {
	"elite": {"name": "ELITE PATH", "info": "Elites 40% (was 20%)"},
	"market": {"name": "MARKET PATH", "info": "Shop: +1 relic, prices -15%"},
	"omen": {"name": "OMEN PATH", "info": "5 events (was 4)"},
	"quiet": {"name": "QUIET PATH", "info": "30% fewer demons (less Macca)"},
}
## 2.4 / 2.5: bênçãos e maldições.
const BLESSINGS := ["gilded", "mercy", "keen_eyes", "favor"]
const CURSES := ["darkness", "famine", "dread", "closed"]
const RULE_INFO := {
	"gilded": {"name": "GILDED", "info": "Macca x1.5"},
	"mercy": {"name": "MERCY", "info": "2 free HEALs"},
	"keen_eyes": {"name": "KEEN EYES", "info": "Map shows chests and events"},
	"favor": {"name": "FAVOR", "info": "Ally offers 40% (was 25%)"},
	"darkness": {"name": "DARKNESS", "info": "No automap"},
	"famine": {"name": "FAMINE", "info": "No free HEAL"},
	"dread": {"name": "DREAD", "info": "Foes act first in round 1"},
	"closed": {"name": "CLOSED", "info": "Shop closed"},
}
const ELITE_PATH_CHANCE := 0.40
const MARKET_DISCOUNT := 0.85
const BASE_EVENTS := 4          # 12.1
const OMEN_PATH_EVENTS := 5     # 1.2
const QUIET_CUT := 0.30         # 1.2
const GILDED_MULT := 1.5        # 2.4
const MERCY_FREE_HEALS := 2     # 2.4
const BASE_OFFER := 0.25        # D-111
const FAVOR_OFFER := 0.40       # 2.4

# ------------------------------------------------------------------ 5: lua

## D-181 (criador 2026-11-28): 48 passos por fase (ciclo de 384) e 8 iluminações distintas.
const MOON_STEPS := 48
const MOON_PHASES := ["NEW", "1/4", "3/8", "HALF", "5/8", "3/4", "7/8", "FULL"]
const MOON_NEW := 0
const MOON_FULL := 7
const MOON_STAT := 0.10           # 5.3 / 5.4
const MOON_FULL_CHASE := 8
const MOON_NEW_CHASE := 4
const MOON_FULL_MACCA := 1.25
const MOON_NEW_OFFER := 0.40

# ------------------------------------------------------------------ 7: tesouro

const TREASURE_CHANCE := 0.30      # 7.1
const TREASURE_FLEE_ROUND := 3     # 7.2
const TREASURE_MACCA_MULT := 5     # 7.3
## 7.2 "pouco HP, muita AGI e DEF" (valores de implementação; ver o documento da D-143).
const TREASURE_HP_SHARE := 0.40
const TREASURE_AGI_BONUS := 8
const TREASURE_DEF_BONUS := 8

# ------------------------------------------------------------------ 3: salas especiais

const MIMIC_CHANCE := 0.35         # D-181: era 0.10 na D-143 (3.5)
const TRAPS_PER_STRATUM := 4       # 3.6
const TRAP_HP_CUT := 0.10
const TRAP_MACCA := 15
const TRAP_KINDS := ["wound", "toll", "ambush"]
const CHALLENGE_WAVES := 2         # 3.3
const VAULT_RELIC_CHOICES := 2     # 3.4
## Sufixos de instância (o id da espécie continua antes do "@").
const ELITE_TAG := "@elite"
const MIMIC_TAG := "@mimic"

# ------------------------------------------------------------------ 12 + 13

const NEW_EVENTS := ["sarcophagus", "dice", "statue", "pilgrim"]
const DICE_BET := 30
const DICE_WIN := 75
const STATUE_HP_SHARE := 0.20
const STATUE_CHANCE := 0.70
const STATUE_GAIN := 2
const SARCOPHAGUS_RELIC := 0.50
const WANDERER_CHANCE := 0.40      # 13.1
const WANDERER_ITEMS := 2          # 13.2
const REROLL_BASE := 10            # 13.3

# ------------------------------------------------------------------ 4: Necrópole

const DOORS_MIN := 2               # 4.2
const DOORS_MAX := 3
const DOOR_SPACING := 12
static var _door_cache := {}


static func _rng(seed: int, stratum: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (absi(seed) + stratum * 9_576_890 + salt * 130_363) % 2147483647
	return r


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = list[i]
		list[i] = list[j]
		list[j] = tmp


## Estado atual sem criar run nova (os testes puros rodam sem estado).
static func _state() -> Dictionary:
	if Engine.has_meta(SurvivalState.META_KEY):
		var s: Variant = Engine.get_meta(SurvivalState.META_KEY)
		if s is Dictionary:
			return s
	return {}


# ------------------------------------------------------------------ 1 + 2

## As 2 opções da escada que leva a `to_stratum` (2..5): caminhos distintos, cada um com 1 regra.
static func descent_offers(seed: int, to_stratum: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if to_stratum < 2 or to_stratum > SurvivalStrata.COUNT:
		return out
	var rng := _rng(seed, to_stratum, 601)
	var paths: Array = PATHS.duplicate()
	_shuffle(paths, rng)
	for i in 2:
		var blessing := rng.randf() < 0.5
		var pool: Array = BLESSINGS if blessing else CURSES
		out.append({"path": String(paths[i]), "rule": String(pool[rng.randi_range(0, pool.size() - 1)])})
	return out


static func is_blessing(rule: String) -> bool:
	return BLESSINGS.has(rule)


static func offer_label(offer: Dictionary) -> String:
	return "%s · %s" % [String(PATH_INFO[offer.path].name), String(RULE_INFO[offer.rule].name)]


static func offer_info(offer: Dictionary) -> String:
	var rule := String(offer.rule)
	return "%s: %s.  %s %s: %s." % [String(PATH_INFO[offer.path].name), String(PATH_INFO[offer.path].info),
		"BLESSING" if is_blessing(rule) else "CURSE", String(RULE_INFO[rule].name), String(RULE_INFO[rule].info)]


## Caminho e regra escolhidos para o estrato (vazio no estrato 1 ou sem escolha).
static func choice_of(stratum: int, s: Dictionary = {}) -> Dictionary:
	var st := s if not s.is_empty() else _state()
	var paths: Variant = st.get("fortune_paths", {})
	if paths is Dictionary:
		var c: Variant = (paths as Dictionary).get(str(stratum), {})
		if c is Dictionary:
			return c
	return {}


static func path_of(stratum: int, s: Dictionary = {}) -> String:
	return String(choice_of(stratum, s).get("path", ""))


static func rule_of(stratum: int, s: Dictionary = {}) -> String:
	return String(choice_of(stratum, s).get("rule", ""))


static func current_rule(s: Dictionary = {}) -> String:
	var st := s if not s.is_empty() else _state()
	return rule_of(int(st.get("stratum", 1)), st)


static func current_path(s: Dictionary = {}) -> String:
	var st := s if not s.is_empty() else _state()
	return path_of(int(st.get("stratum", 1)), st)


static func elite_chance(stratum: int, base: float) -> float:
	return maxf(base, ELITE_PATH_CHANCE) if path_of(stratum) == "elite" else base


static func event_count(stratum: int) -> int:
	return OMEN_PATH_EVENTS if path_of(stratum) == "omen" else BASE_EVENTS


## 1.2 QUIET: corta 30% do total de encontros do estrato (sai das patrulhas extras).
static func extra_patrols(stratum: int, base_mobs: int, extra: int) -> int:
	if path_of(stratum) != "quiet":
		return extra
	var cut := int(round(float(base_mobs + extra) * QUIET_CUT))
	return maxi(0, extra - cut)


# ------------------------------------------------------------------ 5: lua

static func moon_index(steps: int) -> int:
	return posmod(steps / MOON_STEPS, MOON_PHASES.size())


static func moon_now(s: Dictionary = {}) -> int:
	var st := s if not s.is_empty() else _state()
	return moon_index(int(st.get("moon_steps", 0)))


static func moon_name(index: int) -> String:
	return String(MOON_PHASES[posmod(index, MOON_PHASES.size())])


static func chase_radius(moon: int, base: int) -> int:
	if moon == MOON_FULL:
		return MOON_FULL_CHASE
	if moon == MOON_NEW:
		return MOON_NEW_CHASE
	return base


static func foe_stat_mult(moon: int) -> float:
	if moon == MOON_FULL:
		return 1.0 + MOON_STAT
	if moon == MOON_NEW:
		return 1.0 - MOON_STAT
	return 1.0


## Multiplicador de Macca das vitórias: lua cheia (5.3) e GILDED (2.4) se somam por produto.
static func macca_mult(stratum: int, moon: int) -> float:
	var m := 1.0
	if moon == MOON_FULL:
		m *= MOON_FULL_MACCA
	if rule_of(stratum) == "gilded":
		m *= GILDED_MULT
	return m


## Chance da oferta de aliado ao vencer: lua cheia zera (5.3); lua nova e FAVOR levam a 40%.
static func offer_chance(stratum: int, moon: int) -> float:
	if moon == MOON_FULL:
		return 0.0
	if moon == MOON_NEW or rule_of(stratum) == "favor":
		return maxf(MOON_NEW_OFFER, FAVOR_OFFER)
	return BASE_OFFER


# ------------------------------------------------------------------ 7: tesouro

## Instância (o próprio id da espécie, nunca guardião/humano) que é o demônio tesouro do estrato, ou "".
static func treasure_of(seed: int, stratum: int) -> String:
	var rng := _rng(seed, stratum, 707)
	if rng.randf() >= TREASURE_CHANCE:
		return ""
	var pool: Array[String] = []
	for id in SurvivalStrata.ids_for(stratum):
		if not SurvivalStrata.is_warden(id):
			pool.append(id)
	return "" if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]


static func is_treasure(seed: int, id: String) -> bool:
	if SurvivalData.is_ghoul_id(id) or tag_of(id).begins_with("@post"):
		return false
	if id.is_empty() or id.contains("#") or id.contains("@"):
		return false
	var st := SurvivalStrata.stratum_of(id)
	return st > 0 and treasure_of(seed, st) == id


## Macca média do estrato (para o prêmio 7.3).
static func stratum_avg_macca(stratum: int) -> int:
	var ids := SurvivalStrata.ids_for(stratum)
	var total := 0
	for id in ids:
		total += int(SurvivalData.demon_by_id(id).get("macca", 25))
	return int(round(float(total) / float(maxi(1, ids.size()))))


static func treasure_stats(stats: UnitStats) -> void:
	stats.max_hp = maxi(1, int(round(float(stats.max_hp) * TREASURE_HP_SHARE)))
	stats.agi += TREASURE_AGI_BONUS
	stats.defense += TREASURE_DEF_BONUS


# ------------------------------------------------------------------ 3: salas

static func special_room_kind(seed: int, stratum: int) -> String:
	return "challenge" if _rng(seed, stratum, 303).randf() < 0.5 else "vault"


static func is_mimic(seed: int, stratum: int, chest_id: String, authored: bool = false) -> bool:
	var rng := _rng(seed, stratum, 311 + absi(chest_id.hash()) % 7919)
	return rng.randf() < GILDED_RULES.mimic_chance(stratum, authored)


static func trap_kind(seed: int, stratum: int, trap_id: String) -> String:
	var rng := _rng(seed, stratum, 331 + absi(trap_id.hash()) % 7919)
	return String(TRAP_KINDS[rng.randi_range(0, TRAP_KINDS.size() - 1)])


## Lutas da sala de desafio: espécies comuns do estrato (sem guardião), sorteadas.
static func challenge_waves(seed: int, stratum: int) -> Array[String]:
	var pool: Array = []
	for id in SurvivalStrata.ids_for(stratum):
		if not SurvivalStrata.is_warden(id):
			pool.append(id)
	_shuffle(pool, _rng(seed, stratum, 317))
	var out: Array[String] = []
	for i in CHALLENGE_WAVES:
		out.append(String(pool[i % pool.size()]))
	return out


## Espécie comum do estrato sorteada (armadilha de luta, sarcófago, mímico).
static func stratum_foe(seed: int, stratum: int, salt: String) -> String:
	var pool: Array[String] = []
	for id in SurvivalStrata.ids_for(stratum):
		if not SurvivalStrata.is_warden(id):
			pool.append(id)
	var rng := _rng(seed, stratum, 353 + absi(salt.hash()) % 7919)
	return pool[rng.randi_range(0, pool.size() - 1)]


static func tag_of(id: String) -> String:
	var cut := id.find("@")
	return "" if cut < 0 else id.substr(cut)


## Coloca na grade do estrato as salas especiais, armadilhas, mercador errante e o ponto do
## peregrino, em células livres e alcançáveis. `free` vem embaralhado pela semente.
static func place_specials(seed: int, stratum: int, rows: Array, dist: Dictionary,
		free: Array, occupied: Dictionary, authored_second := false, rooms: RefCounted = null) -> Dictionary:
	var out := {"room": {}, "traps": [], "wanderer": {}, "pilgrim_cell": Vector2i(-1, -1), "stone_npcs": []}
	var max_d := 0
	for v in dist.values():
		max_d = maxi(max_d, int(v))
	# D-186: o que se usa com Z reserva o seu 3x3 de sala; a armadilha só ocupa a própria célula,
	# que nenhum 3x3 pode incluir.
	var take := func(accept: Callable, interactive := true) -> Vector2i:
		for c in free:
			var cell: Vector2i = c
			if occupied.has(cell) or not accept.call(cell):
				continue
			if rooms != null:
				if interactive:
					if not rooms.fits(cell):
						continue
					rooms.claim(cell)
				else:
					if rooms.is_claimed(cell):
						continue
					rooms.block(cell)
			occupied[cell] = true
			return cell
		return Vector2i(-1, -1)
	# 3.2: desafio ou cofre, longe da entrada (pelo menos 40% da maior distância a pé).
	var kind := special_room_kind(seed, stratum)
	var room_cell: Vector2i = take.call(func(c: Vector2i) -> bool: return int(dist.get(c, 0)) >= int(max_d * 0.4))
	if room_cell == Vector2i(-1, -1):
		room_cell = take.call(func(_c: Vector2i) -> bool: return true)
	if room_cell != Vector2i(-1, -1):
		out.room = {"id": "s%d_%s" % [stratum, kind], "kind": "room", "room": kind, "cell": room_cell,
			"name": "CHALLENGE GATE" if kind == "challenge" else "SEALED VAULT"}
	# 3.6: armadilhas em corredores (2 vizinhos abertos), espaçadas.
	var traps: Array = []
	var corridor := func(c: Vector2i) -> bool:
		var open := 0
		for d in SurvivalProps.DIRS:
			var n: Vector2i = c + d
			if SurvivalStrata.is_floor(rows, n) and SurvivalStrata.edge_is_open(c, n, stratum, authored_second):
				open += 1
		if open != 2:
			return false
		for t in traps:
			var tc: Vector2i = t.cell
			if absi(tc.x - c.x) + absi(tc.y - c.y) < 4:
				return false
		return true
	for i in TRAPS_PER_STRATUM:
		var tcell: Vector2i = take.call(corridor, false)
		if tcell == Vector2i(-1, -1):
			break
		var tid := "s%d_t%d" % [stratum, i]
		traps.append({"id": tid, "kind": "trap", "trap": trap_kind(seed, stratum, tid), "cell": tcell})
	out.traps = traps
	# 13.1: mercador errante (40%).
	if _rng(seed, stratum, 1301).randf() < WANDERER_CHANCE:
		var wcell: Vector2i = take.call(func(_c: Vector2i) -> bool: return true)
		if wcell != Vector2i(-1, -1):
			out.wanderer = {"id": "s%d_wanderer" % stratum, "cell": wcell}
	# 12.5: célula reservada para a volta do peregrino (só aparece se houver dívida pendente).
	if stratum > 1:
		out.pilgrim_cell = take.call(func(_c: Vector2i) -> bool: return true)
	# D-255: até um encontro de cada tipo por estrato, sorteios independentes. A ordem e os
	# salts não tocam no RNG do mercador errante, peregrino, eventos ou caminhos existentes.
	for npc_kind in SurvivalCastingStones.NPC_KINDS:
		var chance := float(SurvivalCastingStones.NPC_CHANCES.get(npc_kind, 0.0))
		if _rng(seed, stratum, int(SurvivalCastingStones.NPC_SALTS.get(npc_kind, 0))).randf() >= chance:
			continue
		var scell: Vector2i = take.call(func(_c: Vector2i) -> bool: return true)
		if scell == Vector2i(-1, -1):
			continue
		out.stone_npcs.append({"id": SurvivalCastingStones.encounter_id(stratum, npc_kind),
			"kind": npc_kind, "cell": scell})
	return out


## 13.2: estoque do mercador errante (2 consumíveis distintos).
static func wanderer_items(seed: int, stratum: int) -> Array[String]:
	# D-241: os 13 itens com preço provisório entram no estoque do mercador errante; os 7
	# sem preço proposto ficam só nos baús até a economia final.
	var pool: Array = SurvivalData.SHOP_FIXED.duplicate() + SurvivalData.SHOP_ROTATING.duplicate()
	pool.append_array(SurvivalData.D241_PRICED_ITEMS)
	_shuffle(pool, _rng(seed, stratum, 1302))
	var out: Array[String] = []
	for i in WANDERER_ITEMS:
		out.append(String(pool[i]))
	return out


## 13.3: preço do próximo reroll (10 × estrato, dobrando a cada uso no estrato).
static func reroll_price(stratum: int, used: int) -> int:
	return REROLL_BASE * stratum * int(pow(2.0, float(maxi(0, used))))


# ------------------------------------------------------------------ 4: portas da Necrópole

## Células de corredor da Necrópole fechadas nesta run (2 ou 3). Fechar nunca isola sala,
## waystone, entrada, Sepulcro ou célula da Ruptura (BFS de verificação a cada porta).
static func necropole_doors(seed: int) -> Array[Vector2i]:
	if _door_cache.has(seed):
		return (_door_cache[seed] as Array[Vector2i]).duplicate()
	var nec := SurvivalStrata.NECROPOLE
	var rows: Array = nec.rows()
	var start: Vector2i = nec.entrance()
	var must: Array[Vector2i] = [start, nec.sepulchre()]
	var room_cells := {}
	for room in nec.DATA.data.centers:
		var c: Vector2i = nec.center(String(room))
		must.append(c)
		room_cells[c] = true
	for pair in nec.DATA.data.ruptura:
		must.append(nec.cell_at(pair))
	var ruptura := {}
	for pair in nec.DATA.data.ruptura:
		ruptura[nec.cell_at(pair)] = true
	var candidates: Array = []
	for y in rows.size():
		var row := String(rows[y])
		for x in row.length():
			var c := Vector2i(x, y)
			if row[x] == "#" or ruptura.has(c):
				continue
			if absi(c.x - start.x) + absi(c.y - start.y) < SurvivalStrata.MIN_START_DISTANCE + 3:
				continue
			# Corredor reto: exatamente 2 vizinhos abertos e opostos, longe dos centros das salas.
			var open: Array[Vector2i] = []
			for d in SurvivalProps.DIRS:
				var n: Vector2i = c + d
				if SurvivalStrata.is_floor(rows, n) and nec.edge_is_open(c, n):
					open.append(n)
			if open.size() != 2 or (open[0] - c) != -(open[1] - c):
				continue
			var near_room := false
			for rc in room_cells:
				var r: Vector2i = rc
				if absi(r.x - c.x) + absi(r.y - c.y) <= 3:
					near_room = true
					break
			if not near_room:
				candidates.append(c)
	var rng := _rng(seed, 1, 404)
	_shuffle(candidates, rng)
	var wanted := rng.randi_range(DOORS_MIN, DOORS_MAX)
	var doors: Array[Vector2i] = []
	var blocked := {}
	for cand in candidates:
		if doors.size() >= wanted:
			break
		var c: Vector2i = cand
		var spaced := true
		for d in doors:
			if absi(d.x - c.x) + absi(d.y - c.y) < DOOR_SPACING:
				spaced = false
				break
		if not spaced:
			continue
		blocked[c] = true
		if _all_reachable(rows, start, must, blocked):
			doors.append(c)
		else:
			blocked.erase(c)
	_door_cache[seed] = doors.duplicate()
	return doors


static func _all_reachable(rows: Array, start: Vector2i, must: Array[Vector2i], blocked: Dictionary) -> bool:
	var nec := SurvivalStrata.NECROPOLE
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in SurvivalProps.DIRS:
			var n: Vector2i = c + d
			if seen.has(n) or blocked.has(n) or not SurvivalStrata.is_floor(rows, n) or not nec.edge_is_open(c, n):
				continue
			seen[n] = true
			queue.append(n)
	for m in must:
		if not seen.has(m):
			return false
	return true


## Linhas da Necrópole com as portas desta run como parede.
static func necropole_rows(seed: int) -> Array[String]:
	var rows: Array[String] = SurvivalStrata.NECROPOLE.rows()
	for d in necropole_doors(seed):
		var row := rows[d.y]
		rows[d.y] = row.substr(0, d.x) + "#" + row.substr(d.x + 1)
	return rows
