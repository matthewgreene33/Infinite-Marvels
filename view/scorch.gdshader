shader_type spatial;
// Burnt ground: black, with embers that still breathe while the building burns.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
#include "res://view/noise.gdshaderinc"

varying float seed;
varying float hot;
varying vec2 at;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	hot = INSTANCE_CUSTOM.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float n = fbm(at * 1.7);
	float crack = smoothstep(0.045, 0.0, abs(fbm(at * 3.1 + 5.0) - 0.5));
	float breathe = 0.55 + 0.45 * sin(TIME * 2.3 + n * 25.0 + seed * 7.0);
	ALBEDO = mix(vec3(0.012, 0.009, 0.008), vec3(0.075, 0.062, 0.055), n) + vec3(1.6, 0.3, 0.01) * crack * breathe * hot * smoothstep(0.45, 0.7, n);
	ALPHA = smoothstep(1.25, 0.6, r + (n - 0.5) * 0.9) * 0.94;
}
