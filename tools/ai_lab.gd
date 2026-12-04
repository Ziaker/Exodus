extends SceneTree
## Enemy Intelligence Overhaul, Fase 1: laboratorio de IA do Survival (baseline e telemetria).
## Joga lutas COMPLETAS com cenarios deterministicos (estrato, encontro, heroi Fallen/Anpu, aliados) e
## um bot de jogador com ESTRATEGIA e PRECISAO MOTORA separadas; registra cada decisao inimiga em
## `user://ai_lab/<nome>.jsonl` (AITrace, separado do Battle Log) e imprime o resumo.
##
## Uso:
##   Godot --headless --fixed-fps 60 --path . -s tools/ai_lab.gd -- [lutas] [semente] [bot] [motor] [commit] [nome] [indice_inicial]
##   bot:  RANDOM | AGGRESSIVE | DEFENSIVE | BALANCED        (padrao BALANCED)
##   motor: LOW (aperta ao acaso) | HIGH (aperta no marco)    (padrao LOW)
## Metas experimentais: smoke 30, desenvolvimento 300, calibracao 3000, validacao 10000.
## Limites conhecidos (relatados na Fase 1): so 4 dos 10 modelos de jogador existem (RANDOM,
## AGGRESSIVE, DEFENSIVE, BALANCED); a mesma semente nao garante cenas identicas entre politicas
## diferentes, pois cada politica consome sorteios diferentes.

var FRAME_LIMIT := int(OS.get_environment("AI_LAB_FRAMES")) if OS.get_environment("AI_LAB_FRAMES") != "" else 12000
const OUT_DIR := "user://ai_lab"

var rng := RandomNumberGenerator.new()
var utility_on := false  ## 9º argumento: liga a escolha por utilidade (Fase 2)
var start_index := 0  ## 7o argumento: indice da 1a luta (fatia para execucao paralela)
var bot := "BALANCED"
var motor := "LOW"
var summary := {"battles": 0, "wins": 0, "deaths": 0, "timeouts": 0, "rounds": 0, "errors": 0}
var by_cell := {}  ## "estrato|heroi" -> {battles, wins}
var out_file: FileAccess
var errors_seen: Array[String] = []
var logger: LabLogger


