extends SceneTree
## Enemy Intelligence Overhaul, Fase 6: gera o catálogo comportamental PROPOSTO (docs/AI_PHASE6_CATALOGO.md) a partir da
## classificação REAL do repositório. Nada é aplicado: é a proposta de atribuição por espécie para o criador aprovar.
## Uso: Godot --headless --path . -s tools/dump_doctrine_catalog.gd

const OUT := "res://docs/AI_PHASE6_CATALOGO.md"
const DOCTRINE_NAME := {
	"liturgical": "ANJOS · Liturgical Warfare",
	"mortal": "HUMANOS · Mortal Solidarity",
	"predatory": "ANIMAIS · Predatory Instinct",
	"profane": "MAZIKS · Profane Opportunism",
	"": "EXCEÇÃO (sem doutrina)",
}


func _initialize() -> void:
	call_deferred("_run")


func _skills(list: Array) -> String:
	var names: Array[String] = []
	for s in list:
		var d := SkillBook.def(StringName(s))
		names.append(String(SkillBook.display_name(StringName(s))) if not d.is_empty() else String(s))
	return ", ".join(names)


func _caps(list: Array) -> String:
	var kinds := {}
	var en := false
	for s in list:
		var d := SkillBook.def(StringName(s))
		if d.is_empty():
			continue
		kinds[String(d.get("kind", "strike"))] = true
		en = en or int(d.get("en", 0)) > 0
	return "%s%s" % [",".join(kinds.keys()), " · gasta EN" if en else ""]


func _row(id: String, name: String, race: String, temperament: String, doctrine: String, skills: Array, exc: String) -> String:
	var flags := ", ".join(EnemyDoctrine.implemented_flags(doctrine)) if doctrine != "" else "—"
	var mult := ""
	if doctrine != "":
		var m: Dictionary = EnemyDoctrine.MULTIPLIERS[doctrine]
		var parts: Array[String] = []
		for k in m:
			parts.append("%s×%.1f" % [k, float(m[k])])
		mult = " ".join(parts)
	var why := "classificação do repositório: raça `%s`" % (race if race != "" else "demônio comum")
	if exc != "":
		why = exc
	return "| %s | %s | %s | %s | %s | %s | %s | %s | %s |" % [name, id, race if race != "" else "(demônio)", temperament,
			DOCTRINE_NAME[doctrine], flags, mult if mult != "" else "—", _caps(skills) + " — " + _skills(skills), why]


func _run() -> void:
	var rows: Array[String] = []
	var specials: Array[String] = []
	# Demônios comuns (Maziks) e exceções reais
	for d in SurvivalData.DEMONS:
		var id := String(d.id)
		var exc := ""
		var doctrine := EnemyDoctrine.of_kind("", id)
		if SurvivalStrata.is_warden(id):
			doctrine = ""
			exc = "Guardião do estrato: planejamento próprio (Fase 7)"
		rows.append(_row(id, String(d.name), "", SurvivalStrata.temperament(id), doctrine, d.skills, exc))
	# Animais
	for a in SurvivalData.ANIMALS:
		var id := String(a.id)
		rows.append(_row(id, String(a.name), "animal", SurvivalStrata.temperament(id), EnemyDoctrine.of_kind("", id),
				SurvivalData.ANIMAL_SKILLS, "Animal oficial (D-230); kit sorteado por arquétipo, não presumir matilha"))
	# Humanos: 10 arquétipos de sprite × temperamento sorteado por luta (BRUTE/CASTER/SUPPORT/HUNTER/TRICKSTER)
	var seen := {}
	for h in SurvivalData.human_defs():
		var key := String(h.name)
		if seen.has(key) or key == "HUMANS":
			continue
		seen[key] = true
		rows.append(_row(String(h.id), key, "human", "sorteado na luta", EnemyDoctrine.of_kind("human", String(h.id)), h.skills,
				"Humano (%s): não absorvível, sem penalidade de ABSORB; sem habilidades defensivas além do kit" % ("EN" if bool(h.get("uses_en", false)) else "PP")))
	# Anjos
	for id in ["zaphkiel", "zadkiel", "tzaphkiel", "metatron"]:
		var d := SurvivalData.demon_by_id(id)
		if d.is_empty() or not bool(d.get("angel", false)):
			continue
		rows.append(_row(id, String(d.name), "angel", "—", "", d.skills, "Entidade especial roteirizada (gêmeos do santuário)"))
	var w := SurvivalData.demon_by_id(SurvivalData.NECROPOLE_WARDEN_ID)
	rows.append(_row(String(w.id), String(w.name), "angel", "—", "", w.skills, "Guardião da Necrópole (anjo, com ES): exceção obrigatória"))
	specials.append("Floater Eyes · Ghouls · Mímicos · Ladrões (Boca Dourada) · Demônios tesouro · Almas invocadas · Guardiões · entidades roteirizadas")

	var md := PackedStringArray()
	md.append("# Enemy Intelligence Overhaul — Fase 6: catálogo comportamental PROPOSTO\n")
	md.append("**Estado: PROPOSTA ao criador. Nada aplicado como distribuição definitiva.** Gerado por `tools/dump_doctrine_catalog.gd` a partir da classificação real do repositório. Os multiplicadores são **experimentais, meus, não decisões do criador**; as doutrinas só multiplicam considerações JÁ existentes e **nunca** substituem temperamento, especialização individual ou regra exclusiva.\n")
	md.append("Exceções preservadas (sem doutrina): " + "; ".join(specials) + ".\n")
	md.append("Flags SEM mecânica real hoje (listadas no código como não implementadas, nunca simuladas): COMBO_SETUP, PROTECTION, OBJECTIVE_PURSUIT, REACTION_ECONOMY, RESOURCE_DRAIN, ADAPTATION, THREAT_ASSESSMENT, SELF_PRESERVATION, FOCUS_FIRE por doutrina (hoje o foco combinado é geral, Fase 4).\n")
	md.append("| Nome | ID | Raça | Temperamento | Doutrina proposta | Flags com mecânica | Multiplicadores | Capacidades · kit | Justificativa / exceção |")
	md.append("|---|---|---|---|---|---|---|---|---|")
	for r in rows:
		md.append(r)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(md) + "\n")
	f.close()
	print("catalog rows: ", rows.size())
	quit(0)
