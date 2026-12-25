shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// Streaks fill a box around whatever the camera looks at. VERTEX holds each streak's place in the box, 0 to 1.
uniform vec3 middle;
uniform vec3 span = vec3(60.0, 40.0, 60.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float slant = 0.12;
uniform vec4 tint : source_color = vec4(0.8, 0.88, 1.0, 0.4);
uniform vec4 under[8];      // roofs we look through: from x, from z, to x, to z
uniform float high[8];
varying float fade;

void vertex() {
	vec3 low = middle - span * vec3(0.5, 0.0, 0.5);
	vec3 p = VERTEX * span;
	float fall = TIME * span.y * (1.3 + VERTEX.x * 0.5);
	p.y -= fall;
	p.x += fall * slant;
	p = low + mod(p - low, span);
	vec3 along = normalize(vec3(-slant, 1.0, 0.0));
	vec3 across = normalize(cross(along, CAMERA_POSITION_WORLD - p));
	p += along * (UV.y - 0.5) * span.y * 0.05 + across * (UV.x - 0.5) * span.y * 0.0016;
	fade = step(UV2.x, amount) * smoothstep(0.0, 0.1, (p.y - low.y) / span.y) * smoothstep(0.1, 0.35, distance(p, CAMERA_POSITION_WORLD) / span.y);
	for (int i = 0; i < 8; i++) {
		if (p.y < high[i] && p.x > under[i].x && p.x < under[i].z && p.z > under[i].y && p.z < under[i].w) fade = 0.0;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * fade;
}
