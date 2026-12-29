shader_type spatial;
render_mode depth_draw_never, cull_back;
// A puff of dust: see-through, soft at the edges.
instance uniform float thick : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(OUTPUT_IS_SRGB ? 1.0 : 2.2));
	ALPHA = thick * 0.6 * smoothstep(0.1, 0.75, abs(dot(NORMAL, VIEW)));
	ROUGHNESS = 1.0;
}
