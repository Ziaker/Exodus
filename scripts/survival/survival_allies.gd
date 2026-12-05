class_name SurvivalAllies
extends RefCounted
## D-111 (criador 2026-11-26): aliados do Survival além do Yoch. Regras puras (sem cena): quem
## aparece no mapa, quem está à venda, oferta ao vencer, crescimento e a ficha de cada aliado.
## Especificação completa: docs/plans/2026-11-26-survival-aliados.md.
##
## Um aliado é um dicionário guardado na run (grupo ou reserva):
##   uid, kind ("demon" | "human" | "yoch" | "anubis" | "fallen"), id, name, picture, stats {7 atributos},
##   skills [String], spells [String] (rezas do Yoch que ele conhece), hp, en, pp, down,
##   relics [String], fights, auto, ai_profile (D-224).

const PARTY_MAX := 2
const RESERVE_MAX := 8
## Oferta ao vencer: 25% das vitórias (pela semente da run).
const OFFER_CHANCE := 0.25
## Yoch: 15% por estrato.
const YOCH_CHANCE := 0.15
const YOCH_NOTICE := "YOCH IS SOMEWHERE IN THIS STRATUM"
## Arte do Yoch no mapa: o battler do Masakado pintado de amarelo chapado (criador 2026-11-26).
const YOCH_PICTURE := "res://assets/graphics/battlers/Zealot Masakado.png"
const YOCH_INK := Color(1.0, 0.86, 0.0)
## D-193 Anúbis: 15% por estrato, como o Yoch; arte com a cor normal.
const ANUBIS_CHANCE := 0.15
const ANUBIS_NOTICE := "ANPU IS SOMEWHERE IN THIS STRATUM"
const ANUBIS_PICTURE := "res://assets/graphics/battlers/Avatar Anubis.png"
## Quem entra no grupo uma única vez por run, falando no mapa.
const COMPANION_ROLES := ["recruit", "yoch", "anubis", "fallen"]
## D-205: numa run do Anpu o Fallen aparece como o Anpu aparece na run do Fallen (mesma chance,
## mesma célula, de graça).
const FALLEN_NOTICE := "FALLEN IS SOMEWHERE IN THIS STRATUM"
## Encontros de recrutamento por estrato: 0 (15%), 1 (35%), 2 (35%), 3 (15%).
const ENCOUNTER_WEIGHTS := [15, 35, 35, 15]
## 75% demônio do estrato / 25% humano.
const DEMON_CANDIDATE_CHANCE := 0.75
const ENCOUNTER_KINDS := ["talk", "item", "money", "duel"]
const ITEM_REQUESTS := ["bead", "chakra", "medicine", "soma", "blast"]
## Crescimento: a cada 2 lutas terminadas de pé, +1 (65%) / +2 (20%) / +3 (15%) num atributo.
const GROWTH_EVERY := 2
const GROWTH_TABLE := [[1, 65], [2, 20], [3, 15]]
const STAT_KEYS := ["max_hp", "max_en", "atk", "mak", "defense", "mef", "agi"]
const STAT_LABELS := {"max_hp": "HP", "max_en": "EN", "atk": "ATK", "mak": "MAK",
	"defense": "DEF", "mef": "MEF", "agi": "AGI"}
## Humano recrutado (não o Yoch): 3 rezas do pool (rezas do Yoch + dos humanos + D-112), sem Ra'am.
const HUMAN_PRAYER_POOL := ["refuah", "haganah", "sanverim", "nechamah", "cherav",
	"tahorah", "magen", "gevurah", "mishpat", "zohar", "mattan"]
const HUMAN_PRAYER_COUNT := 3
## Rezas que vêm do PrayerBook (agora todas as rezas humanas ficam no menu PRAY).
const BOOK_SPELLS := ["refuah", "haganah", "raam", "tahorah", "magen", "gevurah", "mishpat", "zohar",
	"sanverim", "nechamah", "cherav"]


