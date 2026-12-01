shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform vec3 ash : source_color = vec3(0.068, 0.043, 0.022);
uniform vec3 tarnish : source_color = vec3(0.46, 0.27, 0.055);
uniform float pulse = 0.0;
varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.45));
	p += dot(p, p + 23.43);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float cell = hash21(floor(p * 1.35));
	float seam_x = 1.0 - smoothstep(0.015, 0.055, abs(fract(p.x * 0.5 + cell * 0.11) - 0.5));
	float seam_y = 1.0 - smoothstep(0.015, 0.055, abs(fract(p.y * 0.5 - cell * 0.09) - 0.5));
	float seam = max(seam_x, seam_y);
	float stain = hash21(floor(p * 0.42)) * 0.32;
	float sick_glow = seam * (0.20 + 0.045 * sin(pulse * 0.73 + p.x));
	ALBEDO = mix(ash * (0.92 + stain), tarnish, sick_glow);
	ROUGHNESS = 0.98;
}
