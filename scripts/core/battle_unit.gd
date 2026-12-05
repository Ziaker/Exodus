class_name BattleUnit
extends RefCounted

var id: StringName
var display_name: String
var stats: UnitStats
var current_hp: int
var current_en: int
var current_sp: int
var acts_available: int = 0
## D-182: atos no início do turno; serve para saber se é o primeiro comando do bloco.
var turn_open_acts: int = 0
## D-182: um comando já foi executado; atos devolvidos não reabrem FLEE/PARTY.
var turn_acted: bool = false
var stored_acts: int = 0
var is_player: bool = false
var is_fallen: bool = false
## D-205: no Survival o principal pode ser o Anpu (is_fallen = "é o principal") e o Fallen pode
## ser um aliado; por isso o ABSORB e a perda de SP ao usar item têm marcas próprias.
var can_absorb: bool = false
var pays_item_sp: bool = false
var absorbed: bool = false
## D-182: foi alvo de uma tentativa de absorção (mesmo sem sucesso) — nunca pode pedir para entrar.
var absorb_attempted: bool = false
## D-129: true when an orphan Floater Eye fled the battle (yields no Macca).
var fled: bool = false
var sprite_path: String = ""
## Enemy kind for the absorption counter (SkillBook.KIND_SKILLS); empty for heroes.
var kind: StringName = &""
## Skills this unit can use (Fallen: learned by absorption; enemies: their sheet).
var skills: Array[StringName] = []
## ATK stages (SkillBook.ATK_STAGE_BONUS each): {"round": cast round, "owner": turn owner id}.
var atk_stages: Array[Dictionary] = []
## Burns: remaining rounds of each one (they stack).
var burns: Array[int] = []
## D-048: humans pray instead of using EN (Yoch). Every current PP is worth +2 SP.
var prays: bool = false
var current_pp: int = 0
## D-048: race (Ra'am has no effect on PrayerBook.ANGEL). Effects beyond that: PENDING.
var race: StringName = &""
## D-048 Haganah: {"round": cast round, "step": cast step} while the shield is up, else {}.
var haganah: Dictionary = {}
## D-106 (Survival skills, see SkillFx): id -> {"rounds": int, "mod": {"stat","delta"}}.
var statuses: Dictionary = {}
## D-124 BLEED: remaining rounds of each stack (up to SkillFx.BLEED_MAX_STACKS); each stack cuts
## the healing received by 20%.
var bleeds: Array[int] = []
## D-124 VULN PIERCE: set when the unit's last action this round was non-offensive (PASS, REST, ITEM, buff,
## heal, a non-hostile prayer) or when it is defending; cleared by an offensive action and every round.
var passive_stance: bool = false
## D-124 temporização de ação: global actions left before a trapped unit is freed (0 = free).
var trapped_actions: int = 0
## REGEN: HP restored at the start of each of the next `regen_rounds` rounds.
var regen_amount: int = 0
var regen_rounds: int = 0
## D-107 NECHAMAH: remaining rounds of each mend (they stack, SkillFx.MEND_HEAL HP each per round).
var mends: Array[int] = []
## D-112 MAGEN: remaining rounds of each physical DEF stage (+25% physical DEF each).
var def_stages: Array[int] = []
## D-129 Floater Eye buffs (1 full round each, {"round": cast round, "owner": turn owner id}).
var mak_stages: Array[Dictionary] = []
## D-237: ultimo round em que cada reza/skill foi usada (Talqa Kora: repetir no round seguinte).
var skill_last_round: Dictionary = {}
var def_round_stages: Array[Dictionary] = []
var mef_stages: Array[Dictionary] = []
var agi_buffs: Array[Dictionary] = []
var sp_buffs: Array[Dictionary] = []
## D-129 KEEN GAZE: the unit's next offensive attack gains HIGH SPEED (consumed on attack).
var next_attack_high_speed: bool = false
## D-112 GEVURAH: damage bonus fraction on the next attack (0.15 + 0.05 per extra PP); consumed on attack.
var gevurah_bonus: float = 0.0
## D-112 MISHPAT: damage dealt by this unit in its last offensive action.
var last_damage_dealt: int = 0
## D-118 NITZOTZ: damage of each burn per round while superheated (0 = the default SkillBook.BURN_DAMAGE).
var burn_power: int = 0
## D-118 ANGEL HUG: acts this unit still has to lose (paralysis); taken from every grant of acts.
var paralyzed_acts: int = 0
## D-131 ENERGY BLOW: temporary change of the max EN until the end of the battle (never touches stats.max_en,
## sp_base() or the save). The thief gains what the victim loses.
var battle_max_en_delta: int = 0
## Parte da EN de batalha que é só reserva de conjuração: não entra no cálculo do ES (criador 2026-12-03).
var es_excluded_en: int = 0
## D-131 WEAKEN / WEAKENEN: accumulated MEF / MAK reduction until the end of the battle (no cap; effective floor 1;
## never touches stats or sp_base()).
var weaken_mef_penalty: int = 0
var weaken_mak_penalty: int = 0
## D-131 MARK OF SUN: hits left before the mark is consumed (0 = no mark) and rounds left (2 ticks, like BLIND).
var sun_mark_hits: int = 0
var sun_mark_rounds: int = 0
## D-131: bosses, Guardians and Angels (the Drain Claw / Vital Claws cap applies against them).
var boss_class: bool = false
## D-139 STURDY: Stone Body (ZAHAV) grants +15 DEF while STURDY lasts; never mutates stats.defense or sp_base().
var sturdy_def_bonus: int = 0
var sturdy_zahav: bool = false
## D-139: per-skill cooldown remaining in rounds (skill_id -> rounds left; decremented each round tick).
var skill_cooldowns: Dictionary = {}
## D-141 VENO: acúmulos permanentes; cada ação de qualquer lutador causa `venom_stacks` direto no HP.
var venom_stacks: int = 0
## D-241 Scorpion Seal: o primeiro compasso global depois de aplicar o VENO não o faz sangrar
## (o item não causa dano inicial). Depois disso o VENO funciona normalmente.
var venom_grace: bool = false
## D-147 Tzaraat (doença angelical permanente; hoje só a Yoch infectada, desligado até a D-226): imune a novos
## acúmulos de VENO e aplica +1 VENO a quem atinge (ver `BattlePlayable.tzaraat_touch`).
var tzaraat: bool = false
## Última conjuração que já aplicou o +1 de Tzaraat a esta unidade (um +1 por conjuração, nunca dois).
var tz_cast_seen: int = -1