static func _rng(seed: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (absi(seed) + salt) % 2147483647
	return r


# ------------------------------------------------------------------ fichas

static func stats_dict(stats: UnitStats) -> Dictionary:
	var out := {}
	for k in STAT_KEYS:
		out[k] = int(stats.get(k))
	return out


static func to_stats(d: Dictionary) -> UnitStats:
	var s := UnitStats.new()
	for k in STAT_KEYS:
		s.set(k, int(d.get(k, 0)))
	return s


static func sp_of(d: Dictionary) -> int:
	var total := 0
	for k in STAT_KEYS:
		total += int(d.get(k, 0))
	return total


## "Como na luta": a ficha da tabela ajustada ao SP do Fallen naquele estrato (D-101), sem elite
## nem OMEN. Vale para quem entra pelo santuário e pelo mapa.
static func stats_like_battle(id: String, fallen_sp: int) -> Dictionary:
	var def := SurvivalData.demon_by_id(id)
	if def.is_empty():
		return {}
	var s := to_stats(def.stats)
	var stratum := maxi(1, SurvivalStrata.stratum_of(id))
	var par := SurvivalStrata.par_sp(stratum)
	SurvivalData.follow_hero(s, SurvivalData.foe_reference_sp(fallen_sp, par), par)
	return stats_dict(s)


static func is_human_id(id: String) -> bool:
	return SurvivalData.is_human_id(id)


## Ficha nova de aliado. `stats` já pronta; HP/EN cheios; PP 0 (como os humanos na luta).
## Kit de um demônio que nunca lutou contra você (recruta no mapa, HIRE): o mesmo sorteio do inimigo.
static func demon_kit(id: String, seed: int) -> Array:
	var out: Array = []
	for sk in SurvivalData.roll_enemy_skills(SurvivalData.demon_by_id(id), seed, id, 0):
		out.append(String(sk))
	return out


static func new_member(uid: String, id: String, stats: Dictionary, seed: int = 0, kit: Array = []) -> Dictionary:
	var def := SurvivalData.demon_by_id(id)
	var human := is_human_id(id)
	var uses_en := bool(def.get("uses_en", false))
	var skills: Array = []
	var spells: Array = []
	if human and not uses_en:
		var picks := human_prayers(_rng(seed, absi(uid.hash()) + 77))
		for p in picks:
			if PrayerBook.is_book_spell(StringName(p)):
				spells.append(p)
			else:
				skills.append(p)
	elif bool(def.get("animal", false)):
		# D-230: o kit do Animal contratado vem do mesmo perfil mostrado no HIRE.
		for sk in hire_animal_profile(id, seed, SurvivalState.stratum()).skills:
			skills.append(String(sk))
	else:
		# Criador 2026-12-03: o aliado usa o MESMO kit que o demônio tinha como inimigo (nunca re-sorteia).
		# `kit` vem da luta; sem ele, usa o kit sorteado do inimigo dessa espécie (o mesmo do HIRE).
		var source: Array = kit if not kit.is_empty() else demon_kit(id, seed)
		for sk in source:
			var migrated := String(SkillBook.migrate_id(StringName(sk)))
			if not migrated.is_empty() and not skills.has(migrated):
				skills.append(migrated)
	return {
		"uid": uid,
		"kind": "human" if human else "demon",
		"uses_en": uses_en,
		"id": id,
		"name": String(def.get("name", id)),
		# D-195: o aliado humano de prece usa cultista; humanos de EN usam sua arte de battler.
		"picture": SurvivalData.cultist_picture(seed, id) if human else String(def.get("picture", "")),
		"stats": stats.duplicate(),
		"skills": skills,
		"spells": spells,
		"hp": int(stats.get("max_hp", 1)),
		"en": int(stats.get("max_en", 0)),
		"pp": 0,
		"down": false,
		"relics": [],
		"fights": 0,
		"auto": false,
		"ai_profile": AllyAI.MANUAL,
	}


static func yoch_member(uid: String) -> Dictionary:
	return {
		"uid": uid, "kind": "yoch", "id": "yoch", "name": "YOCH", "picture": YOCH_PICTURE,
		"stats": {}, "skills": [],
		"spells": ["refuah", "haganah", "raam"], "hp": -1, "en": 0,
		"pp": int(SurvivalData.YOCH_BASE.pp), "down": false, "relics": [], "fights": 0,
		"auto": false, "ai_profile": AllyAI.MANUAL,
	}


## D-193: usa EN e tem ES; cresce como os demais aliados.
static func anubis_member(uid: String) -> Dictionary:
	var stats: Dictionary = SurvivalData.ANUBIS_BASE.duplicate()
	return {
		"uid": uid, "kind": "anubis", "id": "anubis", "name": "ANPU", "picture": ANUBIS_PICTURE,
		"stats": stats, "skills": SurvivalData.ANUBIS_SKILLS.duplicate(), "spells": [],
		"hp": int(stats.max_hp), "en": int(stats.max_en),
		"pp": 0, "down": false, "relics": [], "fights": 0, "auto": false, "ai_profile": AllyAI.MANUAL,
	}


## D-205: o Fallen aliado usa EN, tem ABSORB, não tem ES e cresce como os demais.
static func fallen_member(uid: String) -> Dictionary:
	var stats: Dictionary = SurvivalData.FALLEN_ALLY_BASE.duplicate()
	return {
		"uid": uid, "kind": "fallen", "id": "fallen", "name": "FALLEN", "picture": SurvivalData.FALLEN_PICTURE,
		"stats": stats, "skills": [], "spells": [],
		"hp": int(stats.max_hp), "en": int(stats.max_en),
		"pp": 0, "down": false, "relics": [], "fights": 0, "auto": false, "ai_profile": AllyAI.MANUAL,
	}


static func human_prayers(rng: RandomNumberGenerator) -> Array:
	var pool: Array = PrayerBook.human_pool_ids()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: String = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	return pool.slice(0, HUMAN_PRAYER_COUNT)


## Yoch: sempre o mesmo SP do Fallen (criador 2026-11-26), repartido na proporção da ficha dele
## (sem EN: reza com PP). `fallen_sp` = SP da ficha completa do Fallen.
static func yoch_base_stats(fallen_sp: int) -> UnitStats:
	var base := SurvivalData.YOCH_BASE
	var keys := ["max_hp", "atk", "mak", "defense", "mef", "agi"]
	var own := 0
	for k in keys:
		own += int(base[k])
	var s := UnitStats.new()
	s.max_en = 0
	var spent := 0
	for k in keys:
		if k == "max_hp":
			continue
		var v := maxi(1, int(round(float(base[k]) * float(fallen_sp) / float(own))))
		s.set(k, v)
		spent += v
	s.max_hp = maxi(1, fallen_sp - spent)
	return s


## Ficha completa do aliado na batalha/mapa: base (ou a do Yoch) + relíquias e pactos dele.
static func member_stats(m: Dictionary, fallen_sp: int) -> UnitStats:
	var s: UnitStats
	if String(m.get("kind", "")) == "yoch":
		s = yoch_base_stats(fallen_sp)
	else:
		s = to_stats(m.get("stats", {}))
	s.es_bearer = String(m.get("kind", "")) == "anubis"
	SurvivalRelics.apply_all(s, m.get("relics", []))
	if String(m.get("kind", "")) == "yoch" or (String(m.get("kind", "")) == "human" and not bool(m.get("uses_en", false))):
		s.max_en = 0
	return s


static func prays(m: Dictionary) -> bool:
	var k := String(m.get("kind", ""))
	return k == "yoch" or (k == "human" and not bool(m.get("uses_en", false)))


# ------------------------------------------------------------------ mapa

## Yoch no estrato? 15% por estrato, pela semente.
static func yoch_in_stratum(seed: int, stratum: int) -> bool:
	return _rng(seed, stratum * 92_821 + 5).randf() < YOCH_CHANCE


static func encounter_count(seed: int, stratum: int) -> int:
	var r := _rng(seed, stratum * 31_607 + 11).randi_range(1, 100)
	var acc := 0
	for i in ENCOUNTER_WEIGHTS.size():
		acc += int(ENCOUNTER_WEIGHTS[i])
		if r <= acc:
			return i
	return 0


## Encontros de recrutamento do estrato nas células livres do layout (depois dos eventos).
## Cada um: {id, kind, candidate (id do demônio/humano), item (se pede item), cell}.
## As duas últimas células livres ficam para o Yoch (última) e o Anúbis (penúltima).
static func encounters(seed: int, stratum: int, authored_second := false) -> Array:
	var spare: Array = SurvivalStrata.layout(seed, stratum, authored_second).get("spare", [])
	var count := mini(encounter_count(seed, stratum), maxi(0, spare.size() - 2))
	var demons := SurvivalStrata.ids_for(stratum)
	demons.erase(SurvivalStrata.warden_of(stratum))
	var humans := SurvivalData.human_unit_ids(stratum)
	var out: Array = []
	for i in count:
		var r := _rng(seed, stratum * 7_919 + i * 104_729 + 23)
		var candidate := ""
		if r.randf() < DEMON_CANDIDATE_CHANCE:
			candidate = String(demons[r.randi_range(0, demons.size() - 1)])
		else:
			candidate = String(humans[r.randi_range(0, humans.size() - 1)])
		var kind := String(ENCOUNTER_KINDS[r.randi_range(0, ENCOUNTER_KINDS.size() - 1)])
		var entry := {"id": "s%d_r%d" % [stratum, i], "kind": kind, "candidate": candidate,
			"cell": spare[i]}
		if kind == "item":
			entry["item"] = String(ITEM_REQUESTS[r.randi_range(0, ITEM_REQUESTS.size() - 1)])
		out.append(entry)
	return out


static func yoch_cell(seed: int, stratum: int, authored_second := false) -> Vector2i:
	var spare: Array = SurvivalStrata.layout(seed, stratum, authored_second).get("spare", [])
	return spare[spare.size() - 1] if not spare.is_empty() else Vector2i(-1, -1)


## D-193: Anúbis no estrato? 15% por estrato, sorteio independente do Yoch.
static func anubis_in_stratum(seed: int, stratum: int) -> bool:
	return _rng(seed, stratum * 67_867 + 29).randf() < ANUBIS_CHANCE


static func anubis_cell(seed: int, stratum: int, authored_second := false) -> Vector2i:
	var spare: Array = SurvivalStrata.layout(seed, stratum, authored_second).get("spare", [])
	return spare[spare.size() - 2] if spare.size() >= 2 else Vector2i(-1, -1)


# ------------------------------------------------------------------ santuário

## D-183 (criador 2026-11-28): personagens iniciais para ajudar a aventura, não aliados já vistos:
## 2 demônios de tier 1 (nunca guardião) sorteados UMA vez por run (o estrato não muda a oferta).
static func hire_stock(seed: int, _stratum: int = 1) -> Array[String]:
	var ids: Array[String] = []
	for d in SurvivalData.DEMONS:
		if int(d.tier) == 1 and not SurvivalStrata.is_warden(String(d.id)):
			ids.append(String(d.id))
	ids.sort()
	var r := _rng(seed, 15_485_863 + 3)
	for i in range(ids.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t: String = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	var out: Array[String] = []
	out.assign(ids.slice(0, 2))
	return out


## Contratar no santuário: SP × 2 Macca.
static func hire_price(stats: Dictionary) -> int:
	return sp_of(stats) * 2


## D-230 (criador 2026-12-02): um Animal tem 30% de chance de aparecer no santuário de cada estrato
## (sorteio por semente + estrato) e custa 3x o preço de um recruta comum.
const ANIMAL_HIRE_CHANCE := 0.30
const ANIMAL_HIRE_MULT := 3
const ANIMAL_HIRE_INSTANCE := "hire"


static func hire_animal(seed: int, stratum: int) -> String:
	var r := _rng(seed, 15_485_863 + 400 + stratum)
	if r.randf() >= ANIMAL_HIRE_CHANCE:
		return ""
	var ids := SurvivalData.animal_ids()
	return ids[r.randi_range(0, ids.size() - 1)]


## Ficha e kit do Animal contratado (os mesmos que a linha do HIRE mostra).
static func hire_animal_profile(id: String, seed: int, stratum: int) -> Dictionary:
	var par := SurvivalStrata.par_sp(maxi(1, stratum))
	return SurvivalData.animal_profile(id, seed, ANIMAL_HIRE_INSTANCE, stratum,
			SurvivalData.foe_reference_sp(SurvivalState.fallen_sp(), par))


## 3x o preço de um recruta comum: a média dos preços dos recrutas comuns oferecidos no mesmo santuário.
static func hire_animal_price(common_prices: Array) -> int:
	var total := 0
	for p in common_prices:
		total += int(p)
	return int(round(float(total) / float(maxi(1, common_prices.size())))) * ANIMAL_HIRE_MULT


## Quem pede dinheiro no mapa: SP × 1 Macca.
static func money_price(stats: Dictionary) -> int:
	return sp_of(stats)


# ------------------------------------------------------------------ batalha

## Oferta ao vencer (25% das vitórias), pela semente + número da luta.
## D-143 (2.4 FAVOR / 5.3-5.4 lua): a chance vem de SurvivalFortune.offer_chance quando informada.
static func offer_rolls(seed: int, battle_number: int, chance: float = OFFER_CHANCE) -> bool:
	return _rng(seed, battle_number * 2_750_159 + 41).randf() < chance


## Qual dos derrotados oferece (nunca anjo). -1 = nenhum elegível.
static func offer_pick(seed: int, battle_number: int, candidates: Array) -> int:
	var ok: Array[int] = []
	for i in candidates.size():
		var u: BattleUnit = candidates[i]
		if u != null and u.race != PrayerBook.ANGEL:
			ok.append(i)
	if ok.is_empty():
		return -1
	return ok[_rng(seed, battle_number * 3_571 + 43).randi_range(0, ok.size() - 1)]


## Crescimento: conta a luta e, a cada 2, sorteia +1/+2/+3 num atributo. Devolve {} ou
## {"stat", "amount"} (o dicionário do aliado já sai mudado). O Yoch não cresce: o SP dele é
## sempre o do Fallen.
static func grow(m: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if String(m.get("kind", "")) == "yoch":
		return {}
	m["fights"] = int(m.get("fights", 0)) + 1
	if int(m.fights) % GROWTH_EVERY != 0:
		return {}
	var keys: Array = STAT_KEYS.duplicate()
	if prays(m):
		keys.erase("max_en")
	var stat := String(keys[rng.randi_range(0, keys.size() - 1)])
	var roll := rng.randi_range(1, 100)
	var amount := 1
	var acc := 0
	for row in GROWTH_TABLE:
		acc += int(row[1])
		if roll <= acc:
			amount = int(row[0])
			break
	var st: Dictionary = m.get("stats", {})
	st[stat] = int(st.get(stat, 0)) + amount
	m["stats"] = st
	if stat == "max_hp":
		m["hp"] = int(m.get("hp", 0)) + amount
	elif stat == "max_en":
		m["en"] = int(m.get("en", 0)) + amount
	return {"stat": stat, "amount": amount}


static func growth_line(m: Dictionary, g: Dictionary) -> String:
	return "%s +%d %s" % [String(m.get("name", "?")), int(g.amount), String(STAT_LABELS.get(String(g.stat), g.stat))]


## Figura recortada de um battler do VX (sem moldura nem fundo), para mostrar colorida (o mapa e a
## oferta ao vencer). O fundo do VX também fica preso em bolsões fechados pela sombra do chão
## (entre as patas): todo pixel da cor do fundo some. `tint` pinta a figura inteira de uma cor (Yoch).
static func cutout_image(path: String, tint: Color = Color(0, 0, 0, 0)) -> Image:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var src: Texture2D = load(path)
	var img := src.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var framed := img.get_pixel(0, 0).a > 0.15
	if framed and img.get_width() > 8 and img.get_height() > 8:
		img = img.get_region(Rect2i(2, 2, img.get_width() - 4, img.get_height() - 4))
	var bg := img.get_pixel(0, 0)
	var hud_script: GDScript = load("res://scripts/battle/playable_hud.gd")
	hud_script._strip_opaque_bg(img)
	if framed:
		hud_script.strip_frame_lines(img)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0 and absf(c.r - bg.r) < 0.03 and absf(c.g - bg.g) < 0.03 and absf(c.b - bg.b) < 0.03:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
	var used := img.get_used_rect()
	if used.size.x > 0 and used.size.y > 0:
		img = img.get_region(used)
	if tint.a > 0.0:
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.05:
					img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, 1.0))
	return img
