extends "res://scripts/battle/playable_controller.gd"
## Batalha do modo Survival: 1 a 3 demônios SMT da lista de 35, itens compráveis
## (BEAD para HP / CHAKRA para EN) e sistema de 3 continues sem perder metade dos status.
## Nunca lê nem escreve no ProgressStore do jogo principal.

signal item_chosen
signal continue_answered
signal absorb_chosen

const NECROPOLE_MAP := preload("res://scripts/survival/necropole_map.gd")
const NECROPOLE_VISUAL := preload("res://scripts/survival/necropole_visual.gd")
const SANCTUARY_ARENA := preload("res://scripts/survival/sanctuary_of_the_other/arena_stage.gd")
const DUNGEON_PROTO := preload("res://prototypes/dungeon-crawler/dungeon_proto.gd")
const GILDED_RULES := preload("res://scripts/survival/the_gilded_maw/rules.gd")
const STAGE_PSY := preload("res://scripts/battle/stage_psychedelic.gd")
const CASTING_STONE_FX := preload("res://scripts/battle/casting_stone_fx.gd")

var demon_def: Dictionary = {}
## Demônios desta luta (o tocado no mapa + reforços por tier).
var encounter_ids: Array[String] = []
## RNG semeado pela run: mesmas escolhas de absorção para a mesma semente.
var run_rng := RandomNumberGenerator.new()

## Painel largo das 3 recompensas de absorção (a barra de comando é só 132 px).
var absorb_options: Array[Dictionary] = []
var absorb_index := 0
var _absorb_layer: CanvasLayer
var _absorb_panel: Control
var item_ids: Array[String] = []
var _item_choice := -1
## D-255: apresentação do arremesso (A/B/C) e variante em uso. A estética final é do criador.
var casting_stone_fx: Control
## D-255: opção C aprovada pelo criador em 2026-12-05. A/B continuam disponíveis para testes.
var casting_stone_variant := "C"

var continue_prompt_open := false
var _continue_yes := false
var _continue_layer: CanvasLayer
var _continue_panel: Control
var _survival_gameover := false
var _result_recorded := false
var suppress_scene_change := false
var left_to_title := false
## D-111: aliados do grupo nesta luta (os caídos ficam fora) e o uid de cada um na run.
var _members: Array[BattleUnit] = []
var _member_uid: Dictionary = {}
## D-205: atributos que cada Fallen aliado absorveu nesta luta (unit.id -> {atributo: pontos}).
var _ally_absorbed: Dictionary = {}
## D-111 / D-224: aliados em AUTO (unit.id -> true) e seu perfil tático (unit.id -> profile).
var _auto: Dictionary = {}
var _profiles: Dictionary = {}
## D-111: ficha de cada inimigo ao começar a luta (a oferta ao vencer entra "igual ao inimigo").
var _foe_base: Dictionary = {}
## D-111: luta-teste de um encontro do mapa (sem absorção e sem morte de verdade).
var duel := false
var duel_won := false
## D-111: aliado em AUTO agindo agora (alvos escolhidos pela IA, nunca pelo jogador).
var _auto_actor: BattleUnit = null
## D-069: intenção da primeira ação de cada inimigo na rodada (id -> dados).
var intents: Dictionary = {}
var _intent_round := -1
var _ai_unit: BattleUnit = null
var _forced_target: BattleUnit = null
## D-225: último inimigo atacado/focado pelo personagem principal nesta luta.
var _leader_target: BattleUnit = null
## Saque da vitória (relíquia de elite) para o log/testes.
var loot_relic := ""
## PP de cada aliado que reza, salvo na run antes do bônus da ARK SHARD (uid -> PP).
var _saved_pp: Dictionary = {}
## Fase 1/2: instância do encontro no mapa (para cleared_instances e stun pós-FLEE),
## fuga tática (FLEE).
var encounter_instance := ""
## D-143: lutas especiais (tesouro, mímico, sala de desafio).
var treasure_fight := false
var mimic_fight := false
var challenge_fight := false
## D-143 (3.3): a vitória desta onda abre a próxima direto (sem voltar ao mapa).
var next_wave := false
var fled_battle := false
var _sanctuary_twins := false
## Boca Dourada: papel de cada inimigo, Macca roubada ainda recuperável e turnos dos ladrões.
var _gilded_roles: Dictionary = {}
var _gilded_stolen: Dictionary = {}
var _gilded_theft_key := ""
var _gilded_turns: Dictionary = {}


func _init() -> void:
	persist_progress = false
	apply_saved_gains = false
	# Os status do elenco Survival são bem menores que os da campanha: um ataque
	# básico de potência 100 daria 100+ de dano e mataria um demônio ou herói
	# num golpe. Aqui a escala é a mesma das habilidades placeholder (4..11).
	basic_power = 10


func _build_ui() -> void:
	SkillBook.set_stone_cast(false)
	super._build_ui()
	var run := SurvivalState.data()
	var guardian := SurvivalStrata.warden_of(2)
	var encounter := String(run.get("encounter_instance", ""))
	if encounter.is_empty():
		encounter = String(run.get("encounter_id", ""))
	_sanctuary_twins = SurvivalState.stratum() == 2 and SurvivalState.uses_authored_second() \
			and encounter == guardian and String(run.get("duel", {}).get("candidate", "")) != guardian
	if SurvivalState.stratum() == 1:
		_install_necropole_stage()
	elif SurvivalState.stratum() == 2 and SurvivalState.uses_authored_second():
		var arena := SANCTUARY_ARENA.new()
		arena.name = "SanctuaryArena"
		stage.add_child(arena)
		if not arena.install(stage, SurvivalState.data()):
			arena.queue_free()
	STAGE_PSY.install(stage)   # PROTÓTIPO: só age com o meta exodus_stage_psy
	# D-255: camada do arremesso da pedra, acima do HUD e antes do VFX original.
	casting_stone_fx = CASTING_STONE_FX.new()
	casting_stone_fx.name = "CastingStoneFX"
	casting_stone_fx.battle = self
	casting_stone_fx.hud = hud
	casting_stone_fx.size = hud.SCREEN
	casting_stone_fx.z_index = 60
	add_child(casting_stone_fx)


## D-114 / criador 2026-11-27: palco 3D real da Necrópole Saturnina no fundo da batalha do Estrato 1.
func _install_necropole_stage() -> void:
	if stage == null or stage.size.x <= 0.0:
		return
	var sub := SubViewport.new()
	sub.name = "NecropoleViewport"
	sub.size = Vector2i(stage.size * (DUNGEON_PROTO.SCREEN.x / stage.size.x))
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.add_child(sub)
	var world := Node3D.new()
	sub.add_child(world)
	var pivot := Node3D.new()
	var view := NECROPOLE_MAP.sepulchre() + Vector2i(0, 2)
	pivot.position = Vector3(view.x, 0.0, view.y)
	world.add_child(pivot)
	var camera := Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = rad_to_deg(2.0 * atan(sub.size.y * 0.5 / DUNGEON_PROTO.PX_PER_TILE))
	camera.position = Vector3(0.0, DUNGEON_PROTO.EYE_HEIGHT, 0.5)
	camera.near = 0.01
	camera.far = DUNGEON_PROTO.FAR_TILES
	pivot.add_child(camera)
	camera.current = true
	var visual := NECROPOLE_VISUAL.new()
	world.add_child(visual)
	visual.install(pivot, camera)
	stage.material = null
	var image := TextureRect.new()
	image.name = "NecropoleView"
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = sub.get_texture()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.size = stage.size
	stage.add_child(image)
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	stage.add_child(copy)
	var style := ShaderMaterial.new()
	style.shader = DUNGEON_PROTO.MIXED_FILTER
	style.set_shader_parameter("mixed_palette", DUNGEON_PROTO.MIXED_PALETTE)
	style.set_shader_parameter("frame_height", sub.size.y)
	var filter := ColorRect.new()
	filter.name = "NecropoleFilter"
	filter.size = stage.size
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.material = style
	stage.add_child(filter)


func _exit_tree() -> void:
	BattleUnit.enemy_hp_floor = 0
	SkillBook.clear_survival_upgrades()
	# Without this the window kept the battle layout scale (544 x 416) after the fight and the
	# world showed zoomed, cropped and pixelated.
	super._exit_tree()


func _create_units() -> void:
	var s := SurvivalState.data()
	SkillBook.set_survival_upgrades(SurvivalState.skill_upgrades())
	var gains: Dictionary = s.get("gains", {})
	_progress_gains = gains.duplicate(true)
	var run_seed := int(s.get("seed", 1))
	var omen_level := int(s.get("omen", 0))
	_gilded_roles.clear()
	_gilded_stolen.clear()
	_gilded_turns.clear()
	var gilded_active := GILDED_RULES.active(int(s.get("stratum", 1)), SurvivalState.uses_authored_second())

	# Base + absorções + relíquias + pactos (D-073), os mesmos números do mapa.
	# D-205: "_fallen" é o principal da run (o Fallen ou o Anpu).
	_fallen = BattleUnit.new(&"fallen", SurvivalState.hero_name(), SurvivalState.fallen_stats(), true, true)
	_fallen.current_hp = clampi(int(s.get("fallen_hp", _fallen.stats.max_hp)), 1, _fallen.stats.max_hp)
	_fallen.current_en = clampi(int(s.get("fallen_en", _fallen.stats.max_en)), 0, _fallen.stats.max_en)
	var saved_skills: Array[StringName] = []
	for sk in s.get("skills", []):
		saved_skills.append(StringName(str(sk)))
	_fallen.skills = saved_skills
	_ally_absorbed.clear()
	if SurvivalState.anpu_run():
		# D-205: só DUAT (sem ABSORB); com ES e as almas guardadas.
		_fallen.can_absorb = false
		_fallen.set_meta("ally_kind", "anubis")
		_fallen.sprite_path = SurvivalAllies.ANUBIS_PICTURE
		_fallen.set_meta("souls", (s.get("hero_souls", []) as Array).duplicate(true))
		_fallen.restore_sp()
		_fallen.es_begin_battle()
		_fallen.damaged.connect(_on_anpu_damaged.bind(_fallen))
	_absorb_counts = (s.get("absorbs", {}) as Dictionary).duplicate(true)

	# D-111: o grupo é o Fallen + até 2 aliados de pé (o caído espera o HEAL do santuário).
	_members.clear()
	_member_uid.clear()
	_auto.clear()
	_profiles.clear()
	_saved_pp.clear()
	_foe_base.clear()
	_leader_target = null
	var slot := 0
	for m in SurvivalState.party():
		if bool(m.get("down", false)):
			continue
		var u := _unit_from_member(m, slot, s)
		_members.append(u)
		_member_uid[u.id] = String(m.uid)
		var prof := AllyAI.profile_of(m)
		if AllyAI.is_auto(prof):
			_auto[u.id] = true
			_profiles[u.id] = prof
		slot += 1
	_ally = _members[0] if not _members.is_empty() else null
	var duel_state: Dictionary = s.get("duel", {})
	# Só é luta-teste quando o encontro é o candidato dela (um duel velho no save não vaza).
	duel = not duel_state.is_empty() and String(duel_state.get("candidate", "")) == String(s.get("encounter_id", ""))

	var enc_id := String(s.get("encounter_id", "pixie"))
	encounter_instance = String(s.get("encounter_instance", ""))
	if encounter_instance.is_empty():
		encounter_instance = enc_id
	fled_battle = false
	# Uma run tem uma semente, mas cada encontro deve sortear uma oferta diferente:
	# deriva por id do encontro, derrotados e continues já gastos.
	var defeated: Array = s.get("defeated", [])
	var continues_used: int = SurvivalData.MAX_CONTINUES - int(s.get("continues", SurvivalData.MAX_CONTINUES))
	var derived: int = run_seed + absi(encounter_instance.hash()) + defeated.size() * 7919 + continues_used * 104729
	run_rng.seed = absi(derived) % 2147483647
	if duel:
		# D-111: a luta-teste é só contra o candidato do encontro.
		encounter_ids.assign([String(duel_state.get("candidate", ""))])
	elif _sanctuary_twins:
		encounter_ids.assign(["zaphkiel", "tzaphkiel"])
	else:
		encounter_ids.assign(SurvivalData.encounter_for(encounter_instance, defeated, run_seed))
		if SurvivalState.stratum() == 1 and SurvivalStrata.is_warden(encounter_instance) and not encounter_ids.is_empty():
			encounter_ids[0] = SurvivalData.NECROPOLE_WARDEN_ID
	if encounter_ids.is_empty():
		encounter_ids.assign([String(SurvivalData.DEMONS[0].id)])
	# D-189: tocar quem está no meio da briga abre a luta com os dois: o inimigo e o ghoul.
	var ghoul_instance := String(s.get("encounter_ghoul", ""))
	if not duel and not _sanctuary_twins and not ghoul_instance.is_empty():
		encounter_ids.assign([encounter_ids[0], SurvivalData.species_of(ghoul_instance)])
	# D-143 (7 / 3.5): o demônio tesouro e o mímico lutam sozinhos.
	treasure_fight = not duel and SurvivalFortune.is_treasure(run_seed, encounter_instance)
	mimic_fight = not duel and SurvivalFortune.tag_of(encounter_instance) == SurvivalFortune.MIMIC_TAG
	if treasure_fight or mimic_fight:
		encounter_ids.assign([SurvivalData.species_of(encounter_instance)])
	challenge_fight = not duel and not (s.get("challenge", {}) as Dictionary).is_empty()
	_gilded_theft_key = ""
	var theft_accounts := {}
	if gilded_active and not duel:
		_gilded_theft_key = SurvivalState.gilded_theft_key(encounter_instance,
				String(s.get("challenge", {}).get("id", "")), String(s.get("encounter_trap", "")))
		var theft := SurvivalState.gilded_theft_at(_gilded_theft_key)
		if not theft.is_empty():
			encounter_ids.assign(theft.formation)
			theft_accounts = theft.accounts
	var moon := SurvivalFortune.moon_now(s)
	demon_def = SurvivalData.demon_by_id(encounter_ids[0])

	# D-070/D-066: elite ou guardião na luta liga a SLING OF DAVID de quem a usa.
	var big_fight := false
	for idx in encounter_ids.size():
		var check_id := encounter_instance if idx == 0 else encounter_ids[idx]
		if not duel and (SurvivalStrata.is_warden(check_id) or SurvivalData.is_elite(run_seed, check_id, omen_level)):
			big_fight = true
	if big_fight:
		for pair in _relic_pairs():
			if SurvivalRelics.has_perk(pair[1], "giant_slayer"):
				var u: BattleUnit = pair[0]
				u.stats.atk += 4
				u.stats.mak += 4
				u.restore_sp()
	# AARON'S ROD: quem a usa abre a luta com +1 estágio de ATK (dura a rodada 1).
	for pair in _relic_pairs():
		if SurvivalRelics.has_perk(pair[1], "opening_stage"):
			(pair[0] as BattleUnit).atk_stages.append({"round": 1, "owner": (pair[0] as BattleUnit).id})

	state.add_unit(_fallen)
	for u in _members:
		state.add_unit(u)

	# 1 a 3 inimigos por luta, conforme o tier do encontrado e D-129 (Floater Eyes).
	var floater_total := 0
	for eid in encounter_ids:
		if SurvivalData.is_floater_eye_id(eid):
			floater_total += 1
	var floater_idx := 0
	var cur_stratum := SurvivalState.stratum()
	var paths: Array[String] = []
	var human_classes_used: Array[String] = []
	for i in encounter_ids.size():
		var def := SurvivalData.demon_by_id(encounter_ids[i])
		if def.is_empty():
			continue
		var is_eye := bool(def.get("floater_eye", false))
		var is_ghoul := bool(def.get("ghoul", false))
		var is_animal := bool(def.get("animal", false))
		var animal := {}
		var ds: Dictionary = def.stats
		var enemy_stats := UnitStats.new()
		enemy_stats.max_hp = int(ds.max_hp)
		enemy_stats.max_en = int(ds.max_en)
		enemy_stats.atk = int(ds.atk)
		enemy_stats.mak = int(ds.mak)
		enemy_stats.defense = int(ds.defense)
		enemy_stats.mef = int(ds.mef)
		enemy_stats.agi = int(ds.agi)
		var power := {"skills": [], "tag": ""}
		var label := String(def.name)
		if duel and i == 0 and not String(duel_state.get("label", "")).is_empty():
			label = String(duel_state.label)
		if is_eye:
			# D-129: Floater Eyes ficam fracos e fáceis de derrotar em todo estrato (HP 8..12, EN 24..40).
			if cur_stratum > 1:
				enemy_stats.max_hp += cur_stratum - 1
				enemy_stats.max_en += (cur_stratum - 1) * 4
			if floater_total > 1:
				label = "FLOATER EYE %s" % char(65 + floater_idx)
			floater_idx += 1
		elif is_ghoul:
			enemy_stats = SurvivalData.ghoul_battle_stats(_fallen.stats.sp_value(), omen_level)
		elif is_animal:
			# D-230: Animal elite: SP 130..180 + 15 por estrato e arquétipo sorteado; não segue o herói.
			var hero_ref := SurvivalData.foe_reference_sp(_fallen.stats.sp_value(), SurvivalStrata.par_sp(maxi(1, cur_stratum)))
			animal = SurvivalData.animal_profile(String(def.id), run_seed, encounter_instance, cur_stratum, hero_ref)
			for key in animal.stats:
				enemy_stats.set(key, int(animal.stats[key]))
			power = SurvivalData.empower(enemy_stats, encounter_instance, run_seed, omen_level)
			label = SurvivalData.battle_label(encounter_instance, run_seed, omen_level)
		else:
			# D-101: os inimigos acompanham o SP atual do Fallen (com o herói no esperado, nada muda).
			var stats_stratum := cur_stratum if _sanctuary_twins else SurvivalStrata.stratum_of(String(def.id))
			# D-208: na run do Anpu, só o que ele cresceu desde o início.
			var par := SurvivalStrata.par_sp(maxi(1, stats_stratum))
			SurvivalData.follow_hero(enemy_stats, SurvivalData.foe_reference_sp(_fallen.stats.sp_value(), par), par)
			if SurvivalState.anpu_run() and stats_stratum == 1 and not _sanctuary_twins:
				SurvivalData.anpu_stratum1_floor(enemy_stats, run_seed, encounter_instance, i)  # SP 90..100 no 1º estrato do Anpu
			# D-111: na luta-teste o candidato vem "como na luta" (sem elite, guardião nem OMEN).
			if not duel:
				var power_id := encounter_instance if (i == 0 and not SurvivalData.is_human_id(String(def.id))) else String(def.id)
				if _sanctuary_twins:
					power_id = encounter_instance
				power = SurvivalData.empower(enemy_stats, power_id, run_seed, omen_level)
				if not _sanctuary_twins:
					label = SurvivalData.battle_label(power_id, run_seed, omen_level)
		var is_treasure := i == 0 and treasure_fight
		if is_treasure:
			# D-143 (7.2): pouco HP, muita AGI e DEF.
			SurvivalFortune.treasure_stats(enemy_stats)
			label = "TREASURE " + String(def.name)
		if i == 0 and mimic_fight:
			label = "MIMIC"
		var disguised := i == 0 and mimic_fight
		# D-143 (5.3 / 5.4): lua cheia +10% ATK/MAK nos inimigos, lua nova -10%.
		var moon_mult := SurvivalFortune.foe_stat_mult(moon)
		if moon_mult != 1.0:
			enemy_stats.atk = maxi(1, int(round(float(enemy_stats.atk) * moon_mult)))
			enemy_stats.mak = maxi(1, int(round(float(enemy_stats.mak) * moon_mult)))
		# D-208 (refinamento criador 2026-12-01): elite/mímico entra com o SP base dos 7 atributos
		# do principal (sem somar max_es()), evitando inflar ATK/MAK/AGI na run do Anpu.
		var is_elite_foe := not _sanctuary_twins and not is_treasure and String(power.tag).begins_with("ELITE")
		if is_elite_foe:
			SurvivalData.match_sp(enemy_stats, _fallen.stats.sp_value() - _fallen.stats.max_es())
		var gilded_role := &""
		if gilded_active and not duel and not is_eye and not is_ghoul and not is_treasure \
				and not disguised and not _sanctuary_twins and not SurvivalStrata.is_warden(String(def.id)):
			gilded_role = GILDED_RULES.role(run_seed, encounter_instance, i)
			if gilded_role == &"hoarder":
				GILDED_RULES.apply_greed(enemy_stats, int(s.get("macca", 0)))
				label = "HOARDER " + label
			elif gilded_role == &"thief":
				label = "THIEF " + label
		# Criador 2026-12-03: os humanos genéricos (HUMAN A/B/C) não se distinguem por letra: cada um
		# ganha um nome de classe sorteado a partir do arquétipo de IA que usa (BRUTE, CASTER, ...).
		var human_class := ""
		if String(def.get("name", "")).begins_with("HUMAN ") and not _sanctuary_twins:
			human_class = SurvivalData.human_class_pick(run_seed, String(encounter_ids[i]), i, human_classes_used)
			human_classes_used.append(human_class)
			label = String(SurvivalStrata.TEMPERAMENT_LABELS[human_class])
		var enemy := BattleUnit.new(StringName("foe_%d" % i), label, enemy_stats, false)
		if is_elite_foe:
			enemy.set_meta("elite", true)  # Fase 7: classificação de objetivos multirrodada
		enemy.kind = StringName(String(def.id))
		if not human_class.is_empty():
			enemy.set_meta("human_temperament", human_class)
		if gilded_role != &"":
			_gilded_roles[enemy.id] = gilded_role
			enemy.set_meta("gilded_role", gilded_role)
		if disguised:
			enemy.set_meta("mimic", true)  # mímico (elegível ao MUT; alma RARE em D-218)
		enemy.sprite_path = SurvivalData.MIMIC_PICTURE if (i == 0 and mimic_fight) else String(def.picture)
		var enemy_skills: Array[StringName] = SurvivalData.roll_enemy_skills(def, run_seed, encounter_instance, i)
		if is_animal:
			enemy_skills.assign(animal.skills)
		for sk in power.skills:
			if not enemy_skills.has(sk):
				enemy_skills.append(sk)
		enemy.skills = enemy_skills
		_foe_base[enemy.id] = SurvivalAllies.stats_dict(enemy_stats)
		if bool(def.get("human", false)):
			# D-107: humans cannot be absorbed; praying humans use PP (no EN), while EN-class humans use EN.
			enemy.race = &"human"
			if not bool(def.get("uses_en", false)):
				enemy.start_praying(0)
		elif is_eye:
			enemy.race = &"floater_eye"
		elif is_ghoul:
			enemy.race = &"ghoul"
			enemy.damaged.connect(_on_ghoul_damaged.bind(enemy))
		elif is_treasure:
			enemy.race = &"treasure"
		elif _sanctuary_twins or bool(def.get("angel", false)):
			enemy.race = PrayerBook.ANGEL
			# Criador 2026-12-03: os gêmeos (e todo anjo) nunca conjuravam: a EN de ~16 esvaziava na 1ª magia e inimigo
			# não regenera EN. Reserva de batalha = custo somado das magias que possuem (não altera atributos nem SP).
			var spell_en := 0
			for sk in enemy.skills:
				spell_en += PrayerBook.en_cost(sk) if PrayerBook.is_prayer(sk) else int(SkillBook.def(sk).get("en", 0))
			var gap := spell_en - enemy.stats.max_en
			if gap > 0:
				enemy.battle_max_en_delta += gap
				enemy.es_excluded_en += gap  # a reserva não infla o ES
				enemy.current_en += gap
		# D-131: Guardiões contam como chefe (teto do Drain Claw / Vital Claws).
		enemy.boss_class = SurvivalStrata.is_warden(String(def.id)) or bool(def.get("angel", false))
		# D-193: Guardiões e anjos têm ES (somado à ficha: o SP sobe).
		if enemy.is_boss_class():
			enemy.enable_es()
		if theft_accounts.has(str(i)):
			var held := int(theft_accounts[str(i)])
			if held == 0:
				enemy.fled = true
				enemy.current_hp = 0
			else:
				_gilded_stolen[enemy.id] = held
		state.add_unit(enemy)
		paths.append(enemy.sprite_path)

	# O HUD exige Array[String] tipado, não um Array comum.
	hud.set_opponent_sprites(paths)
	# Fase 2: vantagem de encontro vinda do posicionamento no corredor.
	# D-143 (2.5 DREAD): no estrato amaldiçoado os inimigos agem primeiro na rodada 1.
	if not duel and SurvivalFortune.current_rule(s) == "dread":
		state.foes_first_round = 1
	# D-194: armadilha de posto — nesta luta os inimigos agem primeiro (gasta-se aqui).
	if not duel and bool(s.get("foes_first_next", false)):
		state.foes_first_round = 1
		_post_curse = true
		SurvivalState.patch({"foes_first_next": false})
	# D-241 Tyet Knot: STURDY no grupo durante a primeira rodada, sem ACT de combate.
	# `tyet_battle` é desarmado na hora, então recarregar o save não reaplica o efeito.
	if bool(s.get("tyet_battle", false)):
		var sturdy_units := 0
		for u: BattleUnit in state.units:
			if u.is_player and u.is_alive():
				u.apply_sturdy(0, 2)
				sturdy_units += 1
		SurvivalState.patch({"tyet_battle": false})
		if sturdy_units > 0:
			_append_log("TYET KNOT: the party opens the battle with STURDY (round 1).")
			_event("TYET KNOT  STURDY")


