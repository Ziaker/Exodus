extends RefCounted
## PROTÓTIPO: instala a distorção psicodélica por cima do fundo (arena do estrato) de uma luta.
## Fica desligado: só age quando o meta `exodus_stage_psy` (0 = A Maré, 1 = B Vórtice, 2 = C Derretimento)
## existe. Não muda regra, HUD nem inimigos; o efeito lê o palco já desenhado e fica abaixo da interface.

const SHADER := preload("res://scenes/battle/stage_psychedelic.gdshader")
const META := "exodus_stage_psy"
const META_AMOUNT := "exodus_stage_psy_amount"


## Parâmetros efetivos: o meta (capturas/vídeos) vence as configurações; sem nenhum dos dois, desligado.
static func params() -> Dictionary:
	if Engine.has_meta(META):
		return {"mode": int(Engine.get_meta(META)), "amount": float(Engine.get_meta(META_AMOUNT, 1.0)),
			"speed": float(Engine.get_meta("exodus_stage_psy_speed", 1.0)), "color": float(Engine.get_meta("exodus_stage_psy_color", 1.0))}
	return GameSettings.stage_fx()


static func install(stage: Control) -> void:
	var cfg := params()
	if stage == null or int(cfg.mode) < 0:
		return
	var copy := BackBufferCopy.new()
	copy.name = "StagePsyCopy"
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	stage.add_child(copy)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("mode", int(cfg.mode))
	mat.set_shader_parameter("amount", float(cfg.amount))
	mat.set_shader_parameter("speed", float(cfg.speed))
	mat.set_shader_parameter("color_amt", float(cfg.color))
	mat.set_shader_parameter("stage_size", stage.size)
	var overlay := ColorRect.new()
	overlay.name = "StagePsychedelic"
	overlay.size = stage.size
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.material = mat
	stage.add_child(overlay)
