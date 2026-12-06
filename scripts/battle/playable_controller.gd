extends "res://scripts/battle/battle_controller.gd"
## Live presentation adapter. Combat formulas, AI and rewards remain in the existing controller.

signal target_selected
signal reaction_answered
signal continue_requested
signal skill_chosen
signal en_extra_chosen

const HUD_SCRIPT = preload("res://scripts/battle/playable_hud.gd")
const COMPACT_RHYTHM = preload("res://scripts/battle/compact_rhythm_bar.gd")
const EFFECTS_SCRIPT = preload("res://scripts/battle/battle_effects.gd")
const COUNTER_RHYTHM = preload("res://scripts/battle/counter_rhythm_bar.gd")
const PRAYER_FLOW = preload("res://scripts/battle/prayer_flow.gd")
const SKILL_LETTERS = preload("res://scripts/battle/skill_letters.gd")
const SKILL_GROTESQUE = preload("res://scripts/battle/skill_grotesque_fx.gd")
const ANIMAL_EGYPTIAN := preload("res://scripts/battle/duat_fx.gd")
const ROUND_END_FX := preload("res://scripts/battle/round_end_fx.gd")
var hud: Control
var fx: Control
const ABSORB_VFX = preload("res://scripts/battle/absorb_vfx.gd")
const STAGE_SHADER = preload("res://scenes/battle/battle_stage.gdshader")
const ENEMY_DEPTH := 0.85
## The HUD's SP green, also used by the D-052 mash letters.
const ABSORBED_INK := Color("81e6a8")
var stage: ColorRect
var absorb_fx: Node2D
## D-049: two-rail counter-attack exchange and its interruption bookkeeping.
var counter: Control
var last_counter: Dictionary = {}
var _counter_resolved := false
var _enemy_interrupted := false
var _player_interrupted := false
var _interrupt_gainer: BattleUnit = null
var active_actor: BattleUnit
var _selected_target := -1
var _reaction_decision := false
var waiting_players: Dictionary = {}
## D-105 (creator 2026-11-25): PASS hands the turn over without spending acts. Units that
## passed with no real turn taken since, by id; coming back to one of them means everyone
## left with a turn passed, so the round ends (leftover acts go to the stock).
var _pass_streak: Dictionary = {}
## D-105: set when the turn being played ended with PASS.
var _turn_passed := false
## REGRA PROVISÓRIA D-231 (criador 2026-12-02), FÁCIL DE REVERTER: `false` volta ao PASS da D-105
## (custo 0, sem salto de vez, PASS perdido não dá ato). Os testes de PASS (verify_playable_pass,
## verify_d124_rules) esperam a regra D-231; com `false` eles voltam à versão da D-105 (git).
const PASS_JUMP_PROVISIONAL := true
## Regra provisória (criador 2026-12-02): PASS gasta 1 ACT e a vez vai já ao outro aliado, sem olhar a
## AGI; o turno do aliado acaba e a ordem volta ao inimigo que vinha logo depois de quem passou.
## `_pass_jump`: o turno que acabou foi um PASS de comando. `_jump_resume`: quem passou (a ordem
## recomeça logo depois dele quando o aliado terminar).
var _pass_jump := false
var _jump_resume: BattleUnit = null
var in_reaction := false
## D-022: set when the player actually executes any reaction command to an
## announced enemy attack; without it the enemy attack is an automatic hit.
var reaction_declared := false
## Creator 2026-11-23: Fallen's death plays this cutscene, halves the stat gains of
## absorptions and returns to the title screen (no save points exist yet).
const DEATH_CUTSCENE = preload("res://scripts/battle/death_cutscene.gd")
const DEATH_SCENE := "res://scenes/title/Title.tscn"
## Encontro no dungeon: o mapa grava a cena de volta antes de trocar de cena.
const DUNGEON_RETURN_META := &"exodus_dungeon_return_scene"
var death_cutscene: Node2D
var reaction_attacker: BattleUnit
var reaction_defender: BattleUnit
var reaction_actor: BattleUnit
## Creator 2026-11-24: REACT left the own-turn menu. Test drivers turn this on to reserve
## acts and reach an enemy announcement quickly (the old D-047 flow).
var offer_reserve := false
var target_side := "enemy"
var _target_filter_skill: StringName = &""
## D-244: the caster and the amount of acts of a filtered target pick (ACT transfer receivers).
var _target_filter_caster: BattleUnit = null
var _target_filter_acts: int = -1
var action_attacker: BattleUnit
var action_defender: BattleUnit
var phase_text := "PLAYER COMMAND"
var timing_role := "ATTACK"
var attack_result := BattleMath.RhythmResult.MISS
var defense_result := BattleMath.RhythmResult.MISS
## Creator 2026-11-23: the ATTACK command is now FIGHT; with learned skills it opens a
## submenu (ATTACK + skills, dimmed when HP/EN/acts are short), the battle log line
## explains the highlighted entry.
const FIGHT := "FIGHT"
const ATTACK_INFO := "ATTACK 1 ACT: normal physical attack."
## D-104 (creator 2026-11-25): ABSORB is an immediate action of the hero's own turn. It
## costs 2 ACT, puts nothing in the queue and resolves the moment it is chosen; it is
## never offered as a reaction.
const ABSORB_ACTS := 2
## Gap between hits on different targets (Heat wave) so each impact reads.
const MULTI_HIT_GAP := 0.3
## Indicador visual: quantos atos já foram apontados para cada inimigo nesta rodada.
var queued_acts_by_foe: Dictionary = {}
var _indicator_round := -1
## D-057 (creator 2026-11-25): who does what in the action on screen, by unit id:
## "ATTACK", "TARGET", "DEFEND", "COUNTER" or "REACT". Set from the announcement (or the
## start of the hero's command) and cleared once the result is confirmed.
var roles: Dictionary = {}
## D-057: the target of each planned command, chosen while planning (null = none).
var _planned_targets: Array = []
## D-057: index of the planned command being executed (-1 = still planning).
var _exec_index := -1
## D-057: true while a queued ATTACK continues a chain on the same target.
var _chain_continues := false
## D-057: during a D-049 tie the falls are told after both blows (_release_down).
var _hold_down := false
var _pending_down: Array[BattleUnit] = []
## submit_command() keeps its "execute now" meaning for drivers and tests: when the
## command still needs its target, the plan runs as soon as that target is chosen.
var _auto_exec := false


func queued_acts_for(unit: BattleUnit) -> int:
	return int(queued_acts_by_foe.get(unit.id, 0))


var skill_ids: Array[StringName] = []
var skill_unit: BattleUnit
var skill_disabled: Array[int] = []
var skill_reasons: Dictionary = {}
var _skill_choice := -1
var en_extra := 0
var en_extra_max := 0
var _en_extra_ok := false
## Parallel to _planned: {} for a plain command, {"skill", "extra"} for a skill.
var _planned_skills: Array[Dictionary] = []
var _rhythm_marks: Array[float] = [0.5]
## Whose turn it is (ATK stage expiry: "the same point of the next round").
var turn_owner: BattleUnit
## Skill of the enemy announcement being reacted to (&"" = ATTACK).
var _announced_skill: StringName = &""
## D-048: Yoch's prayer (PRAY command, PP, Refuah / Haganah / Ra'am).
var prayer: RefCounted
## Hebrew-letter effects of Lunge, Heat wave, Bleedbuff and Energy Eat (creator 2026-11-23).
var letter_fx: Node2D
## D-125: Anatômico Grotesco + Moiré dos ataques não-reza (z_index 50, abaixo do DamageLayer).
var grotesque_fx: Node2D
## D-140 / D-202: magias egípcias 2D (SEGER, MEKHAT).
var egyptian_fx: Node2D
var round_end_fx: Control
## D-202: quem anunciou a skill que está aberta à reação.
var _announcing_unit: BattleUnit
## D-142 Shesasa: instância única por combate até o fim do round.
var _shesasa_active := false
var _shesasa_just_cast := false
## Creator 2026-11-23: a Lunge hit shows the normal hit effect normal + mirrored (an X).
var cross_hit := false
## Creator 2026-11-23: the Lunge's second hit is part of the same effect: only its number.
var next_hit := false


func _build_ui() -> void:
	# Approved battle layout (creator 2026-11-22, prototype battle-bg; "always use the new
	# one" 2026-11-23): the stage is background D, an animated plasma sky shader painted
	# behind the HUD, and the enemies are 15% smaller with their feet on the same ground line.
	stage = ColorRect.new()
	stage.name = "Stage"
	# Creator 2026-11-24: the stage art drawn STAGE_SHIFT higher. The scene goes on behind
	# the HUD windows down to SCENE_BOTTOM (the bottom of the screen), the floor continuing.
	stage.position = Vector2(0, HUD_SCRIPT.STAGE_SHIFT)
	stage.size = Vector2(HUD_SCRIPT.SCREEN.x, HUD_SCRIPT.SCENE_BOTTOM - HUD_SCRIPT.STAGE_SHIFT)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage_material := ShaderMaterial.new()
	stage_material.shader = STAGE_SHADER
	stage_material.set_shader_parameter("stage_size", stage.size)
	stage.material = stage_material
	add_child(stage)
	hud = HUD_SCRIPT.new()
	hud.battle = self
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(hud)
	# O pai tem tamanho 0, então o HUD ficava com tamanho 0 e SUMIA inteiro enquanto o canvas tremia (camera_shake):
	# o corte de visibilidade usa o retângulo do nó. Com o tamanho da tela o HUD acompanha o tremor.
	hud.size = hud.SCREEN
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.stage_backdrop = false
	hud.enemy_horizon = hud.enemy_sprite_rect(0).end.y
	hud.enemy_depth = ENEMY_DEPTH
	rhythm = COMPACT_RHYTHM.new()
	add_child(rhythm)
	# Acima de todas as camadas de silhueta e VFX (hud 0, fx 3, grotesque/egyptian 50, letters 99, pray/damage 100),
	# para o ponteiro e a linha de ritmo nunca aparecerem atrás do inimigo ou de efeitos (item 3).
	rhythm.z_index = 120
	counter = COUNTER_RHYTHM.new()
	counter.name = "CounterRhythm"
	add_child(counter)
	counter.z_index = 120
	fx = EFFECTS_SCRIPT.new()
	fx.name = "BattleEffects"
	fx.battle = self
	add_child(fx)
	absorb_fx = ABSORB_VFX.new()
	absorb_fx.name = "AbsorbVFX"
	absorb_fx.battle = self
	absorb_fx.hud = hud
	add_child(absorb_fx)
	prayer = PRAYER_FLOW.new(self)
	letter_fx = SKILL_LETTERS.new()
	letter_fx.name = "SkillLetters"
	letter_fx.battle = self
	letter_fx.hud = hud
	add_child(letter_fx)
	grotesque_fx = SKILL_GROTESQUE.new()
	grotesque_fx.name = "SkillGrotesqueFX"
	grotesque_fx.battle = self
	grotesque_fx.hud = hud
	add_child(grotesque_fx)
	egyptian_fx = ANIMAL_EGYPTIAN.new()
	egyptian_fx.name = "AnimalEgyptianFX"
	egyptian_fx.battle = self
	egyptian_fx.hud = hud
	add_child(egyptian_fx)
	# D-229: feedback de fim de round, acima do HUD e dos VFX e abaixo da barra de ritmo (z 120).
	round_end_fx = ROUND_END_FX.new()
	round_end_fx.name = "RoundEndFX"
	round_end_fx.hud = hud
	round_end_fx.battle = self
	round_end_fx.size = hud.SCREEN
	round_end_fx.z_index = 110
	add_child(round_end_fx)


func _refresh_all() -> void:
	if state.units.size() < 4:
		return
	if state.round_number != _indicator_round:
		_indicator_round = state.round_number
		queued_acts_by_foe.clear()
	hud.players.assign([_fallen, _ally])
	var opps: Array[BattleUnit] = []
	for u in state.units:
		if not u.is_player:
			opps.append(u)
	hud.opponents.assign(opps)
	hud.souls.assign(state.units.filter(func(u: BattleUnit) -> bool: return u.is_soul))
	hud.actor = 0 if active_actor == null or active_actor == _fallen else 1
	hud.queue_redraw()


## Complete diagnostics (rhythm, defense, crit, SP roll) for tests and debugging.
## D-057: it is no longer what the Battle Log shows; the player sees _event() lines.
func _append_log(text: String) -> void:
	log_history.append(text)
	_refresh_all()


## D-057 (creator 2026-11-25, "só frases de evento"): one plain event sentence in the
## Battle Log, no instructions and no internal numbers.
func _event(text: String, ink: Color = Color(0, 0, 0, 0)) -> void:
	hud.push_event(text, ink)
	_refresh_all()


func _set_role(unit: BattleUnit, role: String) -> void:
	if unit != null:
		roles[unit.id] = role
		# D-059: every new blow runs its arrow again from the attacker.
		if role == "ATTACK" and hud != null: hud.restart_arrows(unit.id)
		_refresh_all()


func _clear_roles() -> void:
	if not roles.is_empty():
		roles.clear()
		_refresh_all()


## D-110 (criador 2026-11-26): o log rola sozinho, sem paginação com Z; a batalha nunca
## espera por ele. Mantida como ponto único caso o log volte a precisar de uma pausa.
func _flush_log() -> void:
	if not is_inside_tree():
		return
	hud.page_log()
	_refresh_all()


func _flash_feedback(text: String) -> void:
	hud.feedback = text
	hud.queue_redraw()


func _input(_event: InputEvent) -> void:
	# One input owner: the HUD forwards events, avoiding double mash/rhythm presses.
	pass


func _wait_command(options: Array[String]) -> int:
	await _flush_log()
	# HTML renderMenu: keep the cursor on the same command name, else the first row.
	var previous: String = hud.command_options[hud.command_index] if hud.command_index >= 0 and hud.command_index < hud.command_options.size() else ""
	hud.command_options = options
	hud.command_index = maxi(0, options.find(previous))
	hud.mode = "command"
	phase_text = "REACTION COMMAND" if in_reaction else "PLAYER COMMAND"
	hud.feedback = "Z: confirm | X: back"
	_chosen = -1
	_refresh_all()
	await command_chosen
	hud.mode = "busy"
	return _chosen


func submit_command(index: int) -> void:
	# No modo de planejamento, manter a API "execute já" permite que drivers e
	# testes continuem usando submit_command(); a interface usa submit_plan().
	if hud.mode == "plan":
		# D-104: a refused (dimmed) row must not run the commands already queued.
		if plan_row_disabled(index):
			submit_plan(index)
			return
		submit_plan(index)
		if hud.mode == "plan":
			exec_plan()
		elif hud.mode in ["target", "skill"]:
			# D-057: the command asks for its target first; the plan runs right after.
			_auto_exec = true
		return
	if hud.mode != "command" or index < 0 or index >= hud.command_options.size():
		return
	_chosen = index
	hud.command_index = index
	hud.press_command(index, "confirm")
	command_chosen.emit()


## D-046: um comando escolhido no plano é comprometido, não executado na hora.
func submit_plan(index: int) -> void:
	if hud.mode != "plan" or index < 0 or index >= _plan_options.size():
		return
	# D-104: like a skill the hero cannot pay (creator 2026-11-23), a dimmed row refuses.
	if plan_row_disabled(index):
		hud.press_command(index, "reject")
		return
	_chosen = index
	hud.plan_index = index
	hud.press_command(index, "confirm")
	command_chosen.emit()


## D-046: EXEC encerra o planejamento e começa a resolução do bloco.
func exec_plan() -> void:
	# D-057: EXEC sent while the command being planned still picks its target (or skill)
	# runs the plan right after that choice (drivers and tests).
	if hud.mode in ["target", "skill", "item"] and _exec_index < 0 and not in_reaction:
		_auto_exec = true
		return
	if hud.mode != "plan" or _planned.is_empty():
		return
	_chosen = _plan_options.size() - 2
	command_chosen.emit()


## D-185: R no plano vazio repõe a fila do turno anterior deste herói (ATTACK, skills, rezas,
## ITEM com o mesmo item e alvo (criador 2026-11-30), REST e PASS). A fila reposta só roda com o
## EXEC (X ou a linha EXEC, onde o cursor fica); nada é gasto antes.
const REPEAT_CHOICE := -4
var _last_plans: Dictionary = {}


func repeat_plan() -> void:
	if hud.mode != "plan" or in_reaction or not _planned.is_empty() or active_actor == null \
			or not _last_plans.has(active_actor.id):
		if hud.mode == "plan":
			hud.press_command(hud.plan_index, "reject")
		return
	_chosen = REPEAT_CHOICE
	command_chosen.emit()


func _remember_plan(unit: BattleUnit, options: Array[String]) -> void:
	var memory: Array[Dictionary] = []
	for i in _planned.size():
		var command: String = options[_planned[i]]
		if command not in [FIGHT, "PRAY", "ITEM", "REST", "PASS"]:
			break
		memory.append({"command": command, "detail": _planned_skills[i].duplicate(), "target": _planned_targets[i]})
	# Um turno que começou por algo não repetível (FLEE) apaga a memória: R nunca repõe um turno velho.
	if memory.is_empty():
		_last_plans.erase(unit.id)
	else:
		_last_plans[unit.id] = memory


## Cada entrada passa pelas mesmas regras da escolha manual; a primeira que não couber encerra.
func _apply_repeat(unit: BattleUnit, options: Array[String], max_acts: int) -> void:
	for entry: Dictionary in _last_plans.get(unit.id, []):
		var command: String = entry.command
		var index := options.find(command)
		var detail: Dictionary = (entry.detail as Dictionary).duplicate()
		var left := max_acts - _planned_cost()
		if index < 0 or (left <= 0 and command != "PASS"):
			break
		if command == "PRAY":
			# A reza passa pelas regras do submenu PRAY; o +1 PP entra depois, um a um.
			var wanted: Dictionary = detail
			detail = prayer.repeat_entry(unit, _planned_skills, wanted, left, hud.opponents)
			if detail.is_empty():
				break
			_planned.append(index)
			_planned_skills.append(detail)
			_planned_targets.append(null)
			prayer.after_append(unit, _planned_skills)
			prayer.repeat_extra(unit, _planned_skills, _planned_skills.size() - 1, int(wanted.get("extra", 0)))
			continue
		if detail.has("skill"):
			var skill := StringName(detail.skill)
			var extra := int(detail.get("extra", 0))
			if not unit.skills.has(skill) or unit.skill_cooldown(skill) > 0 or not _any_foe_meets_cond(skill) \
					or _silence_blocks(unit, skill) \
					or (unit.is_shesasa_bound() and SkillBook.is_physical_skill(skill)) \
					or (bool(SkillBook.def(skill).get("unique_field", false)) and _is_shesasa_in_play()) \
					or not SkillBook.affordable(skill, left, unit.current_en - _planned_en() - extra,
						unit.current_hp - _planned_hp(), unit.current_pp if unit.prays else 99, unit.stats.max_hp, unit.current_sp - _planned_sp()):
				break
			if bool(SkillBook.def(skill).get("all_acts", false)):
				detail["all_acts_spent"] = maxi(1, left)
		if not _repeat_choices(detail):
			break
		var target: BattleUnit = null
		if _needs_enemy_target(command, detail):
			target = entry.target
			if target == null or not target.is_alive():
				target = null
				for foe in hud.opponents:
					if foe.is_alive():
						target = foe
						break
			if target == null:
				break
		_planned.append(index)
		_planned_skills.append(detail)
		_planned_targets.append(target)
		_mark_target(target, 1)
		prayer.after_append(unit, _planned_skills)
		if command in ["REST", "PASS"]:
			break


## criador 2026-11-30: escolhas repostas pelo R que não valem mais: aliado caído encerra a reposição; 2º alvo
## caído passa para o primeiro inimigo de pé.
func _repeat_choices(detail: Dictionary) -> bool:
	if detail.has("ally") and not (detail.ally as BattleUnit).is_alive():
		return false
	if detail.has("second") and not (detail.second as BattleUnit).is_alive():
		detail.erase("second")
		for foe in hud.opponents:
			if foe.is_alive():
				detail["second"] = foe
				break
	return true


## Criador 2026-12-03: ao definir uma ação, o log mostra a ação já definida (a última da fila) e a
## que está prestes a ser definida. Texto da ação já definida ("" se a fila está vazia).
func queued_action_text() -> String:
	if _planned.is_empty() or _planned.back() >= _plan_options.size():
		return ""
	var i := _planned.size() - 1
	var command: String = _plan_options[_planned[i]]
	var detail: Dictionary = _planned_skills[i] if i < _planned_skills.size() else {}
	var label := command
	if command == FIGHT:
		var sk := StringName(detail.get("skill", &""))
		label = "ATTACK" if sk == &"" else NameCase.of(SkillBook.display_name(sk))
	var target: BattleUnit = _planned_targets[i] if i < _planned_targets.size() else null
	if target != null:
		label += " ▸ " + NameCase.of(target.display_name)
	return label


## Tipo da ação, para a cor no log: attack (ATTACK e magias físicas), magic, support (STAT/buff/cura),
## pray, item, wait (REST/PASS/REACT) ou other (ABSORB, FLEE, PARTY, DUAT...).
func action_kind(command: String, detail: Dictionary) -> String:
	match command:
		"FIGHT":
			var sk := StringName(detail.get("skill", &""))
			if sk == &"":
				return "attack"
			var def := SkillBook.def(sk)
			if String(def.get("cat", "")) == "STAT" or String(def.get("kind", "")) in ["buff", "heal"]:
				return "support"
			return "magic" if String(def.get("cat", "")) == "MAGI" else "attack"
		"PRAY": return "pray"
		"ITEM": return "item"
		"REST", "PASS", "REACT": return "wait"
	return "other"


func queued_action_kind() -> String:
	if _planned.is_empty() or _planned.back() >= _plan_options.size():
		return "other"
	var i := _planned.size() - 1
	return action_kind(_plan_options[_planned[i]], _planned_skills[i] if i < _planned_skills.size() else {})


func highlighted_action_kind() -> String:
	return action_kind(highlighted_action_text(), {})


## A ação que o cursor do plano está prestes a definir ("" se o cursor está em EXEC/UNDO).
func highlighted_action_text() -> String:
	var index: int = hud.plan_index
	if index < 0 or index >= _plan_options.size() or _plan_options[index] in ["EXEC", "UNDO"]:
		return ""
	return _plan_options[index]


## D-185: linha do log enquanto o cursor do plano está no ABSORB (a chance base é a diferença
## de SP; cada ponto de SP tirado no aperto soma 1%).
func plan_info(index: int) -> String:
	if index < 0 or index >= _plan_options.size() or _plan_options[index] != "ABSORB" \
			or not absorb_affordable(active_actor):
		return ""
	var chances: Array[int] = []
	for foe in hud.opponents:
		if foe.is_alive() and can_be_absorbed(foe):
			chances.append(maxi(0, active_actor.current_sp - foe.current_sp))
	if chances.is_empty():
		return "ABSORB  no foe can be absorbed"
	chances.sort()
	var spread := "%d%%" % chances[0] if chances[0] == chances.back() else "%d-%d%%" % [chances[0], chances.back()]
	return "ABSORB  base %s  +1%% per SP taken" % spread


var _absorb_targeting := false


func target_info() -> String:
	if not _absorb_targeting or hud.target < 0 or hud.target >= hud.opponents.size():
		return ""
	var foe: BattleUnit = hud.opponents[hud.target]
	if not can_be_absorbed(foe):
		return "ABSORB  this foe cannot be absorbed"
	return "ABSORB  base %d%%  +1%% per SP taken" % maxi(0, active_actor.current_sp - foe.current_sp)


## D-107 / D-143: humanos e o demônio do tesouro não são absorvidos.
func can_be_absorbed(foe: BattleUnit) -> bool:
	return foe.race != &"human" and foe.race != &"treasure"


## D-185: segurar Shift acelera animações e pausas de resultado; nunca as barras de tempo, o
## aperto do ABSORB, o contra-ataque nem a cena de morte.
const FAST_SPEED := 2.5
const GameSpeed := preload("res://scripts/core/game_speed.gd")
const FAST_MODES := ["busy", "continue", "announce"]
var _fast := false


func fast_forward_held() -> bool:
	return Input.is_key_pressed(KEY_SHIFT)


func sync_fast_forward() -> void:
	var want: bool = fast_forward_held() and hud != null and hud.mode in FAST_MODES and not _mash_active \
			and (rhythm == null or not rhythm._running) and (counter == null or not counter.running)
	if want != _fast:
		_fast = want
		Engine.time_scale = GameSpeed.scaled(FAST_SPEED if want else 1.0)


func _process(_delta: float) -> void:
	sync_fast_forward()


func _exit_tree() -> void:
	if _fast:
		_fast = false
		Engine.time_scale = GameSpeed.scaled()
	super._exit_tree()


## D-046: UNDO retira o último comando comprometido, sem gastar ato.
func undo_plan() -> void:
	if hud.mode != "plan" or _planned.is_empty():
		return
	_chosen = _plan_options.size() - 1
	command_chosen.emit()


## Usado pelo HUD para acender os marcadores verde dos atos comprometidos.
## D-046 / D-057: during the execution only the commands not started yet stay green, so
## the green pips never outnumber the acts left ("ACT 1/4" with two green was a bug).
func planned_acts_for(unit: BattleUnit) -> int:
	if unit == null or unit != active_actor:
		return 0
	if _exec_index < 0:
		return _planned_cost()
	var total := 0
	for i in range(_exec_index + 1, _planned.size()):
		total += _entry_cost(_planned_skills[i] if i < _planned_skills.size() else {})
	return total


## D-104: acts of the plan not committed to a queued command (the queue keeps its own).
func _free_plan_acts(unit: BattleUnit) -> int:
	return mini(BattleMath.MAX_AVAILABLE_ACTS, unit.acts_available) - _planned_cost()


## D-104: ABSORB can be paid now: Fallen, own turn (never a reaction), 2 free acts.
func absorb_affordable(unit: BattleUnit) -> bool:
	return unit != null and unit.can_absorb and not in_reaction and _exec_index < 0 \
		and _free_plan_acts(unit) >= ABSORB_ACTS


## D-104: the HUD dims the plan rows that refuse confirmation (ABSORB without 2 free acts),
## the same treatment as the FIGHT submenu rows the hero cannot pay.
func plan_row_disabled(index: int) -> bool:
	if hud == null or hud.mode != "plan" or index < 0 or index >= _plan_options.size():
		return false
	if _plan_options[index] == "PRAY" and active_actor != null and active_actor.is_silenced():
		return true  # D-202 SEGER: prece é proibida
	return _plan_options[index] == "ABSORB" and not absorb_affordable(active_actor)