func _refresh_all() -> void:
	# D-111: o Fallen pode lutar sozinho (2 unidades: ele e 1 inimigo).
	if hud == null or state.units.size() < 2:
		return
	if state.round_number != _indicator_round:
		_indicator_round = state.round_number
		queued_acts_by_foe.clear()
	hud.players.assign(heroes())
	var foes: Array[BattleUnit] = []
	for u in state.units:
		if not u.is_player:
			foes.append(u)
	hud.opponents.assign(foes)
	hud.souls.assign(state.units.filter(func(u: BattleUnit) -> bool: return u.is_soul))
	hud.actor = maxi(0, hud.players.find(active_actor))
	hud.queue_redraw()
	if state.round_number != _intent_round and state.round_number > 0:
		_intent_round = state.round_number
		roll_intents()
		# D-143 (7.2): o tesouro foge no fim da 3ª rodada.
		if treasure_fight and state.round_number > SurvivalFortune.TREASURE_FLEE_ROUND:
			for u in state.units:
				if not u.is_player and u.race == &"treasure" and u.is_alive():
					_append_log("The treasure demon escapes!")
					_execute_flee(u)
		if state.round_number == 1 and state.foes_first_round == 1 and not duel:
			_append_log("%s: the foes move first this round." % ("TOMB CURSE" if _post_curse else "DREAD"))
		# D-143: o nome na tela vira "FOE"; o aviso diz o que é a luta especial.
		if state.round_number == 1 and treasure_fight:
			_append_log("A TREASURE DEMON! It flees after round %d." % SurvivalFortune.TREASURE_FLEE_ROUND)
			_event("TREASURE DEMON!")
		elif state.round_number == 1 and mimic_fight:
			_append_log("A MIMIC! Beat it to claim a golden chest's loot.")
			_event("MIMIC!")
		elif state.round_number == 1 and challenge_fight:
			var ch: Dictionary = SurvivalState.data().get("challenge", {})
			_append_log("CHALLENGE: wave %d of %d. No escape." % [int(ch.get("wave", 0)) + 1, (ch.get("waves", []) as Array).size()])
			_event("CHALLENGE %d/%d" % [int(ch.get("wave", 0)) + 1, (ch.get("waves", []) as Array).size()])


# ------------------------------------------------- D-069: temperaments & intents

## Peso de cada escolha conforme o temperamento (&"" = ATTACK).
func choice_weight(unit: BattleUnit, skill: StringName) -> float:
	var t := temperament_of(unit)
	var kind := "attack" if skill == &"" else String(SkillBook.def(skill).get("kind", "strike"))
	if skill != &"" and bool(SkillBook.def(skill).get("magic", false)):
		kind = "magic"  # D-124: a single-target magic strike (UMBRAL GAZE, IGNOMA) weighs as magic
	var hurt := float(unit.current_hp) / float(maxi(1, unit.stats.max_hp))
	if kind == "prayer" or PrayerBook.is_prayer(skill):
		return _prayer_weight(unit, skill)
	if kind == "heal":
		if hurt >= 0.6:
			return 0.0
		return 6.0 if t == "support" else 2.0
	if kind == "buff" and not unit.atk_stages.is_empty() and t != "trickster":
		return 0.0
	if t == "trickster":
		return 1.0
	var table := {
		"brute": {"attack": 2.0, "strike": 4.0, "magic": 1.0, "buff": 1.5},
		"caster": {"attack": 1.0, "strike": 1.0, "magic": 5.0, "buff": 0.5},
		"support": {"attack": 2.0, "strike": 1.0, "magic": 2.0, "buff": 3.0},
		"hunter": {"attack": 2.0, "strike": 4.0, "magic": 1.0, "buff": 1.0},
	}
	return float((table.get(t, {}) as Dictionary).get(kind, 1.0))


## D-107: how a human weighs its prayers (PRAY while it has little PP, NECHAMAH only when an
## ally is hurt, SANVERIM only while some hero can still be blinded).
func _prayer_weight(unit: BattleUnit, skill: StringName) -> float:
	var hurt := float(unit.current_hp) / float(maxi(1, unit.stats.max_hp))
	match skill:
		&"refuah":  # curar quem está inteiro não é jogada: só com algum aliado ferido
			for ally in _allies_of(unit):
				if ally.is_alive() and float(ally.current_hp) < 0.8 * float(ally.stats.max_hp):
					return 4.0
			return 0.0
		&"lior": return 3.0 if hurt < 0.7 else 0.0
		&"seraf": return 2.0 if hurt < 0.7 else 1.0
		&"pray": return 3.0 if unit.current_pp < 3 else 1.0
		&"nechamah":
			for ally in _allies_of(unit):
				if float(ally.current_hp) < 0.8 * float(ally.stats.max_hp) and ally.mends.size() < 2:
					return 4.0
			return 0.0
		&"sanverim":
			for hero in state.units:
				if hero.is_player and hero.is_alive() and not hero.has_status(&"blind"):
					return 2.0
			return 0.0
		&"cherav": return 4.0
	if skill in ATTACK_PRAYERS:
		return 3.0  # a prece que machuca pesa mais que as de apoio
	return 1.0


# ------------------------------------------------- D-189: o ghoul é um terceiro lado

## D-194: esta luta carrega a armadilha de um posto.
var _post_curse := false

## Quem deu o último golpe direto no ghoul (queimadura não tem autor).
var _ghoul_hitter: BattleUnit = null
var _dot_tick := false
## Ghouls cuja morte já curou alguém.
var _ghoul_paid := {}


static func is_ghoul(unit: BattleUnit) -> bool:
	return unit != null and unit.race == &"ghoul"


func _living_ghoul() -> BattleUnit:
	for u in state.units:
		if is_ghoul(u) and u.is_alive():
			return u
	return null


func _on_ghoul_damaged(_applied: int, ghoul: BattleUnit) -> void:
	if not _dot_tick and action_attacker != null and action_attacker != ghoul:
		_ghoul_hitter = action_attacker
	if not ghoul.is_alive():
		_reward_ghoul_kill(ghoul, _ghoul_hitter)


## D-189: "a morte do ghoul só cura o usuário que o derrotou": 25% do HP e do EN máximos.
func _reward_ghoul_kill(ghoul: BattleUnit, killer: BattleUnit) -> void:
	if _ghoul_paid.has(ghoul) or killer == null or not killer.is_alive():
		return
	_ghoul_paid[ghoul] = true
	var healed := killer.heal(int(ceil(float(killer.stats.max_hp) * SurvivalData.GHOUL_HEAL)))
	var room := maxi(0, killer.effective_max_en() - killer.current_en)
	var restored := mini(room, int(ceil(float(killer.effective_max_en()) * SurvivalData.GHOUL_HEAL)))
	killer.current_en += restored
	_tell_ghoul_reward.call_deferred(killer, healed, restored)


func _tell_ghoul_reward(killer: BattleUnit, healed: int, restored: int) -> void:
	if not is_inside_tree() or hud == null:
		return
	_append_log("%s devours the ghoul's strength: +%d HP, +%d EN." % [killer.display_name, healed, restored])
	_event("%s  +%d HP  +%d EN" % [short_name(killer), healed, restored])
	fx.play("HEAL", killer, healed)
	_refresh_all()


## O ghoul não é aliado de ninguém e ninguém é aliado dele.
func _allies_of(unit: BattleUnit) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u in super._allies_of(unit):
		if u == unit or (not is_ghoul(u) and not is_ghoul(unit)):
			out.append(u)
	return out


## Golpes em área dos inimigos também pegam o ghoul.
func _skill_victims(attacker: BattleUnit) -> Array:
	var out: Array = super._skill_victims(attacker).duplicate()
	var ghoul := _living_ghoul()
	if not attacker.is_player and ghoul != null and ghoul != attacker:
		out.append(ghoul)
	return out


func temperament_pick(unit: BattleUnit, budget: int) -> StringName:
	if not AITrace.enabled:
		return _temperament_pick_core(unit, budget)
	var t0 := Time.get_ticks_usec()
	var chosen := _temperament_pick_core(unit, budget)
	AITrace.record_pick(self, unit, budget, chosen, Time.get_ticks_usec() - t0)
	return chosen


func _temperament_pick_core(unit: BattleUnit, budget: int) -> StringName:
	var acts := mini(budget, maxi(unit.acts_available, 0))
	if unit.race == &"floater_eye":
		# D-129: Floater Eyes only cast buffs on their accompanied human/Mazik; if the host
		# is down, they flee automatically; if out of EN with a living host, they REST (D-038).
		var host := _buff_ally_target(unit)
		if host == null:
			return &"flee"
		var buffs: Array[StringName] = []
		var weights: Array[float] = []
		var total_w := 0.0
		for skill in unit.skills:
			if EnemyActionValidator.eligible(self, unit, skill, acts, false):
				var w := _floater_buff_weight(host, skill)
				buffs.append(skill)
				weights.append(w)
				total_w += w
		if buffs.is_empty():
			return &"rest"
		var roll := rng.randf() * total_w
		for i in buffs.size():
			roll -= weights[i]
			if roll < 0.0:
				return buffs[i]
		return buffs[buffs.size() - 1]
	var choices: Array[StringName] = []
	if EnemyActionValidator.attack_allowed(unit):
		choices.append(&"")
	for skill in unit.skills:
		if EnemyActionValidator.eligible(self, unit, skill, acts):
			choices.append(skill)
	if choices.is_empty():
		return &"rest"
	# Criador 2026-12-03: humanos e anjos nunca "atacam normalmente": agem com preces/magias; o ATTACK só sobra
	# quando nada mais é elegível (nunca trava a luta).
	if _casts_instead_of_attacking(unit) and choices.size() > 1 and choices.has(&""):
		choices.erase(&"")
	if EnemyUtility.enabled:
		return EnemyUtility.pick(self, unit, choices)  # Fase 2: utilidade modular (desligada por padrão)
	var weights := _pick_weights(unit, choices)
	var total := 0.0
	for w in weights:
		total += w
	if total <= 0.0:
		return &""
	var r := rng.randf() * total
	for i in choices.size():
		r -= weights[i]
		if r < 0.0:
			return choices[i]
	return choices[choices.size() - 1]


## Humanos (EN ou PP) e anjos agem com preces/magias, não com o golpe comum.
func _casts_instead_of_attacking(unit: BattleUnit) -> bool:
	return unit != null and not unit.is_player and unit.race in [&"human", PrayerBook.ANGEL]


## Parcela mínima de golpes que causam dano (ATTACK incluso) no sorteio de demônios e animais: o que não machuca
## (buff, cura, debuff de poder 0) não pode engolir a luta. Valor PROPOSTO pelo agente, a confirmar pelo criador.
const OFFENSE_FLOOR := 0.6
## Parcela mínima do PRAY entre as escolhas de um humano que reza (PP): "dar mais pray do que qualquer outra coisa".
const HUMAN_PRAY_SHARE := 0.5


## Pesos do sorteio D-069, já com a correção de comportamento acima. Mesma ordem de `choices`.
func _pick_weights(unit: BattleUnit, choices: Array[StringName]) -> Array[float]:
	var weights: Array[float] = []
	for c in choices:
		weights.append(maxf(0.0, choice_weight(unit, c)))
	return apply_pick_floors(unit, choices, weights)


## Pisos de comportamento do criador (PRAY dos humanos, ofensiva de demônios/animais) sobre uma massa de escolha.
## Usado pelo sorteio antigo e pelo utility (as probabilidades do softmax entram como pesos), para que os dois
## respeitem as mesmas regras. Mesma ordem de `choices`; devolve novo vetor.
func apply_pick_floors(unit: BattleUnit, choices: Array, in_weights: Array) -> Array[float]:
	var weights: Array[float] = []
	for w in in_weights:
		weights.append(float(w))
	var total := 0.0
	for w in weights:
		total += w
	if total <= 0.0 or choices.size() < 2:
		return weights
	if unit.race == &"human" and unit.prays and choices.has(PrayerBook.PRAY):
		var at := choices.find(PrayerBook.PRAY)
		var others := total - weights[at]
		if others > 0.0 and weights[at] < others * HUMAN_PRAY_SHARE / (1.0 - HUMAN_PRAY_SHARE):
			weights[at] = others * HUMAN_PRAY_SHARE / (1.0 - HUMAN_PRAY_SHARE)
		return weights
	if unit.race in [&"floater_eye", &"ghoul", &"treasure"]:
		return weights
	var offense := 0.0
	for i in choices.size():
		if _is_offense(choices[i]):
			offense += weights[i]
	var rest := total - offense
	if offense > 0.0 and rest > 0.0 and offense < total * OFFENSE_FLOOR:
		var scale := (rest * OFFENSE_FLOOR / (1.0 - OFFENSE_FLOOR)) / offense
		for i in choices.size():
			if _is_offense(choices[i]):
				weights[i] *= scale
	return weights


## Preces que machucam o oponente (o "ataque" de humanos e anjos).
const ATTACK_PRAYERS: Array[StringName] = [&"raam", &"mishpat", &"cherav", &"shachar", &"lehavah", &"esh_sinai",
		&"shalhevet", &"esh", &"ur_esh", &"nitzotz", &"esh_ochelet"]


func _is_offense(skill: StringName) -> bool:
	return skill == &"" or SkillBook.deals_damage(skill) or skill in ATTACK_PRAYERS


## D-129: prefere buffs ainda não ativos no aliado principal para diversificar o suporte.
func _floater_buff_weight(host: BattleUnit, skill: StringName) -> float:
	match skill:
		&"verdant_might": return 3.0 if host.atk_stages.is_empty() else 1.0
		&"verdant_shell": return 3.0 if host.def_round_stages.is_empty() else 1.0
		&"keen_gaze": return 3.0 if host.agi_buffs.is_empty() else 0.75
		&"ether_link": return 2.5 if host.sp_buffs.is_empty() else 0.75
		&"aegis_iris": return 3.0 if host.haganah.is_empty() else 0.5
	return 1.0


## HUNTER persegue o herói com menor % de HP; os outros seguem a regra base (mais SP).
func temperament_target(unit: BattleUnit) -> BattleUnit:
	var picked := _temperament_target_core(unit)
	if AITrace.enabled:
		AITrace.record_target(self, unit, picked)
	return picked


func _temperament_target_core(unit: BattleUnit) -> BattleUnit:
	# D-189: para um demônio o ghoul é mais um adversário possível, pela mesma regra de escolha.
	var ghoul := _living_ghoul()
	if ghoul == unit:
		ghoul = null
	var pool: Array = state.units.filter(func(u: BattleUnit) -> bool:
			return u.is_alive() and (u.is_player or (u == ghoul and unit != null and not unit.is_player)))
	if unit != null and temperament_of(unit) == "hunter":
		var best: BattleUnit = null
		for hero: BattleUnit in pool:
			if best == null or float(hero.current_hp) / float(hero.stats.max_hp) \
					< float(best.current_hp) / float(best.stats.max_hp):
				best = hero
		if best != null:
			return best
	# Fase 4: sem TAUNT, quem não é HUNTER segue o alvo que aliados da MESMA facção já anunciaram.
	if EnemyUtility.enabled and unit != null and not unit.is_player and not is_ghoul(unit) \
			and SkillFx.taunter(_party_targets()) == null:
		# Fase 5: a condição interna que ocorreu (ES do alvo rompeu) orienta a DECISÃO SEGUINTE permitida pelo motor.
		var followed := EnemyBlackboard.of(self).triggered_target(unit, self)
		if followed != null and followed.is_player:
			return followed
		var focus := EnemyBlackboard.of(self).focus_target(unit, self)
		if focus != null:
			return focus
	var strongest: BattleUnit = super._player_with_most_sp()
	if ghoul != null and unit != null and not unit.is_player \
			and (strongest == null or ghoul.current_sp > strongest.current_sp):
		return ghoul
	return strongest


