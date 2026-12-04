extends SceneTree
## Opcao "Visual do ABSORB" (Atual / A / B / C): padrao A, persistencia, sanitizacao, passo circular no menu.
## Usa arquivo temporario: nunca toca nas configuracoes do jogador.

var checks := 0
var failed := false


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failed = true
		print("FAIL: ", msg)


func _initialize() -> void:
	GameSettings.save_path_override = "user://test_absorb_style_settings.json"
	GameSettings.clear_file()
	_check(GameSettings.absorb_style() == &"a", "padrao = A")
	_check(str(GameSettings.ABSORB_STYLES) == str([&"current", &"a", &"b", &"c"]), "4 opcoes: atual, a, b, c")
	for st in [&"b", &"c", &"current", &"a"]:
		_check(GameSettings.set_absorb_style(st), "aceita %s" % st)
		GameSettings.clear_cache()
		_check(GameSettings.absorb_style() == st, "%s persiste apos recarregar" % st)
	_check(not GameSettings.set_absorb_style(&"zzz"), "estilo invalido recusado")
	_check(String(GameSettings.sanitize({"absorb_style": "lixo"}).absorb_style) == "a", "valor invalido volta ao padrao (A)")
	_check(String(GameSettings.sanitize({}).absorb_style) == "a", "arquivo sem a chave usa o padrao")
	GameSettings.set_absorb_style(&"c")
	GameSettings.reset_defaults()
	_check(GameSettings.absorb_style() == &"a", "restaurar padrao volta ao A")
	var ov := SettingsOverlay.new()
	root.add_child(ov)
	await process_frame
	_check(ov.absorb_style() == &"a", "menu abre no A (padrao)")
	ov.step_absorb_style(1)
	_check(ov.absorb_style() == &"b" and GameSettings.absorb_style() == &"b", "+1 -> B e salva na hora")
	ov.step_absorb_style(1); ov.step_absorb_style(1)
	_check(ov.absorb_style() == &"current", "B -> C -> atual (circular)")
	ov.step_absorb_style(-1)
	_check(ov.absorb_style() == &"c", "atual -1 -> C (circular)")
	ov.restore_defaults()
	_check(ov.absorb_style() == &"a", "menu: restaurar padrao volta ao A")
	# a barra de SP continua independente
	ov.step_sp_style(1)
	_check(ov.absorb_style() == &"a", "mudar a barra de SP nao mexe no ABSORB")
	ov.queue_free()
	GameSettings.clear_file()
	print("verify_absorb_style: %d checks, %s" % [checks, "FAILED" if failed else "OK"])
	quit(1 if failed else 0)