## Único ponto por onde VENO entra. Quem tem Tzaraat não acumula (D-147). Devolve o quanto entrou.
func add_venom(amount: int) -> int:
	if tzaraat or amount <= 0:
		return 0
	venom_grace = false
	venom_stacks += amount
	return amount
## D-142 Seshen / Shesasa / Metut iguep: penalidade de MAK/MEF até o fim do round e nuvens de veneno empilháveis.
var seshen_magi_penalty: int = 0
var venom_clouds: Array[int] = []
## D-204 AK: o SLOW dele acaba no fim do round (não reordena o seguinte) e tem a marca de água.
var slow_ends_round: bool = false
## D-204 IMIUT: alma invocada por Anpu (figura em campo, sem cartão).
var is_soul: bool = false

func _init(unit_id: StringName, unit_name: String, unit_stats: UnitStats,
		player_side: bool, fallen: bool = false) -> void:
	id = unit_id
	display_name = unit_name
	stats = unit_stats.duplicate_stats()
	current_hp = stats.max_hp
	current_en = stats.max_en
	current_sp = stats.sp_value()
	current_es = stats.max_es()
	is_player = player_side
	is_fallen = fallen
	can_absorb = fallen
	pays_item_sp = fallen

func sp_base() -> int:
	return stats.sp_value() + (PrayerBook.SP_PER_PP * current_pp if prays else 0)


## D-048: enables prayer with `pp` stored PP (0..8); the SP follows the PP.
func start_praying(pp: int) -> void:
	prays = true
	current_pp = 0
	change_pp(pp)


