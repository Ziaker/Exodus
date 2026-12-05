extends SceneTree
## Grava a luta do Estrato 2 em OUTRA posição/direção do jogador (o fundo vem da célula da run), com o efeito psicodélico.
## Uso: Godot --path . --resolution 816x624 --fixed-fps 30 --write-movie x.avi --script res://tools/record_stage_psy_pos.gd -- <k 0..5> <modo -1..8> <segundos> [intensidade]
## k escolhe a k-ésima de 6 células espaçadas da lista de zonas do santuário; a direção é k % 4.

const MAP := preload("res://scripts/survival/sanctuary_of_the_other_map.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := int(args[0])
	var mode := int(args[1])
	var seconds := float(args[2]) if args.size() > 2 else 8.0
	var amount := float(args[3]) if args.size() > 3 else 0.55
	if mode >= 0:
		Engine.set_meta("exodus_stage_psy", mode)
		Engine.set_meta("exodus_stage_psy_amount", amount)
	var data := load("res://assets/generated/survival/sanctuary_of_the_other/visual.tres") as JSON
	var zones: Array = data.data.zona_por_celula
	var item: Array = zones[int(float(zones.size()) * (float(k) + 0.5) / 6.0)]
	var origin := MAP.origin()
	var cell := [origin.x + int(item[0]), origin.y - int(item[1])]
	SurvivalState.reset(true)
	SurvivalState.patch({"stratum": 2, "cell": cell, "facing": k % 4})
	SurvivalState.patch({"encounter_id": SurvivalStrata.warden_of(2)})
	print("POS k=", k, " cell=", cell, " facing=", k % 4)
	if change_scene_to_file(SurvivalData.BATTLE_SCENE) != OK:
		quit(1)
		return
	await scene_changed
	await create_timer(seconds).timeout
	quit(0)
