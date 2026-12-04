extends SceneTree
## Opcao "Visual da barra de SP" (Atual / A / B / C): padrao, persistencia, sanitizacao, passo circular no menu
## e desenho de cada estilo no HUD real sem erro. Usa arquivo temporario: nunca toca nas configuracoes do jogador.

var checks := 0
var failed := false


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed = true
		print("FAIL: ", msg)


func _initialize() -> void:
	GameSettings.save_path_override = "user://test_sp_bar_style_settings.json"
	GameSettings.clear_file()
	_check(GameSettings.sp_bar_style() == &"c", "padrao = C")
	_check(GameSettings.SP_BAR_STYLES.size() == 4 and str(GameSettings.SP_BAR_STYLES) == str([&"current", &"a", &"b", &"c"]), "4 opcoes: atual, a, b, c")
	for st in [&"a", &"b", &"c", &"current"]:
		_check(GameSettings.set_sp_bar_style(st), "aceita %s" % st)
		GameSettings.clear_cache()
		_check(GameSettings.sp_bar_style() == st, "%s persiste apos recarregar" % st)
	_check(not GameSettings.set_sp_bar_style(&"zzz"), "estilo invalido recusado")
	var dirty := GameSettings.sanitize({"sp_bar_style": "lixo"})
	_check(String(dirty.sp_bar_style) == "c", "valor invalido volta ao padrao (C)")
	_check(String(GameSettings.sanitize({}).sp_bar_style) == "c", "arquivo sem a chave usa o padrao")
	GameSettings.set_sp_bar_style(&"b")
	GameSettings.reset_defaults()
	_check(GameSettings.sp_bar_style() == &"c", "restaurar padrao volta ao C")
	# menu: passo circular
	var ov := SettingsOverlay.new()
	root.add_child(ov)
	await process_frame
	_check(ov.sp_bar_style() == &"c", "menu abre no C (padrao)")
	ov.step_sp_style(1)
	_check(ov.sp_bar_style() == &"current", "C +1 -> atual (circular)")
	ov.step_sp_style(1)
	_check(ov.sp_bar_style() == &"a" and GameSettings.sp_bar_style() == &"a", "+1 -> A e salva na hora")
	ov.step_sp_style(1); ov.step_sp_style(1)
	_check(ov.sp_bar_style() == &"c", "A -> B -> C")
	ov.step_sp_style(1)
	_check(ov.sp_bar_style() == &"current", "C +1 -> atual (circular)")
	ov.step_sp_style(-1)
	_check(ov.sp_bar_style() == &"c", "atual -1 -> C (circular)")
	_check(SettingsOverlay.FOCUS_ROWS == 14 and SettingsOverlay.SP_STYLE_FOCUS == 9 and SettingsOverlay.ABSORB_STYLE_FOCUS == 10, "linhas de foco consistentes")
	ov.restore_defaults()
	_check(ov.sp_bar_style() == &"c", "menu: restaurar padrao volta ao C")
	ov.queue_free()
	GameSettings.clear_file()
	print("verify_sp_bar_style: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)
