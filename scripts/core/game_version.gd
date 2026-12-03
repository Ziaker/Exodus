class_name GameVersion
extends RefCounted

## D-228 (criador, 2026-12-02): numero de versao exibido no topo da tela principal. Comecou em
## .0008 e sobe 1 a cada atualizacao do jogo (so aumentar BUILD, nunca reiniciar).
const BUILD := 13


static func label() -> String:
	return "v.%04d" % BUILD