## D-048: adds (or removes) PP within 0..8 and moves the SP by 2 per PP actually
## changed. Returns the PP actually applied.
func change_pp(amount: int) -> int:
	var before := current_pp
	current_pp = clampi(current_pp + amount, 0, PrayerBook.MAX_PP)
	var applied := current_pp - before
	add_sp(PrayerBook.SP_PER_PP * applied)
	return applied

## D-118: damage of one round of burns (NITZOTZ raises each burn from 3 to 10).
func burn_round_damage() -> int:
	var per_burn := burn_power if burn_power > 0 else SkillBook.BURN_DAMAGE
	return per_burn * burns.size()


## D-118 ANGEL HUG: removes up to `paralyzed_acts` of the acts available now; returns how many were lost.
func apply_paralysis() -> int:
	if paralyzed_acts <= 0:
		return 0
	var lost := mini(paralyzed_acts, acts_available)
	acts_available -= lost
	paralyzed_acts -= lost
	if paralyzed_acts <= 0:
		remove_status(&"paralyzed")
	return lost


## D-202 MEKHAT: valor fixo somado ao lado mais fraco no instante do lançamento (chaves = nomes em `stats`).
## Buffs posteriores não são acompanhados; nunca altera `stats` nem o SP base.
var mekhat_add: Dictionary = {}


func mekhat_bonus(stat: StringName) -> int:
	return int(mekhat_add.get(stat, 0))


## "Lado inteiro": o maior valor entre ATK, MAK, DEF e MEF (com os buffs do momento) vai para o lado cujo maior
## valor é o menor. {"weak": [nomes em stats] ou [], "top": int, "add": {stat: int}}. Empate: nada muda.
func mekhat_plan() -> Dictionary:
	var now := {
		&"atk": int(round(effective_atk())) - mekhat_bonus(&"atk"),
		&"mak": int(round(effective_mak())) - mekhat_bonus(&"mak"),
		&"defense": effective_def() - mekhat_bonus(&"defense"),
		&"mef": effective_mef() - mekhat_bonus(&"mef"),
	}
	var offence := maxi(now[&"atk"], now[&"mak"])
	var defence := maxi(now[&"defense"], now[&"mef"])
	var top := maxi(offence, defence)
	var weak: Array[StringName] = []
	if offence != defence:
		weak.assign([&"atk", &"mak"] if offence < defence else [&"defense", &"mef"])
	var add := {}
	for stat in weak:
		add[stat] = top - int(now[stat])
	return {"weak": weak, "top": top, "add": add}


## Dura até o fim do próximo round (2 ticks). Falso quando os dois lados já estão iguais.
func apply_mekhat(plan: Dictionary, rounds: int = 2) -> bool:
	if (plan.get("weak", []) as Array).is_empty():
		return false
	add_status(&"mekhat", rounds, {})
	mekhat_add = (plan.add as Dictionary).duplicate()
	return true


## D-202: MAK / MEF que as preces usam (base, sem estágios, mais o MEKHAT).
func prayer_mak() -> int:
	return stats.mak + mekhat_bonus(&"mak")


func prayer_mef() -> int:
	return stats.mef + mekhat_bonus(&"mef")


## D-202 SEGER / D-142 Seshen & Shesasa.
func is_silenced() -> bool:
	return has_status(&"silence")


func is_drowsy() -> bool:
	return has_status(&"drowsy")


func is_shesasa_bound() -> bool:
	return has_status(&"shesasa_bound")


## ATK with the active stages applied (+25% per stage).
func effective_atk() -> float:
	return float(stats.atk) * (1.0 + SkillBook.ATK_STAGE_BONUS * float(atk_stages.size())) + float(mekhat_bonus(&"atk"))


## MAK with the active stages applied (+25% per stage, D-129 VERDANT MIGHT) and WEAKENEN / SESHEN penalties.
func effective_mak() -> float:
	var base := stats.mak
	if weaken_mak_penalty > 0 or seshen_magi_penalty > 0:
		base = maxi(1, base - weaken_mak_penalty - seshen_magi_penalty)
	return float(base) * (1.0 + SkillBook.ATK_STAGE_BONUS * float(mak_stages.size())) + float(mekhat_bonus(&"mak"))


