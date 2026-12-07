extends SubViewportContainer
## Criador 2026-12-04: o painel INSPECT mostra, ao vivo e em loop, o VFX real da skill selecionada.
## Roda o MESMO código do combate (`_gfx_start` do PlayableController) numa batalha muda dentro de um
## SubViewport 544x416: sem arquivos novos, sem cópia dos efeitos, e qualquer mudança de VFX aparece aqui.
## A batalha é só palco: nunca lê teclado/mouse, nunca grava progresso e não age sozinha.

const SCREEN := Vector2(544, 416)
const LOOP_GAP := 0.8      # pausa entre repetições (s)
const MAX_PLAY := 7.0      # teto de uma repetição (s)
const PRAY_FX := preload("res://scripts/battle/pray_fx.gd")

class PreviewBattle extends "res://scripts/battle/playable_controller.gd":
	## A batalha real troca a escala de conteúdo da JANELA (1,5x) enquanto existe; o palco vive dentro de outra
	## cena e não pode mexer nisso (sem super: a janela do jogador fica como está).
	func _enter_tree() -> void: pass
	## Palco mudo: o jogador real (Shift, teclas) nunca mexe no tempo nem na luta.
	func fast_forward_held() -> bool: return false
	## O palco não tem jogador: mantém o HUD fora do modo de comando (o menu FIGHT/ITEM... não aparece).
	func _process(delta: float) -> void:
		super._process(delta)
		if hud != null and hud.mode in ["plan", "command"]:
			hud.mode = "busy"
	func _enemy_skill_pick(_n: int) -> int: return 0
	func _ai_roll(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.POINT
	func _defender_reaction(_a: BattleUnit, _b: BattleUnit) -> int: return BattleMath.RhythmResult.MISS
	func _enemy_counter_roll(_e: BattleUnit) -> bool: return false

var viewport: SubViewport
var battle: PreviewBattle
var skill: StringName = &""
var playing := false          # true quando a skill selecionada tem VFX próprio rodando
var _token := 0               # cancela o loop anterior ao trocar de skill
## Quem hospeda diz quando o painel está aberto; fechado, o palco para (sem render, sem loop).
var is_wanted := Callable()
signal playing_changed


func _init() -> void:
	stretch = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	viewport = SubViewport.new()
	viewport.size = Vector2i(SCREEN)
	viewport.gui_disable_input = true
	viewport.handle_input_locally = false
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	size = SCREEN


func _ready() -> void:
	battle = PreviewBattle.new()
	battle.persist_progress = false
	battle.apply_saved_gains = false
	battle.offer_reserve = true
	viewport.add_child(battle)


func _process(_delta: float) -> void:
	var want: bool = not is_wanted.is_valid() or bool(is_wanted.call())
	if want != visible:
		visible = want
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if want else SubViewport.UPDATE_DISABLED
	if not want and skill != &"":
		show_skill(&"")
	modulate.a = 1.0 if playing else 0.0


## Skills egípcias que o combate liga a um VFX próprio (`_gfx_start`). Egípcia fora desta lista cairia no visual do Seger.
const EGYPTIAN_WIRED: Array[StringName] = [&"seger", &"mekhat", &"ak", &"seshen", &"shesasa", &"metut_iguep", &"kha_heka", &"peseh_metut",
		&"seti", &"sesher", &"hema", &"aton_hema", &"talqa_kora", &"henek", &"henek_zahav"]


## Tem VFX próprio de skill (os mesmos dois motores que o combate usa).
static func has_vfx(id: StringName) -> bool:
	var d := SkillBook.def(id)
	return PrayerBook.SPELLS.has(id) or bool(d.get("grotesque", false)) or (bool(d.get("egyptian", false)) and EGYPTIAN_WIRED.has(id))


## Seleciona a skill a mostrar. Trocar reinicia o loop; repetir a mesma não faz nada.
func show_skill(id: StringName) -> void:
	if id == skill:
		return
	skill = id
	_token += 1
	_stop_fx()
	playing = false
	if id != &"" and has_vfx(id):
		playing = true
		_loop(_token)


func _stop_fx() -> void:
	if battle == null or not battle.is_node_ready():
		return
	if battle.grotesque_fx != null:
		battle.grotesque_fx.clear_all()
	if battle.egyptian_fx != null:
		battle.egyptian_fx.clear_all()
	_reset_prayer_fx()


## O PrayFX não tem "limpar tudo": para cortar uma reza em andamento (ou as sarças da Hasneh, que ficam) troca-se
## a instância por uma nova.
func _reset_prayer_fx() -> void:
	var flow = battle.prayer
	if flow == null or flow.fx == null or not flow.fx.is_busy():
		return
	flow.fx.queue_free()
	var fresh: Node2D = PRAY_FX.new()
	fresh.name = "PrayFX"
	fresh.hud = battle.hud
	battle.add_child(fresh)
	flow.fx = fresh


func _busy() -> bool:
	return (battle.grotesque_fx != null and battle.grotesque_fx.is_busy()) \
			or (battle.egyptian_fx != null and battle.egyptian_fx.is_busy()) \
			or (battle.prayer != null and battle.prayer.fx != null and battle.prayer.fx.is_busy())


## Quem conjura e quem recebe, igual ao combate: buff/cura no aliado (ou na equipe/em si, conforme o fx),
## ataque no(s) inimigo(s).
func _victims(id: StringName) -> Array:
	var d := SkillBook.def(id)
	var foes: Array = battle.hud.opponents
	var caster: BattleUnit = battle._fallen
	var fxd: Dictionary = d.get("fx", {})
	if String(d.get("kind", "")) in ["buff", "heal"]:
		if bool(fxd.get("team", false)):
			return [battle._fallen, battle._ally]
		# Mesma regra do combate: só vai no aliado quando a skill pede alvo aliado; senão, em quem conjura.
		return [battle._ally] if battle._needs_ally_target(caster, id) else [caster]
	var wanted := 1
	match String(d.get("targets", "1T")):
		"3T": wanted = 3
		"2T": wanted = 2
	var out: Array = []
	for i in mini(wanted, foes.size()):
		out.append(foes[i])
	if out.is_empty() and not foes.is_empty():
		out.append(foes[0])
	# Golpes de dois tempos (Fang Spine, Twin Fang, Blade Dance...) pedem um segundo alvo; repete o primeiro.
	if out.size() == 1:
		out.append(out[0])
	return out


## `_gfx_start` do combate cobre quase tudo; estas três têm fluxo próprio lá (defesa de cada alvo antes do VFX),
## então o palco chama o motor direto, sem defesa, com o jogador dando raios duplos para mostrar o máximo.
func _start(id: StringName, victims: Array) -> float:
	if PrayerBook.SPELLS.has(id):
		return _start_prayer(id)
	var caster: BattleUnit = battle._fallen
	match id:
		&"dark_breath": return battle.grotesque_fx.play_dark_breath(caster, victims, [])
		&"thunder_call":
			var bolts := {}
			for v in victims:
				bolts[(v as BattleUnit).id] = 2
			return battle.grotesque_fx.play_thunder_call(caster, victims, bolts)
		&"ember_ignoma": return battle.grotesque_fx.play_ember_ignoma(caster, victims, [])
	battle.set("_gfx_point", true)  # o preview mostra a versão do ponteiro no POINT (a mais completa)
	return battle._gfx_start(caster, id, victims)


## Reza: quem reza é o Yoch (aliado que reza); o alvo segue o `target` da reza, igual ao fluxo de rezas do combate.
func _start_prayer(id: StringName) -> float:
	var fx = battle.prayer.fx
	var caster: BattleUnit = battle._ally
	var other: BattleUnit = battle._fallen
	var foes: Array = battle.hud.opponents
	var foe: BattleUnit = foes[0]
	match id:
		&"refuah": fx.play_refuah(other, 0)
		&"haganah": fx.cast(other)
		&"raam": fx.play_raam(foe)
		&"tahorah": fx.play_tahorah(other)
		&"magen": fx.play_magen([battle._fallen, battle._ally])
		&"gevurah": fx.play_gevurah(other)
		&"mishpat": fx.play_mishpat(caster, foe)
		&"zohar": fx.play_zohar(other)
		&"sanverim": fx.play_sanverim(foe)
		&"nechamah": fx.play_nechamah(other, 1)
		&"cherav": fx.play_cherev(true)
		&"chaki": fx.play_chaki(foe)
		&"shachar": fx.play_shachar()
		&"lehavah": fx.play_lehavah(foe)
		&"esh_sinai": fx.play_esh_sinai(foe)
		&"hasneh_haboer": fx.play_hasneh_haboer(caster)
		&"shalhevet": fx.play_shalhevet(foes)
		&"nogah": fx.play_nogah(foes)
		&"lior": fx.play_lior(caster)
		&"esh": fx.play_esh(caster, foe, false)
		&"meir": fx.play_meir(caster, foes)
		&"ur_esh": fx.play_ur_esh(caster, foe, false)
		&"seraf": fx.play_seraf(caster, 10)
		&"nitzotz": fx.play_nitzotz(caster, foe)
		&"esh_ochelet": fx.play_esh_ochelet(foe)
		&"gever": fx.play_gever(caster)
		&"angel_hug": fx.play_angel_hug(caster, foe, true)
		&"gods_message": fx.play_gods_message(caster, foe, true)
		&"adin": fx.play_adin(caster, 0)
		&"adina": fx.play_adin(caster, 1)
		&"adinut": fx.play_adin(caster, 2)
		&"mattan":
			if fx.has_method("play_mattan"):
				fx.call("play_mattan", caster, other, false)
			else:
				return -1.0
		&"mattan_zahav":
			if fx.has_method("play_mattan"):
				fx.call("play_mattan", caster, other, true)
			else:
				return -1.0
		_: return -1.0
	return 0.0


## Rezas que continuam no começo do round seguinte (o amanhecer da Shachar): o preview mostra a segunda parte também.
func _followup(id: StringName) -> void:
	if id == &"shachar":
		battle.prayer.fx.play_shachar_dawn()


func _loop(token: int) -> void:
	# Espera o palco ficar pronto (a batalha monta unidades no _ready).
	var guard := 0
	while token == _token and (battle == null or not battle.is_node_ready() or battle.hud == null or battle.hud.opponents.is_empty()):
		guard += 1
		if guard > 600 or not is_inside_tree():
			return
		await get_tree().process_frame
	while token == _token and is_inside_tree():
		_stop_fx()
		var started := _start(skill, _victims(skill))
		if started < 0.0:
			playing = false
			playing_changed.emit()
			return
		var t := 0.0
		while token == _token and is_inside_tree() and t < MAX_PLAY:
			await get_tree().process_frame
			t += get_process_delta_time()
			if t > 0.2 and not _busy():
				break
		if token != _token or not is_inside_tree():
			return
		if skill == &"shachar":
			_followup(skill)
			t = 0.0
			while token == _token and is_inside_tree() and t < MAX_PLAY:
				await get_tree().process_frame
				t += get_process_delta_time()
				if t > 0.2 and not _busy():
					break
		await get_tree().create_timer(LOOP_GAP).timeout
