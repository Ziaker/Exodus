shader_type canvas_item;
// PROTÓTIPO: fundo distorcido psicodélico das arenas dos estratos (estilo EarthBound / Mother 3, suave, sem pixelar).
// Lê o que o palco já desenhou (cena 3D do estrato + filtro) e distorce por cima; HUD e inimigos são
// desenhados depois, então nada disso os atinge. Desligado por padrão (ver stage_psychedelic.gd).
// mode: 0 Maré · 1 Vórtice · 2 Derretimento · 3 Entrelaçado · 4 Ciclo de paleta · 5 Camadas fluidas
//       6 Espiral · 7 Cortina · 8 Lente de lava

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform int mode = 0;
uniform float amount = 1.0;
uniform vec2 stage_size = vec2(816.0, 460.0);
uniform float speed = 1.0;       // velocidade da animação (config)
uniform float color_amt = 1.0;   // força das cores/matiz (config)
uniform bool use_source = false; // prévia das configurações: lê src_tex em vez da tela
uniform sampler2D src_tex : filter_linear, repeat_disable;

const float PSY_TAU = 6.2831853;

float tri(float x, float s) {
	return s - abs(mod(x, 2.0 * s) - s);   // espelha nas bordas: nada de borda esticada
}

vec3 hue_shift(vec3 c, float a, float sat) {
	a *= color_amt;
	sat = 1.0 + (sat - 1.0) * color_amt;
	float cs = cos(a);
	float sn = sin(a);
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	float i = dot(c, vec3(0.596, -0.274, -0.322));
	float q = dot(c, vec3(0.211, -0.523, 0.312));
	float i2 = (i * cs - q * sn) * sat;
	float q2 = (i * sn + q * cs) * sat;
	return vec3(y + 0.956 * i2 + 0.621 * q2, y - 0.272 * i2 - 0.647 * q2, y - 1.106 * i2 + 1.703 * q2);
}

vec3 grab(vec2 p, vec2 origin) {
	p = vec2(tri(p.x, stage_size.x), tri(p.y, stage_size.y));
	p = clamp(p, vec2(0.5), stage_size - vec2(0.5));
	if (use_source) {
		return texture(src_tex, p / stage_size).rgb;
	}
	return texture(screen_tex, (origin + p) / vec2(textureSize(screen_tex, 0))).rgb;
}