## Sorteia e anuncia a primeira ação de cada inimigo vivo nesta rodada.
func roll_intents() -> void:
	intents.clear()
	if EnemyUtility.enabled:
		EnemyBlackboard.of(self).new_round(state.round_number)  # Fase 4: o quadro começa a rodada limpo
	for unit in state.units:
		if unit.is_player or not unit.is_alive():
			continue
		var skill := temperament_pick(unit, 2)
		var target: BattleUnit = null
		var kind := "flee" if skill == &"flee" else ("rest" if skill == &"rest" else ("attack" if skill == &"" else String(SkillBook.def(skill).get("kind", "strike"))))
		if kind in ["attack", "strike"]:
			target = temperament_target(unit)
		elif kind == "buff" and bool(SkillFx.fx_of(skill).get("ally_only", false)):
			target = _buff_ally_target(unit)
		intents[unit.id] = {"skill": skill, "kind": kind, "target": target, "used": false}
		if EnemyUtility.enabled:
			EnemyBlackboard.of(self).commit(unit, skill, kind, target)  # a intenção anunciada vira compromisso
		if AITrace.enabled:
			AITrace.record_intent(self, unit, skill, kind, target)


func intent_text(unit: BattleUnit) -> String:
	var it: Dictionary = intents.get(unit.id, {})
	if it.is_empty():
		return ""
	var skill: StringName = it.skill
	if skill == &"flee":
		return "FLEE"
	if skill == &"rest":
		return "REST (+2 EN)"
	var name := "ATTACK" if skill == &"" else NameCase.of(SkillBook.display_name(skill))
	match String(it.kind):
		"attack", "strike":
			var t: BattleUnit = it.target
			return "%s ▸ %s" % [name, NameCase.of(t.display_name) if t != null else "?"]
		"buff":
			var bt: BattleUnit = it.target
			if bt != null:
				return "%s ▸ %s" % [name, NameCase.of(bt.display_name)]
		"magic":
			return "%s ▸ ALL" % name
	return name


func _enemy_turn(unit: BattleUnit) -> void:
	_ai_unit = unit
	var board_target: BattleUnit = intents.get(unit.id, {}).get("target", null)
	var hp_before := board_target.current_hp if board_target != null else 0
	_enemy_interrupted = false
	await super._enemy_turn(unit)
	if EnemyUtility.enabled:
		var board := EnemyBlackboard.of(self)
		if not unit.is_alive() or unit.absorbed or unit.fled:
			board.interrupt(unit, "actor_removed")
		elif _enemy_interrupted:
			board.interrupt(unit, "counter_interrupt")
		var seen: BattleUnit = board_target if is_instance_valid(board_target) else null
		board.result(unit, seen, hp_before, seen.current_hp if seen != null else 0)
		board.resolve_conditionals(self)
	_ai_unit = null
	_forced_target = null
	if intents.has(unit.id):
		intents[unit.id].used = true
	if unit.is_alive() and _gilded_roles.get(unit.id, &"") == &"thief":
		_gilded_thief_after_turn(unit)


func _gilded_thief_after_turn(unit: BattleUnit) -> void:
	var balance := int(SurvivalState.data().get("macca", 0))
	var result := GILDED_RULES.resolve_thief_turn(balance, int(_gilded_stolen.get(unit.id, 0)),
			int(_gilded_turns.get(unit.id, 0)))
	var stolen := int(result.taken)
	var escaped := bool(result.escape) and unit.is_alive()
	_gilded_turns[unit.id] = int(result.turns)
	# D-241 Debtor's Seal: bloqueia o próximo roubo de verdade. Só é consumido aqui, nunca ao
	# armar; o Macca extra/passado e a recuperação da D-238 não são tocados.
	var seal_blocked := false
	var previous_stolen := int(_gilded_stolen.get(unit.id, 0))
	if stolen > 0 and bool(SurvivalState.data().get("debtor_seal_armed", false)):
		if SurvivalState.consume_item("debtors_seal"):
			seal_blocked = true
			SurvivalState.patch({"debtor_seal_armed": false})
			_append_log("DEBTOR'S SEAL blocks %s's theft: %d MACCA kept." % [unit.display_name, stolen])
			_event("DEBTOR'S SEAL  THEFT BLOCKED")
			stolen = 0
		else:
			SurvivalState.patch({"debtor_seal_armed": false})
	_gilded_stolen[unit.id] = previous_stolen if seal_blocked else int(result.stolen_total)
	var recorded_stolen := previous_stolen if seal_blocked else int(result.stolen_total)
	var recorded_balance := balance if seal_blocked else int(result.balance)
	if recorded_stolen > 0 or escaped:
		var foe_slot := int(String(unit.id).trim_prefix("foe_"))
		SurvivalState.record_gilded_theft(_gilded_theft_key, encounter_ids, foe_slot,
				recorded_balance, recorded_stolen, escaped)
	if stolen > 0:
		_append_log("%s steals %d MACCA (%d recoverable)." % [unit.display_name, stolen, int(_gilded_stolen[unit.id])])
		_event("-%d MACCA" % stolen)
	if escaped:
		_append_log("%s escapes with %d stolen MACCA." % [unit.display_name, int(_gilded_stolen.get(unit.id, 0))])
		_event("THIEF ESCAPES")
		_execute_flee(unit)


## A primeira escolha do turno executa a intenção anunciada (se ainda der para pagar);
## as seguintes seguem o temperamento.
func _enemy_choice(unit: BattleUnit, budget: int) -> StringName:
	_ai_unit = unit
	# D-189: o ghoul só ataca, e sorteia o alvo dos dois lados a cada ação.
	if is_ghoul(unit):
		_forced_target = null
		return &""
	if unit.race == &"floater_eye" and _buff_ally_target(unit) == null:
		return &"flee"
	var it: Dictionary = intents.get(unit.id, {})
	if not it.is_empty() and not bool(it.used):
		it.used = true
		var skill: StringName = it.skill
		if skill == &"flee" or skill == &"rest":
			if unit.race != &"floater_eye" and EnemyUtility.enabled:
				EnemyBlackboard.of(self).cancel(unit, "not_executable")
			return skill if unit.race == &"floater_eye" else temperament_pick(unit, budget)
		if (skill == &"" and EnemyActionValidator.attack_allowed(unit)) or (skill != &"" and EnemyActionValidator.eligible(self, unit, skill, mini(budget, unit.acts_available))):
			var t: BattleUnit = it.target
			_forced_target = t if t != null and t.is_alive() else null
			if EnemyUtility.enabled:
				var board := EnemyBlackboard.of(self)
				if t != null and not t.is_alive():
					# a habilidade ainda executa; o motor reescolhe o alvo por regra existente: só registramos a troca
					board.retarget(unit, "target_invalid", null)
				else:
					_note_conditional(unit, skill, t)
			return skill
		if EnemyUtility.enabled:
			EnemyBlackboard.of(self).cancel(unit, "ineligible")  # não dá para executar como anunciado
	_forced_target = null
	return temperament_pick(unit, budget)


## Fase 5: possibilidade interna ligada à ação comprometida (nunca a troca): "se a ruptura do ES ocorrer, explorar".
func _note_conditional(unit: BattleUnit, skill: StringName, target: BattleUnit) -> void:
	if target == null or not target.is_alive() or target.es_vulnerable or target.stats.max_es() <= 0:
		return
	var kind := "attack" if skill == &"" else String(SkillBook.def(skill).get("kind", "strike"))
	if kind in ["attack", "strike"]:
		EnemyBlackboard.of(self).conditional(unit, "es_broken", target)


func _player_with_most_sp() -> BattleUnit:
	# D-106 TAUNT beats the announced target and the temperament.
	var heroes: Array = []
	for u in state.units:
		if u.is_player: heroes.append(u)
	var taunter := SkillFx.taunter(heroes)
	if taunter != null:
		_forced_target = null
		if EnemyUtility.enabled and _ai_unit != null and not _ai_unit.is_player:
			EnemyBlackboard.of(self).retarget(_ai_unit, "taunt", taunter)  # exceção legítima D-106, só registrada
		return taunter
	if _ai_unit != null and not _ai_unit.is_player:
		if is_ghoul(_ai_unit):
			var prey: Array = state.units.filter(func(u: BattleUnit) -> bool: return u != _ai_unit and u.is_alive())
			return prey[rng.randi_range(0, prey.size() - 1)] if not prey.is_empty() else null
		# D-189: com 50% de HP ou menos o inimigo procura o ghoul para se curar.
		var ghoul := _living_ghoul()
		if ghoul != null and _ai_unit.current_hp * 2 <= _ai_unit.stats.max_hp:
			_forced_target = null
			return ghoul
	if _forced_target != null and _forced_target.is_alive():
		var t := _forced_target
		_forced_target = null
		return t
	if _ai_unit != null and not _ai_unit.is_player:
		return temperament_target(_ai_unit)
	return super._player_with_most_sp()


## Coordenadas lógicas abaixo da arte do inimigo (mantido para testes de layout; nada é desenhado).
func intent_rect(index: int) -> Rect2:
	var art: Rect2 = hud.enemy_sprite_rect(index)
	var w := 150.0
	return Rect2(art.get_center().x - w * 0.5, art.end.y + 11.0, w, 24.0)


## D-133 (criador 2026-11-26): the cards under the enemies' art (announced action and
## temperament) are gone, "eles atrapalham"; the enemies keep deciding by their intents, only
## nothing is drawn. `intent_text` / `intent_rect` stay for the tests and the AI.
func _draw_intents() -> void:
	pass


## D-073 LEVIATHAN SCALE: quem a usa não queima (as queimaduras somem antes do tique).
func _burn_tick() -> void:
	var s := SurvivalState.data()
	var _unused := s
	for pair in _relic_pairs():
		if SurvivalRelics.has_perk(pair[1], "burn_immune"):
			(pair[0] as BattleUnit).burns.clear()
			(pair[0] as BattleUnit).burn_power = 0
	_dot_tick = true
	await super._burn_tick()
	_dot_tick = false


func short_name(unit: BattleUnit) -> String:
	return NameCase.of(unit.display_name) if unit != null else ""


func _has_warden() -> bool:
	if _sanctuary_twins:
		return true
	for eid in encounter_ids:
		# Stratum 1 swaps its warden for the Archangel (D-114): it is still the warden (no FLEE).
		if SurvivalStrata.is_warden(eid) or eid == SurvivalData.NECROPOLE_WARDEN_ID:
			return true
	return false


func flee_chance() -> int:
	if _fallen == null:
		return 55
	var max_agi := 0
	for u in state.units:
		if not u.is_player and u.is_alive():
			max_agi = maxi(max_agi, u.effective_agi())
	return clampi(55 + (_fallen.effective_agi() - max_agi) * 4, 25, 90)


## D-185: a chance do FLEE aparece no log enquanto o cursor está nele.
func plan_info(index: int) -> String:
	if index >= 0 and index < _plan_options.size() and _plan_options[index] == "FLEE":
		return "FLEE  %d%% to escape  (1 ACT)" % flee_chance()
	return super.plan_info(index)


## Na luta-teste não há absorção.
func can_be_absorbed(foe: BattleUnit) -> bool:
	return not duel and super.can_be_absorbed(foe)


func _commands(unit: BattleUnit, reacting: bool = false) -> Array[String]:
	if unit != null and unit.is_soul:
		# D-204: a alma tem ataque, magias (PRAY para quem reza), PASS e REST.
		var own: Array[String] = [FIGHT, "PASS", "REST"]
		return prayer.commands_for(unit, own)
	var options := super._commands(unit, reacting)
	if SurvivalDuat.is_anpu(unit) and not reacting:
		options.insert(mini(1, options.size()), "DUAT")  # criador 2026-12-02: DUAT é o 2º item, logo após FIGHT
	if SurvivalState.battle_items() <= 0 and options.has("ITEM"):
		options.erase("ITEM")
	# D-111: a luta-teste não deixa absorver; o comando PARTY é só do turno do Fallen.
	if duel:
		options.erase("ABSORB")
	# D-182: FLEE e PARTY só no PRIMEIRO comando do turno do principal — a fila do plano
	# também conta, porque os atos só são gastos no EXEC.
	var first_act := unit != null and unit.acts_available == unit.turn_open_acts \
			and _planned.is_empty() and not unit.turn_acted
	if unit != null and unit.is_fallen and not reacting and first_act:
		# D-143 (3.3) / D-142 Shesasa: a sala de desafio tranca; preso por Shesasa não foge.
		if not duel and not _has_warden() and not challenge_fight and not unit.is_shesasa_bound():
			options.append("FLEE")
		options.append("PARTY")
	return options


# ------------------------------------------------- Skill identification

## D-134 (criador 2026-11-26): "remova essa regra de magia ter que ser usada uma vez pra saber
## oq ela faz". Every skill shows its real name and info from the moment it is learned: the
## identification (Hebrew name, UNKNOWN EFFECT, IDENTIFIED line) is gone.


# ------------------------------------------------- Survival items (BEAD / CHAKRA)

## criador 2026-11-30: o ITEM da fila já sai com o item e quem o recebe.
func _plan_choices(unit: BattleUnit, command: String, detail: Dictionary, target: BattleUnit) -> bool:
	if command != "ITEM":
		return await super._plan_choices(unit, command, detail, target)
	var chosen_id := await _wait_item_menu()
	if chosen_id.is_empty():
		return false
	var stone := SurvivalCastingStones.is_stone(chosen_id)
	var kind := String(SurvivalData.shop_item(chosen_id).get("kind", ""))
	var item_target := SurvivalCastingStones.target(chosen_id) if stone \
			else String(SurvivalData.shop_item(chosen_id).get("target", "ally"))
	if stone:
		var cost := SurvivalCastingStones.act_cost(chosen_id)
		var room := mini(BattleMath.MAX_AVAILABLE_ACTS, unit.acts_available) - _planned_cost()
		if room < cost:
			hud.feedback = "NEED %d ACT for %s (only %d free)." % [cost,
				SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(chosen_id)), maxi(0, room)]
			return false
	var recipient: BattleUnit = null
	if item_target == "all_enemies" or item_target == "all_allies" or item_target == "self":
		recipient = unit if item_target == "self" else null
	elif item_target == "enemy" or kind == "damage":
		recipient = await _wait_target("enemy")
	else:
		recipient = await _pick_ally()
	if recipient == null and item_target not in ["all_enemies", "all_allies", "self"]:
		return false
	detail["item"] = chosen_id
	if stone:
		detail["stone"] = chosen_id
	if recipient != null:
		detail["recipient"] = recipient
	return true


## Quantos deste item sobram na bolsa descontando os já postos na fila.
func _item_free(id: String) -> int:
	var count := int(SurvivalState.data().get(id, 0))
	for i in range(maxi(0, _exec_index + 1), _planned_skills.size()):
		if String(_planned_skills[i].get("item", "")) == id:
			count -= 1
	return count


func _repeat_choices(detail: Dictionary) -> bool:
	if detail.has("item"):
		if _item_free(String(detail.item)) <= 0:
			return false
		var queued: Variant = detail.get("recipient")
		if queued is BattleUnit and not (queued as BattleUnit).is_alive():
			return false
	return super._repeat_choices(detail)


func _wait_item_menu() -> String:
	var s := SurvivalState.data()
	var labels: Array[String] = []
	item_ids.clear()
	for entry in SurvivalData.item_defs():
		var id := String(entry.id)
		if not SurvivalData.item_context(id) in ["battle", "both"]:
			continue
		var count := _item_free(id) if _exec_index < 0 else int(s.get(id, 0))
		if count > 0:
			if SurvivalCastingStones.is_stone(id):
				labels.append("%s x%d (%d ACT)" % [String(entry.name), count,
					SurvivalCastingStones.act_cost(id)])
			else:
				labels.append("%s x%d" % [NameCase.of(String(entry.name)), count])
			item_ids.append(id)
	if labels.is_empty():
		return ""
	hud.command_options = labels
	hud.command_index = 0
	hud.mode = "item"
	hud.feedback = "Z: confirm | X: back"
	_item_choice = -2
	_refresh_all()
	await item_chosen
	hud.mode = "busy"
	if _item_choice < 0 or _item_choice >= item_ids.size():
		return ""
	return item_ids[_item_choice]


func item_info(index: int) -> String:
	if index < 0 or index >= item_ids.size():
		return ""
	if not _duat_menu.is_empty():
		var why: Array = _duat_menu.why
		var reason := String(why[index]) if index < why.size() else ""
		return String(_duat_menu.infos[index]) + (" | " + reason if reason != "" else "")
	var def := SurvivalData.shop_item(item_ids[index])
	if def.is_empty():
		return ""
	if SurvivalCastingStones.is_stone(item_ids[index]):
		# Decisão do criador (2026-12-05): a linha já mostra Stone: <magia>; o tooltip
		# traz só o efeito, para não repetir o nome no texto.
		return String(def.info)
	return "%s: %s" % [NameCase.of(String(def.name)), String(def.info)]


## Quantidade real do item: SHEPHERD'S STAFF faz HP/EN de itens render +50%.
func item_amount(item_id: String) -> int:
	var def := SurvivalData.shop_item(item_id)
	var amount := int(def.get("amount", 0))
	if String(def.get("kind", "")) in ["hp", "en"] \
			and SurvivalRelics.party_has(SurvivalState.data(), "item_boost"):
		amount = int(round(float(amount) * 1.5))
	return amount


func submit_item(index: int) -> void:
	if hud.mode != "item" or index < 0 or index >= item_ids.size():
		return
	if menu_row_disabled(index):
		hud.press_command(index, "reject")
		_flash_feedback(String(_duat_menu.why[index]))
		return
	_item_choice = index
	hud.command_index = index
	hud.press_command(index, "confirm")
	item_chosen.emit()


func cancel_item() -> void:
	if hud.mode == "item":
		_item_choice = -1
		item_chosen.emit()