class LabLogger extends Logger:
	var sink: Array[String]

	func _init(target: Array[String]) -> void:
		sink = target

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if file.begins_with("core/") or file.begins_with("servers/") or file.begins_with("./core"):
			return
		sink.append("%s:%d %s %s" % [file, line, function, code if code != "" else rationale])

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	# Teste do teto de 5 minutos: multiplicador global de todo dano (1,0 = jogo normal). Só o laboratório o liga.
	if OS.get_environment("AI_LAB_DAMAGE_MULT") != "":
		BattleUnit.damage_multiplier = float(OS.get_environment("AI_LAB_DAMAGE_MULT"))  # experimento; sem a variável vale o padrão do jogo
	var battles := int(args[0]) if args.size() > 0 else 30
	var seed := int(args[1]) if args.size() > 1 else 1
	bot = String(args[2]).to_upper() if args.size() > 2 else "BALANCED"
	motor = String(args[3]).to_upper() if args.size() > 3 else "LOW"
	var commit := String(args[4]) if args.size() > 4 else "unknown"
	var name := String(args[5]) if args.size() > 5 else "run_%s_%s_%d" % [bot, motor, seed]
	start_index = int(args[6]) if args.size() > 6 else 0
	logger = LabLogger.new(errors_seen)
	OS.add_logger(logger)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	# Save PROPRIO por processo: permite varios processos em paralelo (tools/ai_lab_parallel.py) sem disputar
	# o save real nem o de outro processo.
	SurvivalState.SAVE_PATH = "%s/save_%s.json" % [OUT_DIR, name]
	out_file = FileAccess.open("%s/%s.jsonl" % [OUT_DIR, name], FileAccess.WRITE)
	ProgressStore.save_path_override = "%s/progress_guard_%s.json" % [OUT_DIR, name]
	ProgressStore.clear()
	var backup := FileAccess.get_file_as_string(SurvivalState.SAVE_PATH) if FileAccess.file_exists(SurvivalState.SAVE_PATH) else ""
	# Preflight: sessoes concorrentes editam scripts na mesma arvore; se a cena nao carrega (erro de parse
	# transitorio), tenta de novo e, se persistir, aborta com codigo 2 em vez de contar lutas falsas.
	var ready := false
	for attempt in 4:
		var probe: Control = (load(SurvivalData.BATTLE_SCENE) as PackedScene).instantiate() if ResourceLoader.exists(SurvivalData.BATTLE_SCENE) else null
		if probe != null and "suppress_scene_change" in probe:
			probe.free()
			ready = true
			break
		if probe != null:
			probe.free()
		print("AI LAB PREFLIGHT: battle scene not loadable (attempt %d), waiting" % (attempt + 1))
		OS.delay_msec(5000)
	if not ready:
		print("AI LAB RESULT: TREE_BROKEN, no battles were run")
		quit(2)
		return
	AITrace.enabled = not (args.size() > 7 and String(args[7]) == "notrace")  # "notrace": auditoria de que a telemetria só observa
	utility_on = args.size() > 8 and String(args[8]) in ["utility", "doctrine", "objectives"]
	EnemyDoctrine.enabled = args.size() > 8 and String(args[8]) == "doctrine"  # Fase 6
	EnemyObjectives.enabled = args.size() > 8 and String(args[8]) == "objectives"  # Fase 7
	twins_only = args.size() > 10 and String(args[10]) == "twins"
	EnemyUtility.disabled.clear()
	if args.size() > 9 and String(args[9]) != "" and String(args[9]) != "-":
		for k in String(args[9]).split(","):
			EnemyUtility.disabled.append(k)  # ablação: 10º argumento, lista separada por vírgula
	EnemyUtility.enabled = utility_on  # Fase 2: escolha por utilidade (9º argumento)
	var wall := Time.get_ticks_msec()
	for i in range(start_index, start_index + battles):
		await _battle(i, seed, commit)
	var wall_ms := Time.get_ticks_msec() - wall
	AITrace.enabled = false
	EnemyUtility.enabled = false
	EnemyDoctrine.enabled = false
	EnemyObjectives.enabled = false
	OS.remove_logger(logger)
	ProgressStore.clear()
	ProgressStore.save_path_override = ""
	if backup.is_empty():
		SurvivalState.clear()
	else:
		var f := FileAccess.open(SurvivalState.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	_report(name, battles, seed, commit, wall_ms)
	out_file.close()
	quit(1 if (summary.timeouts > 0 or summary.errors > 0 or not AITrace.violations.is_empty()) else 0)


## Cenario deterministico: estrato cicla 1..5, encontro cicla pelos do estrato (a cada 7 luta, o grupo de
## humanos), heroi alterna Fallen/Anpu, 0..1 aliado.
var twins_only := false  # 11º argumento "twins": toda luta é contra os gêmeos do 2º estrato (autoria)


func _scenario(i: int, seed: int) -> Dictionary:
	if twins_only:
		return {"stratum": 2, "encounter": SurvivalStrata.warden_of(2), "hero": "anpu" if i % 2 == 1 else "fallen", "ally": (i / 3) % 2 == 1}
	var stratum := 1 + i % 5
	var ids := SurvivalStrata.ids_for(stratum)
	var enc: String = ids[(i / 5) % ids.size()]
	if i % 7 == 6:
		enc = SurvivalData.human_group_id(stratum)
	return {"stratum": stratum, "encounter": enc, "hero": "anpu" if i % 2 == 1 else "fallen", "ally": (i / 3) % 2 == 1}


func _battle(i: int, base_seed: int, commit: String) -> void:
	var sc := _scenario(i, base_seed)
	var bseed := base_seed * 100_003 + i
	rng.seed = bseed
	seed(bseed)  # RNG global do Godot (sorteios do combate): sem isso a mesma semente dava lutas diferentes
	SurvivalState.reset(false, String(sc.hero))
	var party: Array = []
	if bool(sc.ally):
		var ids := SurvivalStrata.ids_for(int(sc.stratum))
		var id: String = ids[0]
		party.append(SurvivalAllies.new_member("lab_%d" % i, id, SurvivalAllies.stats_like_battle(id, 73), bseed))
	var ent := SurvivalStrata.entrance(int(sc.stratum))
	SurvivalState.patch({"seed": bseed, "stratum": int(sc.stratum), "cell": [ent.x, ent.y],
		"encounter_id": String(sc.encounter), "party": party, "battles": 10,
		"authored_second": twins_only, "encounter_instance": String(sc.encounter) if twins_only else ""})
	AITrace.context = {"commit": commit, "seed": bseed, "scenario": "%s/s%d/%s" % [sc.hero, sc.stratum, sc.encounter],
		"bot": bot, "motor": motor}
	var errs_before := errors_seen.size()
	_refusals = 0
	_last_refusal_log = -1
	_item_banned = false
	_cmd_stall = 0
	var b: Control = load(SurvivalData.BATTLE_SCENE).instantiate()
	b.suppress_scene_change = true
	b.seed_override = bseed
	root.add_child(b)
	summary.battles += 1
	var cell := "s%d|%s" % [sc.stratum, sc.hero]
	if not by_cell.has(cell):
		by_cell[cell] = {"battles": 0, "wins": 0}
	by_cell[cell].battles += 1
	var frames := 0
	var outcome := "timeout"
	var rounds := 0
	while frames < FRAME_LIMIT:
		frames += 1
		await process_frame
		if not is_instance_valid(b) or b.hud == null:
			outcome = "gone"
			break
		if b.left_to_title:
			outcome = "death"
			break
		if b.hud.mode == "result":
			outcome = "win" if b.state.player_victory() else "death"
			break
		_bot_step(b)
	var stuck := {}
	if is_instance_valid(b):
		rounds = b.state.round_number
		if outcome == "timeout":
			stuck = {"mode": String(b.hud.mode) if b.hud != null else "?", "round": rounds,
				"plan": (b.hud.plan_options if b.hud != null else []), "command": (b.hud.command_options if b.hud != null else []),
				"acts": b._fallen.acts_available if b._fallen != null else -1, "log_tail": b.log_history.slice(maxi(0, b.log_history.size() - 6))}
			print("AI LAB STUCK: ", JSON.stringify({"scenario": AITrace.context.scenario, "stuck": stuck}))
		_tally_player_rhythm(b)
		b.queue_free()
	await process_frame
	match outcome:
		"win":
			summary.wins += 1
			by_cell[cell].wins += 1
		"death":
			summary.deaths += 1
		_:
			summary.timeouts += 1
	summary.rounds += rounds
	var new_errors := errors_seen.size() - errs_before
	summary.errors += new_errors
	for r in AITrace.records:
		out_file.store_line(JSON.stringify(r))
	out_file.store_line(JSON.stringify({"t": "battle", "ctx": AITrace.context.duplicate(), "outcome": outcome,
		"rounds": rounds, "frames": frames, "errors": new_errors, "stuck": stuck}))
	_tally_records()
	AITrace.records.clear()


var player_rhythm := {"POINT": 0, "BEAM": 0, "MISS": 0}


## Verifica o motor: conta os resultados de ritmo dos golpes do heroi principal no log da luta.
func _tally_player_rhythm(b: Control) -> void:
	var hero_name: String = b._fallen.display_name
	for line in b.log_history:
		var l := String(line)
		if not l.begins_with(hero_name + " -> "):
			continue
		for k in ["POINT", "BEAM", "MISS"]:
			if l.contains("rhythm " + k):
				player_rhythm[k] += 1


var decisions := 0
var kind_counts := {}
var counter_rolls := 0
var counter_hits := 0
var rejected_by := {}
var chosen_by_temperament := {}
var usecs: Array[int] = []
var candidate_counts: Array[int] = []


func _tally_records() -> void:
	for r in AITrace.records:
		kind_counts[String(r.t)] = int(kind_counts.get(String(r.t), 0)) + 1
		if String(r.t) == "counter":
			counter_rolls += 1
			counter_hits += int(bool(r.counters))
		if String(r.t) != "pick":
			continue
		decisions += 1
		usecs.append(int(r.usec))
		candidate_counts.append((r.candidates as Array).size())
		for rej in r.rejected:
			rejected_by[String(rej.reason)] = int(rejected_by.get(String(rej.reason), 0)) + 1
		var key := "%s:%s" % [r.temperament, r.chosen if r.chosen != "" else "ATTACK"]
		chosen_by_temperament[key] = int(chosen_by_temperament.get(key, 0)) + 1


func _pct(sorted: Array[int], p: float) -> int:
	if sorted.is_empty():
		return 0
	return sorted[clampi(int(ceil(p * sorted.size())) - 1, 0, sorted.size() - 1)]


## Impressao digital dos arquivos que mais afetam a IA: identifica trabalho concorrente na arvore.
func _tree_fingerprint() -> String:
	var parts: PackedStringArray = []
	for f in ["scripts/survival/survival_battle.gd", "scripts/battle/playable_controller.gd", "scripts/core/skill_book.gd",
			"scripts/core/skill_fx.gd", "scripts/core/battle_math.gd", "scripts/core/enemy_action_validator.gd", "scripts/core/ally_ai.gd"]:
		parts.append(FileAccess.get_md5("res://" + f).substr(0, 8))
	return "-".join(parts)


func _report(name: String, battles: int, seed: int, commit: String, wall_ms: int) -> void:
	usecs.sort()
	var cmax := 0
	for c in candidate_counts:
		cmax = maxi(cmax, c)
	var rpt := {"name": name, "commit": commit, "battles": battles, "seed": seed, "bot": bot, "motor": motor, "utility": utility_on, "doctrine": EnemyDoctrine.enabled, "objectives": EnemyObjectives.enabled,"off": ",".join(EnemyUtility.disabled),
		"win_rate": snappedf(float(summary.wins) / maxf(1.0, float(summary.battles)), 0.001),
		"summary": summary, "by_cell": by_cell, "decisions": decisions,
		"rejected_by_reason": rejected_by, "violations": AITrace.violations.size(),
		"decision_usec": {"p50": _pct(usecs, 0.5), "p95": _pct(usecs, 0.95), "p99": _pct(usecs, 0.99), "max": usecs.back() if not usecs.is_empty() else 0},
		"max_candidates": cmax, "wall_ms": wall_ms, "player_rhythm": player_rhythm, "records_by_type": kind_counts, "counter_rolls": counter_rolls, "counter_hit_rate": snappedf(float(counter_hits) / maxf(1.0, float(counter_rolls)), 0.001), "bot_picks": picks, "tree_md5": _tree_fingerprint()}
	out_file.store_line(JSON.stringify({"t": "summary", "report": rpt, "choices": chosen_by_temperament}))
	print("AI LAB REPORT: ", JSON.stringify(rpt))
	print("AI LAB CHOICES: ", JSON.stringify(chosen_by_temperament))
	for e in errors_seen:
		print("AI LAB ERROR: ", e)
	for v in AITrace.violations:
		print("AI LAB VIOLATION: ", v)
	print("AI LAB RESULT: %d battles, %d wins, %d deaths, %d timeouts, %d errors, %d violations" % [
		summary.battles, summary.wins, summary.deaths, summary.timeouts, summary.errors, AITrace.violations.size()])


# ------------------------------------------------------------------ bot de jogador

## Pesos por rotulo do menu de plano/comando conforme a estrategia.
var _refusals := 0
var _last_refusal_log := -1
var _item_banned := false
var _cmd_stall := 0


func _weights(label: String) -> float:
	if _item_banned and label == "ITEM":
		return 0.0
	match bot:
		"AGGRESSIVE":
			match label:
				"FIGHT", "ATTACK": return 8.0
				"REST", "PASS", "DEFEND": return 0.3
				_: return 1.0
		"DEFENSIVE":
			match label:
				"DEFEND", "REST", "ITEM": return 4.0
				"FIGHT", "ATTACK": return 1.5
				_: return 1.0
		"BALANCED":
			match label:
				"FIGHT", "ATTACK": return 4.0
				"ITEM", "DEFEND", "REST": return 2.0
				_: return 1.0
		"COUNTER_SPECIALIST":
			match label:
				"DEFEND", "REACT": return 6.0
				"FIGHT", "ATTACK": return 3.0
				"REST", "PASS": return 0.5
				_: return 1.0
		"ABSORBER":
			match label:
				"ABSORB": return 12.0
				"FIGHT", "ATTACK": return 2.0
				"REST", "PASS": return 0.3
				_: return 1.0
		"SOUL_HUNTER":
			match label:
				"DUAT": return 12.0
				"FIGHT", "ATTACK": return 2.0
				"REST", "PASS": return 0.3
				_: return 1.0
		"PRAYER_SPECIALIST":
			if label.begins_with("PRAY") or label in ["REFUAH", "HAGANAH", "RAAM", "RA'AM", "CHEREV"]:
				return 8.0
			match label:
				"FIGHT": return 2.0
				"REST", "PASS": return 0.5
				_: return 1.0
		"STATUS_SPECIALIST":
			if label == "SKILL" or label.begins_with("SKILL"):
				return 8.0
			match label:
				"FIGHT": return 2.0
				"REST", "PASS": return 0.5
				_: return 1.0
		"RESOURCE_MANAGER":
			match label:
				"REST", "ITEM": return 4.0
				"PASS": return 2.0
				"FIGHT", "ATTACK": return 2.0
				_: return 1.0
	return 1.0


var picks := {}


func _count_pick(kind: String, label: String) -> void:
	var key := "%s:%s" % [kind, label]
	picks[key] = int(picks.get(key, 0)) + 1


func _pick_label(options: Array, kind: String = "") -> int:
	var total := 0.0
	for o in options:
		total += _weights(String(o))
	var r := rng.randf() * total
	for i in options.size():
		r -= _weights(String(options[i]))
		if r < 0.0:
			if kind != "": _count_pick(kind, String(options[i]))
			return i
	if kind != "": _count_pick(kind, String(options[options.size() - 1]))
	return options.size() - 1


func _press_ok(b: Control) -> bool:
	if motor == "HIGH":
		var rb: Control = b.rhythm
		if not rb._running:
			return false
		var progress: float = rb._elapsed / maxf(rb.duration, 0.001)
		for m in rb.marks:
			if absf(progress - float(m)) < 0.02:
				return true
		return false
	return rng.randf() < 0.3


func _bot_step(b: Control) -> void:
	var hud: Control = b.hud
	# Anti-travamento do BOT (nao da IA): item recusado ("is full; item kept") volta ao mesmo menu; depois de
	# 3 recusas o bot para de escolher ITEM nesta luta.
	if not _item_banned and not b.log_history.is_empty() and String(b.log_history[b.log_history.size() - 1]).contains("item kept"):
		# log_history e limitado (tamanho constante quando cheio), entao nao da para contar por tamanho:
		# a primeira recusa ja bane ITEM nesta luta.
		_refusals += 1
		_item_banned = true
	if motor == "LOW" and rng.randf() < 0.35:
		return
	match String(hud.mode):
		"plan":
			var n: int = hud.plan_options.size()
			if n == 0 or rng.randf() < 0.2:
				b.exec_plan()
			else:
				var i := _pick_label(hud.plan_options, "plan")
				if String(hud.plan_options[i]) in ["PARTY", "FLEE"] and bot != "RANDOM":
					b.exec_plan()
				else:
					b.submit_plan(i)
		"command":
			var n: int = hud.command_options.size()
			var only_banned := _item_banned and n == 1 and String(hud.command_options[0]) == "ITEM"
			if only_banned:
				# Unica opcao e ITEM (sem ato para atacar) e o item foi recusado: sai do menu e encerra o turno.
				_cmd_stall += 1
				if _cmd_stall % 2 == 0:
					b.exec_plan()
				else:
					b.handle_back()
			elif _item_banned and n > 0 and String(hud.command_options[0]).contains(" x"):
				b.handle_back()  # submenu de itens: sai dele
			elif n > 0:
				b.submit_command(_pick_label(hud.command_options, "cmd"))
			else:
				b.handle_back()
		"target":
			var units: Array = b.target_units()
			var best := -1
			for i in units.size():
				if units[i].is_alive() and (best < 0 or (bot != "RANDOM" and units[i].current_hp < units[best].current_hp)):
					best = i
			if best < 0 or rng.randf() < (0.5 if _item_banned else 0.1):
				b.handle_back()
			elif bot == "RANDOM":
				var alive: Array[int] = []
				for i in units.size():
					if units[i].is_alive(): alive.append(i)
				b.submit_target(alive[rng.randi_range(0, alive.size() - 1)])
			else:
				b.submit_target(best)
		"timing":
			if b.rhythm._running and _press_ok(b):
				b.rhythm.press()
		"counter":
			if rng.randf() < (0.9 if bot == "COUNTER_SPECIALIST" else 0.3):
				b.counter.press_player()
		"skill", "pray", "item":
			var n: int = hud.command_options.size()
			if n == 0 or rng.randf() < (1.0 if (_item_banned and String(hud.mode) == "item") else 0.1):
				b.handle_back()
			else:
				hud.command_index = rng.randi_range(0, n - 1)
				b.handle_confirm()
		"en_extra":
			b.handle_confirm()
		"react":
			if rng.randf() < (0.9 if bot == "COUNTER_SPECIALIST" else (0.5 if bot == "DEFENSIVE" else 0.2)):
				hud.react_index = 0
				b.handle_confirm()
			else:
				b.handle_back()
		"absorb":
			b.register_mash_press()
		"absorb_choice":
			b.submit_absorb_choice(rng.randi_range(0, maxi(0, b.absorb_options.size() - 1)))
		"continue", "announce", "turn":
			b.handle_confirm()
		"death":
			if b.continue_prompt_open:
				b.answer_continue(false)
		"party":
			b.overlay_key(KEY_X)
		"offer":
			b.answer_offer(false)
		_:
			pass