void fragment() {
	vec2 origin = SCREEN_UV * vec2(textureSize(screen_tex, 0)) - UV * stage_size;
	vec2 p = UV * stage_size;
	float t = TIME * speed;
	float a = amount;
	vec3 col;
	vec2 ctr = stage_size * vec2(0.5, 0.42);
	vec2 r = p - ctr;
	float rl = length(r);

	if (mode == 0) {
		// A · Maré
		float up = 1.0 - smoothstep(0.0, stage_size.y, p.y) * 0.45;
		vec2 d = vec2(
			14.0 * sin(p.y * 0.045 + t * 1.6) + 6.0 * sin(p.y * 0.12 - t * 2.3),
			7.0 * sin(p.x * 0.03 + t * 1.2)) * a * up;
		float sw = 1.3 * exp(-rl / 150.0) * sin(t * 0.8) * a;
		mat2 rot = mat2(vec2(cos(sw), sin(sw)), vec2(-sin(sw), cos(sw)));
		col = grab(ctr + rot * (r + d), origin);
		float h = (0.65 * sin(p.x * 0.006 + p.y * 0.009 + t * 0.7) + 0.4 * sin(rl * 0.02 - t * 2.0)) * a;
		col = hue_shift(col, h, 1.0 + 0.45 * a);
		col += 0.09 * a * sin(rl * 0.07 - t * 3.0);
	} else if (mode == 1) {
		// B · Vórtice
		float ang = atan(r.y, r.x);
		float tw = a * (1.5 * exp(-rl / 200.0)) * sin(t * 0.55 + 0.6) + a * 0.3 * sin(t * 0.9 + rl * 0.012) + a * 0.5 * exp(-rl / 120.0);
		float pulse = 1.0 + 0.09 * a * sin(rl * 0.03 - t * 2.0);
		float ang2 = ang + tw;
		float seg = PSY_TAU / 6.0;
		float fold = abs(mod(ang2, seg) - seg * 0.5) + seg * 0.25;
		vec2 q = mix(ctr + vec2(cos(ang2), sin(ang2)) * rl * pulse, ctr + vec2(cos(fold), sin(fold)) * rl * pulse, 0.3 * clamp(a, 0.0, 1.0));
		vec2 ab = normalize(r + 0.001) * (3.0 + 5.0 * sin(t * 0.7) * sin(t * 0.7)) * a;
		col = vec3(grab(q + ab, origin).r, grab(q, origin).g, grab(q - ab, origin).b);
		col = hue_shift(col, a * (1.5 * sin(rl * 0.018 - t * 1.4) + 0.5 * sin(t * 0.5)), 1.0 + 0.7 * a);
	} else if (mode == 2) {
		// C · Derretimento (suave)
		float n = 0.5 + 0.5 * sin(p.x * 0.07 + 2.0 * sin(p.x * 0.19) + 1.3);
		float drip = n * n * 34.0 * a * (0.5 + 0.5 * sin(t * 0.6 + n * PSY_TAU));
		float burst = pow(max(0.0, sin(p.y * 0.05 + t * 3.0 + sin(p.y * 0.2) * 2.0)), 14.0);
		float tear = burst * 36.0 * a * sin(t * 1.3 + floor(p.y * 0.05 + t * 0.5));
		float split = (3.0 + 6.0 * pow(sin(t * 0.9), 2.0)) * a;
		vec2 q = vec2(p.x + tear, p.y - drip + 4.0 * sin(p.x * 0.05 + t));
		col = vec3(grab(q + vec2(split, 0.0), origin).r, grab(q, origin).g, grab(q - vec2(split, 0.0), origin).b);
		float pulse = smoothstep(0.8, 0.98, sin(t * 0.45));
		col = hue_shift(col, (1.3 * pulse + 0.3 * sin(t * 0.6 + p.y * 0.01)) * a, 1.0 + 0.6 * pulse * a);
	} else if (mode == 3) {
		// D · Entrelaçado (EarthBound clássico): linhas alternadas deslizam em sentidos opostos.
		float row = mod(floor(p.y / 2.0), 2.0) * 2.0 - 1.0;
		float dx = row * 26.0 * a * sin(p.y * 0.021 + t * 1.4);
		float dy = 7.0 * a * sin(p.x * 0.017 + t * 0.9);
		col = grab(p + vec2(dx, dy), origin);
		col = hue_shift(col, 0.9 * a * sin(p.y * 0.012 + t * 0.6), 1.0 + 0.5 * a);
	} else if (mode == 4) {
		// E · Ciclo de paleta: a luminância vira arco-íris que gira (mapa de gradiente animado).
		vec2 d = vec2(8.0 * sin(p.y * 0.03 + t), 5.0 * sin(p.x * 0.025 - t * 0.8)) * a;
		col = grab(p + d, origin);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float ph = lum * 3.2 + t * 0.32 + p.y * 0.0012 + p.x * 0.0008;
		vec3 rainbow = 0.5 + 0.5 * cos(PSY_TAU * (ph + vec3(0.0, 0.33, 0.67)));
		col = mix(col, rainbow * (0.3 + 1.1 * lum), clamp(0.72 * a * color_amt, 0.0, 0.95));
	} else if (mode == 5) {
		// F · Camadas fluidas (Mother 3): duas cópias do ambiente fluem em campos diferentes e se fundem.
		vec2 f1 = vec2(sin(p.y * 0.012 + t * 0.7) + sin(p.x * 0.009 - t * 0.5), cos(p.x * 0.011 + t * 0.6) + sin(p.y * 0.008 + t * 0.4)) * 22.0 * a;
		vec2 f2 = vec2(sin(p.y * 0.017 - t * 0.5), cos(p.x * 0.015 + t * 0.8)) * 30.0 * a;
		vec3 c1 = grab(p + f1, origin);
		vec3 c2 = hue_shift(grab(vec2(stage_size.x - p.x, p.y * 0.9) + f2, origin), 2.4, 1.3);
		col = 1.0 - (1.0 - c1) * (1.0 - c2 * 0.85);
	} else if (mode == 6) {
		// G · Espiral girante: giro e zoom que crescem com o raio, espelhado nas bordas.
		float ang = atan(r.y, r.x);
		float ang2 = ang + a * (rl * 0.011 * sin(t * 0.32 + 0.5) + t * 0.22);
		float zoom = 1.0 + 0.18 * a * sin(rl * 0.02 - t * 1.0);
		col = grab(ctr + vec2(cos(ang2), sin(ang2)) * rl * zoom, origin);
		col = hue_shift(col, 0.9 * a * sin(rl * 0.02 - t * 1.2), 1.0 + 0.5 * a);
	} else if (mode == 7) {
		// H · Cortina: colunas balançam, faixas diagonais de cor correm.
		float dy = 22.0 * a * sin(p.x * 0.018 + t * 1.1) * (0.5 + 0.5 * sin(p.x * 0.004 - t * 0.3));
		float dx = 8.0 * a * sin(p.y * 0.05 + t * 1.7);
		col = grab(p + vec2(dx, dy), origin);
		float stripe = 0.5 + 0.5 * sin(p.x * 0.02 + p.y * 0.01 + t);
		col = hue_shift(col, 2.2 * a * stripe, 1.0 + 0.6 * a);
		col *= 0.88 + 0.3 * stripe;
	} else {
		// I · Lente de lava: bolhas que ampliam o ambiente e pintam a cor.
		float v = sin(p.x * 0.011 + t * 0.6) + sin(p.y * 0.014 - t * 0.5) + sin((p.x + p.y) * 0.008 + t * 0.4) + sin(rl * 0.012 - t * 0.7);
		vec2 g = vec2(cos(p.x * 0.011 + t * 0.6) * 0.011 + cos((p.x + p.y) * 0.008 + t * 0.4) * 0.008,
			cos(p.y * 0.014 - t * 0.5) * 0.014 + cos((p.x + p.y) * 0.008 + t * 0.4) * 0.008)
			+ cos(rl * 0.012 - t * 0.7) * 0.012 * r / max(rl, 1.0);
		col = grab(p - g * 1700.0 * a, origin);
		col = hue_shift(col, v * 0.75 * a, 1.0 + 0.5 * a);
		col += 0.07 * a * sin(v * 3.0);
	}
	if (mode < 0) {   // prévia "desligado" (aba de configurações): a referência sem efeito
		COLOR = vec4(texture(src_tex, UV).rgb, 1.0);
	} else {
		COLOR = vec4(clamp(col * 1.08, 0.0, 1.0), 1.0);
	}
}
