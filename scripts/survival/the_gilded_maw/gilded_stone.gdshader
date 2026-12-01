shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 tone : source_color = vec4(0.45, 0.41, 0.37, 1.0);
uniform bool metal = false;
uniform bool floor_slabs = false;
uniform bool glowing = false;
varying vec3 world;
varying vec3 world_normal;

float hash_point(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	float a = mix(hash_point(i), hash_point(i + vec3(1, 0, 0)), f.x);
	float b = mix(hash_point(i + vec3(0, 1, 0)), hash_point(i + vec3(1, 1, 0)), f.x);
	float c = mix(hash_point(i + vec3(0, 0, 1)), hash_point(i + vec3(1, 0, 1)), f.x);
	float d = mix(hash_point(i + vec3(0, 1, 1)), hash_point(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float weather = grain(world * 5.0) * 0.62 + grain(world * 24.0) * 0.38;
	float stain = mix(0.37, 1.23, weather);
	if (floor_slabs) {
		vec2 slabs = world.xz * vec2(2.1, 1.65) + vec2(weather * 0.07);
		slabs.x += floor(slabs.y) * 0.43;
		vec2 edge = abs(fract(slabs) - 0.5);
		stain *= mix(0.46, 1.0, 1.0 - smoothstep(0.43, 0.50, max(edge.x, edge.y)));
		stain *= mix(0.68, 1.25, hash_point(vec3(floor(slabs), 1.0)));
	} else if (!metal && abs(world_normal.y) < 0.25) {
		float along = abs(world_normal.x) > 0.5 ? world.z : world.x;
		vec2 courses = vec2(along * 1.6, world.y * 4.4) + vec2(weather * 0.12);
		courses.x += floor(courses.y) * 0.47;
		vec2 edge = abs(fract(courses) - 0.5);
		stain *= mix(0.52, 1.0, 1.0 - smoothstep(0.44, 0.50, max(edge.x, edge.y)));
		stain *= mix(0.75, 1.24, hash_point(vec3(floor(courses), 2.0)));
	}
	ALBEDO = tone.rgb * stain;
	METALLIC = metal ? 0.32 : 0.0;
	ROUGHNESS = mix(0.72, 0.98, weather);
	EMISSION = glowing ? tone.rgb * (0.26 + 0.26 * weather) : tone.rgb * 0.085;
}
