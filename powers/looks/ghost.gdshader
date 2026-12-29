shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always;
uniform vec3 colour : source_color = vec3(0.4, 0.8, 1.0);
uniform float left = 0.5;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(COLOR.rgb * colour, colour, 0.65) * (1.0 + edge);
	ALPHA = clamp(left * (0.55 + 0.6 * edge), 0.0, 1.0);
}
