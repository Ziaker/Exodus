class_name EnemyAwareness
extends RefCounted

## Enemy Intelligence Overhaul, Fase 3: considerações que ensinam a IA inimiga as mecânicas centrais de
## Exodus. Cada função devolve um valor em [0,1] só quando a mecânica se aplica ao candidato (ausente =
## "não aplicável", nunca 0). Usa as funções AUTORITATIVAS do motor (BattleMath, BattleState,
## SurvivalDuat, BattleUnit); não copia fórmulas e não inventa regra: SP igual a zero, terceira facção
## etc. seguem o comportamento canônico. Só LÊ estado visível ao jogador (SP, HP, ES, EN, ACT, status).
##
## Considerações: sp_control, absorb, duat, es_breaker, es_preservation, act_economy, status_synergy.
## Pesos e limiares: EXPERIMENTAIS (docs/AI_PHASE3_GATE.md).

const SP_REACH_EVENTS := 2  ## quantos eventos de SP (+1 cada) a IA acha alcançáveis num bloco (EXPERIMENTAL)
const ABSORB_PRESSES_SCENARIO := 10  ## cenário plausível: o jogador usa o máximo de apertos (pior caso)


## Estado lido uma vez por decisão.
static func context(battle, unit: BattleUnit) -> Dictionary:
	var heroes: Array = []
	var fallen: BattleUnit = null
	var anpu_present := false
	var vulnerable_hero := false
	var es_hero := false
	var focus: BattleUnit = null
	for h in battle._party_targets():
		if not h.is_alive():
			continue
		heroes.append(h)
		if h.is_fallen and fallen == null:
			fallen = h
		if SurvivalDuat.is_anpu(h):
			anpu_present = true
		if h.es_vulnerable:
			vulnerable_hero = true
		if h.current_es > 0 and not h.es_broken:
			es_hero = true
		if focus == null or float(h.current_hp) / float(maxi(1, h.stats.max_hp)) < float(focus.current_hp) / float(maxi(1, focus.stats.max_hp)):
			focus = h
	var rival: BattleUnit = battle.state.strongest_opposite(unit)
	return {"heroes": heroes, "fallen": fallen, "anpu": anpu_present, "vuln": vulnerable_hero, "es_hero": es_hero,
		"focus": focus, "rival": rival}


## Só entra na comparação por ato quem causa dano de verdade: um "strike" de poder 0 (SESHEN, STAT) é efeito, não golpe.
static func _deals_damage(skill: StringName, def: Dictionary, kind: String) -> bool:
	return kind in ["attack", "strike", "magic"] and (skill == &"" or int(def.get("power", 0)) > 0)


static func _power_norm(skill: StringName, def: Dictionary) -> float:
	return 0.3 if skill == &"" else clampf(float(def.get("power", 0)) / 30.0, 0.0, 1.0)


## D-007: dominância estrita (D > 0,7) concede +1 ACT na próxima rodada. Gastar SP que derruba a dominância
## perde o ato; um golpe que pode cruzar o limiar em poucos eventos de SP vale mais.
static func sp_control(ctx: Dictionary, unit: BattleUnit, skill: StringName, def: Dictionary, kind: String) -> Variant:
	var rival: BattleUnit = ctx.rival
	if rival == null:
		return null
	var own := unit.current_sp
	var d_now := BattleMath.dominance_ratio(own, rival.current_sp)
	var spend := int(def.get("sp", 0))
	if spend > 0:
		var d_after := BattleMath.dominance_ratio(own - spend, rival.current_sp)
		if d_now > BattleMath.THRESHOLD_RATIO and not (d_after > BattleMath.THRESHOLD_RATIO):
			return 0.0  # perderia a dominância estrita (exatamente 70% não conta)
		return null
	if kind in ["attack", "strike", "magic"] and not (d_now > BattleMath.THRESHOLD_RATIO):
		for gain in range(1, SP_REACH_EVENTS + 1):
			if BattleMath.dominance_ratio(own + gain, rival.current_sp) > BattleMath.THRESHOLD_RATIO:
				return 1.0 - float(gain - 1) / float(SP_REACH_EVENTS)  # quanto menos eventos faltam, mais vale
	return null


## D-051/D-103: só o Fallen absorve. Chance = max(0, diferença inicial de SP) + 1% por SP drenado (até 20),
## e esgotar o SP garante a absorção. Gastar SP aumenta o risco; só pesa quando há risco a mudar.
static func absorb(ctx: Dictionary, unit: BattleUnit, def: Dictionary) -> Variant:
	var fallen: BattleUnit = ctx.fallen
	var spend := int(def.get("sp", 0))
	if fallen == null or spend <= 0 or unit.absorbed:
		return null
	var before := _absorb_risk(fallen.current_sp, unit.current_sp)
	if before >= 1.0:
		return null  # já é absorção garantida; gastar SP não muda o risco
	var after := _absorb_risk(fallen.current_sp, unit.current_sp - spend)
	return clampf(1.0 - maxf(0.0, after - before), 0.0, 1.0)


