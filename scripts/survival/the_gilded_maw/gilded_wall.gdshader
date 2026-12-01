shader_type spatial;
render_mode cull_back, diffuse_lambert;

uniform vec3 soot : source_color = vec3(0.082, 0.052, 0.026);
uniform vec3 old_gold : source_color = vec3(0.58, 0.34, 0.07);
uniform float pulse = 0.0;
varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz * 1.7 + vec2(world_pos.y * 0.77, world_pos.y * 1.31);
	float rubble = hash21(floor(p * 2.0));
	float broken_course = abs(fract((p.x + rubble * 0.42) * 0.53) - 0.5);
	float cracked = 1.0 - smoothstep(0.018, 0.075, broken_course);
	float bruise = hash21(floor(p * 0.65)) * 0.42;
	float vein = pow(max(0.0, sin(p.x * 2.1 + sin(p.y * 1.4) * 2.4)), 18.0);
	float glint = clamp(cracked * 0.24 + vein * (0.18 + 0.08 * sin(pulse)), 0.0, 0.34);
	ALBEDO = mix(soot * (0.88 + bruise), old_gold, glint);
	ROUGHNESS = 0.92;
}
