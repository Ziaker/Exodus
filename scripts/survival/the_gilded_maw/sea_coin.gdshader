shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform vec4 amber : source_color = vec4(0.73, 0.34, 0.06, 1.0);
uniform vec4 polished : source_color = vec4(1.0, 0.80, 0.29, 1.0);

void fragment() {
	vec3 reflection = normalize(VIEW + vec3(-0.46, 0.68, 0.30));
	float face = abs(dot(normalize(NORMAL), reflection));
	float gleam = smoothstep(0.26, 0.87, face);
	ALBEDO = mix(amber.rgb, polished.rgb, gleam);
	EMISSION = mix(amber.rgb * 0.42, polished.rgb * 0.89, gleam);
	METALLIC = 0.49;
	ROUGHNESS = 0.28;
}
