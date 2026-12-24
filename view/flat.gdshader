shader_type spatial;
// Flat colour from the vertices. Windows light up at night, neon always glows.
uniform float night : hint_range(0.0, 1.0) = 0.0;
instance uniform float awake : hint_range(0.0, 1.0) = 1.0;   // 0 when nobody is up inside
uniform float wet : hint_range(0.0, 1.0) = 0.0;
varying float kind;
varying vec3 at;
varying float side;

void vertex() {
	kind = COLOR.a;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = 1.0 - abs(NORMAL.y);
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(OUTPUT_IS_SRGB ? 1.0 : 2.2));
	// Walls darken a little where they meet the ground.
	col *= mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 2.6, at.y)), side);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	float soak = wet * (1.0 - side);   // rain darkens whatever faces the sky, and makes it shine
	ALBEDO *= 1.0 - 0.3 * soak;
	ROUGHNESS = mix(0.95, 0.4, soak);
	SPECULAR = mix(0.1, 0.5, soak);
	if (kind < 0.25) {
		EMISSION = col * mix(0.7, 2.2, night);
	} else if (kind < 0.75) {
		ROUGHNESS = 0.35;
		SPECULAR = 0.5;
		float lit = step(UV.x, 0.55) * step(0.001, UV.x);
		vec3 warm = mix(vec3(1.0, 0.62, 0.25), vec3(1.0, 0.8, 0.5), fract(UV.x * 17.0));
		EMISSION = warm * lit * night * awake * 1.5;
	}
}