## Physical DEF with active Magen, Verdant Shell (+25% per stage) and D-139 Stone Body (+15 while STURDY lasts).
func effective_def() -> int:
	var base := stats.defense
	if not (def_stages.is_empty() and def_round_stages.is_empty()):
		base = maxi(1, int(round(float(stats.defense) * (1.0 + SkillBook.ATK_STAGE_BONUS * float(def_stages.size() + def_round_stages.size())))))
	if has_status(&"sturdy") and sturdy_def_bonus > 0:
		base += sturdy_def_bonus
	return base + mekhat_bonus(&"defense")


## Magic DEF (MEF) with active Verdant Shell stages and WEAKEN / SESHEN penalties.
func effective_mef() -> int:
	var base := stats.mef
	if weaken_mef_penalty > 0 or seshen_magi_penalty > 0:
		base = maxi(1, base - weaken_mef_penalty - seshen_magi_penalty)
	if mef_stages.is_empty():
		return base + mekhat_bonus(&"mef")
	return maxi(1, int(round(float(base) * (1.0 + SkillBook.ATK_STAGE_BONUS * float(mef_stages.size()))))) + mekhat_bonus(&"mef")


## D-131: max EN of this battle (stats.max_en + ENERGY BLOW delta); 0 for those who pray (Yoch has no EN).
func effective_max_en() -> int:
	if prays or (stats.max_en <= 0 and battle_max_en_delta <= 0):
		return 0
	return maxi(1, stats.max_en + battle_max_en_delta)


## D-131 ENERGY BLOW: takes half of the target's effective max EN until the end of the battle and gives it to
## `self`. Returns the amount moved (0 = nothing: target or thief without EN, or an empty half).
func steal_max_en_from(target: BattleUnit) -> int:
	if prays or target.prays:
		return 0
	var amount := int(floor(float(target.effective_max_en()) / 2.0))
	if amount <= 0:
		return 0
	target.battle_max_en_delta -= amount
	target.current_en = mini(target.current_en, target.effective_max_en())
	# D-193: o ES é o dobro do EN máximo, então o teto dele cai junto.
	target.current_es = mini(target.current_es, target.max_es())
	battle_max_en_delta += amount
	current_en += amount
	return amount


## D-131: boss, Guardian or Angel.
func is_boss_class() -> bool:
	return boss_class or race == PrayerBook.ANGEL


## D-131 MARK OF SUN: applies (or renews) the mark: 3 charges and 2 round ticks.
func apply_sun_mark(hits: int = 3, rounds: int = 2) -> void:
	add_status(&"mark_of_sun", rounds, {})
	sun_mark_hits = hits
	sun_mark_rounds = rounds


## D-139 ROCK BODY / STONE BODY: grants positive buff STURDY until the end of the round (+DEF when ZAHAV).
func apply_sturdy(def_bonus: int = 0, rounds: int = 1, is_zahav: bool = false) -> void:
	add_status(&"sturdy", maxi(1, rounds), {})
	sturdy_def_bonus = maxi(0, def_bonus)
	sturdy_zahav = is_zahav


## D-139: per-skill cooldown helpers (cooldown_rounds = 2 -> used Round 1, blocked Round 2, ready Round 3).
func set_skill_cooldown(skill: StringName, rounds: int) -> void:
	if rounds > 0:
		skill_cooldowns[skill] = rounds


func skill_cooldown(skill: StringName) -> int:
	return int(skill_cooldowns.get(skill, 0))


func tick_cooldowns() -> void:
	for k in skill_cooldowns.keys():
		var left := int(skill_cooldowns[k]) - 1
		if left <= 0:
			skill_cooldowns.erase(k)
		else:
			skill_cooldowns[k] = left


## AGI with active Keen Gaze buffs applied (D-129: never mutates stats.agi or sp_base()).
func effective_agi() -> int:
	if agi_buffs.is_empty():
		return stats.agi
	var bonus := 0
	for info in agi_buffs:
		bonus += int(info.get("amount", 0))
	return maxi(1, stats.agi + bonus)