func _entry_cost(detail: Dictionary) -> int:
	# D-231 provisória: PASS gasta 1 ACT (cai no custo padrão 1 abaixo). D-105: gasta 0.
	if not PASS_JUMP_PROVISIONAL and detail.get("pass", false): return 0
	if detail.has("all_acts_spent"):
		return int(detail.all_acts_spent)
	if detail.has("stone"):
		return SurvivalCastingStones.act_cost(String(detail.stone))
	if detail.has("pray"):
		return PrayerBook.act_cost(StringName(detail.pray))
	if detail.is_empty() or not detail.has("skill"): return 1
	return int(SkillBook.def(StringName(detail.skill)).get("acts", 1))


func _planned_cost() -> int:
	var total := 0
	for i in _planned.size():
		total += _entry_cost(_planned_skills[i] if i < _planned_skills.size() else {})
	return total


func _planned_en() -> int:
	var total := 0
	for detail in _planned_skills:
		if detail.has("stone"):
			continue
		if detail.has("skill") and StringName(detail.skill) != &"":
			total += int(SkillBook.def(StringName(detail.skill)).en) + int(detail.get("extra", 0))
	return total


func _planned_hp() -> int:
	var total := 0
	for detail in _planned_skills:
		if detail.has("stone"):
			continue
		if detail.has("skill") and StringName(detail.skill) != &"":
			total += SkillBook.hp_cost_of(StringName(detail.skill), active_actor.stats.max_hp if active_actor != null else 0)
	return total


func _planned_sp() -> int:
	var total := 0
	for detail in _planned_skills:
		if detail.has("stone"):
			continue
		if detail.has("skill") and StringName(detail.skill) != &"":
			total += int(SkillBook.def(StringName(detail.skill)).get("sp", 0))
	return total


func _is_shesasa_in_play() -> bool:
	if _shesasa_active:
		return true
	for u in state.units:
		if u.is_alive() and u.is_shesasa_bound():
			return true
	return false


## Linha onde o cursor do plano começa na próxima espera ("" = a primeira).
var _plan_cursor_row := ""


func _wait_plan_command(options: Array[String]) -> int:
	await _flush_log()
	_plan_options = options.duplicate()
	# Creator 2026-11-24: EXEC and UNDO only show once something is queued.
	if not _planned.is_empty():
		_plan_options.append("EXEC")
		_plan_options.append("UNDO")
	hud.mode = "plan"
	hud.plan_index = maxi(0, _plan_options.find(_plan_cursor_row))
	_plan_cursor_row = ""
	hud.plan_options = _plan_options
	hud.command_options = _plan_options
	hud.feedback = "Z: add command | X: EXEC | Backspace: UNDO"
	_chosen = -99
	_refresh_all()
	await command_chosen
	hud.mode = "busy"
	if _chosen == options.size():
		return -2
	if _chosen == options.size() + 1:
		return -3
	return _chosen


func target_units() -> Array[BattleUnit]:
	if target_side == "any":
		var all_units: Array[BattleUnit] = []
		all_units.append_array(hud.opponents)
		all_units.append_array(hud.players)
		return all_units
	if target_side != "player":
		return hud.opponents
	# D-204: a alma que está agindo pode escolher a si mesma; os heróis nunca a miram.
	if active_actor != null and active_actor.is_soul:
		var mine: Array[BattleUnit] = hud.players.duplicate()
		mine.append(active_actor)
		return mine
	return hud.players


## D-244: one place for the target filter, so skills whose validity depends on the caster
## (the ACT transfer receivers) work in the picker, the cursor and the click.
func _target_ok(u: BattleUnit) -> bool:
	if _target_filter_skill == &"":
		return u.is_alive()
	return u.is_alive() and SkillFx.cond_met(_target_filter_skill, u, false, _target_filter_caster, _target_filter_acts)


func first_living_target() -> int:
	var units := target_units()
	if _target_filter_skill != &"":
		for i in units.size():
			if _target_ok(units[i]):
				return i
	for i in units.size():
		if units[i].is_alive():
			return i
	return -1


func _wait_filtered_target(side: String, filter_skill: StringName,
		caster: BattleUnit = null, acts: int = -1) -> BattleUnit:
	_target_filter_skill = filter_skill
	_target_filter_caster = caster
	_target_filter_acts = acts
	var chosen: BattleUnit = await _wait_target(side)
	_target_filter_skill = &""
	_target_filter_caster = null
	_target_filter_acts = -1
	return chosen


func _wait_target(side: String = "enemy") -> BattleUnit:
	await _flush_log()
	var same_side := target_side == side
	target_side = side
	# D-057: queuing several commands on one target keeps the cursor on the last target.
	var units := target_units()
	var valid_cursor: bool = same_side and hud.target >= 0 and hud.target < units.size() and units[hud.target].is_alive()
	if valid_cursor and _target_filter_skill != &"" and not _target_ok(units[hud.target]):
		valid_cursor = false
	if not valid_cursor:
		hud.target = first_living_target()
	if hud.target < 0:
		_target_filter_skill = &""
		return null
	# D-182: alvo único (o único vivo, mesmo com outros caídos) não pede confirmação.
	var living: Array[BattleUnit] = []
	for u in units:
		if u.is_alive():
			living.append(u)
	if living.size() == 1 and (_target_filter_skill == &"" or _target_ok(living[0])):
		var only := units.find(living[0])
		_selected_target = only
		hud.target = only
		hud.mode = "busy"
		_target_filter_skill = &""
		return living[0]
	hud.mode = "target"
	var label := "target" if target_side == "any" else ("ally" if target_side == "player" else "enemy")
	hud.message = "Choose %s: Left / Right or click. Z: confirm. X: back." % label
	_selected_target = -1
	await target_selected
	hud.mode = "busy"
	var out: BattleUnit = target_units()[_selected_target] if _selected_target >= 0 else null
	_target_filter_skill = &""
	return out


func submit_target(index: int) -> void:
	if hud.mode != "target" or index < 0 or index >= target_units().size():
		return
	var u: BattleUnit = target_units()[index]
	if not u.is_alive():
		return
	if _target_filter_skill != &"" and not _target_ok(u):
		var msg := "NO VENOM" if bool(SkillFx.fx_of(_target_filter_skill).get("req_venom", false)) else \
				("NO ACT ROOM" if bool(SkillFx.fx_of(_target_filter_skill).get("act_transfer", false)) else "INVALID TARGET")
		hud.announce(msg)
		return
	_selected_target = index
	hud.target = index
	target_selected.emit()


func cancel_target() -> void:
	if hud.mode == "target":
		_selected_target = -1
		target_selected.emit()


func run_battle() -> void:
	_append_log("Battle start.")
	_connect_es()
	while not state.is_over():
		waiting_players.clear()
		var es_down: Array = state.units.filter(func(u: BattleUnit) -> bool: return u.es_broken)
		state.start_round()
		for u: BattleUnit in es_down:
			if not u.es_broken:
				_append_log("%s's magic shield returns (%d ES)." % [u.display_name, u.current_es])
				_event("%s  ES BACK" % short_name(u))
		for u in state.units:
			u.passive_stance = false  # D-124: the stance lasts only through the round it was taken
		prayer.round_start()
		if state.round_number > 1:
			hud.announce("ROUND %02d" % state.round_number)
			_event("ROUND %02d" % state.round_number)
		_refresh_all()
		await _burn_tick()
		if not is_inside_tree(): return
		await _status_tick()
		if not is_inside_tree(): return
		if state.is_over(): break
		var unit := _next_live_actor()
		while unit != null:
			turn_owner = unit
			_expire_stages(unit)
			prayer.expire(unit)
			if _skip_if_asleep(unit):
				pass
			elif unit.trapped_actions > 0:
				_auto_pass_trapped(unit)
			elif unit.is_player:
				await _player_turn(unit)
			else:
				await _enemy_turn(unit)
			prayer.turn_end(unit)
			_refresh_all()
			if state.is_over(): break
			var finished := unit
			unit = _next_live_actor()
			if unit != null and finished.is_alive() and GameSettings.counter_option("turn_end_cut"):
				hud.mode = "busy"  # o menu do turno que acabou nao fica clicavel durante o corte
				await round_end_fx.play_turn_cut(finished)
				if not is_inside_tree(): return
		# D-058: between rounds nobody owns the turn (the HUD turn strip shows no one).
		turn_owner = null
		if state.is_over(): break
		_expire_stages(null)
		prayer.expire(null)
		# D-124: a round with only auto-PASSes would never free anyone; it counts as one action.
		if _round_actions == 0:
			_global_action_done(true)
		_round_actions = 0
		_shesasa_active = false
		_shesasa_just_cast = false
		state.end_round()
		_append_log("End of round %d: +20%% EN." % state.round_number)
		_event("ROUND %d END  +20%% EN" % state.round_number)
		# D-229: o round seguinte so comeca quando a faixa de turnos renasce.
		round_end_fx.play(state.round_number)
		await round_end_fx.relit
		if not is_inside_tree(): return
	if state.fallen_fell():
		await _play_death()
	else:
		await _flush_log()
		if not is_inside_tree(): return
		_show_result()


## D-193: toda perda de ES aparece no registro (o HUD do ES aguarda o protótipo escolhido).
func _connect_es() -> void:
	for u in state.units:
		var cb := _on_es_hit.bind(u)
		if u.stats.es_bearer and not u.es_hit.is_connected(cb):
			u.es_hit.connect(cb)


## Adiado: a linha do ES sai depois da linha do golpe que a causou.
func _on_es_hit(absorbed: int, broke: bool, en_lost: int, unit: BattleUnit) -> void:
	_tell_es_hit.call_deferred(unit, absorbed, unit.current_es, broke, en_lost)


func _tell_es_hit(unit: BattleUnit, absorbed: int, left: int, broke: bool, en_lost: int) -> void:
	if not is_inside_tree() or hud == null:
		return
	_append_log("%s's magic shield takes %d (%d/%d ES)." % [unit.display_name, absorbed, left, unit.max_es()])
	if broke:
		_append_log("%s's magic shield breaks: -%d EN." % [unit.display_name, en_lost])
		_event("%s  ES BREAK  -%d EN" % [short_name(unit), en_lost])
	else:
		_event("%s  ES %d/%d" % [short_name(unit), left, unit.max_es()])


## Creator 2026-11-23: Fallen died. The penalty is stored first (half of every stat gain,
## the odd half kept; counters and skills stay), then the cutscene plays over the battle
## and the game goes back to the title screen. A defeat also zeroes Yoch's PP (D-048).
func _play_death() -> void:
	prayer.battle_end(false)
	var before := ProgressStore.load_gains()
	var after := ProgressStore.halve_gains()
	ProgressStore.add_death()
	var losses := {}
	for stat in before.keys():
		losses[stat] = int(before[stat]) - int(after[stat])
	_append_log("DEFEAT.")
	_event("DEFEAT")
	phase_text = "DEFEAT"
	hud.mode = "death"
	hud.feedback = ""
	_refresh_all()
	var layer := CanvasLayer.new()
	layer.name = "DeathLayer"
	layer.layer = 50
	add_child(layer)
	death_cutscene = DEATH_CUTSCENE.new()
	death_cutscene.name = "DeathCutscene"
	death_cutscene.losses = losses
	layer.add_child(death_cutscene)
	await death_cutscene.finished
	if is_inside_tree():
		_leave_after_death()


## Overridden by tests, which must not change the scene.
func _leave_after_death() -> void:
	get_tree().change_scene_to_file(DEATH_SCENE)


func _next_live_actor() -> BattleUnit:
	# D-105: a turn ended with PASS joins the streak; any other turn breaks it. Between
	# rounds nobody owns the turn, so the streak starts empty each round.
	var jumped_pass := _pass_jump
	_pass_jump = false
	if turn_owner == null:
		_pass_streak.clear()
	elif _turn_passed:
		_pass_streak[turn_owner.id] = true
	else:
		_pass_streak.clear()
	_turn_passed = false
	if turn_owner == null:
		_jump_resume = null
	elif _jump_resume != null:
		# O aliado do salto acabou: a ordem recomeça logo depois de quem passou (o inimigo
		# que foi pulado age agora).
		var at := state.turn_order.find(_jump_resume)
		_jump_resume = null
		if at >= 0:
			state.turn_index = at + 1
	elif jumped_pass:
		var ally := _pass_jump_ally(turn_owner)
		if ally != null:
			_jump_resume = turn_owner
			return ally
	# Reserving acts changes presentation scheduling, not the shared resource pool.
	for i in state.turn_order.size():
		var unit := state.next_actor()
		if unit == null: return null
		# D-047: REACT reserves acts without spending them; skip that player's turns
		# so the enemy still gets its turn instead of skipping to the next round.
		if waiting_players.has(unit.id): continue
		# D-105: back to someone who passed with no real turn since: everyone left with a
		# turn passed too, so the round ends.
		if _pass_streak.has(unit.id): return null
		return unit
	return null


## Regra provisória (2026-12-02): o outro aliado que recebe a vez de quem passou (ignora a AGI);
## o primeiro da ordem depois de quem passou. Null se ninguém puder agir.
func _pass_jump_ally(passer: BattleUnit) -> BattleUnit:
	var order := state.turn_order
	var from := order.find(passer)
	for k in range(1, order.size()):
		var u: BattleUnit = order[(from + k) % order.size()]
		if u == passer or not u.is_player or not u.is_alive() or u.acts_available <= 0:
			continue
		if waiting_players.has(u.id) or _pass_streak.has(u.id) or u.has_status(SkillFx.SLEEP_ID):
			continue
		return u
	return null


func _commands(unit: BattleUnit, reacting: bool = false) -> Array[String]:
	# D-105 (creator 2026-11-25): PASS sits right before REST on the own turn; neither
	# REST nor PASS is a reaction. D-104: ABSORB is an action of the hero's own turn, never a reaction.
	var options: Array[String] = [FIGHT, "ITEM"]
	if not reacting: options.append_array(["PASS", "REST"])
	if unit.can_absorb and not reacting: options.append("ABSORB")
	if unit != null and unit.is_shesasa_bound() and unit.skills.is_empty():
		options.erase(FIGHT)
	if reacting:
		var no_counter := bool(SkillBook.def(_announced_skill).get("no_counter", false))
		# D-045: only the attacked character may block (DEFEND) or use any command;
		# another reactor may only counter-attack or use an item.
		# D-139 BLADE DANCE (`no_counter`): cannot be reacted to offensively (DEFEND only, no COUNTER/FIGHT).
		if unit != reaction_defender:
			var limited: Array[String] = []
			if no_counter: limited.assign(["ITEM"])
			else: limited.assign([FIGHT, "ITEM"])
			return prayer.commands_for(unit, limited)
		if no_counter:
			options.erase(FIGHT)
		options.append("DEFEND")
	else:
		# Creator 2026-11-24: REACT is only offered when an enemy action is announced (the
		# reaction prompt), not in the own-turn menu. Tests can still reserve acts.
		if offer_reserve: options.append("REACT")
	return prayer.commands_for(unit, options)


func _execute_command(unit: BattleUnit, command: String, reacting: bool = false, chain: bool = false, skill: Dictionary = {}, planned: BattleUnit = null) -> bool:
	_high_speed = false
	if command == "PRAY":
		return await prayer.execute(unit, skill, reacting)
	if command == FIGHT and not skill.is_empty():
		return await _execute_skill(unit, skill, reacting, planned)
	if command == FIGHT and skill.is_empty() and unit.is_shesasa_bound():
		hud.announce("BOUND")
		_append_log("%s is bound by Shesasa and cannot perform physical attacks." % unit.display_name)
		return false
	phase_text = "SELECT " + command + " TARGET"
	action_attacker = unit
	action_defender = null
	attack_result = BattleMath.RhythmResult.MISS
	defense_result = BattleMath.RhythmResult.MISS
	if command == "ABSORB":
		return await _execute_absorb(unit, planned, reacting)
	var defender: BattleUnit = null
	if command == FIGHT:
		defender = await _planned_or_new_target(planned)
		if defender == null: return false
	elif command == "ITEM" and reacting:
		defender = await _wait_target("player")
		if defender == null: return false
	# D-038: REST never spends an act — it ends participation and stores the
	# remaining ones. Handle it before the shared spend_act() gate below.
	if command == "REST":
		unit.passive_stance = true
		return _execute_rest(unit, reacting)
	if command == "PASS":
		return _execute_pass(unit)
	if not unit.spend_act():
		_event("%s  NO ACT" % short_name(unit))
		return false
	action_attacker = unit
	action_defender = defender if defender != null else unit
	phase_text = "REACTION " + command if reacting else command
	_refresh_all()
	unit.passive_stance = command in ["ITEM", "DEFEND"]
	match command:
		FIGHT:
			_clear_roles()
			_set_role(unit, "ATTACK")
			_set_role(defender, "TARGET")
			# D-219: linha de intenção antes da ação no Battle Log.
			_event("%s announces Attack on %s." % [short_name(unit), short_name(defender)])
			await _perform_attack(unit, defender, basic_power, reacting, false, false, chain)
		"ITEM":
			var recipient: BattleUnit = defender if defender != null else unit
			if reacting: _set_role(unit, "REACT")
			var healed := recipient.heal(6)
			fx.play("HEAL", recipient, healed)
			if unit.pays_item_sp: unit.add_sp(-2)
			_append_log("%s uses item on %s: +%d HP%s." % [unit.display_name, recipient.display_name, healed, " (-2 SP)" if unit.pays_item_sp else ""])
			_event("%s ITEM → %s  +%d HP" % [short_name(unit), short_name(recipient), healed])
			if reacting: unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
		"DEFEND":
			unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
			_set_role(unit, "DEFEND")
			_append_log("%s reacts with DEFEND (1 act spent)." % unit.display_name)
			_event("%s  DEFEND" % short_name(unit))
	if command == "ITEM":
		hud.feedback = "%s: HP %d/%d | 1 ACT spent" % [action_defender.display_name, action_defender.current_hp, action_defender.stats.max_hp]
	_refresh_all()
	return true


## D-104 (creator 2026-11-25): ABSORB spends exactly 2 ACT and resolves at once on the
## target just chosen. Refused (false, nothing spent) as a reaction, for anyone but Fallen
## or without 2 acts free of the queue.
func _execute_absorb(unit: BattleUnit, target: BattleUnit, reacting: bool) -> bool:
	if reacting or not absorb_affordable(unit):
		return false
	var defender := await _planned_or_new_target(target)
	if defender == null:
		return false
	# D-143 (7.4, Survival): the treasure demon cannot be absorbed either; nothing is spent.
	if defender.race == &"treasure":
		_append_log("%s slips out of the absorption." % defender.display_name)
		_event("NO ABSORB: TREASURE")
		hud.feedback = "The treasure demon cannot be absorbed."
		return false
	# D-107 (creator 2026-11-25): humans cannot be absorbed; nothing is spent.
	if defender.race == &"human":
		_append_log("%s cannot absorb a human." % unit.display_name)
		_event("NO ABSORB: HUMAN")
		hud.feedback = "Humans cannot be absorbed."
		return false
	unit.acts_available -= ABSORB_ACTS
	unit.turn_acted = true # D-182: ABSORB gasta atos sem passar por spend_act().
	action_attacker = unit
	action_defender = defender
	phase_text = "ABSORB"
	_clear_roles()
	_event("%s ABSORB → %s" % [short_name(unit), short_name(defender)])
	await _perform_absorption(unit, defender)
	_refresh_all()
	return true


## D-057 (creator 2026-11-25): the target was chosen when the command was planned and is
## used without asking. Only when it fell meanwhile does the game ask for another one;
## X declines and the command's act is not spent (it goes back to the hero).
## D-222: skills with `targets: "ANY"` (VENOM BITE / Peseh Metut) pick among foes AND allies (the user included),
## and `req_venom` only accepts targets that carry VENOM.
func _skill_side(skill: StringName) -> String:
	return "any" if String(SkillBook.def(skill).get("targets", "")) == "ANY" else "enemy"


func _wait_skill_target(detail: Dictionary) -> BattleUnit:
	if detail.is_empty():
		return await _wait_target()
	var skill := StringName(detail.skill)
	var side := _skill_side(skill)
	var gated := bool(SkillFx.fx_of(skill).get("req_venom", false)) or not String(SkillFx.fx_of(skill).get("cond", "")).is_empty()
	var chosen: BattleUnit = null
	if gated:
		chosen = await _wait_filtered_target(side, skill)
	else:
		chosen = await _wait_target(side)
	target_side = "enemy"
	return chosen


func _planned_or_new_skill_target(planned: BattleUnit, skill: StringName) -> BattleUnit:
	var side := _skill_side(skill)
	if side == "enemy":
		return await _planned_or_new_target(planned)
	if planned != null and planned.is_alive():
		return planned
	if planned != null:
		await _flush_log()
		_clear_roles()
		hud.announce("CHOOSE ANOTHER TARGET")
	var chosen: BattleUnit = await _wait_filtered_target(side, skill)
	target_side = "enemy"
	return chosen


func _planned_or_new_target(planned: BattleUnit, side: String = "enemy") -> BattleUnit:
	if planned != null and planned.is_alive():
		return planned
	if planned != null:
		# The fall and the rest of the result are read first; then the banner and the prompt.
		await _flush_log()
		_clear_roles()
		hud.announce("CHOOSE ANOTHER TARGET")
	return await _wait_target(side)


## D-038: REST consome zero ACT, encerra a participação na rodada, guarda os
## atos restantes (teto D-005) e recupera exatamente 2 EN — a mesma regra do
## controlador base e da interface jogável.
func _execute_rest(unit: BattleUnit, reacting: bool) -> bool:
	unit.passive_stance = true
	if unit.prays:
		return prayer.rest(unit, reacting)
	var remaining: int = unit.acts_available
	unit.store_acts(remaining)
	unit.acts_available = 0
	var before: int = unit.current_en
	unit.recover_en_flat(BattleMath.REST_EN_RECOVERY)
	var es_gain := unit.es_rest()
	if es_gain > 0:
		_append_log("%s rests the shield: +%d ES (%d/%d)." % [unit.display_name, es_gain, unit.current_es, unit.max_es()])
	action_attacker = unit
	action_defender = unit
	phase_text = "REST"
	fx.play("REST", unit, unit.current_en - before)
	_append_log("%s %s: +%d EN, %d act(s) stored; round participation ended." % [
		unit.display_name, "reacts with REST" if reacting else "rests",
		BattleMath.REST_EN_RECOVERY, remaining])
	if reacting: _set_role(unit, "REACT")
	_event("%s  REST  +%d EN  %d ACT KEPT" % [short_name(unit), unit.current_en - before, remaining])
	if reacting: unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
	hud.feedback = "%s: EN %d/%d | 0 ACT spent, %d stored" % [
		unit.display_name, unit.current_en, unit.effective_max_en(), remaining]
	_refresh_all()
	return true


## D-105 (creator 2026-11-25): PASS spends no act and hands the turn over; the hero keeps
## the acts left, takes later turns of the same round normally (acting or reacting) and
## whatever is still unused at the end of the round goes to the stock (D-005). No EN, no SP.
func _execute_pass(unit: BattleUnit) -> bool:
	# Regra provisória (criador 2026-12-02): PASS gasta 1 ACT e a vez vai já ao outro aliado.
	if PASS_JUMP_PROVISIONAL and not unit.spend_act():
		return false
	unit.passive_stance = true
	_turn_passed = true
	_pass_jump = PASS_JUMP_PROVISIONAL
	action_attacker = unit
	action_defender = null
	phase_text = "PASS"
	_append_log("%s passes the turn: %d act(s) kept." % [unit.display_name, unit.acts_available])
	_event("%s  PASS" % short_name(unit))
	hud.feedback = "%s: %d ACT spent, %d kept" % [unit.display_name, 1 if PASS_JUMP_PROVISIONAL else 0, unit.acts_available]
	_refresh_all()
	return true


