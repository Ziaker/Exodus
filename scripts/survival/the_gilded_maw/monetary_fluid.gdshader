shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform vec4 mineral : source_color = vec4(1.0);
uniform vec4 mineral_glow : source_color = vec4(1.0);
uniform sampler2D mineral_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool textured = false;
uniform bool course_uses_uv2 = false;
uniform float mineral_metallic;
uniform float mineral_roughness;
uniform float glow;
uniform float grain;
uniform float turbulence;
uniform float flow_phase;

float cell(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float low = mix(mix(cell(i), cell(i + vec3(1, 0, 0)), f.x),
		mix(cell(i + vec3(0, 1, 0)), cell(i + vec3(1, 1, 0)), f.x), f.y);
	float high = mix(mix(cell(i + vec3(0, 0, 1)), cell(i + vec3(1, 0, 1)), f.x),
		mix(cell(i + vec3(0, 1, 1)), cell(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(low, high, f.z);
}

void fragment() {
	vec2 course = course_uses_uv2 ? UV2 : UV;
	float angle = (1.0 - course.y + flow_phase) * TAU;
	vec3 ring = vec3(course.x, sin(angle), cos(angle)) * grain;
	float bands = mix(value_noise(ring), value_noise(ring * 2.0), turbulence);
	float footprint = max(length(dFdx(ring)), length(dFdy(ring)));
	bands = mix(bands, 0.5, smoothstep(0.5, 1.0, footprint));
	ALBEDO = mineral.rgb * (textured ? texture(mineral_texture, UV).rgb : vec3(1.0));
	EMISSION = mineral_glow.rgb * (glow * bands);
	METALLIC = mineral_metallic;
	ROUGHNESS = mineral_roughness;
}
