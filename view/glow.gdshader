shader_type spatial;
// The light a fire throws on the ground round it.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb;
	ALPHA = pow(clamp(1.0 - r, 0.0, 1.0), 1.8) * COLOR.a;
}
