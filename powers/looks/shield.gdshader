shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never, unshaded;
// A clear, faceted shell. It is hardly there until something hits it: then the light runs over it from that spot.
uniform vec3 colour : source_color = vec3(0.35, 0.7, 1.0);
uniform float thick = 0.5;       // how much of it shows when nothing happens
uniform float grown = 1.0;       // 0 to 1, from the ground up
uniform vec3 hit_at;
uniform float hit_age = 9.0;     // seconds since the last blow
uniform float hit_hard = 1.0;
varying vec3 at;
varying vec3 own;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = VERTEX;
}

void fragment() {
	float g = OUTPUT_IS_SRGB ? 1.0 : 2.2;
	vec3 flat_n = normalize(cross(dFdx(at), dFdy(at)));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float edge = pow(1.0 - abs(dot(flat_n, eye)), 2.0);
	float line = 1.0 - smoothstep(0.0, 0.035, min(COLOR.r, min(COLOR.g, COLOR.b)));       // the seams between the facets
	float facet = fract(sin(dot(floor(flat_n * 7.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
	float far = distance(at, hit_at);
	float ring = smoothstep(0.35, 0.0, abs(far - hit_age * 5.0)) * exp(-hit_age * 3.5) * hit_hard;
	float spot = smoothstep(0.7, 0.0, far) * exp(-hit_age * 5.0) * hit_hard;
	float low = smoothstep(0.0, 0.12, grown * 2.2 - (own.y + 1.1));
	float a = (0.07 + 0.09 * facet + 0.4 * edge + 0.3 * line) * thick + ring * 0.75 + spot * 0.85;
	ALBEDO = pow(mix(colour, vec3(1.0), clamp(ring * 0.5 + spot + line * 0.2, 0.0, 0.9)), vec3(g));
	ALPHA = clamp(a, 0.0, 0.92) * low;
}
