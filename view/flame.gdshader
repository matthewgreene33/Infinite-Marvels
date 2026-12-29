shader_type spatial;
// One tongue of fire: it stands on its foot, turns to the camera, and licks upward.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;
#include "res://view/noise.gdshaderinc"

varying float seed;
varying float strength;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	strength = INSTANCE_CUSTOM.y;
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.4));      // or it looks flat from high above
	vec3 world = foot + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float h = 1.0 - UV.y;
	float n = fbm(vec2(UV.x * 3.0 + seed * 17.0, h * 2.6 - TIME * 2.2 + seed * 9.0));
	float m = fbm(vec2(UV.x * 6.0 - seed * 5.0, h * 5.0 - TIME * 3.6));
	float x = (UV.x - 0.5) * 2.0 + (n - 0.5) * 1.3 * h + sin(TIME * 3.0 + seed * 20.0 + h * 4.0) * 0.12 * h;
	float width = pow(max(1.0 - h, 0.0), 0.65) * smoothstep(-0.05, 0.22, h) * 0.95;
	float d = abs(x) / max(width, 0.001);
	float body = smoothstep(1.1, 0.45, d) * smoothstep(1.0, 0.45, h + (m - 0.5) * 1.0);
	float heat = (1.0 - d * 0.75) * (1.0 - h * 1.05) + (n - 0.5) * 0.7;
	vec3 col = mix(vec3(0.32, 0.006, 0.0), vec3(1.0, 0.13, 0.0), smoothstep(0.0, 0.3, heat));
	col = mix(col, vec3(1.0, 0.48, 0.015), smoothstep(0.3, 0.6, heat));
	col = mix(col, vec3(1.0, 0.86, 0.36), smoothstep(0.62, 0.95, heat));
	ALBEDO = col * (1.05 + 0.55 * smoothstep(0.35, 0.8, heat));       // the hot middle blooms
	ALPHA = clamp(body * strength, 0.0, 1.0) * 0.93;
}
