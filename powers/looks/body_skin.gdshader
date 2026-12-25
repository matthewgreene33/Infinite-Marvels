shader_type spatial;
// A person's own colours, with what a power does to their body: metal, frost, soot, a held-by-the-mind edge, or half gone.
// Everything spreads outward from `origin`, so it can start where the blow landed.
uniform vec3 origin;
uniform float metal = 0.0;       // metres it has spread
uniform float ice = 0.0;
uniform float soot = 0.0;
uniform float held : hint_range(0.0, 1.0) = 0.0;
uniform vec3 held_colour : source_color = vec3(0.7, 0.3, 1.0);
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform vec3 gone_colour : source_color = vec3(0.3, 0.95, 0.7);
// A body made of something else: its two colours, how much of it glows, how much of it is holes, how fast it streams and which way, and how it sways.
uniform float made : hint_range(0.0, 1.0) = 0.0;
uniform vec3 made_a : source_color = vec3(1.0);
uniform vec3 made_b : source_color = vec3(0.5);
uniform float made_glow = 0.0;
uniform float made_holes = 0.0;
uniform float made_edge = 0.0;
uniform float made_grain = 10.0; // pieces to the metre
uniform vec3 made_flow = vec3(0.0);
uniform float made_sway = 0.0;
uniform float clock = 0.0;
uniform vec3 hole_at;
uniform float hole = 0.0;        // metres. Where something is going through.
uniform float stone = -100.0;   // turned to stone up to this height in the world
uniform float heat = 0.0;        // how white the spreading edge glows
varying vec3 at;
varying float kind;

float speck(vec3 p) { return fract(sin(dot(floor(p), vec3(12.9, 78.2, 37.7))) * 43758.5); }

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = COLOR.a;
	if (made > 0.0 && made_sway > 0.0) {
		vec3 push = vec3(sin(at.y * 9.0 + clock * 6.0), 0.0, cos(at.y * 8.0 + clock * 5.0)) * made_sway * made;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	}
}

void fragment() {
	float g = OUTPUT_IS_SRGB ? 1.0 : 2.2;
	vec3 col = pow(COLOR.rgb, vec3(g));
	float far = distance(at, origin) + (speck(at * 14.0) - 0.5) * 0.12;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	vec3 light = kind < 0.25 ? col * 0.8 : vec3(0.0);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	if (metal > far) {
		// Polished steel: it mirrors a pale sky, a dark skyline and the street, and a bright streak runs over it as it moves.
		vec3 r = reflect(eye, n);
		r.xz += (at.xz - origin.xz) * 0.35;
		float up = r.y + (at.y - origin.y) * 0.25;
		vec3 mirror = mix(vec3(0.20, 0.22, 0.26), vec3(0.66, 0.74, 0.82), smoothstep(-0.05, 0.12, up));
		mirror = mix(mirror, vec3(0.10, 0.12, 0.16), smoothstep(0.1, 0.0, abs(up - 0.02)));
		mirror = mix(mirror, vec3(0.97, 0.99, 1.0), smoothstep(0.86, 0.97, sin(r.x * 3.0 + r.z * 2.0 + up * 4.0)));
		float shade = dot(col, vec3(0.333));
		col = pow(mirror * mix(0.72, 1.0, clamp(shade * 2.0, 0.0, 1.0)), vec3(g));
		light = col * 0.35;
		ROUGHNESS = 0.3;
		SPECULAR = 0.9;
		light += vec3(1.0, 0.72, 0.4) * smoothstep(0.1, 0.0, metal - far) * heat;
	}
	if (soot > far) col = mix(col, vec3(0.012), 0.72 + 0.2 * speck(at * 9.0));
	if (ice > far) {
		vec3 frost = pow(mix(vec3(0.62, 0.84, 0.97), vec3(0.95, 0.99, 1.0), speck(at * 11.0) * 0.6 + edge), vec3(g));
		col = mix(col, frost, 0.82);
		light = frost * (0.16 + 0.5 * edge);
		ROUGHNESS = 0.25;
		SPECULAR = 0.7;
	}
	if (made > 0.0) {
		vec3 run = (at + made_flow * clock) * made_grain;
		float bit = speck(run);
		float big = speck(run * 0.37 + 3.0);
		if (made_holes * made > 0.0 && mix(bit, big, 0.5) < made_holes * made) discard;
		float shade = dot(col, vec3(0.333));
		vec3 stuff = mix(made_a, made_b, clamp(bit * 0.6 + big * 0.5 - 0.15, 0.0, 1.0)) * mix(0.75, 1.15, smoothstep(0.0, 0.5, shade));
		col = mix(col, stuff, made);
		light = mix(light, stuff * made_glow * (0.55 + 0.9 * bit), made) + made_a * edge * made_edge * made;
		ROUGHNESS = 0.6;
	}
	if (hole > 0.0) {
		float gap = distance(at, hole_at) - hole * (0.8 + 0.4 * speck(at * 12.0));
		if (gap < 0.0) discard;
	}
	if (at.y + (speck(at * 12.0) - 0.5) * 0.16 < stone) {
		col = pow(vec3(0.5, 0.49, 0.47) * mix(0.78, 1.08, speck(at * 16.0)) * mix(0.85, 1.15, dot(col, vec3(0.333))), vec3(g));
		light = vec3(0.0);
	}
	light += pow(held_colour, vec3(g)) * held * (0.12 + 1.6 * edge);
	if (gone > 0.0) {
		float left = speck(at * 13.0) * 0.8 + 0.2 * speck(at * 29.0);
		if (left < gone) discard;
		light += pow(gone_colour, vec3(g)) * smoothstep(0.25, 0.0, left - gone) * 2.0 + pow(gone_colour, vec3(g)) * gone;
	}
	ALBEDO = col;
	EMISSION = light;
}
