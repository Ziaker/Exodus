class_name SurvivalCastingStones
extends RefCounted

const CODEX := preload("res://scripts/core/spell_codex_types.gd")
## D-255: Casting Stones — pedras consumíveis que conjuram a magia/prece original.
##
## Fonte única dos 15 vínculos item -> magia. O item NÃO tem resolvedor próprio: o combate
## chama o fluxo original de SkillBook/PrayerFlow com a política `stone` (1 ACT, zero
## HP/EN/PP/SP, extra 0, sem evolução/aprendizado/ZAHAV). Preço derivado dos custos base do
## código (40 + 2 × EN para Mazik/Animal; 90 fixos para preces).

const PREFIX := "casting_stone_"
const NPC_KINDS: Array[String] = ["stonekeeper", "engraver", "magus", "scribe"]
const NPC_NAMES := {
	"stonekeeper": "THE STONEKEEPER",
	"engraver": "THE ENGRAVER",
	"magus": "THE NAMELESS MAGUS",
	"scribe": "THE FORSAKEN SCRIBE",
}
const NPC_CHANCES := {"stonekeeper": 0.10, "engraver": 0.20, "magus": 0.15, "scribe": 0.15}
const NPC_SALTS := {"stonekeeper": 1401, "engraver": 1402, "magus": 1403, "scribe": 1404}
const NPC_TEXTS := {
	"stonekeeper": "Stones remember the words cut into them. Three of each. Pay, and they are yours.",
	"engraver": "Two stones for one. Any two. I cut the old word into the new shell.",
	"magus": "I have no name left to lose. Beat me and take two stones. Lose and walk away empty.",
	"scribe": "I carve for those who cannot pray. Take one you do not know, and forget my name.",
}
## Figuras escolhidas pelo criador (opção C, 2026-12-05): corpo inteiro SMT VX já autorizado.
## Textos aprovados pelo criador em 2026-12-05 (sem pendência de diálogo).
## Caminho local para não criar dependência circular de class_name com SurvivalData.
const NPC_REF_PICTURES := "res://Shin Megami Tensei VX The Genesis/Shin Megami Tensei The Genesis/Graphics/Pictures/"
const NPC_PICTURE_FILES := {
	"stonekeeper": "P99_if魔界人1.png",
	"engraver": "P99_if魔界人5.png",
	"magus": "P99_メシア02.png",
	"scribe": "P99_一般♂20.png",
}
const ORIGIN_ORDER: Array[String] = ["mazik", "animal", "prayer"]

## A ordem é a do catálogo aprovado (página 04 do brief).
const DEFS := [
	{"id": "casting_stone_mend", "spell": "mend",
		"desc": "Restores 8 HP and cleanses burns/bleeds (20 HP on the map; self)."},
	{"id": "casting_stone_ignoma", "spell": "ignoma",
		"desc": "Power 10 fire magic on one foe; 35% BURN."},
	{"id": "casting_stone_thunder_call", "spell": "thunder_call",
		"desc": "Power 10 lightning on one foe; 1-2 bolts."},
	{"id": "casting_stone_weaken", "spell": "weaken",
		"desc": "IMMEDIATE; lowers one foe's MEF by 5 + 50% MAK until battle end."},
	{"id": "casting_stone_mark_of_sun", "spell": "mark_of_sun",
		"desc": "Marks one foe: its next 3 hits take 20 extra MAGI."},
	{"id": "casting_stone_seti", "spell": "seti",
		"desc": "Power 15 hieroglyphic arrow on one foe."},
	{"id": "casting_stone_hema", "spell": "hema",
		"desc": "Power 15 fixed magic on one foe; POINT grants +1 MAK."},
	{"id": "casting_stone_seshen", "spell": "seshen",
		"desc": "DROWSY and -10 MAK/MEF on one foe until round end."},
	{"id": "casting_stone_kha_heka", "spell": "kha_heka",
		"desc": "Power 8 magic on one foe; steals 8 + MAK/2 EN."},
	{"id": "casting_stone_metut_iguep", "spell": "metut_iguep",
		"desc": "Venom cloud on one foe: +1 VENO at the start of the next 3 rounds."},
	{"id": "casting_stone_refuah", "spell": "refuah",
		"desc": "Heals one ally 20 HP (25 on the map)."},
	{"id": "casting_stone_raam", "spell": "raam",
		"desc": "Lightning on one foe: 10 + MAK - MEF."},
	{"id": "casting_stone_magen", "spell": "magen",
		"desc": "+1 DEF stage to one ally until the end of the next round."},
	{"id": "casting_stone_zohar", "spell": "zohar",
		"desc": "Widens one ally's POINT zone until the end of the next round."},
	{"id": "casting_stone_mishpat", "spell": "mishpat",
		"desc": "Deals the foe's last damage + 15 to one foe."},
]


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for d in DEFS:
		out.append(String(d.id))
	return out