## D-241: resolvedor único dos consumíveis novos de combate. O item e o ACT só são gastos
## depois de todas as pré-condições; efeitos sem nada a fazer mantêm os dois (D-148).
func _execute_item_effect(unit: BattleUnit, item_id: String, def: Dictionary,
		recipient: BattleUnit, reacting: bool) -> bool:
	var kind := String(def.get("kind", ""))
	var amount := int(def.get("amount", 0))
	# Durações "até o fim do próximo round" são de ROUND, não da vez de quem usou: o estágio
	# sem dono cai na passagem de fim do round seguinte, inclusive se o item foi reação.
	var owner_id: StringName = &""
	var victims: Array[BattleUnit] = []
	if kind == "pitch":
		for u: BattleUnit in state.units:
			if not u.is_player and u.is_alive() and not u.fled and not u.absorbed:
				victims.append(u)
		if victims.is_empty():
			_append_log("%s: no living enemy for %s; item kept." % [unit.display_name, String(def.name)])
			hud.feedback = "NO EFFECT — item and ACT kept."
			return false
	if recipient != null and not recipient.is_alive():
		return false
	# Nada a dissipar/limpar: não gasta o item nem o ato.
	if kind == "dispel" and not SkillFx.has_dispellable_positive(recipient):
		_append_log("%s: %s has no dispellable positive buff; item kept." % [unit.display_name, recipient.display_name])
		hud.feedback = "NO EFFECT — item and ACT kept."
		return false
	if kind == "cleanse" and not SkillFx.has_dissipable_negative(recipient):
		_append_log("%s: %s has no dissipable negative condition; item kept." % [unit.display_name, recipient.display_name])
		hud.feedback = "NO EFFECT — item and ACT kept."
		return false
	if kind == "venom" and recipient.tzaraat:
		_append_log("%s: %s cannot take VENO; item kept." % [unit.display_name, recipient.display_name])
		hud.feedback = "NO EFFECT — item and ACT kept."
		return false
	if not unit.spend_act():
		return false
	if not SurvivalState.consume_item(item_id):
		unit.grant_acts(1)
		return false
	var item_name := String(def.get("name", item_id))
	match kind:
		"atk_stage":
			for _i in maxi(1, amount):
				recipient.atk_stages.append({"round": state.round_number, "owner": owner_id})
			fx.play("BUFF", recipient, 0)
			_append_log("%s uses %s on %s: +%d ATK stage until the end of the next round." % [
				unit.display_name, item_name, recipient.display_name, maxi(1, amount)])
			_event("%s %s → %s  ATK ↑" % [short_name(unit), item_name, short_name(recipient)])
			hud.feedback = "%s: +%d ATK stage | 1 ACT spent" % [recipient.display_name, maxi(1, amount)]
		"def_stage":
			for _i in maxi(1, amount):
				recipient.def_round_stages.append({"round": state.round_number, "owner": owner_id, "round_end": true})
				recipient.mef_stages.append({"round": state.round_number, "owner": owner_id, "round_end": true})
			fx.play("BUFF", recipient, 0)
			_append_log("%s uses %s on %s: +%d DEF and +%d MEF stage until the end of this round." % [
				unit.display_name, item_name, recipient.display_name, maxi(1, amount), maxi(1, amount)])
			_event("%s %s → %s  DEF/MEF ↑" % [short_name(unit), item_name, short_name(recipient)])
			hud.feedback = "%s: +%d DEF / +%d MEF stage | 1 ACT spent" % [
				recipient.display_name, maxi(1, amount), maxi(1, amount)]
		"sturdy":
			recipient.apply_sturdy(0, 1)
			fx.play("BUFF", recipient, 0)
			_append_log("%s uses %s on %s: STURDY until the end of this round." % [
				unit.display_name, item_name, recipient.display_name])
			_event("%s %s → %s  STURDY" % [short_name(unit), item_name, short_name(recipient)])
			hud.feedback = "%s: STURDY | 1 ACT spent" % recipient.display_name
		"myrrh":
			var sp_gain := int(def.get("amount", 6))
			var agi_gain := int(def.get("agi", 4))
			recipient.add_sp(sp_gain)
			recipient.sp_buffs.append({"round": state.round_number, "owner": owner_id, "amount": sp_gain})
			recipient.agi_buffs.append({"round": state.round_number, "owner": owner_id, "amount": agi_gain})
			fx.play("BUFF", recipient, 0)
			_append_log("%s uses %s on %s: +%d temporary SP, +%d AGI until the end of the next round." % [
				unit.display_name, item_name, recipient.display_name, sp_gain, agi_gain])
			_event("%s %s → %s  +%d SP  +%d AGI" % [short_name(unit), item_name, short_name(recipient), sp_gain, agi_gain])
			hud.feedback = "%s: +%d SP, +%d AGI | 1 ACT spent" % [recipient.display_name, sp_gain, agi_gain]
		"blind":
			var blind_blocked := _item_debuff(unit, recipient, &"blind", 1, item_name)
			if not blind_blocked:
				fx.play("WHITEN", recipient)
			hud.feedback = "%s: %s | 1 ACT spent" % [recipient.display_name, "BLIND BLOCKED" if blind_blocked else "BLINDED"]
		"slow":
			var slow_blocked := _item_debuff(unit, recipient, &"slow", 1, item_name)
			if not slow_blocked:
				recipient.slow_ends_round = true
				fx.play("WHITEN", recipient)
			hud.feedback = "%s: %s | 1 ACT spent" % [recipient.display_name, "SLOW BLOCKED" if slow_blocked else "SLOWED"]
		"silence":
			var silence_blocked := _item_debuff(unit, recipient, &"silence", 1, item_name)
			if not silence_blocked:
				fx.play("WHITEN", recipient)
			hud.feedback = "%s: %s | 1 ACT spent" % [recipient.display_name, "SILENCE BLOCKED" if silence_blocked else "SILENCED"]
		"dispel":
			var removed := SkillFx.dispel_positive(recipient)
			fx.play("WHITEN", recipient)
			_append_log("%s uses %s on %s: %d positive buff(s) dispelled." % [
				unit.display_name, item_name, recipient.display_name, removed])
			_event("%s %s → %s  DISPEL %d" % [short_name(unit), item_name, short_name(recipient), removed])
			hud.feedback = "%s: %d buff(s) dispelled | 1 ACT spent" % [recipient.display_name, removed]
		"pitch":
			var total := 0
			for foe in victims:
				var hp_was := foe.current_hp
				var dealt := foe.take_damage(amount)
				total += dealt
				fx.play("MAGIC", foe, dealt, unit)
				_append_log("%s throws %s at %s: -%d %s." % [unit.display_name, item_name, foe.display_name,
					dealt, "ES" if foe.last_hit_es and foe.current_hp == hp_was else "HP"])
				_event("%s %s → %s  %d" % [short_name(unit), item_name, short_name(foe), dealt])
			_append_log("%s hits every enemy for %d fixed damage (%d total)." % [item_name, amount, total])
			hud.feedback = "%d fixed damage to each of %d enemies | 1 ACT spent" % [amount, victims.size()]
		"venom":
			var applied := recipient.add_venom(maxi(1, amount))
			if applied > 0:
				# D-241: 3 acúmulos sem dano inicial; o VENO cobra a partir da ação seguinte.
				recipient.venom_grace = true
			fx.play("WHITEN", recipient)
			_append_log("%s uses %s on %s: +%d VENO (x%d), no initial damage." % [
				unit.display_name, item_name, recipient.display_name, applied, recipient.venom_stacks])
			_event("%s %s → %s  +%d VENO" % [short_name(unit), item_name, short_name(recipient), applied])
			hud.feedback = "%s: VENO x%d | 1 ACT spent" % [recipient.display_name, recipient.venom_stacks]
		"flint":
			var vulnerable := recipient.is_vulnerable()
			var power := SurvivalData.flint_damage(def, vulnerable)
			var dealt := recipient.take_damage(power)
			fx.play("MAGIC", recipient, dealt, unit)
			_append_log("%s throws %s at %s: %d fixed damage%s." % [unit.display_name, item_name,
				recipient.display_name, power, " (VULNERABLE)" if vulnerable else ""])
			_event("%s %s → %s  %d%s" % [short_name(unit), item_name, short_name(recipient), dealt,
				"  VULN" if vulnerable else ""])
			hud.feedback = "%s: -%d HP%s | 1 ACT spent" % [recipient.display_name, dealt, " (VULNERABLE)" if vulnerable else ""]
		"cleanse":
			var removed := SkillFx.cleanse_all(recipient)
			# Sem número de cura: o Broken Ankh não restaura HP/EN/PP.
			fx.play("WHITEN", recipient)
			_append_log("%s uses %s on %s: %d negative condition(s) removed (no HP/EN/PP restored)." % [
				unit.display_name, item_name, recipient.display_name, removed])
			_event("%s %s → %s  CLEANSE %d" % [short_name(unit), item_name, short_name(recipient), removed])
			hud.feedback = "%s: %d condition(s) removed | 1 ACT spent" % [recipient.display_name, removed]
		_:
			# Um kind novo sem resolvedor nunca pode sumir com o item.
			unit.grant_acts(1)
			var refund := {}
			refund[item_id] = int(SurvivalState.data().get(item_id, 0)) + 1
			SurvivalState.patch(refund)
			_append_log("%s: %s has no resolver; item kept." % [unit.display_name, item_name])
			return false
	if reacting:
		unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
	_refresh_all()
	return true


## D-255: a pedra não tem resolvedor próprio. Valida o alvo real da magia e entrega a
## conjuração ao fluxo original (SkillBook/PrayerFlow) com a política `stone`: 1 ACT,
## zero HP/EN/PP/SP, extra 0, sem evolução. A apresentação do arremesso é chamada pelo
## resolvedor depois do commit e antes do VFX original.
func _execute_casting_stone(unit: BattleUnit, stone_id: String, recipient: BattleUnit,
		reacting: bool, _queued: bool = false) -> bool:
	if unit == null or not unit.is_alive():
		return false
	if int(SurvivalState.data().get(stone_id, 0)) <= 0:
		_append_log("%s: no %s left; nothing cast." % [unit.display_name,
			SurvivalCastingStones.spell_name(SurvivalCastingStones.spell_of(stone_id))])
		return false
	var spell := SurvivalCastingStones.spell_of(stone_id)
	var target_kind := SurvivalCastingStones.target(stone_id)
	if target_kind == "all_enemies":
		var any_foe := false
		for u: BattleUnit in state.units:
			if not u.is_player and u.is_alive() and not u.fled and not u.absorbed:
				any_foe = true
				break
		if not any_foe:
			_append_log("%s: no living enemy for %s; stone kept." % [unit.display_name,
				SurvivalCastingStones.spell_name(spell)])
			hud.feedback = "NO EFFECT — stone and ACT kept."
			return false
	if target_kind in ["enemy", "ally"] and (recipient == null or not recipient.is_alive()):
		# D-057: alvo caiu entre o plano e a execução → escolhe outro; sem destino, não gasta.
		recipient = await _wait_target("enemy" if target_kind == "enemy" else "player")
		if recipient == null or not recipient.is_alive():
			return false
	if spell == &"mend":
		var can_heal := unit.current_hp < unit.stats.max_hp
		var can_cleanse := not unit.burns.is_empty() or not unit.bleeds.is_empty()
		if not can_heal and not can_cleanse:
			_append_log("%s: MEND has nothing to heal or cleanse; stone kept." % unit.display_name)
			hud.feedback = "NO EFFECT — stone and ACT kept."
			return false
	if spell == &"refuah" and recipient != null and recipient.current_hp >= recipient.stats.max_hp:
		_append_log("%s: %s is already at full HP; stone kept." % [unit.display_name, recipient.display_name])
		hud.feedback = "NO EFFECT — stone and ACT kept."
		return false
	if SurvivalCastingStones.is_prayer(stone_id):
		var detail := {"pray": spell, "stone": stone_id, "stone_no_cost": true,
			"target": recipient if recipient != null else unit, "extra": 0, "paid": 0, "owed": 0,
			"en_paid": false}
		_stone_single_target = recipient if recipient != null else unit
		SkillBook.set_stone_cast(true)
		var ok_prayer: bool = await prayer.execute(unit, detail, reacting)
		SkillBook.set_stone_cast(false)
		_stone_single_target = null
		return ok_prayer
	var detail := {"skill": spell, "stone": stone_id, "stone_no_cost": true}
	if recipient != null:
		detail["ally"] = recipient
	_stone_single_target = recipient if recipient != null else unit
	SkillBook.set_stone_cast(true)
	var ok_skill: bool = await _execute_skill(unit, detail, reacting, recipient)
	SkillBook.set_stone_cast(false)
	_stone_single_target = null
	return ok_skill


## D-255: o resolvedor original é o único dono do pagamento. Depois de gastar 1 ACT,
## ele consome a pedra aqui; se a bolsa mudou desde o plano, devolve o ACT e cancela.
func _commit_casting_stone(unit: BattleUnit, stone_id: String, acts: int) -> bool:
	if unit == null or stone_id.is_empty():
		return true
	if SurvivalState.consume_item(stone_id):
		return true
	if acts > 0:
		unit.grant_acts(acts)
	_append_log("%s: the Stone is no longer in the bag; cast cancelled." % unit.display_name)
	return false


## D-255: etapa visual antes do VFX original. O resolvedor chama este hook depois do
## commit (ACT + pedra) e antes de aplicar dano/status/cura.
func _present_casting_stone(unit: BattleUnit, spell: StringName, target: BattleUnit, stone_id: String) -> void:
	if casting_stone_fx == null or not is_inside_tree():
		return
	await casting_stone_fx.play(unit, spell, target, stone_id,
		SurvivalCastingStones.target(stone_id))


## D-241: um debuff de item respeita Haganah/STURDY pela regra vigente (D-139). Devolve true
## quando o efeito foi bloqueado (o item e o ato continuam gastos: a tentativa aconteceu).
func _item_debuff(unit: BattleUnit, target: BattleUnit, id: StringName, rounds: int, item_name: String) -> bool:
	if not target.haganah.is_empty():
		_append_log("%s's shield blocks %s from %s." % [target.display_name, String(id).to_upper(), item_name])
		_event("%s  RESISTS" % short_name(target))
		return true
	if _try_block_debilitating(target, id):
		return true
	SkillFx.apply_status(target, id, rounds)
	_append_log("%s uses %s on %s: %s until the end of this round." % [
		unit.display_name, item_name, target.display_name, String(id).to_upper()])
	_event("%s %s → %s  %s" % [short_name(unit), item_name, short_name(target), String(id).to_upper()])
	return false


## Barley Cake: os estágios marcados `round_end` caem no fim do round em que foram usados,
## sem esperar a vez do dono no round seguinte.
func _expire_stages(owner: BattleUnit) -> void:
	if owner == null:
		for unit: BattleUnit in state.units:
			for i in range(unit.atk_stages.size() - 1, -1, -1):
				if bool(unit.atk_stages[i].get("round_end", false)):
					unit.atk_stages.remove_at(i)
					_append_log("%s: ATK stage ended (%d active)." % [unit.display_name, unit.atk_stages.size()])
			for i in range(unit.mak_stages.size() - 1, -1, -1):
				if bool(unit.mak_stages[i].get("round_end", false)):
					unit.mak_stages.remove_at(i)
			for i in range(unit.def_round_stages.size() - 1, -1, -1):
				if bool(unit.def_round_stages[i].get("round_end", false)):
					unit.def_round_stages.remove_at(i)
					_append_log("%s: DEF stage ended (%d active)." % [unit.display_name, unit.def_round_stages.size()])
			for i in range(unit.mef_stages.size() - 1, -1, -1):
				if bool(unit.mef_stages[i].get("round_end", false)):
					unit.mef_stages.remove_at(i)
					_append_log("%s: MEF stage ended (%d active)." % [unit.display_name, unit.mef_stages.size()])
			for i in range(unit.agi_buffs.size() - 1, -1, -1):
				if bool(unit.agi_buffs[i].get("round_end", false)):
					unit.agi_buffs.remove_at(i)
			for i in range(unit.sp_buffs.size() - 1, -1, -1):
				if bool(unit.sp_buffs[i].get("round_end", false)):
					unit.add_sp(-int(unit.sp_buffs[i].get("amount", 0)))
					unit.sp_buffs.remove_at(i)
	super._expire_stages(owner)


func _execute_command(unit: BattleUnit, command: String, reacting: bool = false, chain: bool = false, skill: Dictionary = {}, planned: BattleUnit = null) -> bool:
	if command == "FLEE":
		if duel or _has_warden() or not unit.is_fallen:
			hud.feedback = "Cannot flee from this fight!"
			return false
		if unit.is_shesasa_bound():
			hud.feedback = "BOUND BY SHESASA"
			return false
		if not unit.spend_act():
			return false
		var chance := flee_chance()
		var roll := run_rng.randi_range(1, 100)
		action_attacker = unit
		action_defender = null
		phase_text = "FLEE"
		if roll <= chance:
			fled_battle = true
			for u in state.units:
				if not u.is_player and u.is_alive():
					u.fled = true
			_append_log("%s fled the battle! (%d%%)" % [unit.display_name, chance])
			_event("ESCAPED!")
			hud.feedback = "ESCAPED!"
			_refresh_all()
			return true
		_append_log("FLEE failed! (%d%%)" % chance)
		_event("FLEE FAILED")
		hud.feedback = "ESCAPE FAILED! (%d%%)" % chance
		_refresh_all()
		return true
	if command != "ITEM":
		var ok := await super._execute_command(unit, command, reacting, chain, skill, planned)
		if ok and unit == _fallen and command in [FIGHT, "PRAY", "ABSORB"]:
			var focused: BattleUnit = null
			if action_defender != null and not action_defender.is_player and action_defender.is_alive():
				focused = action_defender
			elif planned != null and not planned.is_player and planned.is_alive():
				focused = planned
			elif skill.get("target") is BattleUnit:
				var st := skill.get("target") as BattleUnit
				if st != null and not st.is_player and st.is_alive():
					focused = st
			if focused != null:
				_leader_target = focused
		return ok
	# criador 2026-11-30: item e alvo vêm da fila; a reação (ou item que acabou) pergunta aqui.
	var chosen_id := String(skill.get("item", ""))
	var queued := not chosen_id.is_empty() and int(SurvivalState.data().get(chosen_id, 0)) > 0
	if not queued:
		chosen_id = await _wait_item_menu()
	if chosen_id.is_empty():
		return false
	var item_def := SurvivalData.shop_item(chosen_id)
	if item_def.is_empty():
		return false
	var stone := SurvivalCastingStones.is_stone(chosen_id)
	phase_text = "SELECT CASTING STONE TARGET" if stone else "SELECT ITEM TARGET"
	var kind := String(item_def.kind)
	var target := SurvivalCastingStones.target(chosen_id) if stone \
			else String(item_def.get("target", "ally"))
	# D-072: BLAST STONE mira um inimigo; os outros itens miram um aliado.
	var side := "enemy" if (target == "enemy" or kind == "damage") else "player"
	var recipient: BattleUnit = null
	if target == "self":
		recipient = unit
	elif target not in ["all_enemies", "all_allies"]:
		recipient = await _planned_or_new_target(skill.get("recipient") if queued else null, side)
		if recipient == null:
			return false
	if stone:
		return await _execute_casting_stone(unit, chosen_id, recipient, reacting, queued)
	# D-241: os consumíveis novos têm resolvedores próprios; os cinco antigos seguem abaixo.
	if not kind in ["hp", "en", "full", "damage"]:
		return await _execute_item_effect(unit, chosen_id, item_def, recipient, reacting)
	# Não gasta item nem ato num alvo já cheio: o Macca do vendedor vale.
	var wasted := false
	var en_full := recipient.current_pp >= PrayerBook.MAX_PP if recipient.prays \
			else recipient.current_en >= recipient.stats.max_en
	if kind == "hp":
		wasted = recipient.current_hp >= recipient.stats.max_hp
	elif kind == "full":
		wasted = recipient.current_hp >= recipient.stats.max_hp and en_full
	elif kind == "damage":
		wasted = not recipient.is_alive()
	else:
		wasted = en_full
	if wasted:
		_append_log("%s ignores %s: %s is full; item kept." % [
			unit.display_name, String(item_def.name), recipient.display_name])
		hud.feedback = "NO EFFECT — item and ACT kept. Choose another ally or item."
		return false
	# Gasta o ato antes de mexer na bolsa: se não houver ato, o item não some.
	if not unit.spend_act():
		return false
	if not SurvivalState.consume_item(chosen_id):
		unit.grant_acts(1)
		return false
	if reacting: _set_role(unit, "REACT")
	action_attacker = unit
	action_defender = recipient
	phase_text = "REACTION ITEM" if reacting else "ITEM"
	var amount := item_amount(chosen_id)
	if kind == "damage":
		var hp_was := recipient.current_hp
		var dealt := recipient.take_damage(amount)
		fx.play("MAGIC", recipient, dealt, unit)
		_append_log("%s throws %s at %s: -%d %s." % [
			unit.display_name, String(item_def.name), recipient.display_name, dealt,
			"ES" if dealt > 0 and recipient.current_hp == hp_was else "HP"])
		# D-110: a queda entra na linha do resultado.
		_event("%s %s → %s  %d%s" % [short_name(unit), NameCase.of(String(item_def.name)), short_name(recipient), dealt,
			result_suffix(recipient, unit, not recipient.is_alive(), 0)])
		hud.feedback = "%s: HP %d/%d | 1 ACT spent" % [recipient.display_name, recipient.current_hp, recipient.stats.max_hp]
		if reacting:
			unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
		_refresh_all()
		return true
	if kind == "full":
		var healed_full := recipient.heal(recipient.stats.max_hp)
		var restored := 0
		if recipient.prays:
			restored = recipient.change_pp(PrayerBook.MAX_PP)
		else:
			var en_before := recipient.current_en
			recipient.recover_en_flat(recipient.stats.max_en)
			restored = recipient.current_en - en_before
		fx.play("HEAL", recipient, healed_full)
		if unit.pays_item_sp:
			unit.add_sp(-2)
		_append_log("%s uses %s on %s: +%d HP, +%d %s%s." % [
			unit.display_name, String(item_def.name), recipient.display_name, healed_full, restored,
			"PP" if recipient.prays else "EN", " (-2 SP)" if unit.pays_item_sp else ""])
		_event("%s %s → %s  FULL" % [short_name(unit), NameCase.of(String(item_def.name)), short_name(recipient)])
		hud.feedback = "%s: HP %d/%d | 1 ACT spent" % [recipient.display_name, recipient.current_hp, recipient.stats.max_hp]
		if reacting:
			unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
		_refresh_all()
		return true
	if kind == "hp":
		var healed := recipient.heal(amount)
		fx.play("HEAL", recipient, healed)
		if unit.pays_item_sp:
			unit.add_sp(-2)
		_append_log("%s uses %s on %s: +%d HP%s." % [
			unit.display_name, String(item_def.name), recipient.display_name, healed,
			" (-2 SP)" if unit.pays_item_sp else ""])
		_event("%s %s → %s  +%d HP" % [short_name(unit), NameCase.of(String(item_def.name)), short_name(recipient), healed])
		hud.feedback = "%s: HP %d/%d | 1 ACT spent" % [recipient.display_name, recipient.current_hp, recipient.stats.max_hp]
	else:
		if recipient.prays:
			var gained := recipient.change_pp(2)
			fx.play("REST", recipient, gained)
			_append_log("%s uses %s on %s: +%d PP." % [unit.display_name, String(item_def.name), recipient.display_name, gained])
			_event("%s %s → %s  +%d PP" % [short_name(unit), NameCase.of(String(item_def.name)), short_name(recipient), gained])
			hud.feedback = "%s: PP %d/%d | 1 ACT spent" % [recipient.display_name, recipient.current_pp, PrayerBook.MAX_PP]
		else:
			var before := recipient.current_en
			recipient.recover_en_flat(amount)
			var gained := recipient.current_en - before
			fx.play("REST", recipient, gained)
			if unit.pays_item_sp:
				unit.add_sp(-2)
			_append_log("%s uses %s on %s: +%d EN%s." % [
				unit.display_name, String(item_def.name), recipient.display_name, gained,
				" (-2 SP)" if unit.pays_item_sp else ""])
			_event("%s %s → %s  +%d EN" % [short_name(unit), NameCase.of(String(item_def.name)), short_name(recipient), gained])
			hud.feedback = "%s: EN %d/%d | 1 ACT spent" % [recipient.display_name, recipient.current_en, recipient.stats.max_en]
	if reacting:
		unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
	_refresh_all()
	return true


