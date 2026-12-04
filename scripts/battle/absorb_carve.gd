class_name AbsorbCarve
extends RefCounted

## Efeito do aperto do ABSORB (criador 2026-12-04, variacao "texto" da opcao C): a arte do inimigo vai sendo
## GRAVADA com linhas de letras hebraicas pequenas (de cima para baixo, da direita para a esquerda); a fracao da
## arte recortada acompanha a chance de absorver. O efeito antigo (letras voando, quebra) segue intacto.
## Trabalha no espaco da textura da silhueta: `stamps` = letras em ordem; `carve` aplica as primeiras N.

const LETTER := 9.0   ## lado da letra em px logicos
const PITCH := 8.0    ## passo entre letras em px logicos
const MIN_COVER := 0.08  ## fracao da caixa da letra que precisa cair sobre a arte para valer
const GLYPHS: Array = [
	[31807, 31806, 31870, 31996, 15608, 15864, 16380, 8190, 4094, 4094, 8094, 7967, 16159, 32287, 31775, 64543],
	[511, 2047, 4095, 4095, 8064, 7936, 7936, 7936, 7936, 7936, 7936, 7936, 65535, 65535, 65535, 65535],
	[2040, 4088, 8184, 16376, 16256, 16128, 16128, 16128, 16128, 16320, 16368, 32760, 32764, 32510, 64638, 64575],
	[65535, 65535, 65535, 65535, 16128, 15872, 15872, 15872, 15872, 15872, 15872, 15872, 15872, 15872, 15872, 15872],
	[2047, 8191, 16383, 32767, 32256, 64512, 63488, 63519, 63519, 63519, 63519, 63519, 63519, 63519, 63519, 63519],
	[65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535],
	[65535, 65535, 65535, 65535, 2032, 1008, 1008, 1016, 1016, 1008, 1008, 1008, 1008, 1008, 1008, 1008],
	[4095, 16383, 32767, 32767, 65055, 64543, 63519, 63519, 63519, 63519, 63519, 63519, 63519, 63519, 63519, 63519],
	[7967, 16287, 32735, 32735, 63903, 63519, 63519, 63519, 63519, 63519, 63519, 31806, 32766, 16380, 8184, 4064],
	[65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535],
	[1023, 4095, 8191, 16382, 32512, 65024, 65024, 64512, 64512, 65024, 65024, 32640, 16382, 8191, 4095, 1023],
	[63, 63, 63, 63, 65535, 65535, 65535, 64512, 64512, 64512, 32256, 16256, 8064, 8064, 8064, 8064],
	[3983, 16351, 16382, 32766, 32254, 63740, 63612, 63612, 63612, 63612, 63548, 63550, 65342, 65342, 65342, 65310],
	[4095, 16383, 32766, 32766, 65408, 65280, 65280, 65280, 65280, 65280, 65280, 65280, 65534, 65534, 65534, 65534],
	[2016, 8184, 16380, 32766, 31806, 63519, 63519, 63519, 63519, 63519, 63519, 31806, 32766, 16380, 8184, 2016],
	[63612, 63612, 63612, 63612, 63740, 63736, 63736, 63736, 63736, 31984, 32752, 16368, 8190, 4095, 511, 30],
	[2046, 8191, 16383, 32767, 32287, 64542, 63614, 63742, 63742, 63736, 64512, 32258, 32766, 16383, 4095, 1022],
	[63551, 63614, 63612, 64764, 65016, 32752, 32752, 16352, 8128, 4032, 8064, 16128, 32766, 32766, 32766, 32766],
	[65535, 65535, 65535, 64512, 64512, 64543, 32319, 16191, 7999, 7999, 7999, 7999, 63, 63, 63, 31],
	[2047, 8191, 16383, 32767, 65280, 64512, 64512, 64512, 64512, 64512, 64512, 64512, 64512, 64512, 64512, 64512],
	[62415, 62415, 62415, 62415, 62415, 62415, 63983, 31231, 30975, 30847, 30750, 31806, 16380, 8188, 4088, 2016],
	[4094, 16383, 32767, 32767, 63736, 63736, 61688, 61688, 61688, 61688, 61688, 61688, 61566, 61567, 61567, 61503],
]


