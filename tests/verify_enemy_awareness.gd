extends SceneTree
## Enemy Intelligence Overhaul, Fase 3: cenários controlados das considerações nativas (EnemyAwareness).
## Prova, com as funções autoritativas do motor: dominância estrita (70% exatos NÃO contam), ameaça de ABSORB,
## ameaça de MUT (25% exatos NÃO contam; independente do ABSORB), ES vulnerável e ES íntegro (ruptura nunca
## garantida), preservação do ES (EN > 70%), economia de ACT, matriz mínima de status, e que cada mecânica é
## "não aplicável" (ausente) quando não existe, nunca um zero.

var checks := 0
var failed := false


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		print("FAIL: watchdog - the test did not finish in 240 s")
		quit(3))
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error("FAIL: " + description)
		print("FAIL: ", description)
	else:
		checks += 1


func _battle(encounter: String, hero: String) -> Control:
	SurvivalState.reset(false, hero)
	SurvivalState.patch({"seed": 5, "encounter_id": encounter,
		"gains": {"max_hp": 0, "max_en": 0, "atk": 0, "mak": 0, "defense": 0, "mef": 0, "agi": 30}})
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	if b == null or not ("suppress_scene_change" in b):
		print("FAIL: the Survival battle scene did not load (script parse error?)")
		quit(2)
		return b
	b.suppress_scene_change = true
	b.seed_override = 77
	root.add_child(b)
	for _i in 300:
		if b.hud != null and b.hud.mode == "plan":
			break
		await process_frame
	return b


func _set_heroes_sp(b: Control, sp: int) -> void:
	for h in b._party_targets():
		h.current_sp = sp