func _player_turn(unit: BattleUnit) -> void:
	_turn_passed = false
	_exec_done = false
	active_actor = unit
	action_attacker = unit
	action_defender = null
	phase_text = "PLAYER COMMAND"
	hud.feedback = ""
	if unit.acts_available <= 0: return
	_append_log("%s: %d acts available." % [unit.display_name, unit.acts_available])
	_clear_roles()
	_event("%s  TURN" % short_name(unit))
	var options := _commands(unit)
	# D-046: o jogador compromete até quatro atos antes da resolução; os marcadores verdes
	# mostram os comandos que ainda vão rodar.
	# D-057 (criador 2026-11-25): o alvo de cada comando é escolhido no plano e a fila roda
	# inteira, um comando depois do outro, sem perguntar nada; só se o alvo cair o jogo
	# pede outro alvo (X recusa e o ato não é gasto). Atos que sobram depois da fila (não
	# planejados, ganhos com WEAK +1 ou devolvidos) são planejados de novo no mesmo turno:
	# o turno só acaba com 0 atos ou com REST.
	var remembered := false
	while unit.is_alive() and not state.is_over() and unit.acts_available > 0:
		active_actor = unit
		var max_acts := mini(BattleMath.MAX_AVAILABLE_ACTS, unit.acts_available)
		_planned.clear()
		_planned_skills.clear()
		_planned_targets.clear()
		_exec_index = -1
		_auto_exec = false
		prayer.begin_plan(unit)
		# D-185: uma fila reposta pelo R fica aberta até o EXEC, mesmo cheia.
		var held := false
		while (held and not _planned.is_empty()) or _planned_cost() < max_acts \
				or prayer.can_continue(unit, _planned_skills):
			var choice := await _wait_plan_command(options)
			if choice == REPEAT_CHOICE:
				_apply_repeat(unit, options, max_acts)
				held = not _planned.is_empty()
				if held:
					_plan_cursor_row = "EXEC"
				else:
					hud.press_command(0, "reject")
				continue
			if choice == -2:  # EXEC
				break
			if choice == -3:  # UNDO
				if prayer.undo_allocation(unit, _planned_skills):
					continue
				if not _planned.is_empty():
					_mark_target(_planned_targets.back(), -1)
					_planned.remove_at(_planned.size() - 1)
					_planned_skills.remove_at(_planned_skills.size() - 1)
					_planned_targets.remove_at(_planned_targets.size() - 1)
					prayer.recharge(unit, _planned_skills)
				# Com atos livres de novo, o plano volta a se comportar como o manual.
				if _planned_cost() < max_acts:
					held = false
				continue
			if choice < 0:
				break
			var chosen: String = options[choice]
			# D-104 (creator 2026-11-25): ABSORB is not queued. Its target is chosen and it
			# resolves now for 2 ACT; the queue stays as it was and the plan goes on.
			if chosen == "ABSORB":
				_auto_exec = false
				if not absorb_affordable(unit):
					continue
				_absorb_targeting = true
				var absorb_target := await _wait_target()
				_absorb_targeting = false
				_auto_exec = false
				if absorb_target == null:
					continue
				hud.page_log()
				if await _execute_command(unit, "ABSORB", false, false, {}, absorb_target):
					await _pause_result()
				_auto_exec = false
				if not is_inside_tree(): return
				if not unit.is_alive() or state.is_over():
					break
				max_acts = mini(BattleMath.MAX_AVAILABLE_ACTS, unit.acts_available)
				continue
			# D-111: commands a mode resolves at once without queueing or spending an act
			# (Survival PARTY). The base battle has none.
			if await _immediate_command(unit, chosen):
				_auto_exec = false
				if not is_inside_tree(): return
				if not unit.is_alive() or state.is_over():
					break
				max_acts = mini(BattleMath.MAX_AVAILABLE_ACTS, unit.acts_available)
				continue
			# D-204: a alma faz uma única ação por round.
			if _single_action(unit) and not _planned.is_empty() and chosen != "PRAY":
				_auto_exec = false
				continue
			# Nada entra depois de um REST ou PASS que já está na fila reposta.
			if held and not _planned.is_empty() and options[_planned.back()] in ["REST", "REACT", "PASS"]:
				_auto_exec = false
				continue
			# D-105: the PASS entry costs no act (see _entry_cost).
			var detail: Dictionary = {"pass": true} if chosen == "PASS" else {}
			# D-048: with every act committed only +1 PP on a queued spell is left.
			if chosen != "PRAY" and _planned_cost() >= max_acts:
				_auto_exec = false
				continue
			if chosen == "PRAY" and unit.is_silenced():
				_silence_fail(unit)
				_auto_exec = false
				continue
			if chosen == "PRAY":
				detail = await prayer.plan_pick(unit, _planned_skills, max_acts - _planned_cost())
				if detail.is_empty() or detail.has("allocated"):
					_auto_exec = false
					continue
				if _single_action(unit) and not _planned.is_empty():
					_auto_exec = false
					continue
			if chosen == FIGHT and not unit.skills.is_empty():
				detail = await _wait_skill_menu(unit, max_acts - _planned_cost(),
					unit.current_en - _planned_en(), unit.current_hp - _planned_hp(), unit.current_sp - _planned_sp())
				if detail.is_empty():
					_auto_exec = false
					continue
				if StringName(detail.skill) == &"":
					detail = {}
				else:
					var picked_skill := StringName(detail.skill)
					# D-139 / D-118: IMEDIATO skills (Rock Body / Stone Body) resolve on the spot without queueing or reaction.
					if SkillBook.is_immediate(picked_skill):
						hud.page_log()
						if await _execute_command(unit, FIGHT, false, false, detail):
							await _pause_result()
						_auto_exec = false
						if not is_inside_tree(): return
						if not unit.is_alive() or state.is_over():
							break
						if _single_action(unit):
							_end_single_action(unit)
							return
						max_acts = mini(BattleMath.MAX_AVAILABLE_ACTS, unit.acts_available)
						continue
					# D-139 BLADE DANCE (`all_acts`): spends every remaining act in the plan.
					if bool(SkillBook.def(picked_skill).get("all_acts", false)):
						detail["all_acts_spent"] = maxi(1, max_acts - _planned_cost())
			var target: BattleUnit = null
			if _needs_enemy_target(chosen, detail):
				target = await _wait_skill_target(detail)
				if target == null:
					_auto_exec = false
					continue
			# criador 2026-11-30: o resto das escolhas do comando também é feito agora, ao montar a fila.
			if not await _plan_choices(unit, chosen, detail, target):
				_auto_exec = false
				continue
			_planned.append(choice)
			_planned_skills.append(detail)
			_planned_targets.append(target)
			# Indicador em tempo real: atos da fila apontados para cada inimigo.
			_mark_target(target, 1)
			prayer.after_append(unit, _planned_skills)
			# REST (D-038) encerra a participação; REACT reserva os atos restantes; PASS
			# (D-105) fecha a fila e passa a vez com os atos que sobrarem.
			if chosen in ["REST", "REACT", "PASS"]:
				break
			# Uma prece que ainda aceita +1 PP deixa o plano aberto até o EXEC.
			if _single_action(unit) and (chosen != "PRAY" or not prayer.can_continue(unit, _planned_skills)):
				_auto_exec = false
				break
			if _auto_exec:
				_auto_exec = false
				break
		if _planned.is_empty():
			return
		if options[_planned.back()] == "REACT":
			waiting_players[unit.id] = true
			_append_log("%s reserves %d acts for enemy announcements." % [unit.display_name, unit.acts_available])
			prayer.release_unresolved(unit, _planned_skills)
			_planned.clear()
			_planned_skills.clear()
			_planned_targets.clear()
			return
		# The lines on screen while planning (turn, queued spells) were read: EXEC starts a
		# fresh page, so they never cost an extra Z before the first command.
		# Só a primeira fila do turno conta (atos ganhos no meio abrem filas menores).
		if not remembered:
			remembered = true
			_remember_plan(unit, options)
		hud.page_log()
		var chain_open := false
		var chain_target: BattleUnit = null
		for i in _planned.size():
			if not unit.is_alive() or state.is_over():
				break
			_exec_index = i
			var command: String = options[_planned[i]]
			var detail: Dictionary = _planned_skills[i]
			var target: BattleUnit = _planned_targets[i]
			# D-043: consecutive ATTACKs on the same target share one rhythm line; it closes
			# when the next command changes target or the target fell.
			if chain_open and (target != chain_target or target == null or not target.is_alive()):
				rhythm.stop_chain()
				chain_open = false
			var chain: bool = command == FIGHT and detail.is_empty() and target != null \
				and i + 1 < _planned.size() and options[_planned[i + 1]] == FIGHT \
				and _planned_skills[i + 1].is_empty() and _planned_targets[i + 1] == target
			_player_interrupted = false
			_interrupt_gainer = null
			# A chained ATTACK on the same target is not announced again ("attacks" once).
			_chain_continues = chain_open and target == chain_target
			var done := await _execute_command(unit, command, false, chain, detail, target)
			_exec_done = _exec_done or done
			_chain_continues = false
			if not done:
				# D-057: declined (the target fell and X was pressed): this command and the
				# following ones do not run and spend no act; the hero plans again.
				break
			# D-118 Lior: heal on each completed action (not on the cast of Lior itself).
			var is_lior_cast: bool = command == "PRAY" and StringName(detail.get("pray", &"")) == PrayerBook.LIOR
			if not _player_interrupted and not is_lior_cast and unit.is_alive():
				prayer.tick_lior(unit)
			_global_action_done()
			# D-118 Esh Ochelet: the marked hero is bitten after each action it completes.
			if not _player_interrupted and unit.is_alive():
				prayer.tick_ochelet(unit)
			# Creator 2026-11-25: the rail leaves the screen as soon as no hit follows on it
			# (the target died, the hero was interrupted or this was the last command); it
			# used to stay through the result pause, over the empty spot of a dead enemy.
			if chain and (target == null or not target.is_alive() or _player_interrupted \
					or i == _planned.size() - 1 or not unit.is_alive() or state.is_over()):
				rhythm.stop_chain()
				chain = false
			chain_open = chain
			chain_target = target if chain else null
			# D-057 (creator 2026-11-25): the queued commands run one after the other with
			# no Z in between; the queue only lets the hit and its number finish. The result
			# pause comes after the last command (or after an interruption).
			var last := i == _planned.size() - 1 or not unit.is_alive() or state.is_over()
			if _player_interrupted:
				# D-049: an interrupted hero loses every following command of the plan,
				# with its act; the interrupter gains +1 act per lost command (D-005 cap).
				# D-057: told inside the same result, before its Z.
				var lost_acts := 0
				for j in range(i + 1, _planned.size()):
					if options[_planned[j]] not in (["REST", "REACT"] if PASS_JUMP_PROVISIONAL else ["REST", "REACT", "PASS"]):
						lost_acts += _entry_cost(_planned_skills[j])
				_lose_queue(unit, _planned.slice(i + 1).map(func(c: int) -> String: return options[c]), _interrupt_gainer, lost_acts)
				await _pause_result()
				break
			if last:
				await _pause_result()
			elif not chain:
				# Creator 2026-11-25: chained hits on the same target restart the pointer at
				# once; only a change of command or target waits for the hit to finish.
				await _next_hit_on_same_target()
				if not is_inside_tree(): return
		_exec_index = -1
		prayer.release_unresolved(unit, _planned_skills)
		_planned.clear()
		_planned_skills.clear()
		_planned_targets.clear()
		# Whatever path ended the queue, no chained rail outlives it.
		if chain_open or rhythm._chain_mode:
			rhythm.stop_chain()
		_refresh_all()
		# D-105: PASS ends this turn with the acts left; they wait for a later turn.
		if _turn_passed:
			return
		if _single_action(unit) and _exec_done:
			_end_single_action(unit)
			return


## D-204: a alma invocada faz uma única ação por round (os ACT que sobram vão para o estoque).
var _exec_done := false


func _single_action(unit: BattleUnit) -> bool:
	return unit != null and unit.is_soul


func _end_single_action(unit: BattleUnit) -> void:
	waiting_players[unit.id] = true


## Criador 2026-11-30: "tem que selecionar tudo antes". Além do alvo do golpe (D-057), a
## fila escolhe o aliado de cura/buff, o 2º alvo e (no Survival) o item e quem o recebe; o EXEC
## roda sem perguntar, salvo alvo que caiu (mesma regra da D-057). Preenche `detail`; false = X.
func _plan_choices(unit: BattleUnit, command: String, detail: Dictionary, target: BattleUnit) -> bool:
	if command != FIGHT or not detail.has("skill"):
		return true
	var skill := StringName(detail.skill)
	var d := SkillBook.def(skill)
	# D-244: the ACT transfer chooses its receiver now (another living ally with room for all
	# the free acts); a queue that already spent acts leaves fewer acts to hand over.
	if bool(SkillFx.fx_of(skill).get("act_transfer", false)):
		var receiver := await _pick_transfer_ally(unit, skill, maxi(1, _free_plan_acts(unit)))
		if receiver == null:
			return false
		detail["ally"] = receiver
		return true
	if _needs_ally_target(unit, skill) and _allies_of(unit).size() > 1:
		var ally := await _pick_ally()
		if ally == null:
			return false
		detail["ally"] = ally
	if bool(d.get("dual", false)):
		var second := await _pick_second(skill, target)
		if second == null:
			return false
		detail["second"] = second
	return true


## D-106 DARK BOON / D-129: magias que escolhem um aliado. D-244: o DOA de ACT também.
func _needs_ally_target(unit: BattleUnit, skill: StringName) -> bool:
	var d := SkillBook.def(skill)
	return (d.kind == "heal" and bool(SkillFx.fx_of(skill).get("ally", false))) \
			or (d.kind == "buff" and bool(SkillFx.fx_of(skill).get("ally_only", false))) \
			or bool(SkillFx.fx_of(skill).get("act_transfer", false)) \
			or (_chooses_buff_ally(unit) and POSITIVE_ALLY_BUFFS.has(skill))


func _pick_ally() -> BattleUnit:
	var enemy_cursor: int = hud.target if target_side == "enemy" else -1
	var ally: BattleUnit = await _wait_target("player")
	target_side = "enemy"
	hud.target = enemy_cursor # D-057: o cursor de inimigo não herda o índice do aliado.
	return ally


## D-244: the receiver of the acts. Same cursor care as `_pick_ally`, but only another living
## ally that still fits every act the transfer will move can be confirmed.
func _pick_transfer_ally(unit: BattleUnit, skill: StringName, acts: int) -> BattleUnit:
	var enemy_cursor: int = hud.target if target_side == "enemy" else -1
	var receiver: BattleUnit = await _wait_filtered_target("player", skill, unit, acts)
	target_side = "enemy"
	hud.target = enemy_cursor
	return receiver


## D-244: a legal receiver of the ACT Baton Pass: another living ally of the same side with
## room for every act in the available acts + stock (D-005), never the caster itself.
func _transfer_ok(unit: BattleUnit, receiver: BattleUnit, acts: int) -> bool:
	if unit == null or receiver == null or receiver == unit:
		return false
	if not unit.is_alive() or not receiver.is_alive():
		return false
	if receiver.is_player != unit.is_player:
		return false
	return receiver.can_receive_acts(maxi(1, acts))


func _any_transfer_receiver(unit: BattleUnit, acts: int) -> bool:
	for ally in _allies_of(unit):
		if _transfer_ok(unit, ally, acts):
			return true
	return false


## D-244: the receiver of a queued transfer. Keeps the one chosen while planning when it is
## still legal; otherwise asks again. `null` = X or nobody has room, and the command is
## cancelled before any cost is paid (D-057).
func _transfer_receiver_for(unit: BattleUnit, skill: StringName, detail: Dictionary) -> BattleUnit:
	var acts := maxi(1, unit.acts_available)
	var chosen: BattleUnit = detail.get("ally")
	if _transfer_ok(unit, chosen, acts):
		return chosen
	if chosen != null:
		await _flush_log()
		hud.announce("CHOOSE ANOTHER TARGET")
		_flash_feedback("CHOOSE ANOTHER TARGET")
		_event("%s  TARGET DOWN" % short_name(chosen))
	if not _any_transfer_receiver(unit, acts):
		await _flush_log()
		_append_log("%s cannot hand over the acts: no ally has room for %d." % [unit.display_name, acts])
		_flash_feedback("NO ACT ROOM")
		_event("%s  NO ACT ROOM" % short_name(unit))
		return null
	return await _pick_transfer_ally(unit, skill, acts)


## Segundo alvo de FANG SPINE / IGNOMA ESH (D-124) e dos golpes 2T (D-131); null = X.
func _pick_second(skill: StringName, first: BattleUnit) -> BattleUnit:
	if String(SkillBook.def(skill).get("targets", "")) != "2T":
		return await _wait_target("enemy")
	# D-131 2T: two DISTINCT targets (with a single living foe the skill lands once on it).
	var living: Array[BattleUnit] = []
	for foe in hud.opponents:
		if foe.is_alive():
			living.append(foe)
	if living.size() < 2:
		return first if first != null else (living[0] if not living.is_empty() else null)
	var second: BattleUnit = await _wait_target("enemy")
	while second != null and second == first:
		hud.announce("CHOOSE A DIFFERENT TARGET")
		second = await _wait_target("enemy")
	return second


## D-111: a plan command handled at once by a mode (true = handled, nothing queued). Base: none.
func _immediate_command(_unit: BattleUnit, _command: String) -> bool:
	return false


## D-057: commands whose enemy target is chosen in the plan: ATTACK and a strike skill
## (Lunge). Heat wave hits every enemy; ITEM / REST / PRAY choose their own. D-104: ABSORB
## is not queued; it picks its target and resolves on its own branch of the plan loop.
func _needs_enemy_target(command: String, detail: Dictionary) -> bool:
	if command != FIGHT:
		return false
	if detail.is_empty():
		return true
	var d := SkillBook.def(StringName(detail.skill))
	if String(d.get("targets", "")) == "interleaved":
		return false
	return String(d.kind) == "strike"


func _mark_target(target: BattleUnit, delta: int) -> void:
	if target == null or target.is_player:
		return
	queued_acts_by_foe[target.id] = maxi(0, queued_acts_for(target) + delta)
	_refresh_all()


func _enemy_turn(unit: BattleUnit) -> void:
	active_actor = null
	# D-047 (decisão do criador): o inimigo resolve seus atos em bloco contínuo —
	# dois ataques anunciados, cada um com sua própria reação e seu próprio número
	# de dano na camada principal. A cadeia para se o combatente cair ou o duelo acabar.
	# Creator 2026-11-23: each choice is an equal draw between ATTACK and every skill the
	# enemy can pay with the acts left in this two-act block, its EN and its HP.
	var used := 0
	while used < 2:
		if not unit.is_alive() or state.is_over():
			break
		_counter_resolved = false
		_enemy_interrupted = false
		_interrupt_gainer = null
		_clear_roles()
		var skill := &"" if unit.kind == &"burning_bush" else _enemy_choice(unit, 2 - used)
		if skill == &"flee":
			# D-129: orphan Floater Eye (accompanied human/Mazik is down) flees automatically.
			_execute_flee(unit)
			_global_action_done()
			await _pause_result()
			break
		if skill == &"rest":
			# D-129: Floater Eye out of EN (with living ally) rests via D-038.
			_execute_rest(unit, false)
			_global_action_done()
			prayer.tick_ochelet(unit)
			await _pause_result()
			break
		if skill != &"":
			var sd := SkillBook.def(skill)
			used += 2 if bool(sd.get("all_acts", false)) else int(sd.acts)
			await _enemy_skill(unit, skill)
			_global_action_done()
			prayer.tick_ochelet(unit)
			if _enemy_interrupted:
				var lost: Array[String] = []
				for _rest in mini(2 - used, unit.acts_available):
					lost.append(FIGHT)
				_lose_queue(unit, lost, _interrupt_gainer)
			await _pause_result()
			if _enemy_interrupted:
				break
			continue
		used += 1
		if not unit.spend_act():
			break
		var defender := _player_with_most_sp()
		if defender == null:
			break
		action_attacker = unit
		action_defender = defender
		phase_text = "ENEMY ATTACK"
		# D-189: o alvo pode não ser do grupo do jogador (ghoul contra demônio): ninguém reage.
		var on_party := defender.is_player
		# Creator decision 2026-11-21: no TARGET01 "SEARCH" cue; the attacker whitens and
		# shows a red "!" while the announcement is on screen.
		# Creator decision 2026-11-21: RPG Maker XP whiten on the attacker at the announcement.
		fx.play("WHITEN", unit)
		hud.feedback = ""
		_append_log("%s announces an attack on %s." % [unit.display_name, defender.display_name])
		_set_role(unit, "ATTACK")
		_set_role(defender, "TARGET")
		# D-219: linha de intenção antes da ação no Battle Log.
		_event("%s announces Attack on %s." % [short_name(unit), short_name(defender)])
		hud.announce_attack("NO REACTION AVAILABLE" if on_party and _reactors_for(defender).is_empty() else "%s → %s" % [short_name(unit), short_name(defender)], unit)
		if on_party and _reactors_for(defender).is_empty():
			hud.feedback = "No reaction acts left. Z / Enter: resolve attack"
			await _await_confirm("announce")
		reaction_declared = false
		var defense_paid := false
		if on_party:
			defense_paid = await _maybe_player_reaction(defender, unit)
		else:
			await _pause_result()
		# A reaction can defeat the announced attacker before its action resolves.
		# D-049: a counter-attack exchange already resolved (or interrupted) this attack.
		if not _counter_resolved and unit.is_alive() and defender.is_alive():
			if unit.kind == &"burning_bush":
				var res: Dictionary = prayer.burning_bush_attack_unit(unit, defender)
				fx.play("RAAM", defender, int(res.get("damage", 0)), unit)
			else:
				await _perform_attack(unit, defender, basic_power, false, defense_paid and not defender.is_soul,
					on_party and (not reaction_declared or defender.is_soul))
		_global_action_done()
		prayer.tick_ochelet(unit)
		if _enemy_interrupted:
			var following: Array[String] = []
			for _rest in mini(2 - used, unit.acts_available):
				following.append(FIGHT)
			_lose_queue(unit, following, _interrupt_gainer)
		await _pause_result()
		if _enemy_interrupted:
			break


## D-129: an orphan Floater Eye (no living non-floater ally left) flees immediately.
func _execute_flee(unit: BattleUnit) -> void:
	action_attacker = unit
	action_defender = null
	phase_text = "FLEE"
	unit.fled = true
	unit.current_hp = 0
	unit.acts_available = 0
	unit.stored_acts = 0
	_append_log("%s flees without its ally." % unit.display_name)
	_event("%s  FLEE" % short_name(unit))
	hud.feedback = "%s fled." % short_name(unit)
	_refresh_all()


func short_name(unit: BattleUnit) -> String:
	if unit == null: return ""
	if unit.kind == &"burning_bush":
		return unit.display_name
	var index: int = hud.opponents.find(unit)
	# D-110: names on screen keep only the first letter in upper case ("Foe A", "Fallen").
	return NameCase.of("FOE " + char(65 + index) if index >= 0 else unit.display_name)


func _perform_attack(attacker: BattleUnit, defender: BattleUnit, power: int, is_reaction: bool, defense_act_paid: bool = false, auto_hit: bool = false, chain: bool = false) -> void:
	_current_skill = &""
	_high_speed = attacker.next_attack_high_speed
	attacker.next_attack_high_speed = false
	attacker.passive_stance = false
	action_attacker = attacker
	action_defender = defender
	phase_text = "ATTACK" if attacker.is_player else "ENEMY ATTACK"
	if is_reaction: phase_text = "REACTION ATTACK"
	hud.feedback = ""
	# D-049 / D-142: an attacked enemy with a reaction act may counter-attack (unless drowsy or Shesasa-bound).
	if attacker.is_player and not is_reaction and not defender.is_player and defender.is_alive() \
			and not defender.is_drowsy() and not defender.is_shesasa_bound() \
			and defender.acts_available > 0 and _enemy_counter_roll(defender):
		# The two counter rails replace the attack rail, including a line still kept from the
		# previous chained hit (that hit's own chain flag is false when it ends the queue).
		rhythm.stop_chain()
		await _enemy_counter(attacker, defender)
		return
	tzaraat_begin_cast()
	var dealt_before := defender.damage_total
	await super._perform_attack(attacker, defender, power, is_reaction, defense_act_paid, auto_hit, chain)
	var dealt := defender.damage_total - dealt_before
	_present_strike(attacker, defender, dealt)
	_sun_mark_trigger(attacker, defender, dealt)


## `tell` false: the caller already wrote the result line (D-110: one line per blow).
func _present_strike(attacker: BattleUnit, defender: BattleUnit, damage: int, magic: bool = false, tell: bool = true) -> void:
	var outcome := "HIT"
	var eff_def := BattleMath.RhythmResult.BEAM if ((bool(_hit_mods.get("undodgeable", false)) or defender.is_shesasa_bound()) and defense_result == BattleMath.RhythmResult.POINT) else defense_result
	# D-109: todo golpe com barra acerta; só a defesa paga desvia (centro) ou bloqueia (lateral).
	if eff_def == BattleMath.RhythmResult.POINT: outcome = "DODGE"
	elif eff_def == BattleMath.RhythmResult.BEAM: outcome = "BLOCK"
	var source: String = log_history.back()
	if source.contains("crit YES"): outcome += " / CRITICAL"
	var contact := not source.contains("NO CONTACT")
	hud.message = "%s -> %s: %s, %d damage" % [short_name(attacker), short_name(defender), outcome, damage]
	hud.feedback = "%s | %s HP %d/%d%s | %s: %d ACTS left" % [outcome, short_name(defender), defender.current_hp, defender.stats.max_hp, " DOWN" if not defender.is_alive() else "", short_name(attacker), attacker.acts_available]
	# D-057: the result as plain event sentences (who dodged, who blocked, who hit whom,
	# who fell, who gained an act); the old rhythm/def/crit/SP numbers stay only
	# in log_history.
	if defense_result != BattleMath.RhythmResult.MISS and (not defender.is_player or roles.get(defender.id, "") == "DEFEND"):
		_set_role(defender, "DEFEND")
	var line := ""
	# D-110 + D-219: linha telegráfica preservada ("A → B  N  BLOCK/DODGE/MISS") com nome da magia e crítico.
	var pair := "%s → %s" % [short_name(attacker), short_name(defender)]
	var skill_tag := ""
	if _current_skill != &"":
		skill_tag = "  " + NameCase.of(SkillBook.display_name(_current_skill))
	var crit_tag := "  CRITICAL" if outcome.contains("CRITICAL") else ""
	if outcome.begins_with("DODGE"):
		line = pair + "  DODGE" + skill_tag
	elif outcome.begins_with("MISS"):
		line = pair + "  MISS" + skill_tag
	elif defense_result == BattleMath.RhythmResult.BEAM:
		line = "%s  %d  BLOCK%s%s" % [pair, damage, crit_tag, skill_tag]
	else:
		line = "%s  %d%s%s" % [pair, damage, crit_tag, skill_tag]
	# D-110: a queda e o ato ganho entram na linha do resultado (a queda adiada de _hold_down sai depois, sozinha).
	var fell := contact and not defender.is_alive()
	if contact and not outcome.begins_with("DODGE") and not outcome.begins_with("MISS"):
		tzaraat_touch(attacker, defender)  # D-147: o golpe que atinge leva +1 VENO de quem tem Tzaraat
	line += result_suffix(defender, attacker, fell and not _hold_down, 0)
	if fell and _hold_down:
		_pending_down.append(defender)
	if bool(_hit_mods.get("calm", false)) and defense_result != BattleMath.RhythmResult.POINT:
		line = "%s casts %s." % [short_name(attacker), SkillBook.display_name(_current_skill)]  # D-202: sem número de dano
	if tell:
		_event(line)
	phase_text = "RESULT: " + outcome
	fx.stop_cues()
	var cue := "DODGE" if outcome.begins_with("DODGE") else ("MISS" if outcome.begins_with("MISS") else ("BLOCK" if outcome.begins_with("BLOCK") else ("CRITICAL" if outcome.contains("CRITICAL") else "HIT")))
	# Magic: the letter effect is the impact, so the effect layer shows only the number.
	if magic and cue in ["HIT", "CRITICAL", "BLOCK"]:
		cue = "MAGIC_BLOCK" if cue == "BLOCK" else "MAGIC"
	if next_hit and cue in ["HIT", "CRITICAL", "BLOCK"]:
		cue = "BLOCK_NEXT" if cue == "BLOCK" else "HIT_NEXT"
	# D-202: SEGER não causa dano; o alvo não pisca nem treme (esquiva continua aparecendo).
	if not (bool(_hit_mods.get("calm", false)) and cue in ["HIT", "CRITICAL", "BLOCK", "HIT_NEXT", "BLOCK_NEXT"]):
		fx.play(cue, defender, damage, attacker, cross_hit and not magic and not next_hit)
	_refresh_all()


func _attack_timing(attacker: BattleUnit, defender: BattleUnit, duration: float, auto_hit: bool = false, chain: bool = false) -> int:
	timing_role = "ATTACK"
	phase_text = "ATTACK" if attacker.is_player else "ENEMY ATTACK"
	attack_result = await super._attack_timing(attacker, defender, duration, auto_hit, chain)
	return attack_result