static func is_stone(id: String) -> bool:
	return not id.is_empty() and id.begins_with(PREFIX) and not spell_of(id).is_empty()


static func id_for_spell(spell: StringName) -> String:
	for d in DEFS:
		if String(d.spell) == String(spell):
			return String(d.id)
	return ""


static func entry(id: String) -> Dictionary:
	for d in DEFS:
		if String(d.id) == id:
			var spell := StringName(d.spell)
			var def := {
				"id": id, "name": "Stone: " + spell_name(spell), "spell": String(spell),
				"kind": "casting_stone", "context": context(id), "target": target(id),
				"price": -1, "npc_only": true, "desc": String(d.desc),
				"info": info(id),
			}
			return def
	return {}


static func spell_of(id: String) -> StringName:
	for d in DEFS:
		if String(d.id) == id:
			return StringName(d.spell)
	return &""


static func spell_name(spell: StringName) -> String:
	if PrayerBook.SPELLS.has(spell):
		return String(PrayerBook.entry(spell).get("name", String(spell)))
	var d := SkillBook.def(spell)
	return String(d.get("name", String(spell)))


static func is_prayer(id: String) -> bool:
	return PrayerBook.SPELLS.has(spell_of(id))


static func origin(id: String) -> String:
	return String(CODEX.origin_of(spell_of(id)))


## Decisão do criador (2026-12-05): TODA Casting Stone custa exatamente 1 ACT.
## O ACT original da magia/prece continua valendo para a conjuração aprendida.
static func act_cost(id: String) -> int:
	return 1 if is_stone(id) else 0


## 40 + 2 × EN base (Mazik/Animal) ou 90 fixos (preces). Sem inflação, desconto ou upgrade.
static func price(id: String) -> int:
	if not is_stone(id):
		return -1
	if is_prayer(id):
		return 90
	return 40 + 2 * int(SkillBook.def_base(spell_of(id)).get("en", 0))


static func context(id: String) -> String:
	return "both" if spell_of(id) in [&"mend", &"refuah"] else "battle"


## Decisão do criador (2026-12-05): TODA pedra afeta exatamente 1 alvo, mesmo quando a
## magia original é em área. Magias ofensivas escolhem 1 inimigo; Magen escolhe 1 aliado;
## MEND continua self. Área, multiplicidade e "todos" da magia original não se aplicam.
static func target(id: String) -> String:
	var spell := spell_of(id)
	if spell == &"mend":
		return "self"
	if PrayerBook.SPELLS.has(spell):
		return "ally" if String(PrayerBook.entry(spell).get("target", "self")) in ["ally", "allies"] else "enemy"
	return "enemy"


static func target_label(id: String) -> String:
	match target(id):
		"ally": return "One ally"
		"self": return "Self"
		_: return "One enemy"


