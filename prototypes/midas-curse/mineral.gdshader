shader_type canvas_item;
render_mode unshaded;

uniform float growth : hint_range(0.0, 1.0);
uniform float elapsed;
uniform float variation;
uniform float aspect = 1.0;

vec2 grain_seed(vec2 cell) {
	vec2 keys = vec2(dot(cell, vec2(81.7, 251.3)), dot(cell, vec2(147.1, 93.1)));
	return fract(sin(keys + variation * 8.39) * 31871.31);
}

// First and second distances, plus the facet that owns this pixel.
vec4 mineral_cells(vec2 uv) {
	vec2 base = floor(uv);
	vec2 local = fract(uv);
	float first = 10.0;
	float second = 10.0;
	vec2 facet = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 seed = grain_seed(base + offset);
			vec2 delta = offset + 0.14 + seed * 0.72 - local;
			float d = dot(delta, delta);
			if (d < first) {
				second = first;
				first = d;
				facet = seed;
			} else {
				second = min(d, second);
			}
		}
	}
	return vec4(first, second - first, facet);
}

void fragment() {
	float silhouette = texture(TEXTURE, UV).a;
	vec2 uv = vec2(UV.x * aspect, UV.y);
	vec2 warp = vec2(sin(uv.y * 17.0), sin(uv.x * 20.0 + uv.y * 5.0)) * 0.032;
	vec2 field = (uv + warp) * 17.0 + vec2(3.8, 2.1);
	vec4 cells = mineral_cells(field);
	float source = distance(uv, vec2(aspect * 0.48, 0.68));
	float bands = sin(uv.x * 20.0 + uv.y * 13.0) * sin(uv.y * 19.0 - 2.3);
	float irregularity = sin(UV.x * 38.0 + UV.y * 23.0) * 0.012 + (cells.z - 0.5) * 0.12;
	float front = source + irregularity - growth * 0.94;
	float surface = 1.0 - smoothstep(-0.004, 0.037, front);
	float seam = 1.0 - smoothstep(0.018, 0.085, cells.y);
	float front_veins = 1.0 - smoothstep(0.045, 0.119, abs(front));
	float liquid = 1.0 - smoothstep(0.28, 0.88, growth);
	float breath = mix(0.38, 0.5 + 0.5 * sin(elapsed * 2.4 - source * 17.0), liquid);
	float crust = surface * smoothstep(0.19, 0.58, growth * 0.64 - source * 0.57
		+ cells.w * 0.15 + bands * 0.32);
	float core = smoothstep(0.15, 0.67, growth) * surface;

	vec3 stain = vec3(0.26, 0.13, 0.045);
	vec3 ore_dark = vec3(0.30, 0.16, 0.051);
	vec3 ore_bright = vec3(0.84, 0.57, 0.26);
	vec3 edge = vec3(0.97, 0.76, 0.44);
	float plane = fract(cells.z * 2.9 + cells.w * 5.1);
	vec3 ore = mix(ore_dark, ore_bright, smoothstep(0.04, 0.97, plane));
	ore = mix(ore, ore * 0.67, step(0.0, sin((field.x + field.y * 0.4) * 12.0)) * 0.16);
	ore = mix(ore, ore_dark * 0.52, seam * core * 0.87);
	float active_seam = seam * max(front_veins, surface * liquid * 0.65)
		* (0.35 + breath * 0.65) * (1.0 - core * 0.38);
	float alpha = max(max(surface * 0.27, crust * 0.96), active_seam);
	vec3 ink = mix(stain, ore, crust);
	ink = mix(ink, edge, active_seam * 0.94);
	float onset = smoothstep(0.004, 0.075, growth);
	COLOR = vec4(ink, silhouette * alpha * onset);
}