func _manual_rhythm(duration: float, point_half: float, chain: bool = false) -> int:
	await _flush_log()
	hud.mode = "timing"
	if timing_role == "DEFEND":
		rhythm.place(hud.defense_rail_rect(hud.players.find(action_defender)), "defense")
	else:
		rhythm.place(hud.attack_rail_rect(hud.opponents.find(action_defender)), "attack")
	if timing_role == "DEFEND":
		rhythm._label.text = "DEFEND: %s vs %s | Z" % [short_name(action_defender), short_name(action_attacker)]
	else:
		rhythm._label.text = "ATTACK: %s -> %s | Z" % [short_name(action_attacker), short_name(action_defender)]
	hud.message = rhythm._label.text
	hud.feedback = "Z / Enter or click: stop marker in the center"
	duration = SkillBook.bar_seconds(duration, _high_speed)
	var is_def := timing_role == "DEFEND"
	var own_unit := action_defender if is_def else action_attacker
	var rival_unit := action_attacker if is_def else action_defender
	var active_skill := _announced_skill if (action_attacker != null and not action_attacker.is_player) else _current_skill
	var skill_def: Dictionary = SkillBook.def(active_skill)
	var is_magic: bool = str(skill_def.get("kind", "")) == "MAGI" or str(skill_def.get("dmg_type", "")) == "MAGI"
	var blast_half := BattleMath.unit_blast_half(own_unit, rival_unit, is_def, SkillBook.blast_mult(active_skill), is_magic)
	blast_half = BattleMath.clamp_blast_for_marks(blast_half, _rhythm_marks, point_half)
	var ptr_px := BattleMath.unit_pointer_px(own_unit, rival_unit, SkillBook.pointer_px_bonus(active_skill))
	rhythm.configure(point_half, blast_half, ptr_px)
	rhythm.set_marks(_rhythm_marks)
	if chain:
		rhythm.start_chain(duration)
	else:
		rhythm.start(duration)
	var result: int = await _wait_rhythm()
	hud.feedback = timing_role + ": " + _rhythm_name(result)
	hud.mode = "busy"
	return result


# ------------------------------------------------- D-049 counter-attack exchange

## Overridable by tests: does an attacked enemy counter-attack instead of defending?
func _enemy_counter_roll(enemy: BattleUnit) -> bool:
	if enemy != null and (enemy.race == &"floater_eye" or enemy.is_drowsy() or enemy.is_shesasa_bound()):
		return false
	return rng.randf() < BattleMath.ENEMY_COUNTER_CHANCE


var _counter_white_seconds: float = BattleMath.RHYTHM_FIXED_SECONDS


var _counter_red_half: float = BattleMath.POINT_HALF_WIDTH
## Habilidade do inimigo no contra-ataque (0..1): media da parte dele em AGI e em SP contra o heroi.
var _counter_ai_skill := 0.5
## Plano da IA nesta troca: se vai tentar a interrupcao perfeita (aperta no encontro dos ponteiros) e,
## se sim, onde apertaria na marca caso o heroi aperte antes e o encontro deixe de valer (-1 = sem plano B).
var _counter_ai_perfect_ok := false
var _counter_ai_mark_time := -1.0


static func counter_ai_skill(enemy: BattleUnit, hero: BattleUnit) -> float:
	var e_agi := float(maxi(1, enemy.effective_agi()))
	var h_agi := float(maxi(1, hero.effective_agi()))
	var e_sp := float(maxi(1, enemy.current_sp))
	var h_sp := float(maxi(1, hero.current_sp))
	return 0.5 * e_agi / (e_agi + h_agi) + 0.5 * e_sp / (e_sp + h_sp)


## Overridable by tests: the moment the enemy AI presses on its red rail.
## Strategic (counter_ai_waits ON, default). Per exchange the AI chooses between two plans:
##  - GO FOR THE INTERRUPT (chance 20% weaker .. 60% stronger, by AGI+SP share): presses at the crossing
##    of the two pointers (perfect interruption + POINT) with an error of 1.0 .. 0.5 zones; if the hero
##    presses first, the crossing stops mattering and it presses at its POINT mark instead.
##  - PLAY THE MARK: waits for its red pointer to reach its POINT mark with an error of 1.8 .. 0.8 zones
##    and never keeps an accidental perfect (it delays the press out of the alignment).
## Rough perfect-interruption rate: ~10% weaker, ~30% equal, ~50% stronger. Legacy random when OFF.
func _counter_ai_time(red_seconds: float) -> float:
	var skill := clampf(_counter_ai_skill, 0.0, 1.0)
	_counter_ai_mark_time = -1.0
	if not GameSettings.counter_option("counter_ai_waits"):
		_counter_ai_perfect_ok = true
		return rng.randf_range(0.0, red_seconds)
	var zone := _counter_red_half * red_seconds
	var t_mark := 0.5 * red_seconds
	_counter_ai_perfect_ok = rng.randf() < lerpf(0.2, 0.6, skill)
	if _counter_ai_perfect_ok:
		var t_cross := BattleMath.counter_crossing_time(_counter_white_seconds, red_seconds)
		_counter_ai_mark_time = clampf(t_mark + rng.randfn(0.0, zone * lerpf(1.8, 0.8, skill)), 0.0, red_seconds)
		return clampf(t_cross + rng.randfn(0.0, zone * lerpf(1.0, 0.5, skill)), 0.0, red_seconds)
	return clampf(t_mark + rng.randfn(0.0, zone * lerpf(1.8, 0.8, skill)), 0.0, red_seconds)
## `fast_side`: "white" (the hero's pointer) or "red" (the enemy's) runs 20% faster when that side's
## attack is HIGH SPEED (D-124); "" keeps both at the normal speed.
func _counter_exchange(hero: BattleUnit, enemy: BattleUnit, kind: String, fast_side: String = "") -> Dictionary:
	await _flush_log()
	var index: int = hud.players.find(hero) if kind == "panel" else hud.opponents.find(enemy)
	var rails: Array[Rect2] = hud.counter_rail_rects(kind, index)
	var white_half := BattleMath.unit_point_half(hero, enemy)
	var red_half := BattleMath.unit_point_half(enemy, hero)
	var red_seconds := BattleMath.counter_red_duration(BattleMath.RHYTHM_FIXED_SECONDS, enemy.effective_agi(), hero.effective_agi())
	timing_role = "COUNTER"
	hud.mode = "counter"
	hud.message = "COUNTER: %s x %s | Z" % [short_name(hero), short_name(enemy)]
	hud.feedback = "Z / Enter or click: stop the white pointer"
	var white_seconds := SkillBook.bar_seconds(BattleMath.RHYTHM_FIXED_SECONDS, fast_side == "white")
	red_seconds = SkillBook.bar_seconds(red_seconds, fast_side == "red")
	_counter_white_seconds = white_seconds
	_counter_red_half = red_half
	_counter_ai_skill = counter_ai_skill(enemy, hero)
	var hero_skill := _current_skill if kind == "enemy" else &""
	var foe_skill := _announced_skill if kind == "panel" else &""
	var white_blast := BattleMath.unit_blast_half(hero, enemy, kind == "panel", SkillBook.blast_mult(hero_skill))
	var red_blast := BattleMath.unit_blast_half(enemy, hero, kind == "enemy", SkillBook.blast_mult(foe_skill))
	var white_ptr_px := BattleMath.unit_pointer_px(hero, enemy, SkillBook.pointer_px_bonus(hero_skill))
	var red_ptr_px := BattleMath.unit_pointer_px(enemy, hero, SkillBook.pointer_px_bonus(foe_skill))
	counter.start(kind, rails[0], rails[1], white_seconds, red_seconds, white_half, red_half, _counter_ai_time(red_seconds), {
		"ai_perfect_ok": _counter_ai_perfect_ok,
		"ai_mark_time": _counter_ai_mark_time,
		"white_blast_half": white_blast,
		"red_blast_half": red_blast,
		"white_ptr_px": white_ptr_px,
		"red_ptr_px": red_ptr_px,
		"wide_clash": GameSettings.counter_option("counter_wide_clash"),
		"slow_mo": GameSettings.counter_option("counter_slow_mo"),
	})
	_refresh_all()
	var raw: Dictionary = await counter.finished
	hud.mode = "busy"
	var tie_winner := BattleMath.counter_sp_tiebreak_winner(hero, enemy) if GameSettings.counter_option("counter_sp_tiebreak") else BattleMath.CounterWinner.TIE
	var outcome := BattleMath.resolve_counter(raw.player, raw.enemy, raw.player_perfect, raw.enemy_perfect, tie_winner)
	last_counter = outcome.duplicate()
	last_counter.merge(raw)
	last_counter["hero"] = hero
	last_counter["enemy"] = enemy
	return outcome


## The hero counter-attacks an announced enemy attack (bars in the hero's panel).
func _execute_counter(reactor: BattleUnit, enemy: BattleUnit, target: BattleUnit) -> bool:
	var skill := _announced_skill
	if not enemy.is_alive() or not reactor.spend_act():
		return false
	action_attacker = reactor
	action_defender = enemy
	phase_text = "COUNTER"
	_append_log("%s counter-attacks %s (1 act spent)." % [reactor.display_name, enemy.display_name])
	_set_role(reactor, "COUNTER")
	var o := await _counter_exchange(reactor, enemy, "panel", "red" if SkillBook.is_high_speed(skill) else "")
	_counter_resolved = true
	match int(o.winner):
		BattleMath.CounterWinner.PLAYER:
			_strike(reactor, enemy, o.player_timing, true)
			if enemy.is_alive() and enemy.has_status(&"sturdy"):
				# D-139 STURDY: counter damage still lands, but the enemy is NOT interrupted.
				_sturdy_hold(enemy)
				_counter_resolved = false
				_enemy_interrupted = false
				_interrupt_gainer = null
			else:
				_interrupt(reactor, enemy, o)
				_enemy_interrupted = true
				_interrupt_gainer = reactor
		BattleMath.CounterWinner.ENEMY:
			# Creator 2026-11-22: a losing counter-attacker takes the hit in the target's place.
			# Creator 2026-11-23: an announced Lunge lands whole (2 hits) on the reactor; a
			# Heat wave lands on every hero.
			if skill == &"": _strike(enemy, reactor, o.enemy_timing, false)
			else: await _enemy_skill_lands(enemy, reactor, skill, o.enemy_timing)
			if reactor.is_alive() and reactor.has_status(&"sturdy"):
				_sturdy_hold(reactor)
			else:
				_interrupt(enemy, reactor, o)
		_:
			# D-049 tie: both blows resolve at once, so a fall is told after both.
			_hold_down = true
			_strike(reactor, enemy, o.player_timing, true)
			if skill == &"": _strike(enemy, target, o.enemy_timing, false)
			else: await _enemy_skill_lands(enemy, target, skill, o.enemy_timing)
			_release_down()
			if enemy.is_alive() and enemy.has_status(&"sturdy"):
				_sturdy_hold(enemy)
				_enemy_interrupted = false
				_interrupt_gainer = null
			else:
				_enemy_interrupted = true
				_interrupt_gainer = null
				_tie_report(reactor, enemy)
	return true


## An attacked enemy counter-attacks the hero's own attack (bars over the enemy).
func _enemy_counter(hero: BattleUnit, enemy: BattleUnit, skill: StringName = &"") -> void:
	enemy.spend_act()
	action_attacker = hero
	action_defender = enemy
	phase_text = "ENEMY COUNTER"
	_append_log("%s counter-attacks %s (1 act spent)." % [enemy.display_name, hero.display_name])
	# D-057: the enemy's counter is announced (it used to be overwritten in the same frame).
	_set_role(hero, "ATTACK")
	_set_role(enemy, "COUNTER")
	var o := await _counter_exchange(hero, enemy, "enemy", "white" if SkillBook.is_high_speed(skill) else "")
	match int(o.winner):
		BattleMath.CounterWinner.PLAYER:
			if skill == &"": _strike(hero, enemy, o.player_timing, false)
			else: await _hero_skill_lands(hero, enemy, skill, o.player_timing)
			if enemy.is_alive() and enemy.has_status(&"sturdy"):
				_sturdy_hold(enemy)
			else:
				_interrupt(hero, enemy, o)
		BattleMath.CounterWinner.ENEMY:
			_strike(enemy, hero, o.enemy_timing, true)
			if hero.is_alive() and hero.has_status(&"sturdy"):
				# D-139 STURDY: counter damage still lands, but the hero is NOT interrupted and completes its action/queue.
				_sturdy_hold(hero)
				_player_interrupted = false
				_interrupt_gainer = null
				if hero.is_alive() and enemy.is_alive():
					if skill == &"": _strike(hero, enemy, o.player_timing, false)
					else: await _hero_skill_lands(hero, enemy, skill, o.player_timing)
			else:
				_interrupt(enemy, hero, o)
				_player_interrupted = true
				_interrupt_gainer = enemy
		_:
			# D-049 tie: both blows resolve at once, so a fall is told after both.
			_hold_down = true
			if skill == &"": _strike(hero, enemy, o.player_timing, false)
			else: await _hero_skill_lands(hero, enemy, skill, o.player_timing)
			_strike(enemy, hero, o.enemy_timing, true)
			_release_down()
			if hero.is_alive() and hero.has_status(&"sturdy"):
				_sturdy_hold(hero)
				_player_interrupted = false
				_interrupt_gainer = null
			else:
				_player_interrupted = true
				_interrupt_gainer = null
				_tie_report(hero, enemy)


## D-139 STURDY: prevents pointer-system interruption while still allowing damage/effects to resolve.
func _sturdy_hold(unit: BattleUnit) -> void:
	_append_log("STURDY holds firm — %s is not interrupted!" % unit.display_name)
	_event("%s  STURDY!" % short_name(unit))
	hud.message = "STURDY: %s is not interrupted!" % short_name(unit)
	if grotesque_fx != null and grotesque_fx.has_method("play_sturdy_hold"):
		grotesque_fx.play_sturdy_hold(unit)


## D-139 STURDY: blocks a debilitating effect (after AEGIS IRIS / Haganah priority) and consumes STURDY.
func _try_block_debilitating(target: BattleUnit, kind: StringName) -> bool:
	var was_zahav := target != null and target.sturdy_zahav
	if not SkillFx.try_block_debilitating(target, kind):
		return false
	_append_log("STURDY blocks %s on %s and shatters!" % [String(kind).to_upper(), target.display_name])
	_event("%s  STURDY BREAK" % short_name(target))
	if grotesque_fx != null and grotesque_fx.has_method("play_sturdy_break"):
		grotesque_fx.play_sturdy_break(target, was_zahav)
	_refresh_all()
	return true


## One strike of the exchange with its known timing (no defense rail).
func _strike(attacker: BattleUnit, defender: BattleUnit, timing: int, is_reaction: bool) -> void:
	if not defender.is_alive():
		return
	action_attacker = attacker
	action_defender = defender
	attack_result = timing
	defense_result = BattleMath.RhythmResult.MISS
	tzaraat_begin_cast()
	var dealt_before := defender.damage_total
	_apply_strike(attacker, defender, basic_power, is_reaction, timing, BattleMath.RhythmResult.MISS)
	var dealt := defender.damage_total - dealt_before
	_present_strike(attacker, defender, dealt)
	_sun_mark_trigger(attacker, defender, dealt)


## The winner steals SP; a perfect interruption also flashes the stage and shakes the loser.
func _interrupt(winner: BattleUnit, loser: BattleUnit, o: Dictionary) -> void:
	var stolen := mini(int(o.steal), loser.current_sp)
	loser.add_sp(-stolen)
	winner.add_sp(stolen)
	if bool(o.perfect):
		hud.impact_flash()
		hud.shake(loser)
	var kind := "PERFECT INTERRUPTION" if bool(o.perfect) else ("SP TIEBREAK INTERRUPTION" if bool(o.get("tiebreak", false)) else "INTERRUPTION")
	_append_log("%s: %s interrupts %s (+%d SP stolen)." % [kind, winner.display_name, loser.display_name, stolen])
	_event("%s ✖ %s%s%s" % [short_name(winner), short_name(loser), "  PERFECT" if bool(o.perfect) else "",
		"  +%d SP" % stolen if stolen > 0 else ""])
	hud.message = "%s: %s interrupts %s | +%d SP" % [kind, short_name(winner), short_name(loser), stolen]


func _release_down() -> void:
	_hold_down = false
	_pending_down.clear()


## D-110: "  DOWN" when the blow felled the target and "  +N ACT" when the attacker
## gained acts, appended to the blow's own result line (no separate lines).
func result_suffix(target: BattleUnit, attacker: BattleUnit, fell: bool, acts: int) -> String:
	var suffix := ""
	if fell:
		suffix += "  DOWN"
	if acts > 0 and attacker != null and attacker.is_alive():
		suffix += "  +%d ACT" % acts
	return suffix


func _tie_report(hero: BattleUnit, enemy: BattleUnit) -> void:
	_append_log("COUNTER TIE: %s and %s interrupt each other (no SP)." % [hero.display_name, enemy.display_name])
	_event("%s ✖ %s  TIE" % [short_name(hero), short_name(enemy)])
	hud.message = "COUNTER TIE: %s and %s interrupt each other" % [short_name(hero), short_name(enemy)]


## D-049: the interrupted side loses the following commands of its queue with their
## acts; a winning interrupter gains +1 act per lost command (D-005 cap, rest stored).
func _lose_queue(unit: BattleUnit, commands: Array, gainer: BattleUnit, acts_override: int = -1) -> void:
	if commands.is_empty():
		return
	var acts := 0
	# Regra provisória (2026-12-02): PASS gasta 1 ACT, então um PASS perdido conta como qualquer comando.
	var gained := 0
	for command in commands:
		if String(command) not in (["REST", "REACT"] if PASS_JUMP_PROVISIONAL else ["REST", "REACT", "PASS"]):
			acts += 1
		# D-105 (flag desligada): um PASS perdido não dá ato ao inimigo.
		if PASS_JUMP_PROVISIONAL or String(command) != "PASS":
			gained += 1
	if acts_override >= 0:
		acts = acts_override
	unit.acts_available = maxi(0, unit.acts_available - acts)
	if gainer != null and gainer.is_alive():
		gainer.grant_acts(gained)
	_append_log("%s loses %d queued command(s)%s." % [unit.display_name, commands.size(),
		"; %s gains %d act(s)" % [gainer.display_name, gained] if gainer != null and gainer.is_alive() and gained > 0 else ""])
	# D-057: a queued command never vanishes silently.
	_event("%s  −%d COMMAND%s" % [short_name(unit), commands.size(), "" if commands.size() == 1 else "S"])
	if gainer != null and gainer.is_alive() and gained > 0:
		_event("%s  +%d ACT" % [short_name(gainer), gained])
	_refresh_all()


func eligible_reactors() -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for unit in hud.players:
		if unit.is_alive() and unit.acts_available > 0: result.append(unit)
	return result


## D-142 Seshen: um alvo com SONOLÊNCIA não pode reagir ao próximo ataque que receber,
## mas aliados sem sonolência ainda podem reagir por ele.
func _reactors_for(defender: BattleUnit) -> Array[BattleUnit]:
	var out: Array[BattleUnit] = []
	for u in eligible_reactors():
		if defender != null and u == defender and defender.is_drowsy():
			continue
		out.append(u)
	return out


func select_reactor(index: int) -> void:
	if hud.mode != "react" or index < 0 or index >= hud.players.size(): return
	var unit: BattleUnit = hud.players[index]
	if not unit.is_alive() or unit.acts_available <= 0: return
	if unit == reaction_defender and unit.is_drowsy():
		hud.announce("DROWSY")
		return
	reaction_actor = unit
	active_actor = unit
	_refresh_all()


func _maybe_player_reaction(defender: BattleUnit, attacker: BattleUnit) -> bool:
	var candidates := _reactors_for(defender)
	if candidates.is_empty(): return false
	reaction_attacker = attacker
	reaction_defender = defender
	reaction_actor = defender if candidates.has(defender) else candidates[0]
	while true:
		await _flush_log()
		active_actor = reaction_actor
		action_attacker = attacker
		action_defender = defender
		phase_text = "ENEMY ATTACK"
		_reaction_active = true
		hud.mode = "react"
		hud.react_index = 0
		hud.message = ("%s ATTACKS %s" % [short_name(attacker), short_name(defender)]) if _announced_skill == &"" \
			else ("%s USES %s ON %s" % [short_name(attacker), NameCase.of(SkillBook.display_name(_announced_skill)), short_name(defender)])
		hud.feedback = "Tab: choose reactor | Z: reaction commands | X: deny"
		_refresh_all()
		await reaction_answered
		_reaction_active = false
		if not _reaction_decision:
			hud.mode = "busy"
			return false
		in_reaction = true
		var options := _commands(reaction_actor, true)
		var back_to_prompt := false
		while true:
			var choice := await _wait_command(options)
			if choice < 0:
				in_reaction = false
				back_to_prompt = true
				break
			var command := options[choice]
			if command == FIGHT and not reaction_actor.skills.is_empty():
				# Creator 2026-11-23: skills may be used as reactions too.
				var detail := await _wait_skill_menu(reaction_actor, reaction_actor.acts_available,
					reaction_actor.current_en, reaction_actor.current_hp)
				if detail.is_empty():
					continue
				if StringName(detail.skill) != &"":
					if await _execute_command(reaction_actor, FIGHT, true, false, detail):
						in_reaction = false
						reaction_declared = true
						return false
					continue
			if command == FIGHT:
				if reaction_actor.is_shesasa_bound():
					hud.announce("BOUND")
					continue
				# D-049: a counter-attack always aims at the announcing enemy and
				# resolves both strikes on the two-rail exchange.
				if await _execute_counter(reaction_actor, attacker, defender):
					in_reaction = false
					reaction_declared = true
					return false
				continue
			if command not in ["DEFEND", FIGHT]:
				_set_role(reaction_actor, "REACT")
			if await _execute_command(reaction_actor, command, true):
				in_reaction = false
				reaction_declared = true
				return command == "DEFEND"
		if back_to_prompt: continue
	return false


func cancel_reaction_command() -> void:
	if hud.mode == "command" and in_reaction:
		_chosen = -1
		command_chosen.emit()


func _defense_timing(defender: BattleUnit, attacker: BattleUnit, duration: float, act_paid: bool) -> int:
	if defender.is_soul:
		defense_result = BattleMath.RhythmResult.MISS
		return defense_result  # D-204: a alma não reage nem se defende
	if defender.is_player and act_paid:
		timing_role = "DEFEND"
		phase_text = "DEFENDING"
	var result: int = await super._defense_timing(defender, attacker, duration, act_paid)
	defense_result = result
	if defender.is_player and act_paid and result == BattleMath.RhythmResult.POINT:
		defender.add_sp(BattleMath.SP_GAIN_PER_EVENT)
		_refresh_all()
	return result


func answer_reaction(yes: bool) -> void:
	if hud.mode != "react":
		return
	_reaction_decision = yes
	reaction_answered.emit()


func _perform_absorption(unit: BattleUnit, defender: BattleUnit) -> void:
	hud.mode = "absorb"
	hud.announce("ABSORB")
	absorb_fx.reset_mash()
	# D-182: marca a tentativa ANTES do resultado — absorvido ou resistido nunca entra na equipe.
	defender.absorb_attempted = true
	var was_absorbed := defender.absorbed
	# D-052: the old SMT absorb animation is replaced by absorb_vfx (letters per press,
	# hit and break on success).
	var skills_before := unit.skills.size()
	await super._perform_absorption(unit, defender)
	if not was_absorbed and defender.absorbed:
		_event("%s ABSORBED %s" % [short_name(unit), short_name(defender)])
		if unit.skills.size() > skills_before:
			_event("%s  NEW SKILL: %s" % [short_name(unit), NameCase.of(SkillBook.display_name(unit.skills.back()))])
	elif defender.is_alive():
		_event("%s  RESISTS ABSORB" % short_name(defender))
	if not was_absorbed and defender.absorbed:
		fx.play("ABSORBED", unit)
		# Creator 2026-11-23: the ABSORBED label stays, in green, with the gain taken,
		# where the absorbed enemy stood (not over the log line above Fallen's card).
		# Creator 2026-11-23: under the gain, the absorption counter of that enemy kind
		# ("3/4", "MAX") and, on the 4th, the skill learned.
		fx.label_override(unit, ["ABSORBED", absorb_gain_label, absorb_count_label, absorb_skill_label], hud.enemy_sprite_rect(hud.opponents.find(defender)), ABSORBED_INK)
	hud.mode = "busy"


func _on_absorb_press(_unit: BattleUnit, defender: BattleUnit) -> void:
	absorb_fx.mash_press(defender)
	_refresh_all()


## D-103: the mash result moved the SP once; show it on the cards.
func _on_absorb_result(_unit: BattleUnit, _defender: BattleUnit, _result: Dictionary) -> void:
	# D-182: o resultado real já moveu o SP; a projeção do mash termina aqui.
	absorb_fx.stop_projection()
	# D-182: falha também dá feedback (o antigo D-052 não mostrava nada). Sem nenhum
	# aperto não houve resistência, só falta de input (o log já avisa).
	if int(_result.get("presses", 0)) > 0 and not bool(_result.get("absorbed", false)) and _defender != null:
		absorb_fx.play_fail(_defender)
	_refresh_all()


func _on_absorb_break(_unit: BattleUnit, defender: BattleUnit) -> void:
	await absorb_fx.play_break(defender)


## D-051: with two or more eligible attributes the player picks the gain.
func _choose_absorb_gain(options: Array[Dictionary]) -> void:
	_absorb_gain_pick = 0
	if options.size() <= 1:
		return
	var labels: Array[String] = []
	for option in options:
		labels.append(String(option.label))
	var pick := -1
	while pick < 0 and is_inside_tree():
		hud.message = "ABSORBED: choose the gain. Z: confirm."
		pick = await _wait_command(labels)
	_absorb_gain_pick = maxi(0, pick)


func _pause_result() -> void:
	await _await_confirm("continue")
	# D-057: the roles belong to the action whose result was just confirmed.
	_clear_roles()


## D-057: a Z pause that first pages the event lines still waiting beyond the two-row
## log (each Z shows the next ones); only the Z after the last line goes on.
func _await_confirm(mode_name: String) -> void:
	hud.mode = mode_name
	_refresh_all()
	while is_inside_tree():
		await continue_requested
		if hud.log_hidden():
			hud.page_log()
			_refresh_all()
			continue
		break
	hud.page_log()
	hud.mode = "busy"


func proceed() -> void:
	if hud.mode in ["continue", "announce"]:
		continue_requested.emit()


func _show_result() -> void:
	prayer.battle_end(state.player_victory())
	_append_log("VICTORY." if state.player_victory() else "DEFEAT.")
	_event("VICTORY" if state.player_victory() else "DEFEAT")
	phase_text = "VICTORY" if state.player_victory() else "DEFEAT"
	hud.announce(phase_text)
	hud.feedback = "Battle finished. Z / Enter: return to the dungeon." if Engine.has_meta(DUNGEON_RETURN_META) else "Battle finished. Z / Enter: play again. X: stay."
	hud.mode = "result"
	_refresh_all()


