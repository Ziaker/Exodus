extends SceneTree
## Criador 2026-11-30: inimigo nunca aparece com opacidade reduzida. A tinta da silhueta,
## a sombra e o contorno STURDY usam `foe_ink_alpha`, sempre 1.0, mesmo quando `focus_fade`
## marca a figura como não participante. O avanço (`focus_lift`) e o brilho seguem intactos.

const HUD := preload("res://scripts/battle/playable_hud.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _run() -> void:
	var foe := BattleUnit.new(&"foe_opacity", "Foe", UnitStats.new(), false)
	var ally := BattleUnit.new(&"ally_opacity", "Ally", UnitStats.new(), true)
	var other := BattleUnit.new(&"other_opacity", "Other", UnitStats.new(), false)
	_check(is_equal_approx(HUD.foe_ink_alpha(foe), 1.0), "a foe's ink is fully opaque")
	_check(is_equal_approx(HUD.foe_ink_alpha(ally), 1.0), "a hero is unaffected by the foe helper")
	_check(is_equal_approx(HUD.foe_ink_alpha(other), 1.0), "another foe's ink is fully opaque")

	# Figura fora do momento: fade ligado, avanço ligado — a tinta continua sólida.
	var hud: Control = HUD.new()
	hud._focus[foe.id] = Vector2(0.0, 1.0)
	hud._focus[other.id] = Vector2(1.0, 1.0)
	_check(is_equal_approx(hud.focus_fade(foe), 1.0), "the bystander foe is faded by focus_fade")
	_check(is_equal_approx(hud.focus_lift(other), 1.0), "the acting foe still advances (D-132)")
	_check(is_equal_approx(HUD.foe_ink_alpha(foe), 1.0), "a faded foe stays opaque")
	_check(is_equal_approx(HUD.foe_ink_alpha(other), 1.0), "a lifted and faded foe stays opaque")
	hud.free()

	print("VERIFY_FOE_OPACITY: %d checks, FAILURES: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