func _run() -> void:
	var b := await _battle("cerberus", "fallen")
	var foe: BattleUnit = b.hud.opponents[0]
	foe.acts_available = 2
	foe.current_en = foe.stats.max_en
	var strike := {"sp": 20}
	var plain := {}

	# --- SP CONTROL: D estrito > 0,7 (D-007); exatamente 70% não concede o bônus
	_set_heroes_sp(b, 30)
	foe.current_sp = 70  # D = 70/(70+30) = 0,70 exato
	var ctx: Dictionary = EnemyAwareness.context(b, foe)
	_check(BattleMath.dominance_ratio(70, 30) == 0.7 and not (BattleMath.dominance_ratio(70, 30) > BattleMath.THRESHOLD_RATIO), "exactly 70% is not dominance")
	_check(EnemyAwareness.sp_control(ctx, foe, &"x", strike, "strike") == null, "at exactly 70% there is no dominance to lose: not applicable")
	foe.current_sp = 80  # D = 80/110 = 0,727 > 0,7; gastar 20 -> 60/90 = 0,667 <= 0,7
	ctx = EnemyAwareness.context(b, foe)
	_check(EnemyAwareness.sp_control(ctx, foe, &"x", strike, "strike") == 0.0, "spending SP that breaks strict dominance scores 0")
	foe.current_sp = 200  # gastar 20 -> 180/210 = 0,857 continua dominando
	ctx = EnemyAwareness.context(b, foe)
	_check(EnemyAwareness.sp_control(ctx, foe, &"x", strike, "strike") == null, "spending SP that keeps dominance does not matter: not applicable")
	foe.current_sp = 69  # um evento de SP (+1) cruza o limiar: 70/100 não cruza; +2 -> 71/101 cruza
	ctx = EnemyAwareness.context(b, foe)
	var reach: Variant = EnemyAwareness.sp_control(ctx, foe, &"", plain, "attack")
	_check(reach != null and float(reach) > 0.0, "a strike that can cross the threshold in 2 SP events is worth more")
	foe.current_sp = 30
	ctx = EnemyAwareness.context(b, foe)
	_check(EnemyAwareness.sp_control(ctx, foe, &"", plain, "attack") == null, "dominance out of reach: not applicable")

	# --- ABSORB: só o Fallen absorve; gastar SP aumenta o risco; SP baixo já é absorção garantida
	_set_heroes_sp(b, 60)
	foe.current_sp = 40
	ctx = EnemyAwareness.context(b, foe)
	_check(ctx.fallen != null, "the Fallen hero is recognized")
	var ab: Variant = EnemyAwareness.absorb(ctx, foe, strike)
	_check(ab != null and float(ab) < 1.0, "spending SP while absorbable raises the risk (value %s)" % str(ab))
	_check(EnemyAwareness.absorb(ctx, foe, plain) == null, "a skill that costs no SP does not change the absorb risk")
	foe.current_sp = 20
	ctx = EnemyAwareness.context(b, foe)
	_check(EnemyAwareness.absorb(ctx, foe, strike) == null, "SP <= 20 is already a guaranteed absorption: not applicable")
	foe.current_sp = 40
	var no_fallen := EnemyAwareness.context(b, foe)
	no_fallen["fallen"] = null
	_check(EnemyAwareness.absorb(no_fallen, foe, strike) == null, "no Fallen on the hero side: ABSORB is not a threat")

	# --- MUT (DUAT): HP*4 < HP máx; 25% exatos não bastam; independente do ABSORB
	var anpu_ctx := {"anpu": true}
	foe.current_hp = foe.stats.max_hp / 4
	foe.stats.max_hp = foe.current_hp * 4  # exatamente 25%
	_check(not SurvivalDuat.mut_eligible(foe), "exactly 25% HP is not MUT-eligible")
	_check(EnemyAwareness.duat(anpu_ctx, b, foe, "heal") == null, "not eligible: DUAT awareness is not applicable")
	foe.current_hp -= 1
	var eligible := SurvivalDuat.mut_eligible(foe)
	_check(eligible, "below 25 percent HP is MUT-eligible (race %s)" % str(foe.race))
	_check(EnemyAwareness.duat(anpu_ctx, b, foe, "heal") == 1.0, "eligible with an Anpu on the hero side: healing scores 1")
	_check(EnemyAwareness.duat(anpu_ctx, b, foe, "strike") == null, "DUAT awareness only rewards recovery, never an attack")
	_check(EnemyAwareness.duat({"anpu": false}, b, foe, "heal") == null, "no Anpu: MUT is not a threat")

	# --- ES: vulnerável agora (bônus real) vs ES íntegro (ruptura nunca garantida)
	var sctx := {"vuln": true, "es_hero": false}
	_check(EnemyAwareness.es_breaker(sctx, &"x", {"power": 15}, "strike") == 1.0, "a vulnerable hero is the moment to strike")
	sctx = {"vuln": false, "es_hero": true}
	var brk: Variant = EnemyAwareness.es_breaker(sctx, &"x", {"power": 30}, "strike")
	_check(brk != null and float(brk) < 1.0, "an intact shield is never treated as a guaranteed break (value %s)" % str(brk))
	_check(float(EnemyAwareness.es_breaker(sctx, &"x", {"power": 30}, "strike")) > float(EnemyAwareness.es_breaker(sctx, &"x", {"power": 5}, "strike")), "stronger blows break the shield better")
	sctx = {"vuln": false, "es_hero": false}
	_check(EnemyAwareness.es_breaker(sctx, &"x", {"power": 30}, "strike") == null, "no shield and no vulnerability: not applicable")
	_check(EnemyAwareness.es_breaker({"vuln": true, "es_hero": false}, &"x", {}, "heal") == null, "a non-damaging action does not break shields")

	# --- ES do próprio inimigo: quebrado só volta com EN > 70%
	foe.enable_es()
	foe.stats.max_hp = 100
	foe.current_hp = 100
	foe.es_broken = true
	foe.current_en = foe.effective_max_en()
	var cost_def := {"en": maxi(1, foe.effective_max_en() / 2)}
	_check(EnemyAwareness.es_preservation(foe, cost_def) == 0.0, "a broken shield: spending EN below 70% scores 0")
	_check(EnemyAwareness.es_preservation(foe, {"en": 1}) == 1.0, "a broken shield: a cheap skill keeps EN above 70%")
	foe.es_broken = false
	_check(EnemyAwareness.es_preservation(foe, cost_def) == null, "an intact shield: not applicable")

	# --- ACT: benefício por ato, relativo ao melhor
	var cheap := {"power": 15, "acts": 1}
	var dear := {"power": 15, "acts": 2}
	var best := EnemyAwareness.best_power_per_act([&"", &"lunge", &"heat_wave"])
	_check(best > 0.0, "with 2+ damaging candidates there is something to compare")
	_check(EnemyAwareness.best_power_per_act([&"lunge"]) == 0.0, "a single damaging candidate: nothing to compare")
	var a1 := float(EnemyAwareness.act_economy(&"x", cheap, "strike", 0.5))
	var a2 := float(EnemyAwareness.act_economy(&"x", dear, "strike", 0.5))
	_check(a1 > a2, "the same power for fewer ACT is better")
	_check(EnemyAwareness.act_economy(&"x", cheap, "heal", 0.5) == null, "ACT economy compares damage only")
	_check(EnemyAwareness.act_economy(&"seshen", {"power": 0, "acts": 1}, "strike", 0.5) == null, "a power-0 effect skill (SESHEN) is not a damage candidate")

	# --- status: matriz mínima baseada no motor
	var hero: BattleUnit = b._party_targets()[0]
	var stx := EnemyAwareness.context(b, foe)
	var bleed_def := {"fx": {"bleed": 1}}
	hero.bleeds.clear()
	var focus: BattleUnit = stx.focus
	focus.bleeds.clear()
	_check(float(EnemyAwareness.status_synergy(stx, bleed_def)) == 1.0, "no bleed stacks: applying BLEED is fully useful")
	for _i in SkillFx.BLEED_MAX_STACKS:
		focus.bleeds.append(2)
	_check(float(EnemyAwareness.status_synergy(stx, bleed_def)) == 0.0, "4 bleed stacks (cap): another BLEED only refreshes")
	focus.bleeds.clear()
	var venom_def := {"fx": {"req_venom": true}}
	for h in stx.heroes:
		h.venom_stacks = 0
	_check(float(EnemyAwareness.status_synergy(stx, venom_def)) == 0.0, "no VENOM on the heroes: a venom-fed skill has nothing to eat")
	hero.venom_stacks = 2
	_check(float(EnemyAwareness.status_synergy(stx, venom_def)) == 0.5, "2 VENOM stacks: half value")
	hero.venom_stacks = 0
	_check(EnemyAwareness.status_synergy(stx, {"fx": {"taunt": true}}) == null, "a skill with no modelled synergy is not applicable (no guessing by name)")

	# --- integração: o mesmo inimigo ferido cura mais com um Anpu à vista (MUT) do que contra o Fallen
	EnemyUtility.enabled = true
	var seen := {}
	for hero_id in ["fallen", "anpu"]:
		b.queue_free()
		await process_frame
		b = await _battle("pixie", hero_id)
		var px: BattleUnit = b.hud.opponents[0]
		px.acts_available = 2
		px.current_en = px.stats.max_en
		px.current_hp = maxi(1, px.stats.max_hp / 5)
		b._ai_unit = px
		var legal: Array = []
		if EnemyActionValidator.attack_allowed(px):
			legal.append(&"")
		for s in px.skills:
			if EnemyActionValidator.eligible(b, px, s, 2):
				legal.append(s)
		var cands := EnemyUtility.evaluate(b, px, legal)
		var heal_u := -1.0
		var has_duat := false
		for c in cands:
			if c.kind == "heal" and c.status == "ok":
				heal_u = float(c.u)
				has_duat = c.cons.has("duat")
		seen[hero_id] = {"u": heal_u, "duat": has_duat, "eligible": SurvivalDuat.mut_eligible(px)}
	EnemyUtility.enabled = false
	print("demo heal vs fallen/anpu: ", seen)
	if seen.fallen.u >= 0.0 and seen.anpu.u >= 0.0 and seen.anpu.eligible:
		_check(not seen.fallen.duat and seen.anpu.duat, "only an Anpu on the hero side makes the wounded foe weigh MUT")
		_check(seen.anpu.u >= seen.fallen.u, "the MUT threat never makes healing less attractive")

	print("ENEMY AWARENESS CHECKS PASSED: ", checks, " FAILED: ", 1 if failed else 0)
	quit(1 if failed else 0)
