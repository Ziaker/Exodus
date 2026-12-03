shader_type canvas_item;
// D-222 UMBRAL SYPHON: a silhueta do inimigo cortada ao meio. Metade de cima desliza (-split, -0.42|split|) e a de
// baixo (+split, +0.28|split|), como `drawFoe(..., splitShift)` do canonico. Tambem leva o warp febril e o flash de
// inversao osso do alvo atingido (o mesmo calculo de target_fever_warp). O retangulo e maior que o sprite para a
// metade deslocada nao ser cortada.

uniform sampler2D sil : filter_nearest;
uniform vec2 rect_size = vec2(100.0, 100.0);   // tamanho logico do sprite
uniform vec2 pad = vec2(40.0, 24.0);           // folga logica em cada lado
uniform float split = 0.0;                     // px de design
uniform float warp_amp = 0.0;                  // px de design
uniform float shake_x = 0.0;                   // px de design
uniform float time_val = 0.0;
uniform float invert_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ink : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 bone : source_color = vec4(0.910, 0.867, 0.816, 1.0);
uniform float px_scale = 1.5;

float band_wx(float sy) {
	float band = floor(sy / 3.5) * 3.5;
	return sin(band * 0.18 + time_val * 20.0) * warp_amp + cos(band * 0.09 - time_val * 12.0) * warp_amp * 0.5;
}

float sample_alpha(vec2 d) {
	vec2 src = d / px_scale + rect_size * 0.5;
	vec2 suv = src / rect_size;
	if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
		return 0.0;
	}
	return texture(sil, suv).a;
}

void fragment() {
	vec2 total = rect_size + pad * 2.0;
	vec2 p = UV * total - pad;
	vec2 d = (p - rect_size * 0.5) * px_scale - vec2(shake_x, 0.0);
	float s = abs(split);
	float a = 0.0;
	// conteudo da metade de cima: origem d + (split, 0.42|split|); a de baixo: d - (split, 0.28|split|)
	vec2 dt = vec2(d.x + split, d.y + s * 0.42);
	if (dt.y < 0.0) {
		a = sample_alpha(vec2(dt.x - band_wx(dt.y), dt.y));
	}
	vec2 db = vec2(d.x - split, d.y - s * 0.28);
	if (db.y >= 0.0 && a <= 0.0) {
		a = sample_alpha(vec2(db.x - band_wx(db.y), db.y));
	}
	vec3 rgb = mix(ink.rgb, bone.rgb, invert_mix);
	COLOR = vec4(rgb, a);
}
