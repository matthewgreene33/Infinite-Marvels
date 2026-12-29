shader_type spatial;
// A rolling puff of smoke, lit orange from below while it is still close to the fire.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
#include "res://view/noise.gdshaderinc"

varying float seed;
varying float lit;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	lit = INSTANCE_CUSTOM.y;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV - 0.5;
	float n = fbm(UV * 3.5 + vec2(seed * 31.0, TIME * 0.35));
	float m = fbm(UV * 7.0 - vec2(TIME * 0.5, seed * 11.0));
	float r = length(p) * 2.0 + (n - 0.5) * 1.3 + (m - 0.5) * 0.5;
	vec3 col = COLOR.rgb * (0.7 + 0.6 * n + 0.35 * (0.5 - UV.y));
	col += vec3(0.75, 0.16, 0.01) * lit * smoothstep(0.25, 1.0, UV.y) * (0.6 + 0.4 * m);
	ALBEDO = col;
	ALPHA = smoothstep(1.0, 0.35, r) * COLOR.a;
}