func handle_confirm() -> void:
	if hud.mode == "continue" and (fx.is_busy() or grotesque_fx.is_busy() or egyptian_fx.is_busy()): return
	match hud.mode:
		"turn":
			hud.mode = "command"
			hud.feedback = "Z: confirm | X: back"
		"command": submit_command(hud.command_index)
		"plan": submit_plan(hud.plan_index)
		"target": submit_target(hud.target)
		"timing":
			if rhythm._running:
				rhythm.press()
		"skill": submit_skill(hud.command_index)
		"pray": prayer.submit(hud.command_index)
		"en_extra": confirm_en_extra()
		"counter": counter.press_player()
		"react": answer_reaction(hud.react_index == 0)
		"absorb":
			register_mash_press()
		"continue", "announce": proceed()
		"result":
			# Volta ao dungeon quando a batalha veio de um encontro no mapa.
			var return_scene := String(Engine.get_meta(DUNGEON_RETURN_META, ""))
			if not return_scene.is_empty():
				var fader := get_tree().root.get_node_or_null("SceneFader")
				# Auditoria 2026-11-26: Z during the fade-in of this battle was ignored by the
				# fader but the return scene was already forgotten, so the battle never left.
				# Keep it until the fader is free; the next Z leaves.
				if fader != null and String(fader.get("_phase")) != "":
					return
				Engine.remove_meta(DUNGEON_RETURN_META)
				if fader != null:
					fader.fade_to(return_scene)
				else:
					get_tree().change_scene_to_file(return_scene)
			else:
				get_tree().reload_current_scene()


func handle_back() -> void:
	match hud.mode:
		"target":
			hud.press_command(hud.command_index, "reject")
			cancel_target()
		"react": answer_reaction(false)
		"plan": undo_plan()
		"skill":
			hud.press_command(hud.command_index, "reject")
			cancel_skill()
		"en_extra": cancel_en_extra()
		"pray":
			hud.press_command(hud.command_index, "reject")
			prayer.cancel()
		"command":
			if in_reaction: cancel_reaction_command()
			else:
				hud.mode = "turn"
				hud.feedback = "Command menu closed. Z / Enter: reopen. No act spent."
		"continue":
			if not fx.is_busy() and not grotesque_fx.is_busy() and not egyptian_fx.is_busy(): proceed()
		"timing", "absorb", "counter": hud.feedback = "Action committed. Z / Enter: finish input."
		"announce": hud.feedback = "No acts to react. Z / Enter: resolve enemy attack."
		"result": hud.feedback = "Battle finished. Z / Enter: return to the dungeon." if Engine.has_meta(DUNGEON_RETURN_META) else "Battle finished. Z / Enter: play again."
		"turn": hud.feedback = "Z / Enter: choose command."
	hud.queue_redraw()


# ------------------------------------------------- skills (creator 2026-11-23)

## FIGHT submenu: ATTACK + the unit's skills. Rows it cannot pay now (acts left in the
## plan, EN, HP) are dimmed and refuse confirmation. Returns {} when cancelled,
## {"skill": &""} for ATTACK, or {"skill": id, "extra": EN} for a skill.
## Sobrescrito pelo Survival enquanto a habilidade não foi identificada.
func skill_label(skill: StringName) -> String:
	return NameCase.of(SkillBook.display_name(skill))


var _last_skill: Dictionary = {}


func _wait_skill_menu(unit: BattleUnit, acts_left: int, en_left: int, hp_left: int, sp_left: int = -1) -> Dictionary:
	await _flush_log()
	var eff_sp := unit.current_sp if sp_left < 0 else sp_left
	while true:
		var labels: Array[String] = ["ATTACK"]
		skill_ids.assign([&""])
		skill_disabled.clear()
		skill_reasons.clear()
		skill_unit = unit
		if unit.is_shesasa_bound():
			skill_disabled.append(0)
			skill_reasons[0] = "BOUND"
		for skill in unit.skills:
			labels.append(skill_label(skill))
			skill_ids.append(skill)
			# D-244: the ACT Baton Pass is an action of the caster's own turn, never a reaction.
			if in_reaction and bool(SkillFx.fx_of(skill).get("act_transfer", false)):
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "ACTION ONLY"
			# D-111: a hero who prays pays prayer skills with PP (Survival human allies).
			elif _silence_blocks(unit, skill):
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "SILENCED"
			elif unit.is_shesasa_bound() and SkillBook.is_physical_skill(skill):
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "BOUND"
			elif bool(SkillBook.def(skill).get("unique_field", false)) and _is_shesasa_in_play():
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "ACTIVE (1/1)"
			elif unit.skill_cooldown(skill) > 0:
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "CD %dR" % unit.skill_cooldown(skill)
			elif not SkillBook.affordable(skill, acts_left, en_left, hp_left, unit.current_pp if unit.prays else 99, unit.stats.max_hp, eff_sp):
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = _short_reason(skill, acts_left, en_left, hp_left, eff_sp)
			elif not _any_foe_meets_cond(skill):
				# D-131 ENERGY BLOW `COND` / D-222 `req_venom`: no eligible target satisfies the precondition.
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "NO VENOM" if bool(SkillFx.fx_of(skill).get("req_venom", false)) else "NO VULNERABLE FOE"
			elif bool(SkillFx.fx_of(skill).get("act_transfer", false)) and not _any_transfer_receiver(unit, maxi(1, acts_left)):
				# D-244: no other living ally can receive every free act (available + stock).
				skill_disabled.append(labels.size() - 1)
				skill_reasons[labels.size() - 1] = "NO ALLY ROOM"
		hud.command_options = labels
		# D-185: o cursor volta na última skill que este herói escolheu.
		hud.command_index = maxi(0, skill_ids.find(_last_skill.get(unit.id, &"")))
		hud.mode = "skill"
		hud.feedback = "Z: confirm | X: back"
		_skill_choice = -2
		_refresh_all()
		await skill_chosen
		hud.mode = "busy"
		if _skill_choice < 0:
			return {}
		var skill: StringName = skill_ids[_skill_choice]
		_last_skill[unit.id] = skill
		if skill == &"":
			return {"skill": &""}
		if skill == SkillBook.ENERGY_EAT:
			var extra := await _wait_en_extra(en_left - int(SkillBook.def(skill).en))
			if extra < 0:
				continue
			return {"skill": skill, "extra": extra}
		return {"skill": skill, "extra": 0}
	return {}


## D-131 / D-222: does any eligible living target satisfy the skill's `COND` / `req_venom`?
func _any_foe_meets_cond(skill: StringName) -> bool:
	var fxd := SkillFx.fx_of(skill)
	if String(fxd.get("cond", "")).is_empty() and not bool(fxd.get("req_venom", false)):
		return true
	var candidates: Array[BattleUnit] = []
	candidates.append_array(hud.opponents)
	if String(SkillBook.def(skill).get("targets", "")) == "ANY":
		candidates.append_array(hud.players)
	for unit in candidates:
		if unit != null and unit.is_alive() and SkillFx.cond_met(skill, unit, false):
			return true
	return false


func _short_reason(skill: StringName, acts_left: int, en_left: int, _hp_left: int, sp_left: int = 999) -> String:
	var d := SkillBook.def(skill)
	if int(d.acts) > acts_left: return "NO ACT"
	if int(d.en) > en_left: return "NO EN"
	if int(d.get("sp", 0)) > sp_left: return "NO SP"
	if skill_unit != null and skill_unit.prays and int(d.get("pp", 0)) > skill_unit.current_pp: return "NO PP"
	return "NO HP"


## Battle log text for the highlighted FIGHT submenu row.
func skill_info(index: int) -> String:
	if index < 0 or index >= skill_ids.size(): return ""
	var skill: StringName = skill_ids[index]
	var text: String = ATTACK_INFO if skill == &"" else String(SkillBook.def(skill).info)
	if skill_reasons.has(index):
		text += " | " + String(skill_reasons[index])
	return text


## D-183 / D-222: buffs positivos que só valiam no próprio usuário passam a pedir o aliado (sozinho, vai no próprio usuário).
## PRIMAL ROAR agora é TEAM (absorveu WAR CRY); os ally_only já pediam.
const POSITIVE_ALLY_BUFFS: Array[StringName] = [&"bleedbuff", &"howl", &"rock_body", &"stone_body"]


## Só um herói controlado pelo jogador escolhe quem recebe um buff positivo (D-183).
func _chooses_buff_ally(unit: BattleUnit) -> bool:
	return unit.is_player


func submit_skill(index: int) -> void:
	if hud.mode != "skill" or index < 0 or index >= skill_ids.size():
		return
	if skill_disabled.has(index):
		hud.press_command(index, "reject")
		if String(skill_reasons.get(index, "")) == "SILENCED":
			_silence_fail(skill_unit)
		return
	_skill_choice = index
	hud.command_index = index
	hud.press_command(index, "confirm")
	skill_chosen.emit()


func cancel_skill() -> void:
	if hud.mode == "skill":
		_skill_choice = -1
		skill_chosen.emit()


## Energy Eat: one line "EXTRA EN < n >", Left/Right adjust, Z confirms, X goes back.
func _wait_en_extra(maximum: int) -> int:
	await _flush_log()
	en_extra = 0
	en_extra_max = maxi(0, maximum)
	_en_extra_ok = false
	hud.mode = "en_extra"
	hud.feedback = "Left / Right: extra EN | Z: confirm | X: back"
	_refresh_all()
	await en_extra_chosen
	hud.mode = "busy"
	return en_extra if _en_extra_ok else -1


func adjust_en_extra(delta: int) -> void:
	if hud.mode == "en_extra":
		en_extra = clampi(en_extra + delta, 0, en_extra_max)
		hud.queue_redraw()


func confirm_en_extra() -> void:
	if hud.mode == "en_extra":
		_en_extra_ok = true
		en_extra_chosen.emit()


func cancel_en_extra() -> void:
	if hud.mode == "en_extra":
		_en_extra_ok = false
		en_extra_chosen.emit()


func en_extra_info() -> String:
	var heal := int(SkillBook.def(SkillBook.ENERGY_EAT).heal) + en_extra
	return "ENERGY EAT: +%d extra EN -> heals %d HP | costs %d EN (max extra %d)" % [
		en_extra, heal, int(SkillBook.def(SkillBook.ENERGY_EAT).en) + en_extra, en_extra_max]


## A hero uses a skill (action or reaction). Costs are paid when it resolves.
var _last_acts_spent: int = 1
## D-255: a apresentação da pedra fica pendente até o ponto em que a magia original
## começaria o próprio voo; assim a rocha é o único projétil e o impacto entra no contato.
var _pending_stone: Dictionary = {}
## Decisão do criador (2026-12-05): toda pedra atinge exatamente 1 alvo, mesmo magias de área.
var _stone_single_target: BattleUnit = null


## D-255: hooks do Survival. A batalha normal nunca recebe uma pedra, então ambos são no-op.
func _commit_casting_stone(_unit: BattleUnit, _stone_id: String, _acts: int) -> bool:
	return true


func _present_casting_stone(_unit: BattleUnit, _spell: StringName, _target: BattleUnit, _stone_id: String) -> void:
	return


## D-255: solta a pedra no instante em que o VFX original começaria o voo. O resolvedor
## original continua dono do dano/timing; a apresentação só acontece antes do impacto.
func _flush_pending_stone() -> void:
	if _pending_stone.is_empty():
		return
	var pending := _pending_stone
	_pending_stone = {}
	await _present_casting_stone(pending.unit, pending.spell, pending.target, pending.stone)


func _execute_skill(unit: BattleUnit, detail: Dictionary, reacting: bool, planned: BattleUnit = null) -> bool:
	var skill := StringName(detail.skill)
	var d := SkillBook.def(skill)
	var extra := int(detail.get("extra", 0))
	var stone_id := String(detail.get("stone", ""))
	var stone_mode := not stone_id.is_empty()
	_pending_stone.clear()
	if unit.skill_cooldown(skill) > 0:
		_append_log("%s cannot use %s (cooldown %d round(s))." % [unit.display_name, d.name, unit.skill_cooldown(skill)])
		_event("%s  CD %dR" % [short_name(unit), unit.skill_cooldown(skill)])
		return true
	if bool(d.get("unique_field", false)) and _is_shesasa_in_play():
		_append_log("%s cannot use %s (already active)." % [unit.display_name, d.name])
		_event("%s  ACTIVE (1/1)" % NameCase.of(String(d.name)))
		return true
	if unit.is_shesasa_bound() and SkillBook.is_physical_skill(skill):
		_append_log("%s is bound by Shesasa and cannot use %s." % [unit.display_name, d.name])
		_event("%s  BOUND" % short_name(unit))
		return true
	var affordable := unit.acts_available >= 1 if stone_mode \
			else SkillBook.affordable(skill, unit.acts_available, unit.current_en - extra, unit.current_hp,
				unit.current_pp if unit.prays else 99, unit.stats.max_hp, unit.current_sp)
	if not affordable:
		_append_log("%s cannot pay %s any more." % [unit.display_name, d.name])
		_event("%s  CAN'T PAY %s" % [short_name(unit), NameCase.of(String(d.name))])
		return true
	if _silence_blocks(unit, skill):
		# SILENCE bloqueia a pedra antes do commit: o ACT da fila se perde, a pedra não.
		_pay_skill(unit, skill, extra, stone_mode)
		_silence_cancel(unit, skill)
		_refresh_all()
		return true
	var is_interleaved := String(d.get("targets", "")) == "interleaved"
	var target: BattleUnit = null
	if d.kind == "strike" and not is_interleaved:
		phase_text = "SELECT %s TARGET" % NameCase.of(String(d.name))
		# D-057: the target chosen in the plan (a reaction chooses it here).
		target = await _planned_or_new_skill_target(planned, skill)
		if target == null: return false
		# D-131 ENERGY BLOW `COND` / D-222 `req_venom`: the target must meet the skill's precondition.
		if not SkillFx.cond_met(skill, target, false):
			if bool(SkillFx.fx_of(skill).get("req_venom", false)):
				_append_log("%s cannot use %s on %s (no VENOM)." % [unit.display_name, d.name, target.display_name])
				_flash_feedback("NO VENOM")
				_event("%s  NO VENOM" % short_name(target))
				return false
			_append_log("%s cannot use %s on %s (no vulnerable target, HP above 1/4)." % [unit.display_name, d.name, target.display_name])
			_flash_feedback("NOT VULNERABLE")
			_event("%s  NOT VULNERABLE" % short_name(target))
			return false
	var ally_target: BattleUnit = null
	# D-244: the ACT transfer validates its receiver before paying anything; a receiver who fell
	# or has no room cancels the command with no cost (the D-057 cancel contract). It never
	# accepts the caster itself, a dead ally or an opposing unit.
	if bool(SkillFx.fx_of(skill).get("act_transfer", false)):
		ally_target = await _transfer_receiver_for(unit, skill, detail)
		if ally_target == null:
			return false
	elif _needs_ally_target(unit, skill):
		# Escolhido na fila (criador 2026-11-30); reação, ou aliado que caiu, pergunta aqui. Sozinho = o próprio.
		if _allies_of(unit).size() > 1:
			var chosen_ally: BattleUnit = detail.get("ally")
			if chosen_ally != null and chosen_ally.is_alive():
				ally_target = chosen_ally
			else:
				if chosen_ally != null:
					await _flush_log()
					hud.announce("CHOOSE ANOTHER TARGET")
				ally_target = await _pick_ally()
			if ally_target == null: return false
		else:
			ally_target = unit
	elif detail.has("ally"):
		var chosen_ally: BattleUnit = detail.get("ally")
		if chosen_ally != null and chosen_ally.is_alive():
			ally_target = chosen_ally
	# D-124 FANG SPINE / IGNOMA ESH: the second hit goes to a second target (the same foe or another).
	_second_target = null
	if bool(d.get("dual", false)):
		phase_text = "SELECT %s 2ND TARGET" % d.name
		var chosen_second: BattleUnit = detail.get("second")
		# 2T: o 2º não pode repetir o 1º quando há outro de pé (o 1º pode ter sido trocado).
		var repeated: bool = String(d.get("targets", "")) == "2T" and chosen_second == target \
				and hud.opponents.filter(func(foe: BattleUnit) -> bool: return foe.is_alive()).size() > 1
		if chosen_second != null and chosen_second.is_alive() and not repeated:
			_second_target = chosen_second
		else:
			if chosen_second != null:
				await _flush_log()
				hud.announce("CHOOSE ANOTHER TARGET")
			_second_target = await _pick_second(skill, target)
			if _second_target == null: return false
	_current_skill = skill
	_high_speed = SkillBook.is_high_speed(skill) or (d.kind in ["strike", "magic"] and unit.next_attack_high_speed)
	if d.kind in ["strike", "magic"]:
		unit.next_attack_high_speed = false
	_last_acts_spent = _pay_skill(unit, skill, extra, stone_mode)
	if stone_mode:
		# COMMITTED: ACT real pago e uma unidade consumida, antes do arremesso.
		if not _commit_casting_stone(unit, stone_id, _last_acts_spent):
			return false
		_append_log("%s casts %s from a C. Stone (%d ACT, no HP/EN/PP/SP)." % [
			unit.display_name, d.name, _last_acts_spent])
		var stone_target: BattleUnit = target if target != null else (ally_target if ally_target != null else unit)
		if String(d.kind) in ["strike", "magic"]:
			# A rocha é o projétil: o VFX original entra já no impacto, sem um 2º voo.
			_pending_stone = {"unit": unit, "spell": skill, "target": stone_target, "stone": stone_id}
		else:
			await _present_casting_stone(unit, skill, stone_target, stone_id)
			if not is_inside_tree():
				return true
	unit.passive_stance = d.kind in ["buff", "heal"]
	phase_text = ("REACTION " if reacting else "") + NameCase.of(String(d.name))
	_append_log("%s uses %s." % [unit.display_name, d.name])
	if not reacting: _clear_roles()
	if reacting: _set_role(unit, "REACT")
	match String(d.kind):
		"strike":
			if not reacting: _set_role(unit, "ATTACK")
			if is_interleaved:
				for foe in hud.opponents:
					if foe.is_alive(): _set_role(foe, "TARGET")
			else:
				_set_role(target, "TARGET")
			# D-219: linha de intenção antes da ação no Battle Log.
			if target != null:
				_event("%s announces %s on %s." % [short_name(unit), NameCase.of(String(d.name)), short_name(target)])
			else:
				_event("%s announces %s." % [short_name(unit), NameCase.of(String(d.name))])
		"magic":
			if not reacting: _set_role(unit, "ATTACK")
			for foe in hud.opponents:
				if foe.is_alive(): _set_role(foe, "TARGET")
			# D-219: linha de intenção antes da ação no Battle Log.
			_event("%s announces %s." % [short_name(unit), NameCase.of(String(d.name))])
		_:
			if not bool(d.get("egyptian", false)):
				_event("%s  %s" % [short_name(unit), NameCase.of(String(d.name))])
	match String(d.kind):
		"strike":
			if is_interleaved:
				await _skill_interleaved(unit, skill, reacting, _last_acts_spent)
			else:
				await _skill_strike(unit, target, skill, reacting)
		"magic": await _hero_magic(unit, skill, reacting)
		_:
			if bool(d.get("grotesque", false)):
				var gfxd: Dictionary = d.get("fx", {})
				var gvictims: Array = _allies_of(unit) if bool(gfxd.get("team", false)) else ([ally_target] if (unit.is_player and ally_target != null and not bool(gfxd.get("self_only", false))) else [unit])
				var gstart := _gfx_start(unit, skill, gvictims)
				await _gfx_wait(gstart, skill, 0)
			elif skill == &"mekhat":
				var mstart := _gfx_start(unit, skill, [ally_target if ally_target != null else unit])
				await _gfx_wait(mstart, skill, 0)
			_self_skill(unit, skill, extra, reacting, ally_target)
	_second_target = null
	_pending_stone.clear()
	_refresh_all()
	return true


func _pay_skill(unit: BattleUnit, skill: StringName, extra: int, stone_mode: bool = false) -> int:
	var d := SkillBook.def(skill)
	var spent := 0
	if stone_mode:
		# Decisão do criador (2026-12-05): toda Casting Stone custa exatamente 1 ACT.
		if unit.spend_act():
			spent = 1
	elif bool(d.get("all_acts", false)):
		while unit.acts_available > 0:
			if not unit.spend_act():
				break
			spent += 1
	else:
		for _i in int(d.acts):
			if unit.spend_act():
				spent += 1
	# D-255: a pedra paga o ACT original e ZERO HP/EN/PP/SP. Cooldown continua preservado.
	if not stone_mode:
		# D-244: Mattan costs PP **or** EN, never both — a caster that prays pays PP, the others EN.
		var en_cost := int(d.en)
		var pp_cost := int(d.get("pp", 0))
		if PrayerBook.is_act_transfer(skill):
			if unit.prays:
				en_cost = 0
			else:
				pp_cost = 0
		unit.current_en = maxi(0, unit.current_en - en_cost - extra)
		unit.current_hp = maxi(1, unit.current_hp - SkillBook.hp_cost_of(skill, unit.stats.max_hp))
		if int(d.get("sp", 0)) > 0:
			unit.add_sp(-int(d.sp))
		if pp_cost > 0 and unit.prays:
			unit.change_pp(-pp_cost)
	var cd := int(d.get("cooldown_rounds", 0))
	if cd > 0:
		unit.set_skill_cooldown(skill, cd)
	_refresh_all()
	return maxi(1, spent)


## D-244: hands the acts already paid by the caster to the receiver, 1:1. The receiver is the
## one chosen in the queue (picked again here only for an AI caster). Nothing is created and
## nothing is discarded: the pre-check before the payment already proved the room exists.
func _apply_act_transfer(unit: BattleUnit, receiver: BattleUnit, acts: int, skill: StringName) -> void:
	var d := SkillBook.def(skill)
	var moving := maxi(0, acts)
	if not _transfer_ok(unit, receiver, moving):
		receiver = null
		for ally in _allies_of(unit):
			if _transfer_ok(unit, ally, moving) and (receiver == null or ally.acts_available < receiver.acts_available):
				receiver = ally
	if receiver == null:
		_append_log("%s cannot hand over %s's acts: no ally has room for %d." % [unit.display_name, d.name, moving])
		_event("%s  NO ACT ROOM" % short_name(unit))
		_flash_feedback("NO ACT ROOM")
		# The acts were already paid: give them back so no act is ever discarded (D-005).
		if moving > 0:
			unit.grant_acts(moving)
		return
	for _i in moving:
		receiver.grant_acts(1)
	_append_log("%s uses %s: %d free act(s) go to %s (%d ACT available, %d stored)." % [
		unit.display_name, d.name, moving, receiver.display_name, receiver.acts_available, receiver.stored_acts])
	_event("%s  %s → %s  +%d ACT" % [short_name(unit), NameCase.of(String(d.name)), short_name(receiver), moving])
	hud.message = "%s: %s → %s  +%d ACT" % [short_name(unit), d.name, short_name(receiver), moving]
	_refresh_all()


