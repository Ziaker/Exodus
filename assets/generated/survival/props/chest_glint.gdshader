shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 ink : source_color;
uniform int points = 4;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float sector = TAU / float(points);
	float angle = mod(atan(p.y, p.x) + sector * 0.5, sector) - sector * 0.5;
	float axis = radius * cos(angle);
	float cross_axis = abs(radius * sin(angle));
	float taper = max(1.0 - axis, 0.0);
	float ray = (1.0 - smoothstep(0.025, 0.16 * taper + 0.026, cross_axis)) * smoothstep(0.0, 0.38, taper);
	float center = exp(-radius * radius * 62.0);
	float halo = exp(-radius * radius * 8.0) * 0.08;
	ALBEDO = ink.rgb;
	ALPHA = clamp(max(ray, center) + halo, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, radius));
}
