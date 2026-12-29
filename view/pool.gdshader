shader_type spatial;
// Soft pools of light under the street lamps.
render_mode fog_disabled, unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float night = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.66, 0.3) * night * 0.6 * pow(max(0.0, 1.0 - r), 1.6);
}