## D-106: adds a status (a repeat refreshes it); `mod` changes a stat until it ends.
func add_status(id: StringName, rounds: int, mod: Dictionary = {}) -> void:
	if statuses.has(id):
		remove_status(id)
	if not mod.is_empty():
		stats.set(String(mod.stat), int(stats.get(String(mod.stat))) + int(mod.delta))
	statuses[id] = {"rounds": rounds, "mod": mod}


func has_status(id: StringName) -> bool:
	return statuses.has(id)


## D-131: unified definition of a vulnerable target (performing a non-offensive action /
## defending, or under an effect that forces PASS such as trap, paralysis or sleep).
func is_vulnerable(defending: bool = false) -> bool:
	return passive_stance or defending or trapped_actions > 0 or paralyzed_acts > 0 \
		or has_status(&"trapped") or has_status(&"paralyzed") or has_status(&"sleep")


## Ends a status and gives its stat back.
func remove_status(id: StringName) -> void:
	if not statuses.has(id):
		return
	var mod: Dictionary = statuses[id].mod
	if not mod.is_empty():
		stats.set(String(mod.stat), int(stats.get(String(mod.stat))) - int(mod.delta))
	statuses.erase(id)
	if id == &"slow":
		slow_ends_round = false
	if id == &"mekhat":
		mekhat_add = {}
	if id == &"mark_of_sun":
		sun_mark_hits = 0
		sun_mark_rounds = 0
	elif id == &"weaken_mef":
		weaken_mef_penalty = 0
	elif id == &"weaken_mak":
		weaken_mak_penalty = 0
	elif id == &"sturdy":
		sturdy_def_bonus = 0
		sturdy_zahav = false


func is_alive() -> bool:
	return current_hp > 0

func spend_act() -> bool:
	if acts_available <= 0:
		return false
	acts_available -= 1
	turn_acted = true
	return true

## D-005: at most 4 acts may be available at once. Positive overflow is
## deferred to the act stock; negative values only reduce available acts.
func grant_acts(amount: int) -> void:
	if amount < 0:
		acts_available = maxi(0, acts_available + amount)
		return
	var room := BattleMath.MAX_AVAILABLE_ACTS - acts_available
	var applied := clampi(amount, 0, maxi(0, room))
	acts_available += applied
	var overflow := amount - applied
	if overflow > 0:
		store_acts(overflow)

func store_acts(amount: int) -> void:
	stored_acts = clampi(stored_acts + amount, 0, BattleMath.MAX_STORED_ACTS)


## D-244: how many acts this unit can still receive without losing any (room in the
## available acts plus room in the stock, D-005).
func act_receive_capacity() -> int:
	return maxi(0, BattleMath.MAX_AVAILABLE_ACTS - acts_available) \
			+ maxi(0, BattleMath.MAX_STORED_ACTS - stored_acts)


## D-244: true when every one of `amount` acts fits in this unit (available first, then stock).
func can_receive_acts(amount: int) -> bool:
	return amount >= 0 and amount <= act_receive_capacity()


## D-244 (creator 2026-12-05): the ACT Baton Pass. Hands `amount` free acts of this unit to
## `receiver`, 1:1. All-or-nothing: nothing moves unless the receiver fits every act in its
## available acts + stock, so a transfer never discards an act (D-005). Returns the acts moved.
## `amount < 0` means every free act of this unit.
func transfer_acts_to(receiver: BattleUnit, amount: int = -1) -> int:
	if receiver == null or receiver == self:
		return 0
	if not is_alive() or not receiver.is_alive():
		return 0
	if receiver.is_player != is_player:
		return 0
	var moving := acts_available if amount < 0 else mini(amount, acts_available)
	if moving <= 0 or not receiver.can_receive_acts(moving):
		return 0
	var moved := 0
	for _i in moving:
		if not spend_act():
			break
		moved += 1
	if moved <= 0:
		return 0
	receiver.grant_acts(moved)
	return moved


func add_sp(amount: int) -> void:
	current_sp = maxi(0, current_sp + amount)

func restore_sp() -> void:
	current_sp = sp_base()