## Letras em ordem de gravacao: [{"px": PackedInt32Array de indices y*w+x sobre a arte, "cum": total acumulado}],
## mais "total" (pixels da arte). `scale` = pixels da textura por px logico da tela.
static func build_stamps(img: Image, scale: float) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var minx := w
	var maxx := -1
	var miny := h
	var maxy := -1
	var total := 0
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				total += 1
				minx = mini(minx, x)
				maxx = maxi(maxx, x)
				miny = mini(miny, y)
				maxy = maxi(maxy, y)
	var stamps: Array[Dictionary] = []
	if total == 0:
		return {"stamps": stamps, "total": 0}
	var box := maxi(4, int(round(LETTER * scale)))
	var pitch := maxf(3.0, PITCH * scale)
	var rng := RandomNumberGenerator.new()
	rng.seed = w * 7919 + h
	var taken := PackedByteArray()
	taken.resize(w * h)
	var cum := 0
	var cy := float(miny) + float(box) * 0.5
	while cy < float(maxy) + float(box) * 0.5:
		var cx := float(maxx) - float(box) * 0.5 + 1.0
		while cx > float(minx) - float(box) * 0.5:
			var glyph: Array = GLYPHS[rng.randi() % GLYPHS.size()]
			var idx := PackedInt32Array()
			var x0 := int(round(cx - float(box) * 0.5))
			var y0 := int(round(cy - float(box) * 0.5))
			for j in box:
				var gy := glyph[clampi(j * 16 / box, 0, 15)] as int
				for i in box:
					if (gy >> clampi(i * 16 / box, 0, 15)) & 1 == 0:
						continue
					var px := x0 + i
					var py := y0 + j
					if px < 0 or py < 0 or px >= w or py >= h:
						continue
					if img.get_pixel(px, py).a > 0.5:
						idx.append(py * w + px)
			if float(idx.size()) >= MIN_COVER * float(box * box):
				for p in idx:
					if taken[p] == 0:
						taken[p] = 1
						cum += 1
				stamps.append({"px": idx, "cum": cum})
			cx -= pitch
		cy += pitch
	return {"stamps": stamps, "total": total}


## Quantas letras ja estao gravadas para `fraction` (0-1) da arte; a letra em andamento conta.
static func count_for(stamps: Array, total: int, fraction: float) -> int:
	var n := 0
	for k in stamps.size():
		if int(stamps[k].cum) <= fraction * float(total):
			n = k + 1
	return mini(stamps.size(), n + 1) if n < stamps.size() and fraction > 0.0 else n


## Estado incremental: arte com as letras vazadas e o aro verde (so a borda dos buracos). Devolve `state`.
static func make_state(img: Image) -> Dictionary:
	var rim := Image.create_empty(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	var removed := PackedByteArray()
	removed.resize(img.get_width() * img.get_height())
	return {"art": img.duplicate(), "orig": img, "rim": rim, "removed": removed, "n": 0}


static func carve(state: Dictionary, stamps: Array, n: int) -> bool:
	var done: int = state.n
	if n <= done:
		return false
	var art: Image = state.art
	var orig: Image = state.orig
	var rim: Image = state.rim
	var removed: PackedByteArray = state.removed
	var w := art.get_width()
	var h := art.get_height()
	for k in range(done, mini(n, stamps.size())):
		for p in stamps[k].px as PackedInt32Array:
			if removed[p] != 0:
				continue
			removed[p] = 1
			var x := p % w
			var y := p / w
			art.set_pixel(x, y, Color(0, 0, 0, 0))
			rim.set_pixel(x, y, Color(0, 0, 0, 0))
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
					continue
				if removed[q.y * w + q.x] == 0 and orig.get_pixel(q.x, q.y).a > 0.5:
					rim.set_pixel(q.x, q.y, Color(1, 1, 1, 1))
	state.n = mini(n, stamps.size())
	return true
