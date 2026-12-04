class_name EnemyDoctrine
extends RefCounted

## Enemy Intelligence Overhaul, Fase 6: doutrinas por raça. É uma CAMADA sobre o temperamento (nunca o substitui): só
## multiplica o peso de considerações JÁ existentes. Não cria habilidade, imunidade, ZAHAV nem capacidade que a
## unidade não tenha; as flags sem mecânica real (COMBO_SETUP, PROTECTION, OBJECTIVE_PURSUIT, REACTION_ECONOMY,
## RESOURCE_DRAIN, ADAPTATION, THREAT_ASSESSMENT, SELF_PRESERVATION) ficam registradas no catálogo como NÃO
## IMPLEMENTADAS, não simuladas. DESLIGADA por padrão e com multiplicadores EXPERIMENTAIS (proposta do agente, não do
## criador): nada disto vale sem a aprovação da distribuição por espécie.

static var enabled := false

const LITURGICAL := "liturgical"   # ANJOS | Liturgical Warfare
const MORTAL := "mortal"           # HUMANOS | Mortal Solidarity
const PREDATORY := "predatory"     # ANIMAIS | Predatory Instinct
const PROFANE := "profane"         # MAZIKS | Profane Opportunism
const NONE := ""                   # exceção: sem doutrina

## consideração -> multiplicador. Ausente = 1,0. Só considerações que a unidade já pode ter.
const MULTIPLIERS := {
	LITURGICAL: {"es_preservation": 1.6, "sp_control": 1.4, "heal_overlap": 1.4, "buff_overlap": 1.4},
	MORTAL: {"triage": 1.5, "resource": 1.4, "heal_overlap": 1.3},
	PREDATORY: {"execution": 1.5, "es_breaker": 1.3, "status_synergy": 1.4, "act_economy": 1.2},
	PROFANE: {"sp_control": 1.5, "absorb": 1.4, "duat": 1.4, "status_synergy": 1.2},
}

## Flags candidatas do documento mapeadas à consideração real que as implementa (ou "" se não há mecânica).
const FLAGS := {
	LITURGICAL: {"ES_PRESERVATION": "es_preservation", "SP_CONTROL": "sp_control", "COMBO_SETUP": "", "PROTECTION": "", "OBJECTIVE_PURSUIT": ""},
	MORTAL: {"TRIAGE": "triage", "RESOURCE_MANAGEMENT": "resource", "PROTECTION": "", "REACTION_ECONOMY": ""},
	PREDATORY: {"EXECUTION": "execution", "FOCUS_FIRE": "", "STATUS_SYNERGY": "status_synergy", "THREAT_ASSESSMENT": "", "SELF_PRESERVATION": ""},
	PROFANE: {"SP_CONTROL": "sp_control", "ABSORB_AWARENESS": "absorb", "DUAT_AWARENESS": "duat", "RESOURCE_DRAIN": "", "ADAPTATION": ""},
}


## Doutrina real da unidade a partir da classificação do repositório. Exceções (sem doutrina) devolvem NONE.
static func of_unit(battle, unit: BattleUnit) -> String:
	if unit == null or unit.is_player:
		return NONE
	if unit.race in [&"floater_eye", &"ghoul", &"treasure", &"summon"]:
		return NONE
	if "mimic_fight" in battle and bool(battle.mimic_fight):
		return NONE
	if "_gilded_roles" in battle and battle._gilded_roles.get(unit.id, &"") != &"":
		return NONE  # ladrões e papéis da Boca Dourada
	if bool(unit.get_meta("scripted", false)):
		return NONE
	if SurvivalStrata.is_warden(String(unit.kind)) or (unit.boss_class and unit.race != PrayerBook.ANGEL):
		return NONE  # Guardiões
	if "_sanctuary_twins" in battle and bool(battle._sanctuary_twins):
		return NONE  # entidades especiais roteirizadas (gêmeos do santuário)
	return of_kind(String(unit.race), String(unit.kind))


## Doutrina por raça/espécie (catálogo e testes). Anjos e humanos vêm da raça; Animais da lista oficial; o resto,
## demônios comuns, é Mazik.
static func of_kind(race: String, kind: String) -> String:
	if race == String(PrayerBook.ANGEL):
		return LITURGICAL
	if race == "human":
		return MORTAL
	if SurvivalData.is_animal_id(SurvivalData.species_of(kind)):
		return PREDATORY
	return PROFANE


static func multiplier(doctrine: String, consideration: String) -> float:
	if not enabled or doctrine == NONE:
		return 1.0
	return float((MULTIPLIERS.get(doctrine, {}) as Dictionary).get(consideration, 1.0))


## Flags de uma doutrina que têm mecânica real hoje (para o catálogo).
static func implemented_flags(doctrine: String) -> Array[String]:
	var out: Array[String] = []
	for flag in (FLAGS.get(doctrine, {}) as Dictionary):
		if String(FLAGS[doctrine][flag]) != "":
			out.append(String(flag))
	return out