func recover_en(fraction: float) -> void:
	var cap := stats.max_en + battle_max_en_delta
	current_en = mini(cap, current_en + int(float(cap) * fraction))


## D-038: REST restores a fixed amount, never a percentage.
func recover_en_flat(amount: int) -> void:
	current_en = mini(stats.max_en + battle_max_en_delta, current_en + maxi(0, amount))

## D-017: a successful absorption consumes the target. It cannot act again,
## cannot be absorbed twice and no longer counts as a living enemy.
func consume_by_absorption() -> void:
	absorbed = true
	current_hp = 0


## D-189: avisa quem acompanha quem tirou HP (o ghoul cura quem o derrota).
signal damaged(applied: int)


# ------------------------------------------------------------------ D-193: Escudo Mágico (ES)

## Golpe depois da quebra: +50% (para baixo), uma vez.
const ES_BREAK_BONUS := 0.5
## Regeneração do ES de pé: 25% no fim da rodada, 40% no REST (ambos só com EN > 70%).
const ES_ROUND_REGEN := 0.25
const ES_REST_REGEN := 0.40

var current_es: int = 0
## Quebrado: só volta (cheio) num início de rodada com EN > 70%.
var es_broken: bool = false
## O próximo ataque causa +50%.
var es_vulnerable: bool = false
## Usou REST nesta rodada: não recebe os 25% do fim dela.
var es_rested: bool = false
## O último ataque quebrou o ES: os acréscimos do mesmo golpe também se dissipam.
var es_just_broke: bool = false
## Todo dano recebido (ES + HP); a diferença mede o dano causado por um golpe.
var damage_total: int = 0
## O último dano foi absorvido pelo ES (o número sai em azul).
var last_hit_es: bool = false

## ES atingido: quanto absorveu, se quebrou e quanta EN o portador perdeu.
signal es_hit(absorbed: int, broke: bool, en_lost: int)


## Dobro do EN máximo desta luta (ENERGY BLOW mexe no EN máximo e o ES acompanha).
func max_es() -> int:
	return UnitStats.ES_PER_EN * maxi(0, effective_max_en() - es_excluded_en) if stats.es_bearer else 0


## Liga o ES numa unidade já criada (o SP sobe junto).
func enable_es() -> void:
	if stats.es_bearer:
		return
	stats.es_bearer = true
	add_sp(stats.max_es())
	es_begin_battle()


## Começo de luta: cheio com EN > 70%; senão começa quebrado.
func es_begin_battle() -> void:
	es_vulnerable = false
	es_just_broke = false
	es_rested = false
	es_broken = false
	current_es = 0
	if max_es() <= 0:
		return
	if es_energy_ready():
		current_es = max_es()
	else:
		es_broken = true


## Mais de 70% da EN (70% exatos não bastam).
func es_energy_ready() -> bool:
	return current_en * 10 > effective_max_en() * 7


## Início de rodada: o ES quebrado volta cheio quando a EN passa de 70%.
func es_round_start() -> bool:
	es_rested = false
	es_just_broke = false
	if not es_broken or not is_alive() or max_es() <= 0 or not es_energy_ready():
		return false
	es_broken = false
	es_vulnerable = false
	current_es = max_es()
	return true


func _es_regen(ratio: float) -> int:
	if es_broken or not is_alive() or max_es() <= 0 or not es_energy_ready():
		return 0
	var before := mini(current_es, max_es())
	current_es = mini(max_es(), before + int(floor(float(max_es()) * ratio)))
	return current_es - before


## Fim de rodada (depois da EN recuperada).
func es_round_end() -> int:
	return 0 if es_rested else _es_regen(ES_ROUND_REGEN)


## REST (depois da EN recuperada): 40% no ato; a rodada não dá os 25%.
func es_rest() -> int:
	es_rested = true
	return _es_regen(ES_REST_REGEN)


## D-224: when > 0, HP damage dealt to non-player units cannot reduce their HP below this floor.
## Scoped around ally actions in the SPARE tactical profile.
static var enemy_hp_floor: int = 0


