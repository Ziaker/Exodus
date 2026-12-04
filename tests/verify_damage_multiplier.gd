extends SceneTree
## Criador 2026-12-04: todo dano de tudo +20%. Prova: padrão 1,2; golpe, ES, dano contínuo e magia passam pelo
## multiplicador UMA vez (sem duplicar); 0 continua 0; mínimo 1; e o jogo normal não usa nenhum outro valor.

var checks := 0
var failed := false


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		print("FAIL: ", description)
	else:
		checks += 1


func _unit(hp: int, es: int = 0) -> BattleUnit:
	var st := UnitStats.new()
	st.max_hp = hp
	var u := BattleUnit.new(&"t", "T", st, false)
	u.current_hp = hp
	u.current_es = es
	return u


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(BattleUnit.DAMAGE_MULTIPLIER_DEFAULT == 1.2, "default damage multiplier is 1.2 (+20%)")
	_check(BattleUnit.damage_multiplier == 1.2, "the live multiplier starts at the default")
	_check(BattleUnit.scale_damage(10) == 12, "10 -> 12")
	_check(BattleUnit.scale_damage(25) == 30, "25 -> 30")
	_check(BattleUnit.scale_damage(0) == 0, "0 stays 0")
	_check(BattleUnit.scale_damage(-5) == 0, "negative damage is 0")
	_check(BattleUnit.scale_damage(1) == 1, "1 stays at least 1")

	# golpe no HP: aplicado uma vez só (take_damage -> _apply_hp_loss, sem escalar duas vezes)
	var a := _unit(100)
	_check(a.take_damage(10) == 12 and a.current_hp == 88, "a 10-damage hit removes 12 HP (scaled once)")
	# dano contínuo (queimadura/veneno/sangramento): escala em cada tique
	var b := _unit(100)
	_check(b.take_hp_damage(5) == 6 and b.current_hp == 94, "a 5-damage tick removes 6 HP")
	# ES absorve o dano já escalado
	var c := _unit(100, 20)
	var lost := c.take_damage(10)
	_check(lost == 12 and c.current_es == 8 and c.current_hp == 100, "ES absorbs the scaled 12, HP untouched")
	# heróis e inimigos igual (todo dano em tudo)
	var hero := _unit(100)
	hero.is_player = true
	_check(hero.take_damage(10) == 12, "heroes take the same +20%")

	# multiplicador 1,0 devolve o jogo antigo
	BattleUnit.damage_multiplier = 1.0
	var d := _unit(100)
	_check(d.take_damage(10) == 10 and d.current_hp == 90, "multiplier 1.0 restores the old damage")
	BattleUnit.damage_multiplier = BattleUnit.DAMAGE_MULTIPLIER_DEFAULT

	print("verify_damage_multiplier: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)
