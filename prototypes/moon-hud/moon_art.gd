extends RefCounted
## PROTÓTIPO (criador 2026-11-28: HUD das luas reprovada). Lua em pixel art gerada por código,
## com terminador elíptico (fração iluminada = fase), crateras e pontilhado. Nada aqui é regra.

## Fração iluminada das 8 fases da regra atual (D-181): NEW → FULL.
const LIGHT := [0.0, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875, 1.0]
## Paleta da folha de direção de arte (ocre, ferrugem, rubro, vinho, ameixa, osso).
const BONE := Color("e3cfae")
const FOG := Color("c6a17e")
const OCHRE := Color("b17a35")
const RUST := Color("8a5b33")
const RED := Color("a3302b")
const CRIMSON := Color("6e1817")
const WINE := Color("351216")
const PLUM := Color("1c0e11")

const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
## Crateras em coordenadas do disco unitário: x, y, raio.
const CRATERS := [Vector3(-0.38, -0.30, 0.27), Vector3(0.30, -0.46, 0.15), Vector3(0.42, 0.12, 0.30),
	Vector3(-0.12, 0.44, 0.20), Vector3(-0.55, 0.22, 0.12), Vector3(0.10, -0.02, 0.10), Vector3(0.28, 0.58, 0.11)]

static var _cache := {}


## `source` = pixels reais da arte; `scale` = tamanho de cada pixel na tela.
static func texture(index: int, source: int, scale: int, dim := false) -> ImageTexture:
	var key := "%d_%d_%d_%d" % [index, source, scale, int(dim)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(source, source, false, Image.FORMAT_RGBA8)
	var light: float = LIGHT[posmod(index, 8)]
	var full := light >= 1.0
	var r := source * 0.5
	for py in source:
		for px in source:
			var x := (px + 0.5 - r) / r
			var y := (py + 0.5 - r) / r
			var d := sqrt(x * x + y * y)
			if d > 1.0:
				continue
			var w := sqrt(maxf(0.0, 1.0 - y * y))
			var lit := x >= (1.0 - 2.0 * light) * w and light > 0.0
			var th: float = (BAYER[(py % 4) * 4 + (px % 4)] + 0.5) / 16.0
			var crater := 0
			if source >= 14:
				for c in CRATERS:
					var cd := Vector2(x - c.x, y - c.y).length()
					if cd < c.z:
						# Borda clara de um lado, sombra do outro: relevo.
						crater = 2 if cd > c.z * 0.62 and (x - c.x) + (y - c.y) > 0.0 else 1
			var col: Color
			if lit:
				var base := RED if full else BONE
				var mid := CRIMSON if full else FOG
				var low := WINE if full else RUST
				col = base
				var limb := clampf((d - 0.55) / 0.45, 0.0, 1.0)
				if limb > th:
					col = mid
				if crater == 1:
					col = mid if th > 0.3 else low
				elif crater == 2:
					col = base.lightened(0.22)
				if d > 0.9 and th < 0.5:
					col = low if full else OCHRE
			else:
				col = PLUM.lightened(0.04)
				if crater == 1 and th < 0.55:
					col = WINE.darkened(0.2)
				if d > 1.0 - 2.2 / source:
					col = CRIMSON if light <= 0.0 else WINE.lightened(0.12)
			if dim:
				col = col.darkened(0.45)
			img.set_pixel(px, py, col)
	img.resize(source * scale, source * scale, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