## Ataques e magias: gastam o ES primeiro; o excedente do golpe que quebra se dissipa.
## `same_blow`: acréscimo do mesmo golpe (Marca do Sol, parte % do Drain Claw, detonação).
## Devolve o dano causado (no ES ou no HP).
func take_damage(amount: int, same_blow: bool = false) -> int:
	amount = scale_damage(amount)
	if same_blow:
		if es_just_broke:
			return 0
	else:
		es_just_broke = false
	if amount <= 0 or not is_alive():
		return 0
	if current_es > 0:
		var absorbed := mini(current_es, amount)
		current_es -= absorbed
		damage_total += absorbed
		var lost := 0
		var broke := current_es <= 0
		if broke:
			es_broken = true
			es_vulnerable = true
			es_just_broke = true
			# Metade da EN atual, para baixo.
			lost = int(floor(float(current_en) / 2.0))
			current_en -= lost
		last_hit_es = true
		es_hit.emit(absorbed, broke, lost)
		return absorbed
	if es_vulnerable:
		es_vulnerable = false
		amount += int(floor(float(amount) * ES_BREAK_BONUS))
	return _apply_hp_loss(amount)


## Multiplicador global de TODO dano (ES e HP, golpes, magias, preces, queimadura, veneno, sangramento), de qualquer
## lado. Criador 2026-12-04: todo dano +20% (teto de 5 minutos por luta). O laboratório pode sobrescrevê-lo por
## `AI_LAB_DAMAGE_MULT` (experimentos); sem a variável, vale este padrão.
const DAMAGE_MULTIPLIER_DEFAULT := 1.2
static var damage_multiplier: float = DAMAGE_MULTIPLIER_DEFAULT


static func scale_damage(amount: int) -> int:
	amount = maxi(0, amount)
	if amount <= 0 or damage_multiplier == 1.0:
		return amount
	return maxi(1, int(round(float(amount) * damage_multiplier)))


## Dano contínuo (queimadura, veneno): ignora o ES e vai direto ao HP.
func take_hp_damage(amount: int) -> int:
	return _apply_hp_loss(scale_damage(amount))


func _apply_hp_loss(amount: int) -> int:
	last_hit_es = false
	var max_loss := current_hp
	if not is_player and enemy_hp_floor > 0 and current_hp >= enemy_hp_floor:
		max_loss = maxi(0, current_hp - enemy_hp_floor)
	var applied := mini(max_loss, maxi(0, amount))
	current_hp -= applied
	damage_total += applied
	if applied > 0:
		damaged.emit(applied)
	return applied

## D-124: share of the healing that gets through (BLEED: -20% per stack, 4 stacks at most).
func heal_factor() -> float:
	return 1.0 - SkillFx.BLEED_HEAL_CUT * float(mini(SkillFx.BLEED_MAX_STACKS, bleeds.size()))


## D-124 BLEED: adds `stacks` stacks (4 at most; at the cap every stack is refreshed). Returns the stack count.
func add_bleed(stacks: int = 1) -> int:
	for _i in maxi(0, stacks):
		if bleeds.size() < SkillFx.BLEED_MAX_STACKS:
			bleeds.append(SkillFx.BLEED_ROUNDS)
		else:
			for j in bleeds.size():
				bleeds[j] = SkillFx.BLEED_ROUNDS
	return bleeds.size()


## D-124: traps the unit for `actions` global actions (keeps the larger value). Its queued acts are lost
## by the controller; the acts it did not use stay (the trap acts as an automatic PASS).
func trap(actions: int) -> void:
	trapped_actions = maxi(trapped_actions, maxi(0, actions))
	if trapped_actions > 0:
		add_status(&"trapped", 99, {})


## D-124: one global action was completed in the battle. Returns true when this frees the unit.
func tick_trap() -> bool:
	if trapped_actions <= 0:
		return false
	trapped_actions -= 1
	if trapped_actions > 0:
		return false
	remove_status(&"trapped")
	return true


func heal(amount: int) -> int:
	amount = maxi(0, int(round(float(amount) * heal_factor())))
	var applied := mini(stats.max_hp - current_hp, maxi(0, amount))
	current_hp += applied
	return applied
