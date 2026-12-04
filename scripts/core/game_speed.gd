extends RefCounted

## Velocidade do jogo (opção das configurações, como um speedhack do Cheat Engine): escala o tempo do jogo inteiro
## (animações, barras de tempo, pausas) por `Engine.time_scale`. O valor vem de GameSettings ("game_speed").
## No modo headless (testes e laboratório) o tempo nunca muda.


static func base() -> float:
	return 1.0 if DisplayServer.get_name() == "headless" else GameSettings.game_speed()


## Escala final: velocidade das configurações vezes o avanço rápido (Shift) quando ativo.
static func scaled(extra: float = 1.0) -> float:
	return base() * extra


## Aplica a velocidade base agora (ao mudar a opção).
static func apply() -> void:
	Engine.time_scale = scaled()
