extends RefCounted
## Criador 2026-12-04: o codex de magias separa por ORIGEM (abas) e por FUNÇÃO (filtro).
##   Origem: REZA = as do PrayerBook; ANIMAL = skills de arte egípcia 2D; MAZIK = todas as outras skills.
##   Função: ATAQUE = causa dano direto; SUPORTE = buffs, debuffs, status e controle; UTILIDADE = cura, limpeza de
##   status e recuperação de EN/PP/SP/HP. A tabela de função é classificação minha, para o criador conferir.

const PRAYER := &"prayer"
const ANIMAL := &"animal"
const MAZIK := &"mazik"
const ORIGINS: Array[StringName] = [PRAYER, ANIMAL, MAZIK]
const ORIGIN_LABELS := {PRAYER: "REZAS", ANIMAL: "ANIMAL", MAZIK: "MAZIK"}

const ATTACK := &"attack"
const SUPPORT := &"support"
const UTILITY := &"utility"
const FUNCTIONS: Array[StringName] = [ATTACK, SUPPORT, UTILITY]
const FUNCTION_LABELS := {&"all": "ALL", ATTACK: "ATTACK", SUPPORT: "SUPPORT", UTILITY: "UTILITY"}

const FUNCTION_OF := {
	# Skills: ataque
	&"lunge": ATTACK, &"heat_wave": ATTACK, &"fang_sting": ATTACK, &"fang_spine": ATTACK, &"vuln_pierce": ATTACK,
	&"umbral_gaze": ATTACK, &"ignoma": ATTACK, &"ignoma_esh": ATTACK, &"umbral_syphon": ATTACK, &"mazz_bite": ATTACK,
	&"stone_crush": ATTACK, &"energy_blow": ATTACK, &"drain_claw": ATTACK, &"vital_claws": ATTACK, &"twin_fang": ATTACK,
	&"thunder_call": ATTACK, &"soul_leech": ATTACK, &"ember_ignoma": ATTACK, &"venom_bite": ATTACK, &"blade_dance": ATTACK,
	&"shesasa": ATTACK, &"kha_heka": ATTACK, &"peseh_metut": ATTACK, &"seti": ATTACK, &"sesher": ATTACK, &"hema": ATTACK,
	&"aton_hema": ATTACK, &"talqa_kora": ATTACK,
	# Skills: suporte (buffs, debuffs, status, controle)
	&"bleedbuff": SUPPORT, &"howl": SUPPORT, &"primal_roar": SUPPORT, &"dark_breath": SUPPORT, &"seshen": SUPPORT,
	&"weaken": SUPPORT, &"weakenen": SUPPORT, &"mark_of_sun": SUPPORT, &"metut_iguep": SUPPORT, &"rock_body": SUPPORT,
	&"stone_body": SUPPORT, &"verdant_might": SUPPORT, &"verdant_shell": SUPPORT, &"keen_gaze": SUPPORT,
	&"ether_link": SUPPORT, &"aegis_iris": SUPPORT, &"seger": SUPPORT, &"ak": SUPPORT, &"mekhat": SUPPORT,
	&"bestow": SUPPORT, &"bestow_zahav": SUPPORT, &"henek": SUPPORT, &"henek_zahav": SUPPORT,
	# Skills: utilidade (cura)
	&"energy_eat": UTILITY, &"mend": UTILITY,
	# Rezas
	&"raam": ATTACK, &"mishpat": ATTACK, &"cherav": ATTACK, &"shachar": ATTACK, &"lehavah": ATTACK, &"esh_sinai": ATTACK,
	&"hasneh_haboer": ATTACK, &"shalhevet": ATTACK, &"esh": ATTACK, &"ur_esh": ATTACK, &"nitzotz": ATTACK, &"esh_ochelet": ATTACK,
	&"haganah": SUPPORT, &"magen": SUPPORT, &"gevurah": SUPPORT, &"zohar": SUPPORT, &"sanverim": SUPPORT, &"chaki": SUPPORT,
	&"nogah": SUPPORT, &"meir": SUPPORT, &"gever": SUPPORT, &"angel_hug": SUPPORT, &"gods_message": SUPPORT,
	&"mattan": SUPPORT, &"mattan_zahav": SUPPORT,
	&"refuah": UTILITY, &"tahorah": UTILITY, &"nechamah": UTILITY, &"lior": UTILITY, &"seraf": UTILITY,
	&"adin": UTILITY, &"adina": UTILITY, &"adinut": UTILITY,
}


static func origin_of(id: StringName) -> StringName:
	if PrayerBook.SPELLS.has(id):
		return PRAYER
	return ANIMAL if bool(SkillBook.def(id).get("egyptian", false)) else MAZIK


static func function_of(id: StringName) -> StringName:
	return StringName(FUNCTION_OF.get(id, &""))