## Efeito legível da pedra. É o texto mostrado ao jogador: nunca repete o nome da magia,
## que já aparece no nome do item (decisão do criador, 2026-12-05).
static func desc(id: String) -> String:
	for d in DEFS:
		if String(d.id) == id:
			return String(d.desc)
	return ""


## Linha curta para a oferta dos NPCs: efeito + 1 ACT + alvo.
static func short_info(id: String) -> String:
	if not is_stone(id):
		return ""
	return "%s | %s | 1 ACT" % [desc(id), target_label(id)]


static func info(id: String) -> String:
	if not is_stone(id):
		return ""
	var where := "Battle + map" if context(id) == "both" else "Battle"
	return "%s | %s | %s | %d ACT | no HP/EN/PP/SP" % [desc(id), target_label(id), where, act_cost(id)]


static func is_usable_on_map(id: String) -> bool:
	return spell_of(id) in [&"mend", &"refuah"]


static func field_amount(id: String) -> int:
	match spell_of(id):
		&"mend": return 20
		&"refuah": return 25
	return 0


static func npc_name(kind: String) -> String:
	return String(NPC_NAMES.get(kind, kind.to_upper()))


static func npc_text(kind: String) -> String:
	return String(NPC_TEXTS.get(kind, ""))


static func npc_picture(kind: String) -> String:
	return NPC_REF_PICTURES + String(NPC_PICTURE_FILES.get(kind, ""))


static func is_npc_kind(kind: String) -> bool:
	return NPC_KINDS.has(kind)


static func encounter_id(stratum: int, kind: String) -> String:
	return "s%d_%s" % [stratum, kind]


static func _rng(seed: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (absi(seed) + salt) % 2147483647
	return r


static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp


## Ofertas determinísticas de um encontro. Scribe recebe `known` e só oferece magias
## desconhecidas pelos integrantes ativos, priorizando uma de cada origem.
static func offers(seed: int, stratum: int, kind: String, encounter: String, known: Array = []) -> Array[String]:
	var rng := _rng(seed, absi(encounter.hash()) * 31 + stratum * 97 + int(NPC_SALTS.get(kind, 0)))
	var out: Array[String] = []
	if kind == "scribe":
		var pool: Array = []
		for id in all_ids():
			if not known.has(String(spell_of(id))):
				pool.append(id)
		var by_origin := {}
		for id in pool:
			var o := origin(String(id))
			if not by_origin.has(o):
				by_origin[o] = []
			by_origin[o].append(id)
		for o in ORIGIN_ORDER:
			if not by_origin.has(o):
				continue
			var group: Array = by_origin[o]
			_shuffle(group, rng)
			out.append(String(group[0]))
			if out.size() >= 3:
				break
		if out.size() < 3:
			var rest: Array = []
			for id in pool:
				if not out.has(String(id)):
					rest.append(id)
			_shuffle(rest, rng)
			for id in rest:
				if out.size() >= 3:
					break
				out.append(String(id))
		return out
	var count := 4 if kind == "stonekeeper" else 3
	var pool: Array = all_ids()
	_shuffle(pool, rng)
	for i in mini(count, pool.size()):
		out.append(String(pool[i]))
	return out


## União do que o herói e os aliados ATIVOS conhecem (skills + spells), com aliases
## normalizados. Reserva e Codex não contam como conhecimento de integrante.
static func known_spells(state: Dictionary) -> Array[String]:
	var known := {}
	_add_known(known, state.get("skills", []))
	for m: Variant in state.get("party", []):
		if not (m is Dictionary):
			continue
		_add_known(known, (m as Dictionary).get("skills", []))
		_add_known(known, (m as Dictionary).get("spells", []))
	var out: Array[String] = []
	for k in known.keys():
		out.append(String(k))
	out.sort()
	return out


static func _add_known(known: Dictionary, list: Variant) -> void:
	if not (list is Array):
		return
	for raw: Variant in (list as Array):
		var id := String(SkillBook.migrate_id(StringName(str(raw))))
		if id.is_empty():
			continue
		known[id] = true
