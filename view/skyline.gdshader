shader_type spatial;
// The rest of the city: scenery only, drawn plain so the living district stands out.
// Blocks between the camera and the district sink, so they never hide it.
uniform float night = 0.0;
uniform vec3 sky : source_color = vec3(0.6, 0.8, 0.9);
uniform vec2 focus;
uniform vec2 toward_camera;
varying float up;
varying vec3 at;
varying float luck;

void vertex() {
	float side = dot(UV2 - focus, toward_camera);
	float rise = 1.0 - smoothstep(-70.0, 10.0, side);
	VERTEX.y = max(VERTEX.y, 0.0) * mix(0.04, 1.0, rise) + min(VERTEX.y, 0.0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y;
	luck = UV.x;
}

void fragment() {
	ALBEDO = mix(pow(COLOR.rgb, vec3(OUTPUT_IS_SRGB ? 1.0 : 2.2)), sky, 0.22);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (up < 0.5) {
		vec2 cell = vec2((at.x + at.z) / 3.0, at.y / 3.4);
		vec2 f = fract(cell);
		float pane = step(0.28, f.x) * step(f.x, 0.72) * step(0.3, f.y) * step(f.y, 0.75);
		float r = fract(sin(dot(floor(cell), vec2(12.99, 78.23)) + luck * 91.0) * 43758.5);
		ALBEDO *= 1.0 - pane * 0.18;
		EMISSION = vec3(1.0, 0.68, 0.32) * pane * step(0.62, r) * night * 0.75;
	}
}
