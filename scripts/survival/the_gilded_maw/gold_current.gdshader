shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform vec4 gold : source_color = vec4(0.65, 0.37, 0.12, 1.0);
uniform bool breaker = false;
uniform float shore_x = 20.0;
uniform bool ascending = false;
uniform vec2 fountain_axis;
uniform float fountain_origin_y;
uniform float fountain_speed;
uniform float fountain_time;
uniform bool use_mineral_texture = false;
uniform sampler2D mineral_texture : source_color, filter_linear_mipmap;
uniform vec4 mineral_emission : source_color;
uniform float mineral_metallic;
uniform float mineral_roughness;

varying vec2 surface_position;
varying float authored_height;

vec2 channel_position(vec3 position) {
	if (ascending) {
		return vec2(length(position.xz - fountain_axis), position.y - fountain_origin_y);
	}
	return vec2(abs(position.x - shore_x), position.z);
}

float swell(vec2 position, float time) {
	float long_wave = sin(dot(position, vec2(0.84, 0.52)) - time * 1.20);
	float cross_wave = sin(dot(position, vec2(-0.51, 1.38)) - time * 1.62);
	return long_wave * 0.72 + cross_wave * 0.28;
}

void vertex() {
	surface_position = channel_position(VERTEX);
	authored_height = VERTEX.y;
	float wave = swell(surface_position, TIME);
	if (!ascending && breaker) {
		// Follow the sculpted lip as it rolls, leaving the submerged edge in place.
		float lip = smoothstep(0.04, 2.8, VERTEX.y);
		float roll = dot(surface_position, vec2(0.43, 0.92)) - TIME * 2.05;
		VERTEX.y = min(VERTEX.y, 0.0) + lip * (0.89 + 0.29 * sin(roll)) + 0.10 * wave;
		VERTEX.x += sign(VERTEX.x - shore_x) * lip * 0.69 * cos(roll);
		VERTEX.z += lip * 0.31 * sin(roll);
	} else if (!ascending) {
		float offshore = smoothstep(17.5, 22.0, surface_position.x);
		VERTEX.y += mix(0.08, 0.15, offshore) + wave * mix(0.09, 0.28, offshore);
	}
}

void fragment() {
	// Advect coarse reflected bands and the finer veins in the same direction.
	// Independent wavelengths shear the veins between swells.
	vec2 bed = surface_position;
	float flow_time = ascending ? fountain_time : TIME;
	vec2 velocity = ascending ? vec2(0.0, fountain_speed) : vec2(0.61, 1.16);
	vec2 drift = bed - velocity * flow_time;
	float shear = sin(dot(drift, vec2(0.32, -0.92))) * 0.72
		+ sin(dot(drift, vec2(0.69, 0.54))) * 0.28;
	float stripe = dot(drift, vec2(1.11, 1.72)) + shear * 1.25;
	float backwash = dot(drift, vec2(-2.06, 2.47)) + shear * 1.61;
	float broad = 0.5 + 0.5 * swell(bed, flow_time);
	float bright = smoothstep(0.58, 0.98, 0.5 + 0.5 * sin(stripe));
	float fine_vein = smoothstep(0.70, 0.99, 0.5 + 0.5 * sin(backwash));
	float detail = 1.0 - smoothstep(0.80, 2.2, fwidth(backwash));
	float reflection = bright * (0.22 + 0.39 * broad)
		+ fine_vein * detail * (0.12 + 0.21 * bright);
	if (breaker) {
		reflection += smoothstep(0.28, 2.25, authored_height) * (0.085 + 0.10 * broad);
	}
	vec3 steel_gold = mix(gold.rgb * 0.47, gold.rgb * 1.38, broad * 0.65 + bright * 0.35);
	vec3 molten_ridge = vec3(1.0, 0.70, 0.26) * reflection;
	if (ascending) {
		vec3 mineral = use_mineral_texture ? texture(mineral_texture, UV).rgb : vec3(1.0);
		ALBEDO = gold.rgb * mineral;
		EMISSION = mineral_emission.rgb + molten_ridge * 0.53;
		METALLIC = mineral_metallic;
		ROUGHNESS = mineral_roughness;
	} else {
		ALBEDO = steel_gold;
		EMISSION = steel_gold * 0.18 + molten_ridge * 0.53;
		METALLIC = 0.28;
		ROUGHNESS = mix(0.69, 0.38, bright);
	}
}