## Risco de absorção no cenário de máximo de apertos (rolagem central 50), pela função do motor.
static func _absorb_risk(fallen_sp: int, own_sp: int) -> float:
	var own := maxi(0, own_sp)
	var r := BattleMath.absorb_result(own, maxi(0, fallen_sp - own), ABSORB_PRESSES_SCENARIO, 50.0)
	return 1.0 if (own - int(r.steal) <= 0 and int(r.presses) > 0) else clampf(float(r.chance) / 100.0, 0.0, 1.0)


## MUT (Anpu): HP × 4 < HP máximo (25% exatos não bastam). Com um Anpu entre os heróis, recuperar HP de
## quem está elegível (a própria unidade ou um aliado) tira essa vulnerabilidade. Não é igual à ameaça de ABSORB.
static func duat(ctx: Dictionary, battle, unit: BattleUnit, kind: String) -> Variant:
	if not ctx.anpu or kind != "heal":
		return null
	if SurvivalDuat.mut_eligible(unit):
		return 1.0
	for a in battle._allies_of(unit):
		if SurvivalDuat.mut_eligible(a):
			return 1.0
	return null


## D-193: o dano gasta o ES antes do HP; a ruptura deixa o alvo VULNERÁVEL (bônus no próximo golpe de HP) e
## custa metade do EN. Com um herói vulnerável agora, golpear é o melhor momento; com ES íntegro, golpes
## fortes rompem melhor. A ruptura nunca é tratada como garantida (valor parcial).
static func es_breaker(ctx: Dictionary, skill: StringName, def: Dictionary, kind: String) -> Variant:
	if kind not in ["attack", "strike", "magic"]:
		return null
	if ctx.vuln:
		return 1.0
	if ctx.es_hero:
		return clampf(0.2 + 0.6 * _power_norm(skill, def), 0.0, 0.8)
	return null


## D-193: o ES quebrado só volta quando o EN passa de 70% no começo da rodada. Quem tem ES quebrado não deve
## gastar o EN abaixo desse limiar à toa.
static func es_preservation(unit: BattleUnit, def: Dictionary) -> Variant:
	var cost := int(def.get("en", 0))
	if unit.max_es() <= 0 or not unit.es_broken or cost <= 0:
		return null
	var after := unit.current_en - cost
	return 1.0 if after * 10 > unit.effective_max_en() * 7 else 0.0


## Benefício marginal por ACT: poder por ato, relativo ao melhor candidato de dano desta decisão.
static func act_economy(skill: StringName, def: Dictionary, kind: String, best_per_act: float) -> Variant:
	if not _deals_damage(skill, def, kind) or best_per_act <= 0.0:
		return null
	var acts := 1 if skill == &"" else maxi(1, int(def.get("acts", 1)))
	return clampf((_power_norm(skill, def) / float(acts)) / best_per_act, 0.0, 1.0)


static func best_power_per_act(choices: Array) -> float:
	var best := 0.0
	var damaging := 0
	for s in choices:
		var d: Dictionary = SkillBook.def(s) if s != &"" else {}
		var k := "attack" if s == &"" else String(d.get("kind", "strike"))
		if s != &"" and bool(d.get("magic", false)):
			k = "magic"
		if _deals_damage(s, d, k):
			damaging += 1
			best = maxf(best, _power_norm(s, d) / float(1 if s == &"" else maxi(1, int(d.get("acts", 1)))))
	return best if damaging >= 2 else 0.0  # com um só candidato de dano não há o que comparar


## Matriz mínima fundamentada em `SkillBook.fx` e no estado real: BLEED acumula até 4 pilhas (a 4ª só renova),
## e as habilidades que exigem/devoram VENENO só rendem com pilhas presentes. Não deduz sinergia por nome.
static func status_synergy(ctx: Dictionary, def: Dictionary) -> Variant:
	var fxd: Dictionary = def.get("fx", {})
	var focus: BattleUnit = ctx.focus
	if focus == null:
		return null
	if int(fxd.get("bleed", 0)) > 0:
		return clampf(1.0 - float(focus.bleeds.size()) / float(SkillFx.BLEED_MAX_STACKS), 0.0, 1.0)
	if bool(fxd.get("req_venom", false)) or fxd.has("venom_drain"):
		var most := 0
		for h in ctx.heroes:
			most = maxi(most, int(h.venom_stacks))
		return clampf(float(most) / 4.0, 0.0, 1.0)
	return null
