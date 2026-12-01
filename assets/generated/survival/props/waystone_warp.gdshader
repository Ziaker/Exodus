shader_type canvas_item;
// D-146: transição do waystone — clarão ciano com ondulação da tela (placeholder; o visual é do criador).
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.43, 0.85, 1.0, 1.0);
uniform float time_s = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	float r = length(c);
	float wave = sin(r * 48.0 - time_s * 18.0) * 0.018 * strength;
	uv += normalize(c + vec2(0.0001)) * wave;
	vec3 base = texture(screen_tex, uv).rgb;
	float glow = strength * (0.55 + 0.45 * (1.0 - smoothstep(0.0, 0.75, r)));
	COLOR = vec4(mix(base, tint.rgb, clamp(glow, 0.0, 1.0)), 1.0);
}