## Bleedbuff / Energy Eat on the user itself.
func _self_skill(unit: BattleUnit, skill: StringName, extra: int, reacting: bool, ally_target: BattleUnit = null) -> void:
	var d := SkillBook.def(skill)
	var fxd := SkillFx.fx_of(skill)
	action_attacker = unit
	action_defender = unit
	if d.kind == "prayer":
		_enemy_prayer(unit, skill)
		return
	if d.kind == "buff":
		# D-244: the ACT Baton Pass — every act already paid by _pay_skill is handed over to the
		# receiver, 1:1, with no damage, no scaling and no secondary effect.
		if bool(fxd.get("act_transfer", false)):
			_apply_act_transfer(unit, ally_target, _last_acts_spent, skill)
			return
		# D-129: ally-targeted support buffs (VERDANT MIGHT, VERDANT SHELL, KEEN GAZE, ETHER LINK).
		# Floater Eyes NEVER target themselves or other Floater Eyes — only the accompanied human/Mazik.
		if bool(fxd.get("ally_only", false)):
			var recipient: BattleUnit = null
			if unit.race == &"floater_eye" and not unit.is_player:
				recipient = _buff_ally_target(unit)
			elif not unit.is_player:
				recipient = _buff_ally_target(unit)
				if recipient == null:
					recipient = unit
			else:
				recipient = ally_target if ally_target != null else unit
			if recipient == null or (unit.race == &"floater_eye" and recipient.race == &"floater_eye"):
				_append_log("%s has no valid ally for %s." % [unit.display_name, d.name])
				_event("%s  NO ALLY" % short_name(unit))
				return
			action_defender = recipient
			if bool(fxd.get("mekhat", false)):
				_apply_mekhat(unit, recipient)
				return
			var notes: Array[String] = []
			var tags: Array[String] = []
			for _s in int(fxd.get("atk_stages", 0)):
				_add_stage(recipient)
			if int(fxd.get("atk_stages", 0)) > 0:
				notes.append("+%d ATK stage" % int(fxd.atk_stages))
				tags.append("ATK ↑" if int(fxd.atk_stages) == 1 else "+%d ATK" % int(fxd.atk_stages))
			for _s in int(fxd.get("mak_stages", 0)):
				_add_mak_stage(recipient)
			if int(fxd.get("mak_stages", 0)) > 0:
				notes.append("+%d MAK stage" % int(fxd.mak_stages))
				tags.append("MAK ↑" if int(fxd.mak_stages) == 1 else "+%d MAK" % int(fxd.mak_stages))
			for _s in int(fxd.get("def_stages", 0)):
				_add_def_stage(recipient)
			if int(fxd.get("def_stages", 0)) > 0:
				notes.append("+%d DEF stage" % int(fxd.def_stages))
				tags.append("DEF ↑" if int(fxd.def_stages) == 1 else "+%d DEF" % int(fxd.def_stages))
			for _s in int(fxd.get("mef_stages", 0)):
				_add_mef_stage(recipient)
			if int(fxd.get("mef_stages", 0)) > 0:
				notes.append("+%d MEF stage" % int(fxd.mef_stages))
				tags.append("MEF ↑" if int(fxd.mef_stages) == 1 else "+%d MEF" % int(fxd.mef_stages))
			var agi_delta := int(fxd.get("agi_bonus", 0))
			if agi_delta > 0:
				recipient.agi_buffs.append({"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &"", "amount": agi_delta})
				notes.append("+%d AGI" % agi_delta)
				tags.append("+%d AGI" % agi_delta)
			if bool(fxd.get("high_speed_next", false)):
				recipient.next_attack_high_speed = true
				notes.append("HIGH SPEED")
				tags.append("HIGH SPEED")
			var sp_amt := int(fxd.get("sp_bonus", 0))
			if sp_amt > 0:
				recipient.add_sp(sp_amt)
				recipient.sp_buffs.append({"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &"", "amount": sp_amt})
				notes.append("+%d SP" % sp_amt)
				tags.append("+%d SP" % sp_amt)
			if bool(fxd.get("status_shield", false)):
				recipient.haganah = {"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &"", "non_prayer": true}
				notes.append("STATUS SHIELD")
				tags.append("STATUS SHIELD")
			fx.play("BUFF", recipient, 0)
			var popup_lines: Array[String] = []
			if int(fxd.get("atk_stages", 0)) > 0 and int(fxd.get("mak_stages", 0)) > 0:
				popup_lines.append("ATK/MAK UP")
			elif int(fxd.get("def_stages", 0)) > 0 and int(fxd.get("mef_stages", 0)) > 0:
				popup_lines.append("DEF/MEF UP")
			elif agi_delta > 0:
				popup_lines.append("AGI +%d" % agi_delta)
				if bool(fxd.get("high_speed_next", false)):
					popup_lines.append("HIGH SPEED")
			elif sp_amt > 0:
				popup_lines.append("SP +%d" % sp_amt)
			elif bool(fxd.get("status_shield", false)):
				popup_lines.append("STATUS SHIELD")
			if not popup_lines.is_empty():
				fx.label_override(recipient, popup_lines, fx._unit_rect(recipient), HUD_SCRIPT.FLOATER_EYE_GREEN)
			_append_log("%s casts %s on %s: %s (EN %d/%d)." % [
				unit.display_name, d.name, recipient.display_name, ", ".join(notes), unit.current_en, unit.effective_max_en()])
			# D-110: telegraphic Battle Log line matching the rest of the combat events.
			_event("%s → %s  %s" % [short_name(unit), short_name(recipient), "  ".join(tags)])
		elif bool(fxd.get("sturdy", false)):
			# D-139 ROCK BODY / STONE BODY (ZAHAV): positive buff STURDY until round end (+15 DEF on ZAHAV).
			# D-183 (criador 2026-11-28): o herói escolhe o aliado que recebe (o custo continua do usuário).
			var hardened := ally_target if (unit.is_player and ally_target != null) else unit
			action_defender = hardened
			var def_bonus := int(fxd.get("sturdy_def", 0))
			var is_zahav := bool(d.get("zahav", false))
			hardened.apply_sturdy(def_bonus, int(fxd.get("rounds", 1)), is_zahav)
			var tag := "STURDY +%d DEF" % def_bonus if def_bonus > 0 else "STURDY"
			_append_log("%s hardens %s into %s: gains %s until the end of the round." % [
				unit.display_name, "itself" if hardened == unit else hardened.display_name, "boulders" if is_zahav else "rock", tag])
			_event("%s  %s" % [short_name(hardened), tag])
		else:
			# D-106 / D-222: HOWL taunts (+1 ATK), PRIMAL ROAR [ZAHAV] taunts caster + TEAM +2 ATK stages (no BERSERK).
			# D-183 (criador 2026-11-28): BLEEDBUFF / HOWL vão no aliado escolhido (o custo é do usuário); TEAM força target_unit = unit.
			var is_team := bool(fxd.get("team", false))
			var target_unit := unit if is_team else (ally_target if (unit.is_player and ally_target != null) else unit)
			action_defender = target_unit
			var receivers: Array[BattleUnit] = [target_unit]
			if is_team:
				receivers = _allies_of(unit)
			for receiver in receivers:
				for _s in int(fxd.get("stages", 1)):
					_add_stage(receiver)
			if bool(fxd.get("taunt", false)):
				SkillFx.apply_status(target_unit, &"taunt", 1)
				_append_log("%s taunts: foes can only attack it until the next round." % target_unit.display_name)
			if fxd.has("status") and not fxd.has("chance"):
				SkillFx.apply_status(target_unit, StringName(fxd.status), int(fxd.get("rounds", 1)))
				_append_log("%s: DEF falls (%s)." % [target_unit.display_name, String(fxd.status).to_upper()])
			fx.play("BUFF", target_unit, int(d.hp))
			if not bool(d.get("grotesque", false)) and not bool(d.get("egyptian", false)):
				letter_fx.self_skill(target_unit, "buff")
			# D-183: o HP é sempre pago por quem lança, nunca pelo aliado que recebe.
			var own := target_unit == unit
			_append_log("%s → %s: %s+%d ATK stage(s) (%d active, ATK x%.2f).%s" % [unit.display_name, target_unit.display_name,
				"-%d HP, " % int(d.hp) if own else "", int(fxd.get("stages", 1)), target_unit.atk_stages.size(),
				1.0 + SkillBook.ATK_STAGE_BONUS * target_unit.atk_stages.size(),
				"" if own or int(d.hp) <= 0 else " %s pays %d HP." % [unit.display_name, int(d.hp)]])
			_event("%s  ATK ↑" % short_name(target_unit))
	else:
		var patient := unit
		if bool(fxd.get("ally", false)):
			patient = ally_target if ally_target != null else _weakest_ally(unit)
		var healed := patient.heal(int(d.heal) + extra)
		if bool(fxd.get("cleanse", false)):
			SkillFx.cleanse(patient)
		if fxd.has("regen"):
			patient.regen_amount = int(fxd.regen)
			patient.regen_rounds = int(fxd.get("rounds", 3))
		fx.play("HEAL", patient, healed)
		if not bool(d.get("grotesque", false)) and not bool(d.get("egyptian", false)):
			letter_fx.self_skill(patient, "heal")
		_append_log("%s uses %s on %s: +%d HP%s." % [unit.display_name, d.name, patient.display_name, healed,
			" (%d extra EN)" % extra if skill == SkillBook.ENERGY_EAT else ""])
		_event("%s  +%d HP" % [short_name(patient), healed])
	if reacting: unit.add_sp(BattleMath.SP_GAIN_PER_EVENT)
	hud.feedback = "%s: HP %d/%d | EN %d/%d" % [short_name(unit), unit.current_hp, unit.stats.max_hp, unit.current_en, unit.effective_max_en()]


func _add_stage(unit: BattleUnit) -> void:
	# Owner kept as an id: a BattleUnit reference here would be a RefCounted cycle.
	unit.atk_stages.append({"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &""})


func _add_mak_stage(unit: BattleUnit) -> void:
	unit.mak_stages.append({"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &""})


func _add_def_stage(unit: BattleUnit) -> void:
	unit.def_round_stages.append({"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &""})


func _add_mef_stage(unit: BattleUnit) -> void:
	unit.mef_stages.append({"round": state.round_number, "owner": turn_owner.id if turn_owner != null else &""})


## D-129: living non-Floater-Eye ally on the same side (never self, never another Floater Eye).
func _buff_ally_target(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for other in state.units:
		if other == unit or not other.is_alive() or other.is_player != unit.is_player:
			continue
		if other.race == &"floater_eye" or other.is_soul:
			continue
		if best == null or other.current_sp > best.current_sp:
			best = other
	return best


## A stage lasts 1 full round: it ends when, in a later round, the turn of the unit that
## owned the turn at cast time comes back; `owner == null` = end of round (the owner
## never came back in the following round).
func _expire_stages(owner: BattleUnit) -> void:
	for unit in state.units:
		for i in range(unit.atk_stages.size() - 1, -1, -1):
			var stage_info: Dictionary = unit.atk_stages[i]
			if int(stage_info.round) >= state.round_number:
				continue
			if owner == null or StringName(stage_info.owner) == owner.id:
				unit.atk_stages.remove_at(i)
				_append_log("%s: ATK stage ended (%d active)." % [unit.display_name, unit.atk_stages.size()])
				_event("%s  ATK ↑ END" % short_name(unit))
		for i in range(unit.mak_stages.size() - 1, -1, -1):
			var info: Dictionary = unit.mak_stages[i]
			if int(info.round) >= state.round_number:
				continue
			if owner == null or StringName(info.owner) == owner.id:
				unit.mak_stages.remove_at(i)
				_append_log("%s: MAK stage ended (%d active)." % [unit.display_name, unit.mak_stages.size()])
		for i in range(unit.def_round_stages.size() - 1, -1, -1):
			var info: Dictionary = unit.def_round_stages[i]
			if int(info.round) >= state.round_number:
				continue
			if owner == null or StringName(info.owner) == owner.id:
				unit.def_round_stages.remove_at(i)
				_append_log("%s: DEF stage ended (%d active)." % [unit.display_name, unit.def_round_stages.size()])
		for i in range(unit.mef_stages.size() - 1, -1, -1):
			var info: Dictionary = unit.mef_stages[i]
			if int(info.round) >= state.round_number:
				continue
			if owner == null or StringName(info.owner) == owner.id:
				unit.mef_stages.remove_at(i)
				_append_log("%s: MEF stage ended (%d active)." % [unit.display_name, unit.mef_stages.size()])
		for i in range(unit.agi_buffs.size() - 1, -1, -1):
			var info: Dictionary = unit.agi_buffs[i]
			if int(info.round) >= state.round_number:
				continue
			if owner == null or StringName(info.owner) == owner.id:
				unit.agi_buffs.remove_at(i)
				_append_log("%s: AGI boost ended." % unit.display_name)
		for i in range(unit.sp_buffs.size() - 1, -1, -1):
			var info: Dictionary = unit.sp_buffs[i]
			if int(info.round) >= state.round_number:
				continue
			if owner == null or StringName(info.owner) == owner.id:
				unit.add_sp(-int(info.get("amount", 0)))
				unit.sp_buffs.remove_at(i)
				_append_log("%s: SP boost ended." % unit.display_name)
		if not unit.haganah.is_empty() and bool(unit.haganah.get("non_prayer", false)):
			if int(unit.haganah.round) < state.round_number \
					and (owner == null or StringName(unit.haganah.owner) == owner.id):
				unit.haganah = {}
				_append_log("%s: Aegis Iris ended." % unit.display_name)
				_event("%s  AEGIS END" % short_name(unit))


## Burns: 3 damage per stacked burn at the start of each round, 3 rounds each.
func _burn_tick() -> void:
	var burned := false
	for unit in state.units:
		if not unit.is_alive() or unit.burns.is_empty():
			continue
		var applied := unit.take_hp_damage(unit.burn_round_damage())
		for i in range(unit.burns.size() - 1, -1, -1):
			unit.burns[i] -= 1
			if unit.burns[i] <= 0:
				unit.burns.remove_at(i)
		if unit.burns.is_empty():
			unit.burn_power = 0
		action_attacker = unit
		action_defender = unit
		fx.play("BURN", unit, applied)
		letter_fx.burn(unit)
		_append_log("%s burns: -%d HP (%d burn(s) left)." % [unit.display_name, applied, unit.burns.size()])
		_event("%s  BURN  %d" % [short_name(unit), applied])
		if not unit.is_alive():
			_event("%s  DOWN" % short_name(unit))
		burned = true
	if burned:
		_refresh_all()
		await get_tree().create_timer(0.8).timeout
		if not is_inside_tree(): return


## D-106 SLEEP: a sleeping unit loses its turn (all its acts) and wakes up.
## D-124 temporização de ação: actions completed in this round (a turn of auto-PASS is not one).
var _round_actions := 0


## D-124: one global action was completed; every trapped unit counts it down and is freed at 0.
## `forced` is the stalemate guard (a whole round with no action).
func _global_action_done(forced: bool = false) -> void:
	if not forced:
		_round_actions += 1
	_venom_tick()
	_shesasa_tick(forced)
	for unit in state.units:
		if unit.is_alive() and unit.trapped_actions > 0 and unit.tick_trap():
			_append_log("%s is freed." % unit.display_name)
			_event("%s is freed." % short_name(unit))


## D-142 Shesasa: 10 MAGI base (sem somar MAK, mitigado por MEF) por ação realizada durante o round.
func _shesasa_tick(forced: bool = false) -> void:
	if _shesasa_just_cast:
		_shesasa_just_cast = false
		return
	if forced or not _is_shesasa_in_play():
		return
	if egyptian_fx != null and egyptian_fx.has_method("trigger_shesasa_flare"):
		egyptian_fx.trigger_shesasa_flare()
	for unit in state.units:
		if not unit.is_alive() or not unit.is_shesasa_bound():
			continue
		var res: Dictionary = BattleMath.physical_damage(10, 0.0, 0, unit.effective_mef(), 0, 0, rng, false, true)
		var dmg := unit.take_damage(int(res.amount))
		if fx != null:
			fx.play("HIT", unit, dmg)
		_append_log("%s burns in Shesasa: -%d MAGI." % [unit.display_name, dmg])
		_event("%s  SHESASA  %d" % [short_name(unit), dmg])
		if not unit.is_alive():
			_event("%s  DOWN" % short_name(unit))


## D-141 VENO: a cada ação de qualquer lutador, `venom_stacks` de dano direto no HP.
func _venom_tick() -> void:
	for unit in state.units:
		if not unit.is_alive() or unit.venom_stacks <= 0:
			continue
		# D-241 Scorpion Seal: a aplicação não é uma ação de dano; o primeiro compasso após
		# aplicar o veneno passa em branco e o sistema volta ao normal no seguinte.
		if unit.venom_grace:
			unit.venom_grace = false
			continue
		var applied := unit.take_hp_damage(unit.venom_stacks)
		fx.play("VENOM", unit, applied)
		_append_log("%s suffers venom: -%d HP." % [unit.display_name, applied])
		_event("%s  VENOM  %d" % [short_name(unit), applied])
		if not unit.is_alive():
			_event("%s  DOWN" % short_name(unit))


## D-124: a trapped unit's turn is an automatic PASS: the unused acts and reactions stay and
## the turn is skipped (D-105). Its queued acts are lost when it is trapped (see trap_unit).
func _auto_pass_trapped(unit: BattleUnit) -> void:
	_turn_passed = true
	action_attacker = unit
	action_defender = null
	phase_text = "PASS"
	_append_log("%s is trapped and passes the turn (%d act(s) kept)." % [unit.display_name, unit.acts_available])
	_event("%s is trapped." % short_name(unit))


## D-124: traps `unit` for `actions` global actions; the acts it had queued in its running turn are lost.
func trap_unit(unit: BattleUnit, actions: int) -> void:
	if _try_block_debilitating(unit, &"trapped"):
		return
	unit.trap(actions)
	_append_log("%s is trapped for %d action(s)." % [unit.display_name, actions])
	_event("%s is trapped." % short_name(unit))
	if unit == turn_owner:
		if unit.is_player: _player_interrupted = true
		else: _enemy_interrupted = true


func _skip_if_asleep(unit: BattleUnit) -> bool:
	if not unit.has_status(SkillFx.SLEEP_ID):
		return false
	unit.remove_status(SkillFx.SLEEP_ID)
	unit.acts_available = 0
	unit.stored_acts = 0
	_append_log("%s is asleep and loses the turn." % unit.display_name)
	_event("%s  SLEEP" % short_name(unit))
	return true


## D-106: round start. Bleeds hurt, REGEN heals, statuses count down (SkillFx.tick).
func _status_tick() -> void:
	var changed := false
	for unit in state.units:
		if not unit.is_alive():
			continue
		var was_silenced := unit.is_silenced()
		var was_level := unit.has_status(&"mekhat")
		var res := SkillFx.tick(unit)
		if was_silenced and not unit.is_silenced():
			_append_log("%s can speak again." % unit.display_name)
			_event("%s can speak again." % short_name(unit))
		if was_level and not unit.has_status(&"mekhat"):
			_append_log("MEKHAT fades from %s." % unit.display_name)
			_event("MEKHAT fades from %s." % short_name(unit))
		if int(res.mend) > 0:
			fx.play("HEAL", unit, int(res.mend))
			if prayer != null:
				prayer.fx.play_nechamah_tick(unit, maxi(1, unit.mends.size() + 1))
			_append_log("%s is mended: +%d HP." % [unit.display_name, int(res.mend)])
			_event("%s  MEND +%d HP" % [short_name(unit), int(res.mend)])
			changed = true
		if int(res.regen) > 0:
			fx.play("HEAL", unit, int(res.regen))
			_append_log("%s regenerates: +%d HP." % [unit.display_name, int(res.regen)])
			_event("%s  REGEN +%d HP" % [short_name(unit), int(res.regen)])
			changed = true
		if not unit.venom_clouds.is_empty() and unit.is_alive():
			var added := unit.venom_clouds.size()
			unit.add_venom(added)
			for ci in range(unit.venom_clouds.size() - 1, -1, -1):
				unit.venom_clouds[ci] -= 1
				if unit.venom_clouds[ci] <= 0:
					unit.venom_clouds.remove_at(ci)
			if egyptian_fx != null and egyptian_fx.has_method("trigger_metut_rain"):
				egyptian_fx.trigger_metut_rain(unit)
			_append_log("%s inhales Metut iguep (+%d VENOM -> x%d)." % [unit.display_name, added, unit.venom_stacks])
			_event("%s  +%d VENOM" % [short_name(unit), added])
			changed = true
	if changed:
		_refresh_all()
		await get_tree().create_timer(0.8).timeout


## D-107: a human enemy's prayer that resolves at once (PRAY, SANVERIM, NECHAMAH).
func _enemy_prayer(unit: BattleUnit, skill: StringName) -> void:
	var fxd := SkillFx.fx_of(skill)
	if bool(fxd.get("pray", false)):
		var gained := unit.change_pp(1)
		prayer.fx.cast(unit)
		_append_log("%s prays: +%d PP (%d)." % [unit.display_name, gained, unit.current_pp])
		_event("%s  PRAY" % short_name(unit))
	elif bool(fxd.get("blind", false)):
		var seen: BattleUnit = null
		for hero in hud.players:
			if hero.is_alive() and not hero.has_status(&"blind") and (seen == null or hero.current_sp > seen.current_sp):
				seen = hero
		if seen == null:
			seen = _player_with_most_sp()
		if seen != null:
			if not seen.haganah.is_empty():
				_append_log("%s's shield blocks SANVERIM." % seen.display_name)
				_event("%s  RESISTS BLIND" % short_name(seen))
			elif _try_block_debilitating(seen, &"blind"):
				pass
			else:
				SkillFx.apply_status(seen, &"blind", SkillFx.BLIND_ROUNDS)
				if prayer != null:
					prayer.fx.play_sanverim(seen)
				_append_log("%s is blinded by %s (smaller POINT zone until the end of the next round)." % [seen.display_name, unit.display_name])
				_event("%s  BLIND" % short_name(seen))
	elif bool(fxd.get("mend", false)):
		var patient := _weakest_ally(unit)
		patient.mends.append(SkillFx.MEND_ROUNDS)
		if prayer != null:
			prayer.fx.play_nechamah(patient, patient.mends.size())
		_append_log("%s mends %s (%d mend(s))." % [unit.display_name, patient.display_name, patient.mends.size()])
		_event("%s  MEND" % short_name(patient))
	hud.message = "%s USES %s" % [short_name(unit), NameCase.of(SkillBook.display_name(skill))]
	_refresh_all()


## Living units on the same side as `unit`, itself first.
## Quem um golpe em área (ou intercalado) de `attacker` atinge.
func _skill_victims(attacker: BattleUnit) -> Array:
	return hud.opponents if attacker.is_player else _party_targets()


## Quem os inimigos podem atingir: os heróis e as almas em campo (D-204).
func _party_targets() -> Array[BattleUnit]:
	var out: Array[BattleUnit] = hud.players.duplicate()
	for u: BattleUnit in state.units:
		if u.is_soul and u.is_alive():
			out.append(u)
	return out


func _allies_of(unit: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = [unit]
	for other in state.units:
		if other != unit and other.is_alive() and other.is_player == unit.is_player and not other.is_soul:
			result.append(other)
	return result


## The living ally (or the unit itself) with the lowest share of HP: the AI's DARK BOON target.
func _weakest_ally(unit: BattleUnit) -> BattleUnit:
	var best := unit
	for other in _allies_of(unit):
		if float(other.current_hp) / float(maxi(1, other.stats.max_hp)) < float(best.current_hp) / float(maxi(1, best.stats.max_hp)):
			best = other
	return best


## Overridable by tests: chance (0..100) of a skill status or effect.
func _fx_roll(chance: int) -> bool:
	return rng.randf() * 100.0 < float(chance)


## The skill being resolved (UNBLOCKABLE reads it); stale between skills, which is harmless.
var _current_skill: StringName = &""
## D-124 VULN PIERCE: the struck hero declared DEFEND against the skill being resolved.
var _defender_defending := false
## D-124 HIGH SPEED: the attack being resolved has a 20% faster pointer (reset by every plain attack / command).
var _high_speed := false


## D-106: one hit of a skill with its signature effect. `prev_applied` is the result of the
## previous hit of the same skill (COMBO). Returns the HP removed, -1 when there was no contact.
func _skill_hit_fx(attacker: BattleUnit, defender: BattleUnit, skill: StringName, index: int,
		reacting: bool, attack: int, defense: int, magic: bool, prev_applied: int = -1) -> int:
	var fxd := SkillFx.fx_of(skill)
	var mult := 1.0
	# D-124/D-131 VULN PIERCE: x2 against any vulnerable target (non-offensive action, defending,
	# or under an effect that forces PASS such as trap/paralysis/sleep).
	if fxd.has("vs_passive") and defender.is_vulnerable(_defender_defending):
		mult *= float(fxd.vs_passive)
	if fxd.has("combo") and index > 0 and prev_applied >= 0:
		mult *= 1.0 + float(fxd.combo)
	if fxd.has("execute") and float(defender.current_hp) < float(defender.stats.max_hp) * float(fxd.below):
		mult *= float(fxd.execute)
	_hit_mods = {"mult": mult}
	if fxd.has("prayer_base"):
		_hit_mods["prayer_base"] = true
	if fxd.has("pierce"):
		_hit_mods["pierce"] = float(fxd.pierce)
	if fxd.has("no_damage"):
		_hit_mods["no_damage"] = true
	if fxd.has("calm"):
		_hit_mods["calm"] = true
	if String(SkillBook.def(skill).get("dmg_type", "")) == "DMG":
		_hit_mods["untyped"] = true
	if bool(SkillBook.def(skill).get("no_atk_scale", false)) or bool(SkillBook.def(skill).get("flat_power", false)):
		_hit_mods["flat_power"] = true
	if bool(SkillBook.def(skill).get("undodgeable", false)):
		_hit_mods["undodgeable"] = true
	if bool(fxd.get("exact", false)):
		_hit_mods["exact"] = true
	if fxd.has("drowsy"):
		_hit_mods["keep_drowsy"] = true
	var was_burning := not defender.burns.is_empty()
	# Item 6 (criador 2026-11-30): efetuar efeitos/status ANTES do impacto do ataque,
	# para melhor leitura no log e no campo (preservando contato e multiplicadores).
	var eff_def := BattleMath.RhythmResult.BEAM if ((bool(_hit_mods.get("undodgeable", false)) or defender.is_shesasa_bound()) and defense == BattleMath.RhythmResult.POINT) else defense
	var has_contact := BattleMath.has_contact(attack, eff_def)
	var shielded := not defender.haganah.is_empty()  # Haganah blocks status conditions
	if has_contact:
		if fxd.has("pp_drain") and defender.prays and defender.is_alive():
			var drained_pp := -defender.change_pp(-int(fxd.pp_drain))
			if drained_pp > 0:
				_append_log("%s loses %d PP." % [defender.display_name, drained_pp])
				_event("%s  -%d PP" % [short_name(defender), drained_pp])
		# D-131 ENERGY BLOW: half of the target's max EN moves to the user until the end of the battle.
		if fxd.has("steal_max_en_ratio") and defender.is_alive():
			var moved := attacker.steal_max_en_from(defender)
			if moved > 0:
				_append_log("%s steals %d max EN from %s until the end of the battle." % [attacker.display_name, moved, defender.display_name])
				_event("%s → %s  -%d MAX EN" % [short_name(attacker), short_name(defender), moved])
		# D-131 WEAKEN / WEAKENEN: MEF (and MAK) fall until the end of the battle and every use stacks (floor 1).
		if (fxd.has("weaken_mef_base") or fxd.has("weaken_mak_base")) and defender.is_alive() and defender.haganah.is_empty():
			if not _try_block_debilitating(defender, &"weaken_mef"):
				var cut := SkillFx.apply_weaken(defender, attacker, fxd)
				var tags: Array[String] = []
				if int(cut.mef) > 0: tags.append("MEF -%d" % int(cut.mef))
				if int(cut.mak) > 0: tags.append("MAK -%d" % int(cut.mak))
				_append_log("%s is weakened (MEF -%d, MAK -%d)." % [defender.display_name, defender.weaken_mef_penalty, defender.weaken_mak_penalty])
				_event("%s  %s" % [short_name(defender), "  ".join(tags) if not tags.is_empty() else "WEAKEN MAX"])
		# D-131 MARK OF SUN: 3 charges and 2 round ticks (a repeat renews them).
		if fxd.has("mark_of_sun_hits") and defender.is_alive() and defender.haganah.is_empty():
			if not _try_block_debilitating(defender, &"mark_of_sun"):
				defender.apply_sun_mark(int(fxd.mark_of_sun_hits), SkillFx.SUN_MARK_ROUNDS)
				_append_log("%s is marked by the sun (%d hits)." % [defender.display_name, defender.sun_mark_hits])
				_event("%s  SUN MARK" % short_name(defender))
		var is_point := attack == BattleMath.RhythmResult.POINT
		var bleed_stacks := int(fxd.get("bleed_point", fxd.get("bleed", 0))) if is_point else int(fxd.get("bleed", 0))
		if bool(fxd.get("bleed_point_only", false)) and not is_point:
			bleed_stacks = 0  # D-124 FANG STING: BLEED only on POINT
		if bleed_stacks > 0 and defender.is_alive() and not shielded:
			if not _try_block_debilitating(defender, &"bleed"):
				defender.add_bleed(bleed_stacks)
				_append_log("%s bleeds (%d stack(s): -%d%% healing)." % [defender.display_name, defender.bleeds.size(), int(round((1.0 - defender.heal_factor()) * 100.0))])
				_event("%s  BLEED" % short_name(defender))
		# D-204 AK: SLOW até o fim do round e VENO (D-141).
		if fxd.has("venom") and defender.is_alive() and not shielded:
			if not _try_block_debilitating(defender, &"slow"):
				SkillFx.apply_status(defender, &"slow", 1)
				defender.slow_ends_round = true
				state.act_last(defender)
				defender.add_venom(int(fxd.venom))
				_append_log("%s is slowed. VENOM x%d." % [defender.display_name, defender.venom_stacks])
				_event("%s is SLOWED. VENOM x%d." % [short_name(defender), defender.venom_stacks])
		# D-124 UMBRAL GAZE: trapped for X global actions (the unit's queued acts are lost).
		if fxd.has("trap") and defender.is_alive() and not shielded:
			trap_unit(defender, int(fxd.trap))
		# D-124 IGNOMA / IGNOMA ESH: a single-target magic strike burns like HEAT WAVE (35%).
		var strike_def := SkillBook.def(skill)
		if String(strike_def.get("kind", "")) == "strike" and int(strike_def.get("burn_chance", 0)) > 0 \
				and defender.is_alive() and not shielded and _burn_roll(int(strike_def.burn_chance)):
			if not _try_block_debilitating(defender, &"burn"):
				defender.burns.append(int(fxd.get("burn_rounds", SkillBook.BURN_ROUNDS)))
				_append_log("%s is burning (%d burn(s))." % [defender.display_name, defender.burns.size()])
				_event("%s  BURN" % short_name(defender))
		if defender.is_alive() and not shielded:
			if fxd.has("drowsy"):
				if not _try_block_debilitating(defender, &"drowsy"):
					SkillFx.apply_status(defender, &"drowsy", 1)
					var mag_cut := int(fxd.get("seshen_magi_cut", 0))
					defender.seshen_magi_penalty += mag_cut
					_append_log("%s becomes drowsy (MAK/MEF -%d)." % [defender.display_name, defender.seshen_magi_penalty])
					_event("%s  DROWSY" % short_name(defender))
			if fxd.has("shesasa"):
				_shesasa_active = true
				_shesasa_just_cast = true
				if not _try_block_debilitating(defender, &"shesasa_bound"):
					SkillFx.apply_status(defender, &"shesasa_bound", 1)
					_append_log("%s is bound by Shesasa." % defender.display_name)
					_event("%s  BOUND" % short_name(defender))
			if fxd.has("venom_cloud_rounds"):
				if not defender.tzaraat and not _try_block_debilitating(defender, &"venom_cloud"):
					defender.venom_clouds.append(int(fxd.venom_cloud_rounds))
					_append_log("%s is enveloped by Metut iguep (x%d)." % [defender.display_name, defender.venom_clouds.size()])
					_event("%s  CLOUD" % short_name(defender))
			if fxd.has("sleep_chance") and _fx_roll(int(fxd.sleep_chance)):
				if not _try_block_debilitating(defender, SkillFx.SLEEP_ID):
					SkillFx.apply_status(defender, SkillFx.SLEEP_ID, 1)
					_append_log("%s falls asleep." % defender.display_name)
					_event("%s  SLEEP" % short_name(defender))
			if fxd.has("status") and _fx_roll(int(fxd.get("chance", 100))):
				var st_id := StringName(fxd.status)
				if not _try_block_debilitating(defender, st_id):
					SkillFx.apply_status(defender, st_id, int(fxd.get("rounds", 1)))
					var told := "%s is silenced." % short_name(defender) if st_id == &"silence" else "%s: %s." % [defender.display_name, String(fxd.status).to_upper()]
					_append_log(told)
					_event(told if st_id == &"silence" else "%s  %s" % [short_name(defender), String(fxd.status).to_upper()])
	var hit_power := SkillFx.hit_power(skill, index, attacker)
	# D-222 UMBRAL SYPHON: 25 + ceil(DEF do alvo / 2), exato, sem somar ATK.
	if bool(fxd.get("power_def_half", false)):
		hit_power += int(ceil(float(defender.effective_def()) / 2.0))
	var venom_before := defender.venom_stacks
	var applied := _skill_hit(attacker, defender, hit_power, reacting, attack, defense, magic)
	_hit_mods = {}
	if applied < 0:
		return applied
	# D-237 Hema / Aton Hema: POINT da +N estagios de MAK ao conjurador (ate o fim do proximo round).
	if int(fxd.get("mak_point", 0)) > 0 and attack == BattleMath.RhythmResult.POINT and attacker.is_alive():
		for _s in int(fxd.mak_point):
			_add_mak_stage(attacker)
		_append_log("%s gains +%d MAK stage(s)." % [attacker.display_name, int(fxd.mak_point)])
		_event("%s  MAK +%d" % [short_name(attacker), int(fxd.mak_point)])
	# D-237 Talqa Kora: usada de novo no round seguinte, o espeto causa tambem 15 PHYS (+ATK) no contato.
	if float(fxd.get("repeat_phys", 0)) > 0.0:
		if _anpu_repeats(attacker, skill) and defender.is_alive():
			_hit_mods = {"mult": 1.0}
			_skill_hit(attacker, defender, int(fxd.repeat_phys), reacting, attack, defense, false)
			_hit_mods = {}
		attacker.skill_last_round[skill] = state.round_number
	# D-222 VENOM BITE / Peseh Metut: the target's VENOM is ripped at the bite; the heal (+10 HP per stack) and the
	# user's own 2 VENOM land when the orbs reach the user (`_finish_venom_drain`), always in that order.
	if bool(fxd.get("venom_drain", false)):
		var ripped := venom_before
		defender.venom_stacks = 0
		_venom_pending = {"attacker": attacker, "ripped": ripped, "fx": fxd}
		_append_log("%s rips %d VENOM from %s." % [attacker.display_name, ripped, defender.display_name])
		_event("%s → %s  -%d VENOM" % [short_name(attacker), short_name(defender), ripped])
	if fxd.has("steal_sp"):
		var stolen := mini(int(fxd.steal_sp), defender.current_sp)
		defender.add_sp(-stolen)
		attacker.add_sp(stolen)
	if fxd.has("sp_drain"):
		defender.add_sp(-int(fxd.sp_drain))
	if fxd.has("en_drain"):
		defender.current_en = maxi(0, defender.current_en - int(fxd.en_drain))
	# D-220 KHA HEKA: steals 8 + floor(MAK / 2) EN directly to the caster.
	if fxd.has("steal_en_base") or fxd.has("steal_en_mak_ratio"):
		var want_en := int(fxd.get("steal_en_base", 0)) + int(floor(float(attacker.effective_mak()) * float(fxd.get("steal_en_mak_ratio", 0.0))))
		var stolen_en := 0
		if want_en > 0 and not defender.prays:
			stolen_en = mini(want_en, defender.current_en)
			defender.current_en -= stolen_en
			if not attacker.prays and stolen_en > 0:
				attacker.current_en = mini(attacker.effective_max_en(), attacker.current_en + stolen_en)
		if stolen_en > 0:
			_append_log("%s steals %d EN from %s." % [attacker.display_name, stolen_en, defender.display_name])
			_event("%s  -%d EN" % [short_name(defender), stolen_en])
	# D-131 DRAIN CLAW / VITAL CLAWS: the percentage part (capped against bosses) is taken on top of the
	# mitigated fixed hit; the user heals 80% of the HP drained (BLEED applies) and VITAL CLAWS steals EN.
	if fxd.has("drain_max_hp_ratio"):
		var pct := int(floor(float(defender.stats.max_hp) * float(fxd.drain_max_hp_ratio)))
		if defender.is_boss_class():
			pct = mini(pct, int(fxd.get("boss_cap", pct)))
		var pct_taken := defender.take_damage(pct, true) if defender.is_alive() else 0
		var drained_total := applied + pct_taken
		var healed_hp := attacker.heal(int(floor(float(drained_total) * float(fxd.get("heal_ratio", 0.8)))))
		var steal_en := int(fxd.get("steal_en", 0))
		var en_moved := 0
		if steal_en > 0 and not attacker.prays and not defender.prays:
			en_moved = mini(steal_en, defender.current_en)
			defender.current_en -= en_moved
			attacker.current_en = mini(attacker.effective_max_en(), attacker.current_en + en_moved)
		_append_log("%s drains %d HP from %s (+%d HP%s)." % [attacker.display_name, drained_total, defender.display_name,
			healed_hp, ", +%d EN" % en_moved if en_moved > 0 else ""])
		_event("%s → %s  DRAIN %d  +%d HP%s" % [short_name(attacker), short_name(defender), drained_total, healed_hp,
			"  +%d EN" % en_moved if en_moved > 0 else ""])
	if fxd.has("leech"):
		attacker.heal(int(fxd.leech))
	# D-220 SOUL LEECH (rework): heals 5 + floor(ATK / 2) HP on the caster.
	if fxd.has("leech_base") or fxd.has("leech_atk_ratio"):
		var leech_want := int(fxd.get("leech_base", 0)) + int(floor(float(attacker.effective_atk()) * float(fxd.get("leech_atk_ratio", 0.0))))
		var healed_leech := attacker.heal(leech_want)
		if healed_leech > 0:
			_append_log("%s leeches %d HP." % [attacker.display_name, healed_leech])
			_event("%s  +%d HP" % [short_name(attacker), healed_leech])
	if fxd.has("lifesteal"):
		var drained := attacker.heal(int(round(float(applied) * float(fxd.lifesteal))))
		if drained > 0:
			_append_log("%s drains %d HP." % [attacker.display_name, drained])
	if fxd.get("detonate", false) and was_burning and defender.is_alive():
		var blast := defender.take_damage(defender.burn_round_damage(), true)
		_append_log("%s detonates: %s burns for %d now." % [attacker.display_name, defender.display_name, blast])
		_event("%s  BURN BLAST  %d" % [short_name(defender), blast])
	return applied


## D-222: the rest of a VENOM BITE / Peseh Metut, waiting for the orbs to reach the user.
var _venom_pending: Dictionary = {}


## D-147 Tzaraat: cada conjuração (golpe, prece, cura, auxílio) de quem tem Tzaraat aplica +1 VENO a quem atinge,
## uma vez por alvo por conjuração. Quem tem Tzaraat é imune (add_venom devolve 0).
var _tz_cast := 0


func tzaraat_begin_cast() -> void:
	_tz_cast += 1


func tzaraat_touch(source: BattleUnit, target: BattleUnit) -> void:
	if source == null or target == null or not source.tzaraat or not target.is_alive() or target.tz_cast_seen == _tz_cast:
		return
	target.tz_cast_seen = _tz_cast
	if target.add_venom(1) <= 0:
		return
	_append_log("%s is touched by Tzaraat: +1 VENOM (x%d)." % [target.display_name, target.venom_stacks])
	_event("%s  +1 VENOM" % short_name(target))


func _finish_venom_drain() -> void:
	if _venom_pending.is_empty():
		return
	var pending := _venom_pending
	_venom_pending = {}
	var attacker: BattleUnit = pending.attacker
	var fxd: Dictionary = pending.fx
	if attacker == null or not attacker.is_alive():
		return
	var ripped := int(pending.ripped)
	var healed := attacker.heal(ripped * int(fxd.get("heal_per_stack", 10)))
	_append_log("%s drinks the venom (+%d HP)." % [attacker.display_name, healed])
	_event("%s  +%d HP" % [short_name(attacker), healed])
	var own := int(fxd.get("self_venom", 0))
	if own > 0:
		attacker.add_venom(own)
		_append_log("%s gains %d VENOM (x%d)." % [attacker.display_name, own, attacker.venom_stacks])
		_event("%s  +%d VENOM" % [short_name(attacker), own])
	_refresh_all()


## Overridable by tests: 25% burn roll of Heat wave (true = burn).
func _burn_roll(chance: int) -> bool:
	return rng.randf() * 100.0 < float(chance)


## Overridable by tests: which of the enemy's choices it takes (equal draw).
func _enemy_skill_pick(choices: int) -> int:
	return rng.randi_range(0, choices - 1)


## Overridable by tests: Energy Eat extra EN chosen by the AI (random 0..max).
func _enemy_en_extra(maximum: int) -> int:
	return rng.randi_range(0, maxi(0, maximum))


## D-131 `COND`: the hero an enemy may hit with `skill` (the one with most SP among those that qualify); the
## usual target when the skill has no COND; null when nobody qualifies.
func _cond_target_for_enemy(skill: StringName) -> BattleUnit:
	if String(SkillFx.fx_of(skill).get("cond", "")).is_empty() and not bool(SkillFx.fx_of(skill).get("req_venom", false)):
		return _player_with_most_sp()
	var best: BattleUnit = null
	for hero in _party_targets():
		if hero.is_alive() and SkillFx.cond_met(skill, hero, false):
			if best == null or hero.current_sp > best.current_sp:
				best = hero
	return best


## &"" = ATTACK, &"flee" / &"rest" = D-129 Floater Eye fallback, else the skill drawn among the payable ones.
func _enemy_choice(unit: BattleUnit, budget: int) -> StringName:
	if unit.race == &"floater_eye":
		if _buff_ally_target(unit) == null:
			return &"flee"
		var buffs: Array[StringName] = []
		var f_acts := mini(budget, unit.acts_available)
		for skill in unit.skills:
			if EnemyActionValidator.eligible(self, unit, skill, f_acts, false):
				buffs.append(skill)
		if buffs.is_empty():
			return &"rest"
		return buffs[clampi(_enemy_skill_pick(buffs.size()), 0, buffs.size() - 1)]
	var choices: Array[StringName] = []
	if EnemyActionValidator.attack_allowed(unit):
		choices.append(&"")
	var acts := mini(budget, unit.acts_available)
	for skill in unit.skills:
		if EnemyActionValidator.eligible(self, unit, skill, acts):
			choices.append(skill)
	if choices.is_empty():
		return &"rest"
	return choices[clampi(_enemy_skill_pick(choices.size()), 0, choices.size() - 1)]


## Enemy uses a skill. Lunge and Heat wave are announced and can be reacted to like an
## ATTACK (creator 2026-11-23); Bleedbuff and Energy Eat resolve at once.
func _enemy_skill(unit: BattleUnit, skill: StringName) -> void:
	var d := SkillBook.def(skill)
	# D-244: never pay for an ACT transfer that no ally can receive (no act is discarded).
	if bool(SkillFx.fx_of(skill).get("act_transfer", false)) \
			and not _any_transfer_receiver(unit, maxi(1, unit.acts_available)):
		_append_log("%s has no ally with room for the acts." % unit.display_name)
		_event("%s  NO ACT ROOM" % short_name(unit))
		return
	var extra := 0
	if skill == SkillBook.ENERGY_EAT:
		var room := maxi(0, unit.current_en - int(d.en))
		extra = clampi(_enemy_en_extra(room), 0, room)
	_current_skill = skill
	_high_speed = SkillBook.is_high_speed(skill) or (d.kind in ["strike", "magic"] and unit.next_attack_high_speed)
	if d.kind in ["strike", "magic"]:
		unit.next_attack_high_speed = false
	_last_acts_spent = _pay_skill(unit, skill, extra)
	unit.passive_stance = d.kind in ["buff", "heal"] or (d.kind == "prayer" and String(PrayerBook.entry(skill).get("target", "self")) in ["ally", "allies", "self"])
	action_attacker = unit
	phase_text = "ENEMY " + NameCase.of(String(d.name))
	fx.play("WHITEN", unit)
	hud.feedback = ""
	if d.kind in ["buff", "heal", "prayer"]:
		_append_log("%s uses %s." % [unit.display_name, d.name])
		_event("%s  %s" % [short_name(unit), NameCase.of(String(d.name))])
		if bool(d.get("grotesque", false)):
			var gfxd: Dictionary = d.get("fx", {})
			var gvictims: Array = _allies_of(unit) if bool(gfxd.get("team", false)) else [unit]
			var gstart := _gfx_start(unit, skill, gvictims)
			await _gfx_wait(gstart, skill, 0)
		_self_skill(unit, skill, extra, false)
		hud.message = "%s USES %s" % [short_name(unit), d.name]
		_refresh_all()
		return
	var is_interleaved := String(d.get("targets", "")) == "interleaved"
	var targets: Array[BattleUnit] = []
	if d.kind == "strike" and not is_interleaved:
		var defender := _cond_target_for_enemy(skill)
		if defender != null: targets.append(defender)
	else:
		for hero in _skill_victims(unit):
			if hero.is_alive(): targets.append(hero)
	if targets.is_empty():
		return
	_announced_skill = skill
	_announcing_unit = unit
	var paid := {}
	var declared := {}
	for target in targets:
		if not target.is_alive() or not unit.is_alive() or _counter_resolved or _silence_blocks(unit, skill):
			continue
		action_attacker = unit
		action_defender = target
		_append_log("%s announces %s on %s." % [unit.display_name, d.name, target.display_name])
		_set_role(unit, "ATTACK")
		if not roles.has(target.id): _set_role(target, "TARGET")
		# D-219: linha de intenção antes da ação no Battle Log.
		_event("%s announces %s on %s." % [short_name(unit), NameCase.of(String(d.name)), short_name(target)])
		var on_party: bool = target.is_player
		hud.announce_attack("NO REACTION AVAILABLE" if on_party and _reactors_for(target).is_empty() else "%s %s → %s" % [short_name(unit), d.name, short_name(target)], unit)
		if not on_party:
			await _pause_result()
			paid[target] = false
			declared[target] = false
			continue
		if _reactors_for(target).is_empty():
			hud.feedback = "No reaction acts left. Z / Enter: resolve %s" % d.name
			await _await_confirm("announce")
		reaction_declared = false
		paid[target] = await _maybe_player_reaction(target, unit)
		declared[target] = reaction_declared
	_announced_skill = &""
	_announcing_unit = null
	if unit.is_alive() and _silence_blocks(unit, skill):
		_silence_cancel(unit, skill)  # o custo já foi pago e se perde
		_refresh_all()
		return
	if _counter_resolved or not unit.is_alive():
		return
	if is_interleaved:
		await _skill_interleaved(unit, skill, false, _last_acts_spent, paid, declared)
		return
	if d.kind == "strike":
		var target: BattleUnit = targets[0]
		_second_target = _enemy_second_target(target) if bool(d.get("dual", false)) else null
		if target.is_alive():
			await _skill_strike(unit, target, skill, false, bool(paid.get(target, false)) and not target.is_soul,
				target.is_player and (not bool(declared.get(target, false)) or target.is_soul))
		_second_target = null
		return
	var roll := _ai_roll(unit, targets[0])
	if skill == &"dark_breath":
		var enemy_timings := {}
		for target in targets:
			enemy_timings[target] = roll if (bool(declared.get(target, false)) and not target.is_soul) or not target.is_player else BattleMath.RhythmResult.POINT
		await _dark_breath_flow(unit, targets, enemy_timings, paid, false)
		return
	if skill == &"thunder_call":
		var enemy_timings := {}
		for target in targets:
			enemy_timings[target] = roll if (bool(declared.get(target, false)) and not target.is_soul) or not target.is_player else BattleMath.RhythmResult.POINT
		await _thunder_call_flow(unit, targets, enemy_timings, paid, false)
		return
	if skill == &"ember_ignoma":
		var enemy_timings := {}
		for target in targets:
			enemy_timings[target] = roll if (bool(declared.get(target, false)) and not target.is_soul) or not target.is_player else BattleMath.RhythmResult.POINT
		await _ember_ignoma_flow(unit, targets, enemy_timings, paid, false)
		return
	if skill == PrayerBook.CHEREV and prayer != null:
		await prayer.fx.play_cherev(false)
		if not is_inside_tree(): return
	if bool(d.get("egyptian", false)):
		var e_defenses := {}
		for target in targets:
			if target.is_alive():
				var rolled := await _skill_defense_timing(target, unit, [0.5], bool(paid.get(target, false)))
				e_defenses[target] = rolled[0]
		var egstart := _gfx_start(unit, skill, targets)
		await _gfx_wait(egstart, skill, 0)
		for target in targets:
			if not target.is_alive(): continue
			var timing: int = roll if (bool(declared.get(target, false)) and not target.is_soul) or not target.is_player else BattleMath.RhythmResult.POINT
			_magic_hit(unit, target, skill, false, timing, int(e_defenses.get(target, BattleMath.RhythmResult.MISS)))
		return
	var first := true
	for target in targets:
		if not target.is_alive(): continue
		if not first:
			await get_tree().create_timer(MULTI_HIT_GAP).timeout
			if not is_inside_tree(): return
		first = false
		var timing: int = roll if (bool(declared.get(target, false)) and not target.is_soul) or not target.is_player else BattleMath.RhythmResult.POINT
		var defense: Array[int] = await _skill_defense_timing(target, unit, [0.5], bool(paid.get(target, false)))
		_magic_hit(unit, target, skill, false, timing, defense[0])


## D-125: starts the grotesque choreography of `skill` on `victims` and returns its start time (-1 = none).
## D-237: o ponteiro do golpe que vai tocar o VFX caiu no POINT (Hema marca o MAK so no POINT).
var _gfx_point := false


## D-237 Talqa Kora: a reza foi usada no round anterior (o espeto causa tambem o dano fisico).
func _anpu_repeats(attacker: BattleUnit, skill: StringName) -> bool:
	if float(SkillFx.fx_of(skill).get("repeat_phys", 0)) <= 0.0:
		return false
	return int(attacker.skill_last_round.get(skill, -99)) == state.round_number - 1


func _gfx_start(attacker: BattleUnit, skill: StringName, victims: Array) -> float:
	if egyptian_fx != null and not victims.is_empty() and bool(SkillBook.def(skill).get("egyptian", false)):
		var aim: BattleUnit = victims[0]
		if skill == &"mekhat":
			return egyptian_fx.play_mekhat(aim, aim.mekhat_plan())
		if skill == &"ak":
			return egyptian_fx.play_ak(aim)
		if skill == &"seshen":
			return egyptian_fx.play_seshen(aim)
		if skill == &"shesasa":
			return egyptian_fx.play_shesasa(victims)
		if skill == &"metut_iguep":
			return egyptian_fx.play_metut_iguep(victims)
		if skill == &"kha_heka":
			return egyptian_fx.play_kha_heka(attacker, aim)
		if skill == &"peseh_metut":
			return egyptian_fx.play_peseh_metut(attacker, aim)
		# Rezas do Anpu (criador 2026-12-04: "corrige"): Seti/Sesher, Hema/Aton Hema e Talqa Kora tocam o VFX
		# aprovado em 2026-12-03 (AnpuGlyphFX), nascendo em quem conjura; antes caíam no visual do Seger.
		if bool(SkillFx.fx_of(skill).get("anpu_prayer", false)):
			return egyptian_fx.play_anpu_prayer(skill, attacker, aim, {"point": _gfx_point, "rep": _anpu_repeats(attacker, skill)})
		var lost := &""
		if aim == _announcing_unit and SkillBook.blocked_by_silence(_announced_skill):
			lost = _announced_skill
		return egyptian_fx.play_seger(aim, lost)
	if grotesque_fx == null or victims.is_empty() or not bool(SkillBook.def(skill).get("grotesque", false)):
		return -1.0
	var first: BattleUnit = victims[0]
	match skill:
		&"mazz_bite": return grotesque_fx.play_mazz_bite(attacker, first)
		&"fang_sting": return grotesque_fx.play_fang_sting(attacker, first)
		&"fang_spine": return grotesque_fx.play_fang_spine(attacker, victims)
		&"vuln_pierce": return grotesque_fx.play_vuln_pierce(attacker, first, first.is_vulnerable(_defender_defending))
		&"umbral_gaze": return grotesque_fx.play_umbral_gaze(attacker, first)
		&"ignoma": return grotesque_fx.play_ignoma(attacker, first)
		&"ignoma_esh": return grotesque_fx.play_ignoma_esh(attacker, victims)
		# D-131 (Lote 2)
		&"stone_crush": return grotesque_fx.play_stone_crush(attacker, first)
		&"energy_blow": return grotesque_fx.play_energy_blow(attacker, first)
		&"drain_claw": return grotesque_fx.play_drain_claw(attacker, first)
		&"vital_claws": return grotesque_fx.play_vital_claws(attacker, first)
		&"weaken": return grotesque_fx.play_weaken(attacker, first)
		&"weakenen": return grotesque_fx.play_weakenen(attacker, victims)
		&"mark_of_sun": return grotesque_fx.play_mark_of_sun(attacker, first)
		# D-139 (Lote 3)
		&"twin_fang": return grotesque_fx.play_twin_fang(attacker, first, true)
		&"blade_dance": return grotesque_fx.play_blade_dance(attacker, victims)
		&"rock_body": return grotesque_fx.play_rock_body(attacker)
		&"stone_body": return grotesque_fx.play_stone_body(attacker)
		# D-220 (Lote 5)
		&"soul_leech": return grotesque_fx.play_soul_leech(attacker, first)
		# D-222 (Lote 6A)
		&"howl": return grotesque_fx.play_howl(first)
		&"primal_roar": return grotesque_fx.play_primal_roar(attacker, victims)
		&"mend": return grotesque_fx.play_mend(first)
		# D-222 (Lote 6B)
		&"umbral_syphon": return grotesque_fx.play_umbral_syphon(attacker, first)
		&"venom_bite": return grotesque_fx.play_venom_bite(attacker, first)
	return -1.0


## Waits for the impact moment of hit `index` of the choreography started at `start`, then the hit lands.
func _gfx_wait(start: float, skill: StringName, index: int) -> void:
	if start < 0.0:
		return
	if bool(SkillBook.def(skill).get("egyptian", false)):
		# D-222 Peseh Metut: o índice 1 espera a chegada dos orbes ao conjurador (+HP / +2 VENOM).
		var e_age: float = egyptian_fx.PESEH_ABSORB_AT if (skill == &"peseh_metut" and index >= 1) else egyptian_fx.hit_age(skill)
		await egyptian_fx.wait_age(start, e_age)
		return
	var age := 0.0
	match skill:
		&"mazz_bite": age = grotesque_fx.HIT_MAZZ
		&"fang_sting": age = grotesque_fx.HIT_STING
		&"fang_spine": age = grotesque_fx.HIT_SPINE[mini(index, 1)]
		&"vuln_pierce": age = grotesque_fx.HIT_VULN
		&"umbral_gaze": age = grotesque_fx.HIT_UMBRAL
		&"ignoma": age = grotesque_fx.HIT_IGNOMA
		&"ignoma_esh": age = grotesque_fx.HIT_ESH[mini(index, 1)]
		&"stone_crush": age = grotesque_fx.HIT_STONE
		&"energy_blow": age = grotesque_fx.HIT_ENERGY
		&"drain_claw": age = grotesque_fx.HIT_DRAIN
		&"vital_claws": age = grotesque_fx.HIT_VITAL
		&"weaken": age = grotesque_fx.HIT_WEAKEN
		&"weakenen": age = grotesque_fx.HIT_WEAKENEN[mini(index, 1)]
		&"mark_of_sun": age = grotesque_fx.HIT_SUN
		&"twin_fang": age = grotesque_fx.HIT_TWIN_FANG[mini(index, 1)]
		&"blade_dance": age = grotesque_fx.blade_dance_hit_age(index)
		&"rock_body": age = grotesque_fx.HIT_ROCK_BODY
		&"stone_body": age = grotesque_fx.HIT_STONE_BODY
		&"soul_leech": age = grotesque_fx.HIT_SOUL_LEECH
		&"howl": age = grotesque_fx.HIT_HOWL
		&"primal_roar": age = grotesque_fx.HIT_PRIMAL_ROAR
		&"mend": age = grotesque_fx.HIT_MEND
		&"umbral_syphon": age = grotesque_fx.HIT_UMBRAL_SYPHON
		&"venom_bite": age = grotesque_fx.VENOM_ABSORB_AT if index >= 1 else grotesque_fx.HIT_VENOM_BITE
	await grotesque_fx.wait_age(start, age)


## D-125 DARK BREATH: every target defends first (a perfect dodge keeps its eyes open and loses nothing), then the
## breath reaches each target in turn and its effects land at that moment. `timings`: target -> attack timing.
func _dark_breath_flow(caster: BattleUnit, targets: Array, timings: Dictionary, paid: Dictionary, reacting: bool,
		no_rail: BattleUnit = null) -> void:
	var live: Array = []
	var defs := {}
	for t in targets:
		if not t.is_alive(): continue
		live.append(t)
		if t == no_rail:
			defs[t] = BattleMath.RhythmResult.MISS
		else:
			var rolled: Array[int] = await _skill_defense_timing(t, caster, [0.5], bool(paid.get(t, false)))
			defs[t] = rolled[0]
	if live.is_empty(): return
	var dodged: Array = []
	for t in live:
		if not BattleMath.has_contact(int(timings.get(t, BattleMath.RhythmResult.POINT)), int(defs[t])):
			dodged.append(t.id)
	var start: float = grotesque_fx.play_dark_breath(caster, live, dodged) if grotesque_fx != null else -1.0
	for t in live:
		if start >= 0.0:
			await grotesque_fx.wait_age(start, grotesque_fx.breath_hit_age(caster, t))
		_magic_hit(caster, t, &"dark_breath", reacting, int(timings.get(t, BattleMath.RhythmResult.POINT)), int(defs[t]))


## D-220 THUNDER CALL: all living targets defend first, then 1–2 STORM bolts strike in staggered cadence.
func _thunder_call_flow(caster: BattleUnit, targets: Array, timings: Dictionary, paid: Dictionary, reacting: bool,
		no_rail: BattleUnit = null) -> void:
	var live: Array = []
	var defs := {}
	for t in targets:
		if not t.is_alive(): continue
		live.append(t)
		if t == no_rail:
			defs[t] = BattleMath.RhythmResult.MISS
		else:
			var rolled: Array[int] = await _skill_defense_timing(t, caster, [0.5], bool(paid.get(t, false)))
			defs[t] = rolled[0]
	if live.is_empty(): return
	var second_bolts := {}
	var bolt_counts := {}
	for t in live:
		var two := _fx_roll(50)
		second_bolts[t] = two
		bolt_counts[(t as BattleUnit).id] = 2 if two else 1
	var start: float = grotesque_fx.play_thunder_call(caster, live, bolt_counts) if grotesque_fx != null else -1.0
	for i in live.size():
		var t: BattleUnit = live[i]
		if start >= 0.0:
			await grotesque_fx.wait_age(start, grotesque_fx.thunder_hit_age(i, 0))
		if not t.is_alive(): continue
		var atk_t := int(timings.get(t, BattleMath.RhythmResult.POINT))
		var def_t := int(defs[t])
		var applied := _skill_hit_fx(caster, t, &"thunder_call", 0, reacting, atk_t, def_t, true)
		if applied >= 0 and bool(second_bolts.get(t, false)) and t.is_alive():
			if start >= 0.0:
				await grotesque_fx.wait_age(start, grotesque_fx.thunder_hit_age(i, 1))
			if t.is_alive():
				_skill_hit_fx(caster, t, &"thunder_call", 1, reacting, atk_t, def_t, true)
				_append_log("%s is struck twice." % t.display_name)


## D-220 EMBER IGNOMA [ZAHAV]: Ignoma fireballs (ZERO Hebrew, #ffd84a outline) hit all foes + DETONATE on burning foes.
func _ember_ignoma_flow(caster: BattleUnit, targets: Array, timings: Dictionary, paid: Dictionary, reacting: bool,
		no_rail: BattleUnit = null) -> void:
	var live: Array = []
	var defs := {}
	for t in targets:
		if not t.is_alive(): continue
		live.append(t)
		if t == no_rail:
			defs[t] = BattleMath.RhythmResult.MISS
		else:
			var rolled: Array[int] = await _skill_defense_timing(t, caster, [0.5], bool(paid.get(t, false)))
			defs[t] = rolled[0]
	if live.is_empty(): return
	var detonated_ids: Array = []
	for t in live:
		var bu := t as BattleUnit
		if not bu.burns.is_empty() and BattleMath.has_contact(int(timings.get(t, BattleMath.RhythmResult.POINT)), int(defs[t])):
			detonated_ids.append(bu.id)
	var start: float = grotesque_fx.play_ember_ignoma(caster, live, detonated_ids) if grotesque_fx != null else -1.0
	for i in live.size():
		var t: BattleUnit = live[i]
		if start >= 0.0:
			await grotesque_fx.wait_age(start, grotesque_fx.ember_ignoma_hit_age(i))
		if t.is_alive():
			_magic_hit(caster, t, &"ember_ignoma", reacting, int(timings.get(t, BattleMath.RhythmResult.POINT)), int(defs[t]))


## D-202 SEGER: `unit` está silenciado e `skill` é uma das proibidas.
func _silence_blocks(unit: BattleUnit, skill: StringName) -> bool:
	return unit != null and unit.is_silenced() and SkillBook.blocked_by_silence(skill)


func _silence_cancel(unit: BattleUnit, skill: StringName) -> void:
	var d := SkillBook.def(skill)
	var prayed := unit.prays and int(d.get("pp", 0)) > 0
	var cost := int(d.get("pp", 0)) if prayed else int(d.get("en", 0))
	var told := "%s is cancelled. %s" % [SkillBook.display_name(skill),
		"%d %s lost." % [cost, "PP" if prayed else "EN"] if cost > 0 else "Its cost is lost."]
	_append_log("%s: %s" % [unit.display_name, told])
	_event(told)


## Tentativa de conjurar sob silêncio: os três chacais latem de novo.
func _silence_fail(unit: BattleUnit) -> void:
	if unit == null:
		return
	if egyptian_fx != null:
		egyptian_fx.play_fail(unit)
	_event("%s is silenced and cannot cast." % short_name(unit))
	_flash_feedback("SILENCED")


## D-202 MEKHAT.
func _apply_mekhat(caster: BattleUnit, target: BattleUnit) -> void:
	var plan := target.mekhat_plan()
	var lines: Array[String] = []
	if not target.apply_mekhat(plan):
		lines.assign(["%s casts MEKHAT." % short_name(caster), "Both sides are already level."])
	else:
		var names: Array[String] = []
		for stat: StringName in plan.weak:
			names.append("DEF" if stat == &"defense" else String(stat).to_upper())
		lines.assign(["%s casts MEKHAT on %s." % [short_name(caster), short_name(target)],
			"%s rise to %d." % [" and ".join(names), int(plan.top)]])
	for line in lines:
		_append_log(line)
		_event(line)


## D-124: the second target of a dual skill (FANG SPINE / IGNOMA ESH); null = the same target.
var _second_target: BattleUnit = null


## Overridable by tests: the enemy AI's second target (a random living hero, possibly the first).
func _enemy_second_target(first: BattleUnit) -> BattleUnit:
	var heroes: Array[BattleUnit] = []
	for hero in _party_targets():
		if hero.is_alive(): heroes.append(hero)
	if heroes.is_empty(): return first
	# D-131 2T: a second DISTINCT target whenever another one is alive.
	if String(SkillBook.def(_current_skill).get("targets", "")) == "2T":
		heroes.erase(first)
		if heroes.is_empty(): return first
	return heroes[rng.randi_range(0, heroes.size() - 1)]


## Lunge: one rail with two marks for the attacker and for the defender, then 2 hits.
## D-124: a "dual" skill sends hit 2 at `_second_target` (own defense rail), a "magic" strike uses MAK/MEF.
func _skill_strike(attacker: BattleUnit, defender: BattleUnit, skill: StringName, reacting: bool,
		defense_paid: bool = false, auto_hit: bool = false) -> void:
	var d := SkillBook.def(skill)
	var magic := bool(d.get("magic", false))
	var marks: Array[float] = []
	marks.assign(d.marks)
	action_attacker = attacker
	action_defender = defender
	# D-204 AK: acerta direto — sem barra, sem defesa e sem contra-ataque.
	if bool(SkillFx.fx_of(skill).get("direct", false)):
		# D-204 AK / WEAKENEN: a 2nd target (`dual`) is hit directly too, at the 2nd impact moment.
		var dsecond: BattleUnit = _second_target if bool(d.get("dual", false)) and _second_target != defender and _second_target != null and _second_target.is_alive() else null
		await _flush_pending_stone()
		var astart := _gfx_start(attacker, skill, [defender, dsecond if dsecond != null else defender])
		await _gfx_wait(astart, skill, 0)
		var dprev := -1
		if defender.is_alive():
			dprev = _skill_hit_fx(attacker, defender, skill, 0, reacting, BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.MISS, magic, -1)
		if dsecond != null:
			await _gfx_wait(astart, skill, 1)
			if dsecond.is_alive():
				_skill_hit_fx(attacker, dsecond, skill, 1, reacting, BattleMath.RhythmResult.POINT, BattleMath.RhythmResult.MISS, magic, dprev)
		# D-222 VENOM BITE / Peseh Metut: heal and self VENOM when the ripped venom reaches the user.
		if not _venom_pending.is_empty():
			await _gfx_wait(astart, skill, 1)
			_finish_venom_drain()
		return
	# Creator 2026-11-23 / D-142: an attacked enemy may counter-attack a hero's strike (unless drowsy or Shesasa-bound).
	if attacker.is_player and not reacting and not bool(d.get("no_counter", false)) \
			and not defender.is_player and defender.is_alive() \
			and not defender.is_drowsy() and not defender.is_shesasa_bound() \
			and defender.acts_available > 0 and _enemy_counter_roll(defender):
		await _enemy_counter(attacker, defender, skill)
		return
	var two_t := String(d.get("targets", "")) == "2T"
	if two_t and (_second_target == null or _second_target == defender or not _second_target.is_alive()):
		marks.assign([marks[0]])  # D-131 2T with a single living target: it lands once
	var attack := await _skill_attack_timing(attacker, defender, marks, auto_hit)
	var second: BattleUnit = _second_target if bool(d.get("dual", false)) and marks.size() > 1 else null
	var defense: Array[int] = []
	if second != null and second != defender and second.is_alive():
		var d0 := await _skill_defense_timing(defender, attacker, [0.5], defense_paid)
		var d1 := await _skill_defense_timing(second, attacker, [0.5], false)
		defense = [d0[0], d1[0]]
	else:
		second = null
		defense = await _skill_defense_timing(defender, attacker, marks, defense_paid)
	_defender_defending = defense_paid
	_gfx_point = not attack.is_empty() and attack[0] == BattleMath.RhythmResult.POINT
	await _flush_pending_stone()
	var gstart := _gfx_start(attacker, skill, [defender, second if second != null else defender])
	var prev := -1
	for i in marks.size():
		var victim: BattleUnit = second if (second != null and i == 1) else defender
		if not victim.is_alive():
			if i > 0 or second == null: break
			continue
		await _gfx_wait(gstart, skill, i)
		cross_hit = true
		next_hit = i > 0
		prev = _skill_hit_fx(attacker, victim, skill, i, reacting, attack[i], defense[i], magic, prev)
		cross_hit = false
		next_hit = false
	_defender_defending = false


## D-139 BLADE DANCE (`targets: "interleaved"`): spends all remaining acts for `acts_spent + extra_hit` hits
## alternating across living opponents (`15 PHYS` fixed per hit). Cannot be countered (`no_counter: true`);
## targets may still DEFEND normally.
func _skill_interleaved(attacker: BattleUnit, skill: StringName, reacting: bool, acts_spent: int,
		paid: Dictionary = {}, declared: Dictionary = {}) -> void:
	var d := SkillBook.def(skill)
	var hit_count := maxi(1, acts_spent) + int(d.get("extra_hit", 1))
	var pool: Array = _skill_victims(attacker)
	var live: Array[BattleUnit] = []
	for u in pool:
		if (u as BattleUnit).is_alive():
			live.append(u)
	if live.is_empty():
		return
	var planned_victims: Array[BattleUnit] = []
	for i in hit_count:
		planned_victims.append(live[i % live.size()])
	var marks: Array[float] = []
	for i in hit_count:
		marks.append(0.5)
	action_attacker = attacker
	action_defender = planned_victims[0]
	var auto_hit := not attacker.is_player and declared.values().all(func(v: Variant) -> bool: return not bool(v))
	var attack := await _skill_attack_timing(attacker, planned_victims[0], marks, auto_hit)
	var defenses: Array[int] = []
	for i in hit_count:
		var victim: BattleUnit = planned_victims[i]
		if not victim.is_alive():
			defenses.append(BattleMath.RhythmResult.MISS)
			continue
		var def_paid := bool(paid.get(victim, false))
		var rolled: Array[int] = await _skill_defense_timing(victim, attacker, [0.5], def_paid)
		defenses.append(rolled[0])
	var gstart := _gfx_start(attacker, skill, planned_victims)
	var prev := -1
	for i in hit_count:
		var victim: BattleUnit = planned_victims[i]
		if not victim.is_alive():
			var fallback: BattleUnit = null
			for u in pool:
				if (u as BattleUnit).is_alive():
					fallback = u
					break
			if fallback == null:
				break
			victim = fallback
		await _gfx_wait(gstart, skill, i)
		_defender_defending = bool(paid.get(victim, false))
		cross_hit = true
		next_hit = i > 0
		prev = _skill_hit_fx(attacker, victim, skill, i, reacting, attack[i], defenses[i], false, prev)
		cross_hit = false
		next_hit = false
	_defender_defending = false


## Heat wave by a hero: one attack rail, then each enemy defends on its own; each enemy
## hit may counter-attack first (33% each, the first that passes).
func _hero_magic(attacker: BattleUnit, skill: StringName, reacting: bool) -> void:
	var targets: Array[BattleUnit] = []
	if SkillBook.is_stone_cast() and _stone_single_target != null and _stone_single_target.is_alive():
		# Decisão do criador (2026-12-05): a pedra atinge só o alvo escolhido.
		targets.append(_stone_single_target)
	else:
		for foe in hud.opponents:
			if foe.is_alive(): targets.append(foe)
	if targets.is_empty(): return
	if not reacting and not bool(SkillBook.def(skill).get("undodgeable", false)):
		for foe in targets:
			if foe.acts_available > 0 and not foe.is_drowsy() and not foe.is_shesasa_bound() and _enemy_counter_roll(foe):
				await _enemy_counter(attacker, foe, skill)
				return
	action_attacker = attacker
	action_defender = targets[0]
	var attack := await _skill_attack_timing(attacker, targets[0], [0.5], false)
	await _flush_pending_stone()
	if skill == &"dark_breath":
		var all_timings := {}
		for foe in targets: all_timings[foe] = attack[0]
		await _dark_breath_flow(attacker, targets, all_timings, {}, reacting)
		return
	if skill == &"thunder_call":
		var all_timings := {}
		for foe in targets: all_timings[foe] = attack[0]
		await _thunder_call_flow(attacker, targets, all_timings, {}, reacting)
		return
	if skill == &"ember_ignoma":
		var all_timings := {}
		for foe in targets: all_timings[foe] = attack[0]
		await _ember_ignoma_flow(attacker, targets, all_timings, {}, reacting)
		return
	if skill == PrayerBook.CHEREV and prayer != null:
		await prayer.fx.play_cherev(true)
		if not is_inside_tree(): return
	if bool(SkillBook.def(skill).get("egyptian", false)):
		var h_defenses := {}
		for foe in targets:
			if foe.is_alive():
				var rolled := await _skill_defense_timing(foe, attacker, [0.5], false)
				h_defenses[foe] = rolled[0]
		var egstart := _gfx_start(attacker, skill, targets)
		await _gfx_wait(egstart, skill, 0)
		for foe in targets:
			if foe.is_alive():
				_magic_hit(attacker, foe, skill, reacting, attack[0], int(h_defenses.get(foe, BattleMath.RhythmResult.MISS)))
		return
	var first := true
	for foe in targets:
		if not foe.is_alive(): continue
		if not first:
			await get_tree().create_timer(MULTI_HIT_GAP).timeout
			if not is_inside_tree(): return
		first = false
		var defense := await _skill_defense_timing(foe, attacker, [0.5], false)
		_magic_hit(attacker, foe, skill, reacting, attack[0], defense[0])


## The hero's skill after winning (or tying) an enemy counter-attack exchange: it lands
## with the exchange timing; the counter-attacker does not defend.
func _hero_skill_lands(hero: BattleUnit, counterer: BattleUnit, skill: StringName, timing: int) -> void:
	var d := SkillBook.def(skill)
	if d.kind == "strike":
		var prev := -1
		var gstart := _gfx_start(hero, skill, [counterer, counterer])
		for i in (1 if String(d.get("targets", "")) == "2T" else d.marks.size()):
			if not counterer.is_alive(): break
			await _gfx_wait(gstart, skill, i)
			cross_hit = true
			next_hit = i > 0
			prev = _skill_hit_fx(hero, counterer, skill, i, false, timing, BattleMath.RhythmResult.MISS, bool(d.get("magic", false)), prev)
			cross_hit = false
			next_hit = false
		return
	if skill == &"dark_breath":
		var landed := {}
		for foe in hud.opponents: landed[foe] = timing
		await _dark_breath_flow(hero, hud.opponents.duplicate(), landed, {}, false, counterer)
		return
	if skill == &"thunder_call":
		var landed := {}
		for foe in hud.opponents: landed[foe] = timing
		await _thunder_call_flow(hero, hud.opponents.duplicate(), landed, {}, false, counterer)
		return
	if skill == &"ember_ignoma":
		var landed := {}
		for foe in hud.opponents: landed[foe] = timing
		await _ember_ignoma_flow(hero, hud.opponents.duplicate(), landed, {}, false, counterer)
		return
	var first := true
	for foe in hud.opponents.duplicate():
		if not foe.is_alive(): continue
		if not first:
			await get_tree().create_timer(MULTI_HIT_GAP).timeout
			if not is_inside_tree(): return
		first = false
		var defense: int = BattleMath.RhythmResult.MISS
		if foe != counterer:
			var rolled: Array[int] = await _skill_defense_timing(foe, hero, [0.5], false)
			defense = rolled[0]
		_magic_hit(hero, foe, skill, false, timing, defense)


## The enemy's announced skill after winning (or tying) the hero's counter-attack:
## Lunge whole on `target`, Heat wave on every hero, no defense rail.
func _enemy_skill_lands(enemy: BattleUnit, target: BattleUnit, skill: StringName, timing: int) -> void:
	var d := SkillBook.def(skill)
	if d.kind == "strike":
		var prev := -1
		var gstart := _gfx_start(enemy, skill, [target, target])
		for i in (1 if String(d.get("targets", "")) == "2T" else d.marks.size()):
			if not target.is_alive(): break
			await _gfx_wait(gstart, skill, i)
			cross_hit = true
			next_hit = i > 0
			prev = _skill_hit_fx(enemy, target, skill, i, false, timing, BattleMath.RhythmResult.MISS, bool(d.get("magic", false)), prev)
			cross_hit = false
			next_hit = false
		return
	if skill == &"dark_breath":
		var landed_on := {}
		for hero in _party_targets(): landed_on[hero] = timing
		await _dark_breath_flow(enemy, _party_targets(), landed_on, {}, false, target)
		return
	if skill == &"thunder_call":
		var landed_on := {}
		for hero in _party_targets(): landed_on[hero] = timing
		await _thunder_call_flow(enemy, _party_targets(), landed_on, {}, false, target)
		return
	if skill == &"ember_ignoma":
		var landed_on := {}
		for hero in _party_targets(): landed_on[hero] = timing
		await _ember_ignoma_flow(enemy, _party_targets(), landed_on, {}, false, target)
		return
	var first := true
	for hero in _party_targets():
		if not hero.is_alive(): continue
		if not first:
			await get_tree().create_timer(MULTI_HIT_GAP).timeout
			if not is_inside_tree(): return
		first = false
		_magic_hit(enemy, hero, skill, false, timing, BattleMath.RhythmResult.MISS)


## Lunge's second hit waits until the first impact and its number are gone, so the two
## numbers never overlap on the same target (presentation only).
func _next_hit_on_same_target() -> void:
	var left := 3.0
	while is_inside_tree() and fx.is_busy() and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	if not is_inside_tree(): return
	await get_tree().create_timer(0.1).timeout


func _skill_hit(attacker: BattleUnit, defender: BattleUnit, power: int, is_reaction: bool,
		attack: int, defense: int, magic: bool) -> int:
	if not defender.is_alive():
		return -1
	action_attacker = attacker
	action_defender = defender
	attack_result = attack
	defense_result = defense
	var dealt_before := defender.damage_total
	var applied := _apply_strike(attacker, defender, power, is_reaction, attack, defense, magic)
	var dealt := defender.damage_total - dealt_before
	_present_strike(attacker, defender, dealt, magic)
	_sun_mark_trigger(attacker, defender, dealt)
	return applied


## D-131 MARK OF SUN: every landed hit that deals damage to a marked unit adds `20 - MEF` MAGI damage (floor 5),
## including each hit of a multi-hit skill. The mark is consumed on its 3rd charge.
func _sun_mark_trigger(attacker: BattleUnit, defender: BattleUnit, damage_done: int) -> void:
	if damage_done <= 0 or defender.sun_mark_hits <= 0 or not defender.is_alive():
		return
	var extra := defender.take_damage(SkillFx.sun_mark_damage(defender), true)
	defender.sun_mark_hits -= 1
	_append_log("%s: Mark of Sun burns %d (%d hit(s) left)." % [defender.display_name, extra, defender.sun_mark_hits])
	if grotesque_fx != null:
		grotesque_fx.play_mark_of_sun_trigger(defender)
	var line := "%s  SUN %d" % [short_name(defender), extra]
	if defender.sun_mark_hits <= 0:
		defender.remove_status(&"mark_of_sun")
	if not defender.is_alive():
		line += result_suffix(defender, attacker, true, 0)
		if _hold_down: _pending_down.append(defender)
	_event(line)


func _magic_hit(attacker: BattleUnit, defender: BattleUnit, skill: StringName, is_reaction: bool,
		attack: int, defense: int) -> void:
	var d := SkillBook.def(skill)
	var applied := _skill_hit_fx(attacker, defender, skill, 0, is_reaction, attack, defense, true)
	if applied >= 0:
		if PrayerBook.is_prayer(skill):
			if prayer != null and not prayer.fx.cherev_busy():
				prayer.fx.play_cherev(not defender.is_player)
		elif not bool(d.get("grotesque", false)) and not bool(d.get("egyptian", false)):
			letter_fx.heat_hit(attacker, defender)
		# D-106 STORM: a second bolt on the same foe, 50% of the time, with the same timing.
		if bool(SkillFx.fx_of(skill).get("storm", false)) and defender.is_alive() and _fx_roll(50):
			_skill_hit_fx(attacker, defender, skill, 1, is_reaction, attack, defense, true)
			_append_log("%s is struck twice." % defender.display_name)
	if applied >= 0 and defender.is_alive() and defender.haganah.is_empty() and _burn_roll(int(d.get("burn_chance", 0))):
		if not _try_block_debilitating(defender, &"burn"):
			defender.burns.append(int(SkillFx.fx_of(skill).get("burn_rounds", SkillBook.BURN_ROUNDS)))
			_append_log("%s is burning (%d burn(s))." % [defender.display_name, defender.burns.size()])
			_event("%s  BURN" % short_name(defender))


## Attack timing per mark: the hero presses on the rail; an enemy rolls each mark (or
## lands every mark when no reaction was declared, D-022).
## Creator 2026-11-23: a multi-hit skill (Lunge: 2) uses one normal bar PER HIT, one after
## the other (never one bar with several marks); one press per bar, attack or defense.
func _skill_bars(count: int, point_half: float) -> Array[int]:
	var results: Array[int] = []
	_rhythm_marks = [0.5]
	for i in count:
		# A chained bar stays on screen between the hits of the same skill.
		results.append(await _manual_rhythm(BattleMath.RHYTHM_FIXED_SECONDS, point_half, count > 1))
	if count > 1:
		rhythm.stop_chain()
	return results


func _skill_attack_timing(attacker: BattleUnit, defender: BattleUnit, marks: Array[float], auto_hit: bool) -> Array[int]:
	var results: Array[int] = []
	action_attacker = attacker
	action_defender = defender
	if attacker.is_player:
		timing_role = "ATTACK"
		phase_text = "ATTACK"
		var point_half := BattleMath.unit_point_half(attacker, defender)
		results = await _skill_bars(marks.size(), point_half)
	else:
		for _m in marks:
			results.append(BattleMath.RhythmResult.POINT if auto_hit else _ai_roll(attacker, defender))
	while results.size() < marks.size():
		results.append(BattleMath.RhythmResult.MISS)
	attack_result = results[0]
	return results


## Defense per mark: a hero who paid DEFEND presses on its rail (same marks); an enemy
## rolls each mark and spends one act for the whole rail (D-109: always, defended or not).
func _skill_defense_timing(defender: BattleUnit, attacker: BattleUnit, marks: Array[float], paid: bool) -> Array[int]:
	var results: Array[int] = []
	# D-106 UNBLOCKABLE (VOID GAZE): there is no defense rail and nobody rolls a defense.
	if bool(SkillFx.fx_of(_current_skill).get("unblockable", false)) or defender.is_soul:
		for _m in marks:
			results.append(BattleMath.RhythmResult.MISS)
		defense_result = BattleMath.RhythmResult.MISS
		return results
	if defender.is_player:
		if paid:
			action_attacker = attacker
			action_defender = defender
			timing_role = "DEFEND"
			phase_text = "DEFENDING"
			var point_half := BattleMath.unit_point_half(defender, attacker)
			results = await _skill_bars(marks.size(), point_half)
			for r in results:
				if r == BattleMath.RhythmResult.POINT:
					defender.add_sp(BattleMath.SP_GAIN_PER_EVENT)
	elif defender.acts_available > 0:
		var point_half := BattleMath.unit_point_half(defender, attacker)
		var rolls := BattleMath.extra_block_rolls(defender.current_sp - attacker.current_sp) + 1
		for _m in marks:
			var result: int = BattleMath.RhythmResult.MISS
			for _i in rolls:
				result = _zone_roll(point_half)
				if result != BattleMath.RhythmResult.MISS: break
			results.append(result)
		# D-109: defender custa 1 ACT sempre, dê certo ou não.
		defender.spend_act()
	while results.size() < marks.size():
		results.append(BattleMath.RhythmResult.MISS)
	defense_result = results[0]
	return results


# ------------------------------------------------- D-048 prayer (rules in prayer_flow.gd)

## Overridable by tests: does this enemy attack Yoch's PRAY (33%)?
func _enemy_pray_reaction_roll(_enemy: BattleUnit) -> bool:
	return rng.randf() < PrayerBook.ENEMY_PRAY_REACTION_CHANCE


## Overridable by tests: does the enemy struck by Ra'am counter-attack it (33%)?
func _enemy_raam_counter_roll(_enemy: BattleUnit) -> bool:
	return rng.randf() < PrayerBook.ENEMY_RAAM_COUNTER_CHANCE