func handle_confirm() -> void:
	if hud != null and hud.mode in ["party", "offer"]:
		overlay_key(KEY_Z)
		return
	if continue_prompt_open:
		answer_continue(true)
		return
	# O HUD é filho do controller e marca o evento como handled no _input dele;
	# por isso o _input() deste script nunca recebe as teclas no jogo real.
	# Toda confirmação precisa passar por aqui (o caminho que o HUD usa).
	if hud != null and hud.mode == "absorb_choice":
		submit_absorb_choice(absorb_index)
		return
	if hud.mode == "item":
		submit_item(hud.command_index)
		return
	super.handle_confirm()


func handle_back() -> void:
	if hud != null and hud.mode in ["party", "offer"]:
		overlay_key(KEY_X)
		return
	if continue_prompt_open:
		answer_continue(false)
		return
	if hud != null and hud.mode == "absorb_choice":
		submit_absorb_choice(0)
		return
	if hud.mode == "item":
		hud.press_command(hud.command_index, "reject")
		cancel_item()
		return
	super.handle_back()


# ------------------------------------------------- Roguelike absorption

## A rolagem de sucesso também vem do RNG da run (não do rng global da batalha),
## para que a mesma run/progresso reproduza o mesmo resultado.
func _absorb_roll() -> float:
	return run_rng.randf() * 100.0


## D-071/D-073: contexto da oferta (estrato, relíquias de skill e de 4 opções).
func absorb_context() -> Dictionary:
	var s := SurvivalState.data()
	var bonus := 0.0
	if SurvivalRelics.party_has(s, "skill_chance"):
		bonus += 0.25
	# D-120: BOOK OF RAZIEL no longer identifies skills; it gives its own +25%, stacking
	# with BURNING BUSH.
	if SurvivalRelics.party_has(s, "skill_chance_2"):
		bonus += 0.25
	if SurvivalRelics.party_has(s, "revelation"):
		bonus += 0.20
	return {
		"stratum": int(s.get("stratum", 1)),
		"skill_bonus": bonus,
		"count": 4 if SurvivalRelics.party_has(s, "absorb_four") else SurvivalAbsorb.OPTION_COUNT,
	}

## Regra própria do Survival: 30% de uma habilidade nova; sempre 3 opções na
## mesma barra de comandos; atributo sorteado vale 1..4 pontos. Nada disso
## escreve no ProgressStore da campanha.
func _perform_absorption(unit: BattleUnit, defender: BattleUnit) -> void:
	if not unit.can_absorb or hud == null or not is_instance_valid(hud):
		return
	hud.mode = "absorb"
	hud.announce("ABSORB")
	absorb_fx.reset_mash(unit)
	# D-182: marca a tentativa ANTES do resultado — absorvido ou resistido nunca entra na oferta.
	defender.absorb_attempted = true
	var was_absorbed := defender.absorbed
	_append_log("ABSORPTION: mash Z / ENTER!")
	# D-103 (criador, 2026-11-25): os apertos só contam; o resultado (SP tirado e um
	# único sorteio) é aplicado uma vez, ao acabar o tempo ou no 10º aperto.
	var base_chance: int = maxi(0, unit.current_sp - defender.current_sp)
	await _run_absorb_mash(unit, defender)
	if not is_inside_tree():
		return
	var result := _resolve_absorb_mash(unit, defender, base_chance)
	var presses := int(result.presses)
	var taken := int(result.steal)
	var absorbed := bool(result.absorbed)
	if presses <= 0:
		_append_log("ABSORB failed: no input.")
		_event("%s  RESISTS ABSORB" % short_name(defender))
		_flash_feedback("ABSORB FAILED")
		hud.mode = "busy"
		return
	if not absorbed:
		_append_log("ABSORB failed: %s resisted (%d SP taken, chance %d%%)." % [
			defender.display_name, taken, absorb_chance])
		_event("%s  RESISTS ABSORB" % short_name(defender))
		_flash_feedback("ABSORB FAILED")
		hud.mode = "busy"
		return
	await _on_absorb_break(unit, defender)
	if not is_inside_tree():
		return

	var demon := SurvivalData.demon_by_id(String(defender.kind))
	var owned: Array[StringName] = []
	for sk in unit.skills:
		owned.append(sk)
	var hp_share := float(unit.current_hp) / float(maxi(1, unit.stats.max_hp))
	var absorb_ctx := absorb_context()
	var options := SurvivalAbsorb.roll_options(run_rng, demon, owned, hp_share, absorb_ctx)
	# D-241 Heart Scarab: o reroll usa o mesmo RNG e o mesmo contexto da oferta original.
	var reroll := func() -> Array:
		return SurvivalAbsorb.roll_options(run_rng, demon, owned, hp_share, absorb_ctx)
	var pick: int = await _wait_absorb_choice(options, "", owned, reroll)
	pick = clampi(pick, 0, maxi(0, _absorb_final.size() - 1))
	var chosen: Dictionary = _absorb_final[pick]
	var base_before := unit.sp_base()
	var fallen_sp_before := _fallen.stats.sp_value()
	var hp_before := unit.stats.max_hp
	var en_before := unit.stats.max_en
	# D-205: o ganho vai para quem absorveu (a run, ou a ficha do Fallen aliado no fim da luta).
	var gains := _progress_gains
	if unit != _fallen:
		gains = _ally_absorbed.get_or_add(unit.id, {})
	SurvivalAbsorb.apply_option(unit.stats, gains, unit.skills, chosen)
	unit.add_sp(unit.sp_base() - base_before)
	# HP/EN máximos novos chegam cheios (o ganho também entra no atual).
	unit.current_hp += unit.stats.max_hp - hp_before
	unit.current_en += unit.stats.max_en - en_before
	# D-111: o Yoch tem sempre o SP do Fallen; a ficha dele acompanha a absorção na hora.
	_follow_fallen_with_yoch(fallen_sp_before)
	absorb_gain_label = String(chosen.label)
	absorb_count_label = String(chosen.get("rarity", "RUN"))
	absorb_skill_label = ""
	if String(chosen.get("kind", "")) == "skill":
		absorb_skill_label = "NEW SKILL: " + NameCase.of(SkillBook.display_name(StringName(chosen.get("skill", &""))))
	if unit == _fallen:
		var skill_names: Array[String] = []
		for sk in _fallen.skills:
			skill_names.append(String(sk))
		SurvivalState.patch({
			"gains": _progress_gains.duplicate(true),
			"skills": skill_names,
			"unidentified": [],
		})
	defender.consume_by_absorption()
	# D-189: absorver também derrota o ghoul.
	if is_ghoul(defender):
		_reward_ghoul_kill(defender, unit)
	if not was_absorbed and defender.absorbed:
		fx.play("ABSORBED", unit)
		fx.label_override(unit, ["ABSORBED", absorb_gain_label, absorb_count_label, absorb_skill_label],
				hud.enemy_sprite_rect(hud.opponents.find(defender)), ABSORBED_INK)
	_flash_feedback("ABSORBED")
	_append_log("Absorbed %s: %s (%d presses, %d SP taken); %s eliminated." % [
		defender.display_name, absorb_gain_label, presses, taken, defender.display_name])
	_event("%s ABSORBED %s  %s" % [short_name(unit), short_name(defender), absorb_gain_label])
	hud.mode = "busy"


# ------------------------------------------------- Absorption reward panel

var _reward_title := ""
var _absorb_reroll: Callable = Callable()
var _absorb_owned: Array = []
var _absorb_note := ""
## D-241: opções efetivamente exibidas no momento da escolha (o Heart Scarab pode substituí-las).
var _absorb_final: Array[Dictionary] = []


func _wait_absorb_choice(options: Array[Dictionary], title: String = "", owned: Array = [],
		reroll: Callable = Callable()) -> int:
	_reward_title = title
	absorb_options = options.duplicate(true)
	_absorb_final.clear()
	_absorb_owned = owned
	_absorb_reroll = reroll
	_absorb_note = ""
	for o in absorb_options:
		o["detail"] = SurvivalAbsorb.option_detail(o, owned)
	absorb_index = 0
	# A mensagem de seleção de alvo ficava presa no log durante a recompensa.
	hud.message = ""
	hud.mode = "absorb_choice"
	if is_inside_tree():
		_show_absorb_overlay()
		await absorb_chosen
		_hide_absorb_overlay()
	var chosen := absorb_index
	_absorb_final.assign(absorb_options)
	absorb_options.clear()
	_absorb_reroll = Callable()
	_absorb_owned = []
	return chosen


func move_absorb_cursor(delta: int) -> void:
	if hud == null or hud.mode != "absorb_choice" or absorb_options.is_empty():
		return
	absorb_index = posmod(absorb_index + delta, absorb_options.size())
	if _absorb_panel != null:
		_absorb_panel.queue_redraw()


func submit_absorb_choice(index: int) -> void:
	if hud == null or hud.mode != "absorb_choice":
		return
	absorb_index = clampi(index, 0, absorb_options.size() - 1)
	absorb_chosen.emit()


## D-241 Heart Scarab: troca a oferta atual por um novo sorteio do mesmo RNG. Consome o
## scarab só quando a troca realmente acontece; a oferta antiga é descartada.
func reroll_absorb_choice() -> bool:
	if hud == null or hud.mode != "absorb_choice" or not _absorb_reroll.is_valid():
		return false
	var left := int(SurvivalState.data().get("heart_scarab", 0))
	if left <= 0:
		_absorb_note = "NO HEART SCARAB — the offer is unchanged."
		if _absorb_panel != null:
			_absorb_panel.queue_redraw()
		return false
	var fresh: Variant = _absorb_reroll.call()
	if not (fresh is Array) or (fresh as Array).is_empty():
		_absorb_note = "THE NEW OFFER IS EMPTY — the old one stays."
		if _absorb_panel != null:
			_absorb_panel.queue_redraw()
		return false
	if not SurvivalState.consume_item("heart_scarab"):
		_absorb_note = "NO HEART SCARAB — the offer is unchanged."
		return false
	absorb_options.clear()
	absorb_options.assign(fresh)
	for o in absorb_options:
		o["detail"] = SurvivalAbsorb.option_detail(o, _absorb_owned)
	absorb_index = 0
	_absorb_note = "HEART SCARAB spent: new offer (%d left)." % (left - 1)
	if _absorb_panel != null:
		_absorb_panel.queue_redraw()
	return true


func _input(event: InputEvent) -> void:
	if hud == null or not is_instance_valid(hud) or hud.mode != "absorb_choice" or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_LEFT, KEY_UP:
			move_absorb_cursor(-1)
		KEY_RIGHT, KEY_DOWN:
			move_absorb_cursor(1)
		KEY_R:
			if _absorb_reroll.is_valid():
				reroll_absorb_choice()
			else:
				return
		KEY_Z, KEY_ENTER, KEY_KP_ENTER:
			submit_absorb_choice(absorb_index)
		KEY_X, KEY_ESCAPE:
			submit_absorb_choice(0)
		_:
			return
	get_viewport().set_input_as_handled()


func _show_absorb_overlay() -> void:
	_hide_absorb_overlay()
	_absorb_layer = CanvasLayer.new()
	_absorb_layer.layer = 61
	_absorb_panel = Control.new()
	_absorb_panel.name = "AbsorbReward"
	_absorb_panel.size = HUD_SCRIPT.SCREEN
	_absorb_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_absorb_panel.draw.connect(_draw_absorb_overlay)
	_absorb_layer.add_child(_absorb_panel)
	add_child(_absorb_layer)
	_absorb_panel.queue_redraw()


func _hide_absorb_overlay() -> void:
	if _absorb_layer != null:
		_absorb_layer.queue_free()
	_absorb_layer = null
	_absorb_panel = null


## Mesmo retângulo usado para desenhar e para o clique do mouse no HUD.
## Coordenadas do HUD de batalha (544×416, escalado ×1,5 para a tela 816×624 da
## D-055). Cabe 4 opções (PROPHET'S SCROLL); a fonte encolhe para caber.
const ABSORB_BOUNDS := Rect2(20, 110, 504, 190)
const ABSORB_CELL_H := 62.0


func absorb_option_rect(index: int) -> Rect2:
	var count := maxi(1, absorb_options.size())
	var bounds := ABSORB_BOUNDS
	var margin := 10.0
	var gap := 6.0
	var cell_w := (bounds.size.x - margin * 2.0 - gap * float(count - 1)) / float(count)
	return Rect2(bounds.position.x + margin + float(index) * (cell_w + gap),
			bounds.position.y + 34.0, cell_w, ABSORB_CELL_H)


## Puro (testável sem janela): qual opção está sob este ponto do HUD.
func absorb_option_at(point: Vector2) -> int:
	for i in absorb_options.size():
		if absorb_option_rect(i).has_point(point):
			return i
	return -1


const RARITY_INK := {"COMMON": Color("f7f3ed"), "RARE": Color("7fd4ff"),
	"EPIC": Color("e7a6ff"), "SKILL": Color("f5e08e")}


func _draw_absorb_overlay() -> void:
	if _absorb_panel == null or absorb_options.is_empty():
		return
	var bounds := ABSORB_BOUNDS
	_absorb_panel.draw_rect(Rect2(Vector2.ZERO, HUD_SCRIPT.SCREEN), Color(0.02, 0.01, 0.03, 0.72))
	_absorb_panel.draw_rect(bounds, Color(0.06, 0.03, 0.05, 0.98))
	_absorb_panel.draw_rect(bounds, Color("81e6a8"), false, 1.5)
	var bold: Font = hud.ui_bold
	var count := absorb_options.size()
	var heading := "ABSORPTION REWARD" if _reward_title.is_empty() else _reward_title
	_draw_centered(_absorb_panel, bold, "%s — choose 1 of %d" % [heading, count],
			bounds.get_center().x, bounds.position.y + 20, 13, Color("81e6a8"))
	for i in count:
		var rect := absorb_option_rect(i)
		var active := i == absorb_index
		var rarity := String(absorb_options[i].get("rarity", "COMMON"))
		var ink: Color = RARITY_INK.get(rarity, Color.WHITE)
		_absorb_panel.draw_rect(rect, Color(1, 1, 1, 0.16) if active else Color(1, 1, 1, 0.04))
		_absorb_panel.draw_rect(rect, Color.WHITE if active else ink.darkened(0.35),
				false, 1.5 if active else 1.0)
		_draw_centered(_absorb_panel, bold, rarity, rect.get_center().x, rect.position.y + 18.0, 10, ink)
		var label := String(absorb_options[i].label)
		var text := ("> " if active else "") + label
		var font_px := 13
		while font_px > 9 and hud.ui_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > rect.size.x - 10.0:
			font_px -= 1
		_draw_centered(_absorb_panel, hud.ui_font, text, rect.get_center().x,
				rect.position.y + 44.0, font_px, Color.WHITE if active else Color("f7f3ed"))
	# O que a opção selecionada FAZ: uma faixa larga sob os cartões, fonte grande e branca.
	var detail := String(absorb_options[clampi(absorb_index, 0, count - 1)].get("detail", ""))
	if detail != "":
		_absorb_panel.draw_multiline_string(hud.ui_font, Vector2(bounds.position.x + 16.0, bounds.position.y + 124.0),
				detail, HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 32.0, 13, 3, Color.WHITE)
	var hint := "Z / Enter: choose    Left / Right: select"
	if _absorb_reroll.is_valid():
		hint += "    R: reroll (HEART SCARAB x%d)" % int(SurvivalState.data().get("heart_scarab", 0))
	_draw_centered(_absorb_panel, bold, hint,
			bounds.get_center().x, bounds.end.y - 12.0, 10, Color("f7f3ed"))
	if _absorb_note != "":
		_draw_centered(_absorb_panel, bold, _absorb_note,
				bounds.get_center().x, bounds.end.y - 26.0, 10, Color("f5e08e"))


# ------------------------------------------------- 3 Continues (no stat loss)

func _play_death() -> void:
	# D-111: na luta-teste ninguém morre de verdade: tudo volta (menos itens) e o candidato vai embora.
	if duel:
		_finish_duel(false)
		return
	# Survival Mode: NUNCA chama ProgressStore.halve_gains() nem ProgressStore.add_death().
	var left := int(SurvivalState.data().get("continues", 0))
	_append_log("%s FELL." % _fallen.display_name)
	phase_text = "CONTINUE" if left > 0 else "SURVIVAL OVER"
	hud.mode = "death"
	hud.feedback = ""
	_refresh_all()

	_survival_gameover = (left <= 0)
	_show_continue_overlay(left)
	continue_prompt_open = true
	_continue_yes = false
	await continue_answered
	continue_prompt_open = false
	_hide_continue_overlay()

	if not _survival_gameover and _continue_yes:
		var remaining := SurvivalState.use_continue()
		_revive_party_for_continue()
		_append_log("CONTINUE USED (%d/%d left). Full HP/EN restored, stats kept!" % [remaining, SurvivalState.max_continues()])
		_event("CONTINUE  %d LEFT" % remaining)
		hud.mode = "busy"
		_refresh_all()
		if is_inside_tree():
			await run_battle()
		return

	var st := SurvivalState.data()
	SurvivalMeta.finish_run((st.get("defeated", []) as Array).size(),
			int(st.get("macca", 0)), int(st.get("continues", 0)), st)
	SurvivalState.clear()
	if is_inside_tree():
		_leave_after_death()


func _leave_after_death() -> void:
	left_to_title = true
	# D-185: a run acabou; uma batalha de outro modo não pode "voltar" para o mapa do Survival.
	if Engine.has_meta(DUNGEON_RETURN_META):
		Engine.remove_meta(DUNGEON_RETURN_META)
	if suppress_scene_change:
		return
	super._leave_after_death()


func answer_continue(yes: bool) -> void:
	if not continue_prompt_open:
		return
	_continue_yes = yes
	continue_answered.emit()


func _revive_party_for_continue() -> void:
	_fallen.current_hp = _fallen.stats.max_hp
	_fallen.current_en = _fallen.stats.max_en
	_fallen.burns.clear()
	_fallen.burn_power = 0
	_fallen.restore_sp()
	_fallen.es_begin_battle()
	for u in _members:
		u.current_hp = u.stats.max_hp
		u.burns.clear()
		u.burn_power = 0
		u.restore_sp()
		u.es_begin_battle()
	waiting_players.clear()
	_planned.clear()
	_planned_skills.clear()
	in_reaction = false
	_counter_resolved = false


func _show_continue_overlay(continues_left: int) -> void:
	_hide_continue_overlay()
	_continue_layer = CanvasLayer.new()
	_continue_layer.name = "ContinueLayer"
	_continue_layer.layer = 50
	add_child(_continue_layer)
	_continue_panel = Control.new()
	_continue_panel.name = "ContinueOverlay"
	_continue_panel.size = HUD_SCRIPT.SCREEN
	_continue_panel.draw.connect(_draw_continue_overlay.bind(continues_left))
	_continue_layer.add_child(_continue_panel)
	_continue_panel.queue_redraw()


func _hide_continue_overlay() -> void:
	if _continue_layer != null:
		_continue_layer.queue_free()
		_continue_layer = null
		_continue_panel = null


func _draw_continue_overlay(continues_left: int) -> void:
	if _continue_panel == null:
		return
	var s := HUD_SCRIPT.SCREEN
	_continue_panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.01, 0.02, 0.86))
	var box := Rect2(92, 126, 360, 164)
	_continue_panel.draw_rect(box, Color(0.06, 0.03, 0.05, 0.96))
	_continue_panel.draw_rect(box, Color(0.95, 0.90, 0.91, 0.7), false, 1.5)
	var font: Font = hud.ui_bold
	var regular: Font = hud.ui_font
	var cx := box.get_center().x
	if continues_left > 0:
		_draw_centered(_continue_panel, font, "%s DEFEATED" % SurvivalState.hero_name(), cx, box.position.y + 34, 18, Color("ff9a92"))
		_draw_centered(_continue_panel, font, "CONTINUE?  (%d/%d LEFT)" % [continues_left, SurvivalState.max_continues()], cx, box.position.y + 66, 15, Color("f5e08e"))
		_draw_centered(_continue_panel, regular, "Full HP & EN restored. All stats are kept.", cx, box.position.y + 96, 11, Color("f7f3ed"))
		_draw_centered(_continue_panel, font, "Z / Enter: CONTINUE     X / Esc: TITLE", cx, box.position.y + 136, 12, Color("81e6a8"))
	else:
		var st := SurvivalState.data()
		var def_n := (st.get("defeated", []) as Array).size()
		_draw_centered(_continue_panel, font, "SURVIVAL OVER", cx, box.position.y + 36, 18, Color("ff9a92"))
		_draw_centered(_continue_panel, font, "NO CONTINUES LEFT (0/%d)" % SurvivalState.max_continues(), cx, box.position.y + 66, 13, Color("f5e08e"))
		_draw_centered(_continue_panel, regular, "STRATUM %d/%d   Demons defeated: %d/%d   Macca: %dM" % [int(st.get("stratum", 1)), SurvivalStrata.COUNT, def_n, SurvivalData.DEMONS.size(), int(st.get("macca", 0))], cx, box.position.y + 98, 11, Color("f7f3ed"))
		_draw_centered(_continue_panel, font, "Z / Enter / X: RETURN TO TITLE", cx, box.position.y + 136, 12, Color("f7f3ed"))


static func _draw_centered(canvas: Control, f: Font, text: String, cx: float, y: float, px: int, color: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	canvas.draw_string(f, Vector2(cx - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


# ------------------------------------------------- Victory persistence (SurvivalState only)

func _show_result() -> void:
	if duel:
		_finish_duel(state.player_victory())
		return
	if fled_battle:
		_finish_flee()
		return
	var offer_ready := false
	if state.player_victory() and not _result_recorded:
		_result_recorded = true
		var reward := 0
		var s0 := SurvivalState.data()
		var run_seed := int(s0.get("seed", 1))
		var omen_level := int(s0.get("omen", 0))
		# D-073: GOLDEN CALF +50%; pacto MAMMON dobra.
		var macca_mult := 1.0
		if SurvivalRelics.party_has(s0, "mammon"):
			macca_mult = 2.0
		elif SurvivalRelics.party_has(s0, "macca_up"):
			macca_mult = 1.5
		# D-143 (2.4 GILDED x1,5 / 5.3 lua cheia +25%).
		macca_mult *= SurvivalFortune.macca_mult(int(s0.get("stratum", 1)), SurvivalFortune.moon_now(s0))
		var elite_beaten := false
		var warden_beaten := false
		var defeated_thieves: Array[int] = []
		for u in state.units:
			if not u.is_player and not u.fled and int(_gilded_stolen.get(u.id, 0)) > 0:
				defeated_thieves.append(int(String(u.id).trim_prefix("foe_")))
		SurvivalState.settle_gilded_theft(_gilded_theft_key, defeated_thieves)
		for i in encounter_ids.size():
			# A dupla tem uma recompensa e um selo.
			if _sanctuary_twins and i > 0:
				break
			var id := encounter_ids[i]
			var foe_id := StringName("foe_%d" % i)
			var foe_fled := false
			for u in state.units:
				if not u.is_player and u.id == foe_id:
					foe_fled = u.fled
					break
			if foe_fled:
				# D-143 (7.2): o tesouro que fugiu some do mapa sem render nada.
				if i == 0 and treasure_fight:
					SurvivalState.record_victory("", 0, encounter_instance)
					_append_log("The treasure demon got away.")
				elif _gilded_roles.get(foe_id, &"") == &"thief" and i == 0:
					# O ladrão some do mapa, mas não conta no CODEX nem devolve o saque.
					SurvivalState.record_victory("", 0, encounter_instance)
				continue
			# D-189: o ghoul vencido só sai do mapa (sem Macca nem CODEX).
			if SurvivalData.is_ghoul_id(id):
				SurvivalState.record_victory("", 0,
						encounter_instance if i == 0 else String(s0.get("encounter_ghoul", "")))
				continue
			var def := SurvivalData.demon_by_id(id)
			var gain := int(def.get("macca", 25))
			var check_id := encounter_instance if i == 0 else id
			if SurvivalData.is_elite(run_seed, check_id, omen_level):
				gain *= 2
				elite_beaten = true
			if SurvivalStrata.is_warden(check_id):
				gain *= 2
				warden_beaten = true
			gain = int(round(float(gain) * macca_mult))
			var recovered := GILDED_RULES.recovered_stolen(int(_gilded_stolen.get(foe_id, 0)), false)
			if recovered > 0:
				_append_log("Recovered %d stolen MACCA from %s." % [recovered, String(def.get("name", id))])
				_event("+%d RECOVERED" % recovered)
			reward += gain
			# D-107: um grupo de humanos conta como uma derrota só, no id do grupo do mapa.
			# D-129: Floater Eyes rendem Macca sem entrar em defeated/CODEX.
			# D-230: Animais rendem Macca em dobro (elite) sem entrar em defeated/CODEX (só os 34 demônios).
			var record_id := "" if (SurvivalData.is_floater_eye_id(id) or SurvivalData.is_animal_id(id)) else (SurvivalData.human_group_of(id) if SurvivalData.is_human_id(id) else id)
			if _sanctuary_twins:
				record_id = SurvivalData.SANCTUARY_TWINS
			var inst_id := encounter_instance if i == 0 else record_id
			SurvivalState.record_victory(record_id, gain, inst_id)
		var skill_names: Array[String] = []
		for sk in _fallen.skills:
			skill_names.append(String(sk))
		# D-073 MANNA JAR: cura pós-vitória de 15 HP em cada aliado.
		var bonus_heal := 15 if SurvivalRelics.party_has(s0, "victory_heal") else 0
		SurvivalState.patch({
			"fallen_hp": clampi(_fallen.current_hp + bonus_heal, 1, _fallen.stats.max_hp),
			"fallen_en": clampi(_fallen.current_en, 0, _fallen.stats.max_en),
			"gains": _progress_gains.duplicate(true),
			"skills": skill_names,
			"absorbs": _absorb_counts.duplicate(true),
			"encounter_ghoul": "",
			"battles": int(s0.get("battles", 0)) + 1,
		})
		# D-070: elite deixa 1 relíquia; guardião deixa escolher 1 entre 3 (no mapa).
		var meta_unlocked: Array = SurvivalMeta.data().get("unlocked", [])
		var loot_rng := RandomNumberGenerator.new()
		loot_rng.seed = absi(run_seed + int(SurvivalState.data().get("battles", 0)) * 6151) % 2147483647
		if warden_beaten:
			var offer := SurvivalRelics.roll(loot_rng, SurvivalState.data().get("relics", []), meta_unlocked, 3)
			SurvivalState.patch({"pending_relic_choice": offer})
			if not offer.is_empty():
				_append_log("WARDEN DOWN: choose a relic in the arena.")
		if elite_beaten:
			var drop := SurvivalRelics.roll(loot_rng, SurvivalState.data().get("relics", []), meta_unlocked, 1)
			if not drop.is_empty():
				loot_relic = drop[0]
				SurvivalState.grant_relic(loot_relic)
				SurvivalState.patch({"last_loot": loot_relic})
				_append_log("RELIC FOUND: %s." % SurvivalRelics.name_of(loot_relic))
				_event("RELIC: %s" % NameCase.of(SurvivalRelics.name_of(loot_relic)))
		reward += _fortune_rewards(macca_mult, meta_unlocked, loot_rng)
		# D-111: aliados (HP/EN/PP, caídos) e crescimento a cada 2 lutas; depois a oferta ao vencer.
		_store_members(bonus_heal, s0)
		_grow_members()
		_grow_hero()
		Engine.set_meta(DUNGEON_RETURN_META, SurvivalData.BATTLE_SCENE if next_wave else SurvivalData.WORLD_SCENE)
		_append_log("Earned +%d MACCA (total %dM)." % [reward, int(SurvivalState.data().macca)])
		_event("+%d MACCA" % reward)
		offer_ready = true
	if offer_ready:
		await _offer_flow()
		if not is_inside_tree():
			return
	super._show_result()
	if hud != null:
		hud.feedback = "Wave cleared. Z / Enter: the next challenger." if next_wave else "Battle finished. Z / Enter: return to the Survival Arena."


## D-143: prêmios do tesouro (7.3), do mímico (3.5) e do desafio (3.3). Devolve a Macca extra.
func _fortune_rewards(macca_mult: float, meta_unlocked: Array, loot_rng: RandomNumberGenerator) -> int:
	var s := SurvivalState.data()
	var run_seed := int(s.get("seed", 1))
	var stratum := int(s.get("stratum", 1))
	var extra := 0
	if treasure_fight:
		var foe_fled := false
		for u in state.units:
			if not u.is_player and u.race == &"treasure":
				foe_fled = u.fled
		if not foe_fled:
			var drop: Array[String] = []
			if loot_rng.randf() >= 0.5:
				drop = SurvivalRelics.roll(loot_rng, s.get("relics", []), meta_unlocked, 1)
			if not drop.is_empty():
				SurvivalState.grant_relic(drop[0])
				SurvivalState.patch({"last_loot": drop[0]})
				_append_log("TREASURE: relic %s." % SurvivalRelics.name_of(drop[0]))
				_event("RELIC: %s" % NameCase.of(SurvivalRelics.name_of(drop[0])))
			else:
				extra = int(round(float(SurvivalFortune.stratum_avg_macca(stratum) * SurvivalFortune.TREASURE_MACCA_MULT) * macca_mult))
				SurvivalState.patch({"macca": int(SurvivalState.data().macca) + extra})
				_append_log("TREASURE: +%dM." % extra)
	var extra_info: Dictionary = s.get("encounter_extra", {})
	if mimic_fight and extra_info.has("mimic_chest"):
		var cid := String(extra_info.mimic_chest)
		var loot := SurvivalProps.roll_chest_loot(run_seed, stratum, {"id": cid, "tier": "rare"},
				SurvivalState.data().get("relics", []), meta_unlocked)
		SurvivalState.open_chest(cid, loot)
		_append_log("MIMIC: %s" % String(loot.summary))
	var ch: Dictionary = s.get("challenge", {})
	if challenge_fight and not ch.is_empty():
		var wave := int(ch.get("wave", 0)) + 1
		var waves: Array = ch.get("waves", [])
		if wave < waves.size():
			# 3.3: a próxima luta começa direto, sem voltar ao mapa nem recuperar HP.
			SurvivalState.patch({"challenge": {"id": String(ch.id), "wave": wave, "waves": waves},
				"encounter_id": String(waves[wave]), "encounter_instance": "%s@challenge%d" % [String(waves[wave]), wave]})
			_append_log("CHALLENGE: wave %d of %d is coming." % [wave + 1, waves.size()])
			next_wave = true
		else:
			var done: Array = (SurvivalState.data().get("rooms_done", []) as Array).duplicate()
			if not done.has(String(ch.id)):
				done.append(String(ch.id))
			var drop := SurvivalRelics.roll(loot_rng, SurvivalState.data().get("relics", []), meta_unlocked, 1)
			SurvivalState.patch({"challenge": {}, "rooms_done": done})
			if not drop.is_empty():
				SurvivalState.grant_relic(drop[0])
				SurvivalState.patch({"last_loot": drop[0]})
				_append_log("CHALLENGE CLEARED: relic %s." % SurvivalRelics.name_of(drop[0]))
				_event("RELIC: %s" % NameCase.of(SurvivalRelics.name_of(drop[0])))
	SurvivalState.patch({"encounter_extra": {}})
	return extra


func _finish_flee() -> void:
	if not _result_recorded:
		_result_recorded = true
		SurvivalState.settle_gilded_theft(_gilded_theft_key, [])
		var s0 := SurvivalState.data()
		var skill_names: Array[String] = []
		for sk in _fallen.skills:
			skill_names.append(String(sk))
		SurvivalState.patch({
			"fallen_hp": clampi(_fallen.current_hp, 1, _fallen.stats.max_hp),
			"fallen_en": clampi(_fallen.current_en, 0, _fallen.stats.max_en),
			"gains": _progress_gains.duplicate(true),
			"skills": skill_names,
			"absorbs": _absorb_counts.duplicate(true),
		})
		_store_members(0, s0)
		SurvivalState.stun_enemy(encounter_instance, 3)
		# D-189: o ghoul que morreu antes da fuga sai do mapa; o vivo fica atordoado junto.
		var ghoul_instance := String(s0.get("encounter_ghoul", ""))
		if not ghoul_instance.is_empty():
			if _living_ghoul() == null:
				SurvivalState.record_victory("", 0, ghoul_instance)
			else:
				SurvivalState.stun_enemy(ghoul_instance, 3)
			SurvivalState.patch({"encounter_ghoul": ""})
		Engine.set_meta(DUNGEON_RETURN_META, SurvivalData.WORLD_SCENE)
	super._show_result()
	if hud != null:
		hud.feedback = "Escaped! Z / Enter: return to the dungeon."

# ------------------------------------------------- D-111: aliados (grupo, AUTO, PARTY, oferta, luta-teste)

## Fallen + aliados de pé desta luta, na ordem dos painéis.
func heroes() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = [_fallen]
	out.append_array(_members)
	return out


## [unidade, relíquias] do Fallen e de cada aliado da luta (as relíquias valem para quem as usa).
func _relic_pairs() -> Array:
	var s := SurvivalState.data()
	var out: Array = [[_fallen, s.get("fallen_relics", [])]]
	for u in _members:
		var m := SurvivalState.find_member(String(_member_uid.get(u.id, "")))
		out.append([u, m.get("relics", [])])
	return out


func _unit_from_member(m: Dictionary, slot: int, s: Dictionary) -> BattleUnit:
	var st := SurvivalState.member_stats(m)
	var u := BattleUnit.new(StringName("ally_%d" % slot), String(m.name), st, true)
	u.set_meta("ally_id", String(m.id))
	u.set_meta("ally_kind", String(m.kind))
	u.tzaraat = bool(m.get("tzaraat", false))  # D-147: desligado até a D-226 infectar a Yoch
	u.sprite_path = String(m.get("picture", ""))
	var skills: Array[StringName] = []
	for sk in m.get("skills", []):
		skills.append(StringName(String(sk)))
	if SurvivalAllies.prays(m):
		u.race = &"human"
		var pp := int(m.get("pp", 0))
		_saved_pp[String(m.uid)] = pp
		# ARK SHARD: o Yoch começa a luta com +2 PP.
		if String(m.kind) == "yoch" and SurvivalRelics.party_has(s, "yoch_pp"):
			pp += 2
		u.start_praying(clampi(pp, 0, PrayerBook.MAX_PP))
		u.set_meta("spells", (m.get("spells", []) as Array).duplicate())
		# Em AUTO a IA ganha PP com PRAY (em MANUAL, PRAY é o comando do herói).
		if AllyAI.is_auto(AllyAI.profile_of(m)):
			_add_auto_prayers(u, skills)
	else:
		u.current_en = clampi(int(m.get("en", st.max_en)), 0, st.max_en)
	u.skills = skills
	u.current_hp = SurvivalState.member_hp(m)
	u.restore_sp()
	u.es_begin_battle()
	if String(m.kind) == "fallen":
		# D-205: o Fallen aliado absorve e, como o principal, perde SP ao usar item.
		u.can_absorb = true
		u.pays_item_sp = true
	if String(m.kind) == "anubis":
		u.set_meta("souls", (m.get("souls", []) as Array).duplicate(true))
		u.damaged.connect(_on_anpu_damaged.bind(u))
	return u


## D-205: o uid da ficha salva de quem usa o DUAT (o Anpu principal usa HERO_UID).
func member_uid_of(unit: BattleUnit) -> String:
	if unit == _fallen and SurvivalState.anpu_run():
		return SurvivalState.HERO_UID
	return String(_member_uid.get(unit.id, ""))


## D-205: o Anpu principal cresce como os aliados (a cada 2 lutas terminadas de pé).
func _grow_hero() -> void:
	if not SurvivalState.anpu_run() or not _fallen.is_alive():
		return
	var s := SurvivalState.data()
	var rng_hero := RandomNumberGenerator.new()
	rng_hero.seed = absi(int(s.get("seed", 1)) + int(s.get("battles", 0)) * 1_299_709 + 7_907) % 2147483647
	var m := SurvivalState.hero_member()
	var g := SurvivalAllies.grow(m, rng_hero)
	var changes := {"fights": int(m.fights)}
	if not g.is_empty():
		changes.merge({"stats": m.stats, "hp": int(m.hp), "en": int(m.en)})
	SurvivalState.update_member(SurvivalState.HERO_UID, changes)
	if not g.is_empty():
		var toast: Array = (SurvivalState.data().get("growth_toast", []) as Array).duplicate()
		toast.append(SurvivalAllies.growth_line(m, g))
		SurvivalState.patch({"growth_toast": toast})


## D-111: o Yoch tem sempre o mesmo SP do principal; quando o Fallen absorve, a ficha dele sobe junto.
func _follow_fallen_with_yoch(fallen_sp_before: int) -> void:
	var now := _fallen.stats.sp_value()
	if now == fallen_sp_before:
		return
	for u in _members:
		if String(u.get_meta("ally_kind", "")) != "yoch":
			continue
		var m := SurvivalState.find_member(String(_member_uid.get(u.id, "")))
		var old := SurvivalAllies.member_stats(m, fallen_sp_before)
		var new := SurvivalAllies.member_stats(m, now)
		var base_before := u.sp_base()
		for k in SurvivalAllies.STAT_KEYS:
			u.stats.set(k, int(u.stats.get(k)) + int(new.get(k)) - int(old.get(k)))
		if u.is_alive():
			u.current_hp = clampi(u.current_hp + new.max_hp - old.max_hp, 1, u.stats.max_hp)
		u.add_sp(u.sp_base() - base_before)


func temperament_of(unit: BattleUnit) -> String:
	if unit != null and unit.race == &"floater_eye":
		return "support"
	if unit != null and String(unit.get_meta("ally_kind", "")) == "fallen":
		return SurvivalData.FALLEN_ALLY_TEMPERAMENT
	if unit != null and unit.has_meta("human_temperament"):
		return String(unit.get_meta("human_temperament"))
	if unit != null and unit.has_meta("ally_id"):
		return SurvivalStrata.temperament(String(unit.get_meta("ally_id")))
	return SurvivalStrata.temperament(encounter_instance if _sanctuary_twins else String(unit.kind))


# ---- AUTO: perfis táticos de IA aliada (D-111 / D-224; sem barra, sem reação)

func profile_of_unit(unit: BattleUnit) -> String:
	if unit == null:
		return AllyAI.MANUAL
	if _profiles.has(unit.id):
		return String(_profiles[unit.id])
	if _auto.has(unit.id):
		return AllyAI.BALANCED
	return AllyAI.MANUAL


func is_auto(unit: BattleUnit) -> bool:
	return unit != null and (_auto.has(unit.id) or AllyAI.is_auto(profile_of_unit(unit)))


## Aliado em AUTO só direciona buff para aliado quando AllyAI informa o alvo explicitamente.
func _chooses_buff_ally(unit: BattleUnit) -> bool:
	return super._chooses_buff_ally(unit) and not is_auto(unit)


func _player_turn(unit: BattleUnit) -> void:
	if is_auto(unit):
		await _auto_turn(unit)
		return
	await super._player_turn(unit)


func is_no_kill_active(unit: BattleUnit = null) -> bool:
	return SurvivalState.ai_no_kill() or (unit != null and profile_of_unit(unit) == AllyAI.SPARE)


## D-224 / D-225: turno do aliado em AUTO guiado pelo perfil tático + intents/leader/extra/NO KILL.
func _auto_turn(unit: BattleUnit) -> void:
	_turn_passed = false
	active_actor = unit
	action_attacker = unit
	action_defender = null
	_clear_roles()
	var profile := profile_of_unit(unit)
	var global_nk := SurvivalState.ai_no_kill()
	var nk_note := " [NO KILL]" if global_nk and profile != AllyAI.SPARE else ""
	_append_log("%s (AUTO) [%s]%s: %d acts available." % [unit.display_name, AllyAI.short_label(profile), nk_note, unit.acts_available])
	_event("%s's turn (AUTO: %s%s)." % [short_name(unit), AllyAI.short_label(profile), nk_note])
	_refresh_all()
	_auto_actor = unit
	var guard := 0
	var defended_this_turn := false
	while unit.is_alive() and not state.is_over() and unit.acts_available > 0 and guard < 8:
		guard += 1
		var no_kill := is_no_kill_active(unit)
		BattleUnit.enemy_hp_floor = 1 if no_kill else 0
		if SurvivalDuat.is_anpu(unit) and await duat.auto_action(unit, profile, no_kill):
			BattleUnit.enemy_hp_floor = 0
			if not is_inside_tree():
				return
			await _pause_result()
			if not is_inside_tree():
				return
			continue
		var ai_ctx := {
			"intents": intents,
			"leader_target": _leader_target if (_leader_target != null and _leader_target.is_alive()) else null,
			"no_kill": global_nk,
		}
		var act := AllyAI.choose_action(profile, unit, hud.players, hud.opponents, temperament_of(unit), defended_this_turn, unit.is_silenced(), ai_ctx)
		var act_kind := String(act.get("kind", "fallback"))
		if act_kind == "fallback":
			var skill := temperament_pick(unit, mini(2, unit.acts_available))
			if unit.is_soul and skill in [&"flee", &"rest"]:
				BattleUnit.enemy_hp_floor = 0
				_execute_rest(unit, false)
				waiting_players[unit.id] = true
				break
			var detail := {} if skill == &"" else {"skill": skill, "extra": 0}
			var target: BattleUnit = null
			if skill == &"" or String(SkillBook.def(skill).get("kind", "")) == "strike":
				target = _auto_target(unit)
				if target == null:
					BattleUnit.enemy_hp_floor = 0
					break
			var done_fb: bool = await _execute_command(unit, FIGHT, false, false, detail, target)
			BattleUnit.enemy_hp_floor = 0
			if not is_inside_tree():
				return
			if not done_fb:
				break
			await _pause_result()
			if not is_inside_tree():
				return
			if unit.is_soul:
				waiting_players[unit.id] = true  # D-204: uma ação por round
				break
			continue
		var done: bool = await _run_auto_action(unit, act)
		BattleUnit.enemy_hp_floor = 0
		if not is_inside_tree():
			return
		if not done:
			break
		if act_kind == "defend":
			defended_this_turn = true
		if act_kind == "pass" or act_kind == "rest":
			await _pause_result()
			if not is_inside_tree():
				return
			if unit.is_soul:
				waiting_players[unit.id] = true
			break
		await _pause_result()
		if not is_inside_tree():
			return
		if unit.is_soul:
			waiting_players[unit.id] = true  # D-204: uma ação por round
			break
	BattleUnit.enemy_hp_floor = 0
	_auto_actor = null
	_refresh_all()


func _run_auto_action(unit: BattleUnit, act: Dictionary) -> bool:
	match String(act.get("kind", "")):
		"pass":
			if unit.is_soul:
				return _execute_rest(unit, false)
			return _execute_pass(unit)
		"rest":
			return _execute_rest(unit, false)
		"defend":
			return await _execute_command(unit, "DEFEND", false, false)
		"attack":
			var target: BattleUnit = act.get("target")
			if target == null:
				target = _auto_target(unit)
			if target == null:
				return false
			return await _execute_command(unit, FIGHT, false, false, {}, target)
		"skill":
			var skill: StringName = act.skill
			var sk_extra := maxi(0, int(act.get("extra", 0)))
			var detail := {"skill": skill, "extra": sk_extra}
			if act.has("ally") and act.get("ally") != null:
				detail["ally"] = act.get("ally")
			if act.has("second") and act.get("second") != null:
				detail["second"] = act.get("second")
			var sk_target: BattleUnit = act.get("target")
			return await _execute_command(unit, FIGHT, false, false, detail, sk_target)
		"prayer":
			var pid: StringName = act.pray
			if pid == PrayerBook.PRAY:
				return await _execute_command(unit, "PRAY", false, false, {"pray": PrayerBook.PRAY})
			var pr_extra := maxi(0, int(act.get("extra", 0)))
			var pp_cost := 0 if PrayerBook.uses_en(pid, unit) else PrayerBook.base_cost(pid) + pr_extra
			if pp_cost > 0:
				if unit.current_pp < pp_cost:
					return false
				unit.change_pp(-pp_cost)
			var pr_target: BattleUnit = act.get("target")
			if pr_target == null:
				pr_target = unit
			var pr_detail := {"pray": pid, "target": pr_target, "extra": pr_extra, "paid": pp_cost, "owed": 0}
			return await _execute_command(unit, "PRAY", false, false, pr_detail)
	return false


## Alvo da IA do aliado: TAUNT primeiro; HUNTER persegue o inimigo com menos HP; os outros, o de mais SP.
func _auto_target(unit: BattleUnit) -> BattleUnit:
	var foes: Array = []
	for u in state.units:
		if not u.is_player and u.is_alive():
			foes.append(u)
	if foes.is_empty():
		return null
	var taunter := SkillFx.taunter(foes)
	if taunter != null:
		return taunter
	var best: BattleUnit = foes[0]
	var hunter := temperament_of(unit) == "hunter"
	for f in foes:
		var foe: BattleUnit = f
		if hunter:
			if float(foe.current_hp) / float(maxi(1, foe.stats.max_hp)) < float(best.current_hp) / float(maxi(1, best.stats.max_hp)):
				best = foe
		elif foe.current_sp > best.current_sp:
			best = foe
	return best


func _wait_target(side: String = "enemy") -> BattleUnit:
	if _auto_actor != null:
		if side == "any" or _target_filter_skill != &"":
			var prev_side := target_side
			target_side = side
			var pool := target_units()
			target_side = prev_side
			var ordered: Array[BattleUnit] = []
			for u in pool:
				if not u.is_player:
					ordered.append(u)
			for u in pool:
				if u.is_player:
					ordered.append(u)
			for u in ordered:
				if u != null and u.is_alive() and _target_ok(u):
					return u
			return null
		return _weakest_ally(_auto_actor) if side == "player" else _auto_target(_auto_actor)
	return await super._wait_target(side)


func _attack_timing(attacker: BattleUnit, defender: BattleUnit, duration: float, auto_hit: bool = false, chain: bool = false) -> int:
	var result: int
	if is_auto(attacker):
		attack_result = _ai_roll(attacker, defender)
		result = attack_result
	else:
		result = await super._attack_timing(attacker, defender, duration, auto_hit, chain)
	# D-204: o bote da alma, e o do inimigo contra ela; o dano entra no instante do corte.
	if attacker.is_soul:
		await egyptian_fx.wait_age(egyptian_fx.play_soul_attack(attacker, defender), DuatFX.SOUL_HIT)
	elif defender.is_soul:
		await egyptian_fx.wait_age(egyptian_fx.play_foe_hits_soul(attacker, defender), DuatFX.SOUL_HIT)
	return result


func _skill_attack_timing(attacker: BattleUnit, defender: BattleUnit, marks: Array[float], auto_hit: bool) -> Array[int]:
	if is_auto(attacker):
		var results: Array[int] = []
		for _m in marks:
			results.append(_ai_roll(attacker, defender))
		attack_result = results[0] if not results.is_empty() else BattleMath.RhythmResult.MISS
		return results
	return await super._skill_attack_timing(attacker, defender, marks, auto_hit)


## O contra-ataque inimigo pede a barra do herói: um aliado em AUTO não joga barra nenhuma.
func _enemy_counter_roll(enemy: BattleUnit) -> bool:
	if _auto_actor != null:
		return false
	var counters := super._enemy_counter_roll(enemy)
	if AITrace.enabled:
		AITrace.record_counter(self, enemy, counters)
	return counters


## Ra'am de um aliado em AUTO também não abre contra-ataque em barra dupla.
func _enemy_raam_counter_roll(enemy: BattleUnit) -> bool:
	if _auto_actor != null:
		return false
	return super._enemy_raam_counter_roll(enemy)


## Aliado em AUTO nunca reage.
func eligible_reactors() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u in super.eligible_reactors():
		if not is_auto(u):
			out.append(u)
	return out


func select_reactor(index: int) -> void:
	if index >= 0 and index < hud.players.size() and is_auto(hud.players[index]):
		return
	super.select_reactor(index)


## SANVERIM de um herói cega um inimigo (a regra base é a do inimigo, que cega um herói).
func _enemy_prayer(unit: BattleUnit, skill: StringName) -> void:
	if not unit.is_player or not bool(SkillFx.fx_of(skill).get("blind", false)):
		super._enemy_prayer(unit, skill)
		return
	var seen: BattleUnit = null
	for foe in hud.opponents:
		if foe.is_alive() and not foe.has_status(&"blind") and (seen == null or foe.current_sp > seen.current_sp):
			seen = foe
	if seen == null:
		seen = _auto_target(unit)
	if seen != null:
		if not seen.haganah.is_empty():
			_append_log("%s's shield blocks SANVERIM." % seen.display_name)
			_event("%s  RESISTS BLIND" % short_name(seen))
		else:
			SkillFx.apply_status(seen, &"blind", SkillFx.BLIND_ROUNDS)
			if prayer != null:
				prayer.fx.play_sanverim(seen)
			_append_log("%s is blinded by %s." % [seen.display_name, unit.display_name])
			_event("%s  BLIND" % short_name(seen))
	hud.message = "%s USES %s" % [short_name(unit), SkillBook.display_name(skill)]
	_refresh_all()


# ---- PARTY: status, bolsa e MANUAL/AUTO (comando do Fallen, não gasta ato)

signal party_closed
var party_open := false
var party_index := 0
var _party_layer: CanvasLayer
var _party_panel: Control
var _mode_before_panel := "busy"


func _immediate_command(unit: BattleUnit, command: String) -> bool:
	if command == "DUAT":
		if unit.is_silenced():
			_silence_fail(unit)
			return true
		if await duat.open(unit) and is_inside_tree():
			await _pause_result()
		return true
	if command != "PARTY" or not unit.is_fallen:
		return false
	await open_party()
	return true


# ------------------------------------------------- D-204: DUAT e almas

var duat := SurvivalDuat.new(self)
## O cursor está escolhendo o alvo do MUT.
var mut_targeting := false
var _duat_menu := {}


func plan_row_disabled(index: int) -> bool:
	if hud != null and hud.mode == "plan" and index >= 0 and index < _plan_options.size() \
			and _plan_options[index] == "DUAT" and active_actor != null and active_actor.is_silenced():
		return true
	return super.plan_row_disabled(index)


## Menu do Duat (e a lista de almas) na mesma barra dos itens. Devolve a linha ou -1.
func duat_pick(labels: Array[String], infos: Array[String], why: Array[String], souls: Array) -> int:
	await _flush_log()
	_duat_menu = {"infos": infos, "why": why, "souls": souls}
	item_ids.assign(labels)
	hud.command_options = labels
	hud.command_index = 0
	hud.mode = "item"
	hud.feedback = "Z: confirm | X: back"
	_item_choice = -2
	_refresh_all()
	await item_chosen
	hud.mode = "busy"
	var choice := _item_choice
	_duat_menu = {}
	return choice if choice >= 0 else -1


func menu_row_disabled(index: int) -> bool:
	if _duat_menu.is_empty():
		return false
	var why: Array = _duat_menu.why
	return index >= 0 and index < why.size() and String(why[index]) != ""


## Ficha da alma sob o cursor ({} fora da lista de almas).
func duat_sheet() -> Dictionary:
	var souls: Array = _duat_menu.get("souls", [])
	return souls[hud.command_index] if hud.command_index >= 0 and hud.command_index < souls.size() else {}


func mut_can_take(foe: BattleUnit) -> bool:
	return SurvivalDuat.mut_eligible(foe)


func _mut_refusal(foe: BattleUnit) -> void:
	var line := "MUT needs less than 1/4 HP. %s %d/%d." % [short_name(foe), foe.current_hp, foe.stats.max_hp] \
			if SurvivalDuat.mut_race_ok(foe) else "MUT cannot take %s." % short_name(foe)
	_event(line)
	_flash_feedback("MUT")


func pick_mut_target() -> BattleUnit:
	mut_targeting = true
	var foe: BattleUnit = await _wait_target("enemy")
	mut_targeting = false
	if foe == null:
		return null
	if not SurvivalDuat.mut_eligible(foe):
		_mut_refusal(foe)
		return null
	return foe


func submit_target(index: int) -> void:
	if mut_targeting and hud.mode == "target" and index >= 0 and index < hud.opponents.size() \
			and hud.opponents[index].is_alive() and not SurvivalDuat.mut_eligible(hud.opponents[index]):
		hud.target = index
		_mut_refusal(hud.opponents[index])
		return
	super.submit_target(index)


## Um aliado tentou mirar numa alma.
func soul_refuses(soul: BattleUnit) -> void:
	egyptian_fx.play_ally_tries(soul)
	_event("Cannot target a soul.")


## A alma entra na luta (e na ordem do round) e passa a ser vigiada.
func join_soul(soul: BattleUnit, owner: BattleUnit) -> void:
	state.join_now(soul)
	if is_auto(owner):
		_apply_profile(soul, profile_of_unit(owner))
	soul.damaged.connect(_on_soul_damaged.bind(soul))
	_refresh_all()


func _on_soul_damaged(_applied: int, soul: BattleUnit) -> void:
	if not soul.is_alive():
		egyptian_fx.play_soul_fall(soul)
		_tell_soul_gone.call_deferred(soul)


func _tell_soul_gone(soul: BattleUnit) -> void:
	_append_log("%s soul falls." % soul.display_name)
	_event("%s soul falls." % short_name(soul))


## Se o Anpu cai, as almas em campo somem com ele.
func _on_anpu_damaged(_applied: int, anpu: BattleUnit) -> void:
	if anpu.is_alive():
		return
	for soul in duat.summons():
		if soul.get_meta("owner", &"") == anpu.id:
			soul.current_hp = 0
			egyptian_fx.play_soul_fall(soul)
			_tell_soul_gone.call_deferred(soul)


func open_party() -> void:
	party_open = true
	party_index = 0
	_mode_before_panel = hud.mode
	hud.mode = "party"
	_party_layer = CanvasLayer.new()
	_party_layer.layer = 61
	_party_panel = Control.new()
	_party_panel.name = "PartyPanel"
	_party_panel.size = HUD_SCRIPT.SCREEN
	_party_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_panel.draw.connect(_draw_party)
	_party_layer.add_child(_party_panel)
	add_child(_party_layer)
	await party_closed
	if _party_layer != null:
		_party_layer.queue_free()
	_party_layer = null
	_party_panel = null
	party_open = false
	hud.mode = "busy"
	_refresh_all()


## Linhas do painel: o Fallen e cada aliado do grupo (os caídos aparecem como DOWN).
func party_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{"uid": "", "name": SurvivalState.hero_name(), "unit": _fallen}]
	for m in SurvivalState.party():
		var unit: BattleUnit = null
		for u in _members:
			if String(_member_uid.get(u.id, "")) == String(m.uid):
				unit = u
		rows.append({"uid": String(m.uid), "name": String(m.name), "unit": unit, "member": m})
	return rows


func set_member_auto(uid: String, on: bool) -> void:
	if on:
		var m := SurvivalState.find_member(uid)
		set_member_profile(uid, AllyAI.last_auto_of(m))
	else:
		set_member_profile(uid, AllyAI.MANUAL)


func set_member_profile(uid: String, profile: String) -> void:
	var prof := profile if AllyAI.is_valid(profile) else AllyAI.MANUAL
	var on := AllyAI.is_auto(prof)
	var changes := {"auto": on, "ai_profile": prof}
	if on:
		changes["last_auto_profile"] = prof
	SurvivalState.update_member(uid, changes)
	for u in _members:
		if String(_member_uid.get(u.id, "")) != uid:
			continue
		_apply_profile(u, prof)
		# D-204: as almas seguem o modo e perfil do Anpu.
		for soul in duat.summons():
			if soul.get_meta("owner", &"") == u.id:
				_apply_profile(soul, prof)
	if _party_panel != null:
		_party_panel.queue_redraw()


func cycle_member_profile(uid: String, delta: int = 1) -> void:
	var m := SurvivalState.find_member(uid)
	if m.is_empty():
		return
	set_member_profile(uid, AllyAI.next_profile(AllyAI.profile_of(m), delta))


func _apply_profile(u: BattleUnit, profile: String) -> void:
	var prof := profile if AllyAI.is_valid(profile) else AllyAI.MANUAL
	if AllyAI.is_auto(prof):
		_profiles[u.id] = prof
		_apply_auto(u, true)
	else:
		_profiles.erase(u.id)
		_apply_auto(u, false)


func _apply_auto(u: BattleUnit, on: bool) -> void:
	if on:
		_auto[u.id] = true
		if not _profiles.has(u.id):
			_profiles[u.id] = AllyAI.BALANCED
		if u.prays and not u.has_meta("auto_added"):
			_add_auto_prayers(u, u.skills)
	else:
		_auto.erase(u.id)
		_profiles.erase(u.id)
		if u.prays:
			for sk in u.get_meta("auto_added", []):
				u.skills.erase(sk)
			u.remove_meta("auto_added")


func overlay_key(keycode: int) -> void:
	if offer_open:
		if offer_pick:
			_offer_pick_key(keycode)
			return
		match keycode:
			KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if SurvivalState.has_room():
					answer_offer(true)
				else:
					# Grupo e reserva cheios: escolhe quem sai para o novato entrar.
					offer_pick = true
					offer_pick_index = 0
					offer_pick_target = ""
					if _offer_panel != null:
						_offer_panel.queue_redraw()
			KEY_X, KEY_ESCAPE: answer_offer(false)
		return
	if not party_open:
		return
	var rows := party_rows()
	var row: Dictionary = rows[clampi(party_index, 0, rows.size() - 1)]
	match keycode:
		KEY_UP:
			party_index = posmod(party_index - 1, rows.size())
		KEY_DOWN:
			party_index = posmod(party_index + 1, rows.size())
		KEY_LEFT:
			if not String(row.uid).is_empty():
				cycle_member_profile(String(row.uid), -1)
		KEY_RIGHT:
			if not String(row.uid).is_empty():
				cycle_member_profile(String(row.uid), 1)
		KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not String(row.uid).is_empty():
				set_member_auto(String(row.uid), not bool((row.member as Dictionary).get("auto", false)))
		KEY_N:
			SurvivalState.set_ai_no_kill(not SurvivalState.ai_no_kill())
		KEY_X, KEY_ESCAPE:
			party_closed.emit()
			return
	if _party_panel != null:
		_party_panel.queue_redraw()


## Cada aliado ocupa PARTY_ROW_H: nome/perfil, HP-EN-SP, atributos e efeitos ativos.
const PARTY_BOUNDS := Rect2(40, 44, 464, 330)
const PARTY_ROW_H := 56.0


## Atributos de combate com os efeitos aplicados; verde se subiram, vermelho se caíram.
func _draw_party_attributes(unit: BattleUnit, regular: Font, bold: Font, x: float, baseline: float) -> void:
	var cells := [
		["ATK", int(round(unit.effective_atk())), unit.stats.atk],
		["MAK", int(round(unit.effective_mak())), unit.stats.mak],
		["DEF", unit.effective_def(), unit.stats.defense],
		["MEF", unit.effective_mef(), unit.stats.mef],
		["AGI", unit.effective_agi(), unit.stats.agi],
	]
	var cx := x
	for c in cells:
		var ink := Color("f7f3ed")
		if int(c[1]) > int(c[2]):
			ink = StatusIcons.UP_INK
		elif int(c[1]) < int(c[2]):
			ink = StatusIcons.DOWN_INK
		var label := "%s " % String(c[0])
		_party_panel.draw_string(regular, Vector2(cx, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("9a96a0"))
		cx += regular.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var val := "%d" % int(c[1])
		_party_panel.draw_string(bold, Vector2(cx, baseline), val, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink)
		cx += bold.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 12.0


## Efeitos ativos (os mesmos rótulos das etiquetas da luta); o que não couber vira "+N".
func _draw_party_effects(unit: BattleUnit, regular: Font, bold: Font, x: float, baseline: float, max_w: float) -> void:
	var icons := StatusIcons.of(unit)
	if icons.is_empty():
		_party_panel.draw_string(regular, Vector2(x, baseline), "No active effects", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("9a96a0"))
		return
	var cx := x
	for i in icons.size():
		var text := StatusIcons.text_for(icons[i], StatusIcons.Density.FULL)
		var w := bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var more_w := bold.get_string_size("+%d" % (icons.size() - i), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		if cx + w > x + max_w or (i < icons.size() - 1 and cx + w + 10.0 + more_w > x + max_w):
			_party_panel.draw_string(bold, Vector2(cx, baseline), "+%d" % (icons.size() - i), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, StatusIcons.MORE_TEXT)
			return
		var ink: Color = StatusIcons.TEXT_INKS.get(int(icons[i].kind), StatusIcons.MORE_TEXT)
		_party_panel.draw_string(bold, Vector2(cx, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink)
		cx += w + 10.0


func _draw_party() -> void:
	if _party_panel == null:
		return
	var b := PARTY_BOUNDS
	_party_panel.draw_rect(Rect2(Vector2.ZERO, HUD_SCRIPT.SCREEN), Color(0.02, 0.01, 0.03, 0.72))
	_party_panel.draw_rect(b, Color(0.06, 0.03, 0.05, 0.98))
	_party_panel.draw_rect(b, Color("f5e08e"), false, 1.5)
	var bold: Font = hud.ui_bold
	var regular: Font = hud.ui_font
	_draw_centered(_party_panel, bold, "PARTY", b.get_center().x, b.position.y + 18, 12, Color("f5e08e"))
	var nk := SurvivalState.ai_no_kill()
	var nk_text := "NO KILL [N]: %s" % ("ON" if nk else "OFF")
	var nk_w := bold.get_string_size(nk_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	_party_panel.draw_string(bold, Vector2(b.end.x - 14 - nk_w, b.position.y + 18), nk_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("f5e08e") if nk else Color("9a96a0"))
	var rows := party_rows()
	var selected_desc := ""
	var selected_color := Color("f7f3ed")
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := b.position.y + 30 + i * PARTY_ROW_H
		var active := i == party_index
		if active:
			_party_panel.draw_rect(Rect2(b.position.x + 8, y, b.size.x - 16, PARTY_ROW_H - 4.0), Color(1, 1, 1, 0.14))
		var unit: BattleUnit = row.unit
		var ink := Color.WHITE if active else Color("f7f3ed")
		_party_panel.draw_string(bold, Vector2(b.position.x + 14, y + 13), ("> " if active else "  ") + String(row.name),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, ink)
		var line := ""
		if unit != null:
			line = "HP %d/%d   %s %d/%d   SP %d" % [unit.current_hp, unit.stats.max_hp,
					"PP" if unit.prays else "EN", unit.current_pp if unit.prays else unit.current_en,
					PrayerBook.MAX_PP if unit.prays else unit.stats.max_en, unit.current_sp]
		else:
			line = "DOWN — revive with HEAL at the sanctuary"
		_party_panel.draw_string(regular, Vector2(b.position.x + 26, y + 25), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("f7f3ed"))
		if unit != null:
			_draw_party_attributes(unit, regular, bold, b.position.x + 26, y + 37)
			_draw_party_effects(unit, regular, bold, b.position.x + 26, y + 49, b.size.x - 52.0)
		if not String(row.uid).is_empty():
			var prof := AllyAI.profile_of(row.member as Dictionary)
			var tag := ("< %s >" % AllyAI.short_label(prof)) if active else AllyAI.short_label(prof)
			var pcol := AllyAI.color(prof)
			var w := bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			_party_panel.draw_string(bold, Vector2(b.end.x - 16 - w, y + 13), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, pcol)
			if active:
				selected_desc = "%s: %s" % [AllyAI.label(prof), AllyAI.description(prof)]
				selected_color = pcol
	if not selected_desc.is_empty():
		_party_panel.draw_string(regular, Vector2(b.position.x + 14, b.end.y - 44), selected_desc,
				HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 28, 9, selected_color)
	var s := SurvivalState.data()
	var bag: Array[String] = []
	for id in SurvivalState.ITEM_KEYS:
		if int(s.get(id, 0)) > 0:
			bag.append("%s x%d" % [String(SurvivalData.shop_item(id).name), int(s.get(id, 0))])
	_party_panel.draw_string(regular, Vector2(b.position.x + 14, b.end.y - 26), "BAG: " + (", ".join(bag) if not bag.is_empty() else "empty"),
			HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 28, 9, Color("f5e08e"))
	_draw_centered(_party_panel, bold, "Up/Down: select   Left/Right: profile   Z: AUTO   N: NO KILL   X: close", b.get_center().x, b.end.y - 9, 9, Color("f7f3ed"))


# ---- Fim da luta: aliados, crescimento e oferta ao vencer

func _store_members(bonus_heal: int, s0: Dictionary) -> void:
	var p: Array = SurvivalState.party().duplicate(true)
	for u in _members:
		var uid := String(_member_uid.get(u.id, ""))
		for m in p:
			if String(m.uid) != uid:
				continue
			if u.is_alive():
				m["hp"] = clampi(u.current_hp + bonus_heal, 1, u.stats.max_hp)
				m["down"] = false
			else:
				m["hp"] = 0
				m["down"] = true
			if u.prays:
				var pp := u.current_pp
				if String(m.kind) == "yoch" and SurvivalRelics.party_has(s0, "yoch_pp"):
					pp = mini(pp, int(_saved_pp.get(uid, pp)))
				m["pp"] = clampi(pp, 0, PrayerBook.MAX_PP)
			else:
				m["en"] = clampi(u.current_en, 0, u.stats.max_en)
			# D-205: o que o Fallen aliado absorveu nesta luta entra na ficha dele.
			if String(m.kind) == "fallen":
				var stats: Dictionary = (m.stats as Dictionary).duplicate()
				var gains: Dictionary = _ally_absorbed.get(u.id, {})
				for key: String in gains:
					stats[key] = int(stats.get(key, 0)) + int(gains[key])
				m["stats"] = stats
				var learned: Array = []
				for sk in u.skills:
					learned.append(String(sk))
				m["skills"] = learned
	SurvivalState.patch({"party": p})


## A cada 2 lutas terminadas de pé, +1/+2/+3 num atributo (aviso no mapa).
func _grow_members() -> void:
	var s := SurvivalState.data()
	var p: Array = SurvivalState.party().duplicate(true)
	var toast: Array = (s.get("growth_toast", []) as Array).duplicate()
	var grng := RandomNumberGenerator.new()
	grng.seed = absi(int(s.get("seed", 1)) + int(s.get("battles", 0)) * 1_299_709) % 2147483647
	for u in _members:
		if not u.is_alive():
			continue
		var uid := String(_member_uid.get(u.id, ""))
		for m in p:
			if String(m.uid) == uid:
				var g := SurvivalAllies.grow(m, grng)
				if not g.is_empty():
					toast.append(SurvivalAllies.growth_line(m, g))
	SurvivalState.patch({"party": p, "growth_toast": toast})


signal offer_answered
var offer_unit: BattleUnit = null
var offer_open := false
var offer_accepted := false
## Troca na oferta pós-luta (grupo e reserva cheios): lista de quem pode sair.
var offer_pick := false
var offer_pick_index := 0
var offer_pick_target := ""
var offer_swap_uid := ""
## "party", "reserve", "refused" ou "" (sem oferta).
var offer_result := ""
var _offer_layer: CanvasLayer
var _offer_panel: Control
var _offer_texture: Texture2D


## Derrotados que podem pedir para entrar (não absorvidos; nunca anjo; D-129: nunca Floater Eye nem fugitivo).
func offer_pool() -> Array:
	var pool: Array = []
	for u in state.units:
		if not u.is_player and not u.absorbed and not u.absorb_attempted and not u.fled and u.race != &"floater_eye" and u.race != &"treasure" \
				and not u.has_meta("soul_taken") \
				and u.race != &"ghoul" and u.race != PrayerBook.ANGEL \
				and not (mimic_fight and u.id == &"foe_0") and not SurvivalData.demon_by_id(String(u.kind)).is_empty():
			pool.append(u)
	return pool


func _offer_flow() -> void:
	var s := SurvivalState.data()
	var number := int(s.get("battles", 0))
	var seed := int(s.get("seed", 1))
	var moon := SurvivalFortune.moon_now(s)
	var chance := SurvivalFortune.offer_chance(int(s.get("stratum", 1)), moon)
	# D-241 Pomegranate Offering: +20 p.p. na próxima vitória elegível; lua cheia não gasta.
	if bool(s.get("pomegranate_armed", false)) and moon != SurvivalFortune.MOON_FULL:
		chance = SurvivalData.pomegranate_offer_chance(chance, moon)
		SurvivalState.patch({"pomegranate_armed": false})
		_append_log("POMEGRANATE OFFERING: ally offer chance +20 percentage points (now %d%%)." % int(round(chance * 100.0)))
	if not SurvivalAllies.offer_rolls(seed, number, chance):
		return
	var pool := offer_pool()
	var pick := SurvivalAllies.offer_pick(seed, number, pool)
	if pick < 0:
		return
	offer_unit = pool[pick]
	offer_accepted = false
	offer_pick = false
	offer_pick_target = ""
	offer_swap_uid = ""
	offer_open = true
	hud.mode = "offer"
	hud.message = ""
	_show_offer_overlay()
	if is_inside_tree():
		await offer_answered
	_hide_offer_overlay()
	offer_open = false
	hud.mode = "busy"
	var name := offer_name()
	if offer_accepted:
		var newcomer := member_from_foe(offer_unit)
		var where := SurvivalState.replace_member(offer_swap_uid, newcomer) if not offer_swap_uid.is_empty() else SurvivalState.add_member(newcomer)
		if where.is_empty():
			where = "reserve"
		offer_result = where
		_append_log("%s joins the %s." % [name, where])
		_event("%s  JOINS %s" % [NameCase.of(name), "PARTY" if where == "party" else "RESERVE"])
	else:
		offer_result = "refused"
		_append_log("%s's offer refused." % name)
		_event("%s  LEAVES" % NameCase.of(name))


func offer_name() -> String:
	if offer_unit == null:
		return ""
	return String(SurvivalData.demon_by_id(String(offer_unit.kind)).get("name", offer_unit.display_name))


func offer_roster() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for m in SurvivalState.party():
		rows.append({"where": "PARTY", "member": m})
	for m in SurvivalState.reserve():
		rows.append({"where": "RESERVE", "member": m})
	return rows


func _offer_pick_key(keycode: int) -> void:
	var rows := offer_roster()
	if rows.is_empty():
		offer_pick = false
		return
	match keycode:
		KEY_UP: offer_pick_index = posmod(offer_pick_index - 1, rows.size())
		KEY_DOWN: offer_pick_index = posmod(offer_pick_index + 1, rows.size())
		KEY_Z, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var uid := String(rows[clampi(offer_pick_index, 0, rows.size() - 1)].member.uid)
			if offer_pick_target != uid:
				offer_pick_target = uid
			else:
				offer_swap_uid = uid
				offer_pick = false
				answer_offer(true)
				return
		KEY_X, KEY_ESCAPE:
			if not offer_pick_target.is_empty():
				offer_pick_target = ""
			else:
				offer_pick = false
	if _offer_panel != null:
		_offer_panel.queue_redraw()


func answer_offer(yes: bool) -> void:
	if not offer_open:
		return
	offer_accepted = yes
	offer_answered.emit()


## "Igual ao inimigo": a ficha e as habilidades que ele tinha nesta luta; entra cheio.
func member_from_foe(u: BattleUnit) -> Dictionary:
	var s := SurvivalState.data()
	var stats: Dictionary = (_foe_base.get(u.id, SurvivalAllies.stats_dict(u.stats)) as Dictionary).duplicate()
	var m := SurvivalAllies.new_member(SurvivalState.new_uid(), String(u.kind), stats, int(s.get("seed", 1)))
	if String(m.kind) == "demon":
		var sk: Array = []
		for x in u.skills:
			sk.append(String(x))
		m["skills"] = sk
	m["hp"] = int(stats.get("max_hp", 1))
	m["en"] = int(stats.get("max_en", 0))
	m["pp"] = PrayerBook.MAX_PP if SurvivalAllies.prays(m) else 0
	return m


const OFFER_BOUNDS := Rect2(122, 92, 300, 190)


func _show_offer_overlay() -> void:
	_hide_offer_overlay()
	_offer_texture = null
	if offer_unit != null:
		# Battler do VX recortado (sem moldura e fundo), como a figura do mapa.
		var img := SurvivalAllies.cutout_image(offer_unit.sprite_path)
		if img != null:
			_offer_texture = ImageTexture.create_from_image(img)
	_offer_layer = CanvasLayer.new()
	_offer_layer.layer = 61
	_offer_panel = Control.new()
	_offer_panel.name = "JoinOffer"
	_offer_panel.size = HUD_SCRIPT.SCREEN
	_offer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offer_panel.draw.connect(_draw_offer)
	_offer_layer.add_child(_offer_panel)
	add_child(_offer_layer)
	_offer_panel.queue_redraw()


func _hide_offer_overlay() -> void:
	if _offer_layer != null:
		_offer_layer.queue_free()
	_offer_layer = null
	_offer_panel = null


func _draw_offer_pick() -> void:
	var b := Rect2(22, 20, 500, 376)
	var bold: Font = hud.ui_bold
	var regular: Font = hud.ui_font
	var ledger := TextFit.Ledger.new()
	_offer_panel.draw_rect(Rect2(Vector2.ZERO, HUD_SCRIPT.SCREEN), Color(0.02, 0.01, 0.03, 0.9))
	_offer_panel.draw_rect(b, Color(0.06, 0.03, 0.05, 0.98))
	_offer_panel.draw_rect(b, Color("81e6a8"), false, 1.5)
	TextFit.draw(_offer_panel, bold, "%s JOINS - WHO LEAVES?" % NameCase.of(offer_name()), Rect2(b.position.x + 12, b.position.y + 8, b.size.x - 24, 22),
			13, Color("81e6a8"), HORIZONTAL_ALIGNMENT_CENTER, 9, false, ledger, "title")
	var rows := offer_roster()
	for i in rows.size():
		var m: Dictionary = rows[i].member
		var y := b.position.y + 40 + i * 28
		var selected := i == offer_pick_index
		var target := String(m.uid) == offer_pick_target
		if selected or target:
			_offer_panel.draw_rect(Rect2(b.position.x + 8, y, b.size.x - 16, 26), Color(1, 1, 1, 0.24 if target else 0.14))
		var st := SurvivalState.member_stats(m)
		TextFit.draw(_offer_panel, bold, ("> " if selected else "  ") + String(m.name), Rect2(b.position.x + 14, y + 2, 212, 22), 12,
				Color.WHITE if selected else Color("d8cfc4"), HORIZONTAL_ALIGNMENT_LEFT, 9, false, ledger, "name%d" % i)
		TextFit.draw(_offer_panel, regular, "%sHP %d/%d  SP %d" % ["DOWN  " if bool(m.get("down", false)) else "", SurvivalState.member_hp(m), st.max_hp, st.sp_value()],
				Rect2(b.position.x + 232, y + 2, 170, 22), 10, Color("d8cfc4"), HORIZONTAL_ALIGNMENT_LEFT, 8, false, ledger, "stat%d" % i)
		TextFit.draw(_offer_panel, bold, String(rows[i].where), Rect2(b.end.x - 100, y + 2, 86, 22), 10,
				Color("81e6a8") if String(rows[i].where) == "PARTY" else Color("7fb4ff"), HORIZONTAL_ALIGNMENT_RIGHT, 8, false, ledger, "where%d" % i)
	var hint := "Z: pick (Z again: confirm)   X: back"
	if not offer_pick_target.is_empty():
		hint = "%s leaves for good. Z: confirm   X: back" % String(SurvivalState.find_member(offer_pick_target).get("name", "?"))
	TextFit.draw(_offer_panel, bold, hint, Rect2(b.position.x + 12, b.end.y - 30, b.size.x - 24, 24), 11, Color("f7f3ed"),
			HORIZONTAL_ALIGNMENT_CENTER, 8, true, ledger, "hint")


func _draw_offer() -> void:
	if _offer_panel == null or offer_unit == null:
		return
	if offer_pick:
		_draw_offer_pick()
		return
	var b := OFFER_BOUNDS
	_offer_panel.draw_rect(Rect2(Vector2.ZERO, HUD_SCRIPT.SCREEN), Color(0.02, 0.01, 0.03, 0.72))
	_offer_panel.draw_rect(b, Color(0.06, 0.03, 0.05, 0.98))
	_offer_panel.draw_rect(b, Color("81e6a8"), false, 1.5)
	if _offer_texture != null:
		var box := Rect2(b.position.x + 10, b.position.y + 10, b.size.x - 20, 120)
		var sz := _offer_texture.get_size()
		var k := minf(box.size.x / sz.x, box.size.y / sz.y)
		var dst := Rect2(box.get_center() - sz * k * 0.5, sz * k)
		_offer_panel.draw_texture_rect(_offer_texture, dst, false)
	var bold: Font = hud.ui_bold
	TextFit.draw(_offer_panel, bold, "%s wants to join you." % offer_name(), Rect2(b.position.x + 10, b.position.y + 136, b.size.x - 20, 20),
			12, Color("f7f3ed"), HORIZONTAL_ALIGNMENT_CENTER, 8, false)
	TextFit.draw(_offer_panel, bold, "Z: ACCEPT    X: REFUSE" if SurvivalState.has_room() else "Z: SWAP FOR SOMEONE    X: REFUSE",
			Rect2(b.position.x + 10, b.position.y + 160, b.size.x - 20, 20), 11, Color("81e6a8"), HORIZONTAL_ALIGNMENT_CENTER, 8, false)


# ---- Luta-teste do mapa

## Fim da luta-teste: HP/EN/PP, caídos e continues voltam ao que eram (itens gastos não voltam);
## se venceu, o candidato entra. O encontro some do mapa nos dois casos.
func _finish_duel(won: bool) -> void:
	duel_won = won
	var s := SurvivalState.data()
	var d: Dictionary = s.get("duel", {})
	var snap: Dictionary = d.get("snapshot", {})
	# D-255: o duelo do Nameless Magus é propósito próprio: não recruta, não dá loot/ABSORB.
	var stone_encounter := String(d.get("stone_encounter", ""))
	var stone_purpose := not stone_encounter.is_empty()
	SurvivalState.patch({
		"duel": {},
		"fallen_hp": int(snap.get("fallen_hp", s.get("fallen_hp", 1))),
		"fallen_en": int(snap.get("fallen_en", s.get("fallen_en", 0))),
		"party": (snap.get("party", s.get("party", [])) as Array).duplicate(true),
		"continues": int(snap.get("continues", s.get("continues", 0))),
		"gains": (snap.get("gains", s.get("gains", {})) as Dictionary).duplicate(true),
		"hero_souls": (snap.get("hero_souls", s.get("hero_souls", [])) as Array).duplicate(true),
	})
	if stone_purpose:
		if won:
			SurvivalState.patch_stone_record(stone_encounter, {"duel_done": true, "duel_won": true,
				"reward_pending": true})
		else:
			SurvivalState.patch_stone_record(stone_encounter, {"duel_done": true, "duel_won": false,
				"reward_pending": false, "done": true})
		Engine.set_meta(DUNGEON_RETURN_META, SurvivalData.WORLD_SCENE)
		phase_text = "MAGUS DEFEATED" if won else "MAGUS WINS"
		hud.announce(phase_text)
		hud.feedback = "The Nameless Magus yields. Claim 2 stones at the camp." if won \
				else "The stones are lost. Everything but items is restored. Z / Enter: return to the Survival Arena."
		hud.mode = "result"
		_refresh_all()
		return
	var done: Array = (SurvivalState.data().get("recruits_done", []) as Array).duplicate()
	if not done.has(String(d.get("encounter", ""))):
		done.append(String(d.get("encounter", "")))
	SurvivalState.patch({"recruits_done": done})
	var name := String(SurvivalData.demon_by_id(String(d.get("candidate", ""))).get("name", "?"))
	if won:
		# O candidato entra com o kit exato que usou na luta-teste.
		var duel_kit: Array = []
		for foe in hud.opponents:
			if foe != null and String(foe.kind) == String(d.get("candidate", "")):
				for x in foe.skills:
					duel_kit.append(String(x))
				break
		var m := SurvivalAllies.new_member(SurvivalState.new_uid(), String(d.get("candidate", "")),
				d.get("stats", {}), int(s.get("seed", 1)), duel_kit)
		var swap_uid := String(d.get("replace", ""))
		var where := SurvivalState.replace_member(swap_uid, m) if not swap_uid.is_empty() else SurvivalState.add_member(m)
		if where.is_empty():
			# Quem ia sair já não existe: tenta o lugar livre; sem lugar, o candidato some.
			where = SurvivalState.add_member(m)
		offer_result = where
		_event("%s  JOINS %s" % [NameCase.of(name), "PARTY" if where == "party" else "RESERVE"] if not where.is_empty() else "%s  LEAVES  NO ROOM" % NameCase.of(name))
	else:
		_event("%s  LEAVES  TEST LOST" % NameCase.of(name))
	Engine.set_meta(DUNGEON_RETURN_META, SurvivalData.WORLD_SCENE)
	phase_text = "TEST WON" if won else "TEST LOST"
	hud.announce(phase_text)
	hud.feedback = "Everything but items is restored. Z / Enter: return to the Survival Arena."
	hud.mode = "result"
	_refresh_all()


## AUTO = a IA dos inimigos: quem reza ganha PP com PRAY e usa as rezas que a IA conhece (as que
## o SkillBook também define: SANVERIM, NECHAMAH, CHERAV). Em MANUAL elas ficam no menu PRAY.
func _add_auto_prayers(u: BattleUnit, skills: Array[StringName]) -> void:
	var added: Array[StringName] = []
	var wanted: Array[StringName] = [&"pray"]
	# Só as rezas que a IA dos inimigos sabe resolver (as dos humanos, D-107). Desde a D-112 o
	# SkillBook.def() devolve definição para TODA reza; Refuah, Ra'am, Magen etc. pelo caminho da
	# IA gastavam PP sem efeito nenhum (achado da auditoria 2026-11-26).
	for sp in u.get_meta("spells", []):
		var id := StringName(String(sp))
		if PrayerBook.is_human_spell(id):
			wanted.append(id)
	for id in wanted:
		if not skills.has(id):
			skills.append(id)
			added.append(id)
	u.set_meta("auto_added", added)
