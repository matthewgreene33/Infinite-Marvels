shader_type spatial;
// Flat colour from the vertices. Windows light up at night, neon always glows.
uniform float night : hint_range(0.0, 1.0) = 0.0;
instance uniform float awake : hint_range(0.0, 1.0) = 1.0;   // 0 when nobody is up inside
instance uniform float sheltered = 0.0;           // inside a building no snow falls
uniform float white : hint_range(0.0, 1.0) = 0.0;   // snow on whatever faces the sky
uniform float wet : hint_range(0.0, 1.0) = 0.0;
instance uniform float thins : hint_range(0.0, 1.0) = 0.0;   // 1 for trees, lamps and walls, which must not hide a fight
instance uniform float indoors : hint_range(0.0, 1.0) = 0.0; // 1 for floors and furniture, which stay dry
uniform float clear_to = 0.0;     // metres from the camera within which they fade away
instance uniform float ghost : hint_range(0.0, 1.0) = 0.0;   // thinned out, for a big body in front of somebody
uniform vec3 clear_at = vec3(0.0);   // whoever is being watched: nothing that thins may stand between them and the camera
varying float kind;
varying vec3 at;
varying float side;
varying vec3 facing;

// 1 on a joint between bricks or slabs. It fades out before it gets too fine to draw.
float joint(float u, float wide) {
	float soft = fwidth(u);
	float off = abs(fract(u) - 0.5);
	return smoothstep(0.5 - wide - soft, 0.5 - wide + soft * 0.5, off) * (1.0 - smoothstep(0.25, 0.7, soft));
}

float speck(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(speck(i), speck(i + vec2(1.0, 0.0)), f.x), mix(speck(i + vec2(0.0, 1.0)), speck(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much lighter or darker the surface is here.
float surface(float what) {
	float flatness = abs(facing.y);
	vec3 along = flatness > 0.95 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), facing));
	vec2 p = vec2(dot(at, along), flatness > 0.95 ? at.z : at.y / sqrt(1.0 - flatness * flatness));
	float close = 1.0 - smoothstep(0.3, 1.2, length(fwidth(p)) * 4.0);
	if (what > 0.925) {        // bricks
		vec2 b = vec2(p.x / 0.62, p.y / 0.24);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		return 1.0 + (speck(b) - 0.5) * 0.16 * close - 0.2 * max(joint(b.x, 0.03), joint(b.y, 0.07));
	} else if (what > 0.875) { // boards
		float b = p.y / 0.32;
		return 1.0 + (fract(b) - 0.5) * 0.08 * close - 0.24 * joint(b, 0.05);
	} else if (what > 0.825) { // roof tiles, each row darker toward its lower edge
		vec2 b = vec2(p.x / 0.5, p.y / 0.42);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		return 1.0 + ((speck(b) - 0.5) * 0.18 + (fract(b.y) - 0.5) * 0.14) * close - 0.16 * max(joint(b.x, 0.03), joint(b.y, 0.06));
	} else if (what > 0.785) { // paving slabs
		vec2 b = p / 1.0;
		return 1.0 + (speck(b) - 0.5) * 0.07 * close - 0.13 * max(joint(b.x, 0.02), joint(b.y, 0.02));
	}
	return 0.93 + 0.1 * grain(p * 0.35) + 0.05 * (grain(p * 2.3) - 0.5) + 0.07 * (speck(p * 7.0) - 0.5) * close;
}

void vertex() {
	kind = COLOR.a;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = 1.0 - abs(NORMAL.y);
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (ghost > 0.0 && ghost > fract(dot(floor(mod(FRAGCOORD.xy, 4.0)), vec2(0.25, 0.5625)) + 0.03)) discard;
	if (thins > 0.5 && clear_to > 0.0 && at.y > 0.35) {
		float seen = smoothstep(clear_to * 0.8, clear_to, distance(at, CAMERA_POSITION_WORLD));
		vec2 dot_at = floor(mod(FRAGCOORD.xy, 4.0));
		if (clear_at != vec3(0.0)) {      // floors and roofs stay whole
			vec3 sight = clear_at - CAMERA_POSITION_WORLD;
			float along = dot(at - CAMERA_POSITION_WORLD, normalize(sight));
			if (along < length(sight) - 0.8 && abs(facing.y) < 0.9) seen = min(seen, smoothstep(1.3, 2.4, length(at - CAMERA_POSITION_WORLD - normalize(sight) * along)) * 0.8 + 0.2);
		}
		if (seen < fract(dot(dot_at, vec2(0.25, 0.5625)) + 0.03)) discard;
	}
	vec3 col = pow(COLOR.rgb, vec3(OUTPUT_IS_SRGB ? 1.0 : 2.2));
	// Walls darken a little where they meet the ground.
	col *= mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 2.6, at.y)), side);
	if (kind > 0.76 && kind < 0.975) col *= surface(kind);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	float soak = wet * (1.0 - side) * (1.0 - indoors);   // rain darkens whatever faces the sky, and makes it shine
	ALBEDO *= 1.0 - 0.3 * soak;
	ROUGHNESS = mix(0.95, 0.4, soak);
	SPECULAR = mix(0.1, 0.5, soak);
	float up_here = white * (1.0 - max(sheltered, indoors)) * smoothstep(0.45, 0.8, facing.y) * step(0.75, kind);
	ALBEDO = mix(ALBEDO, vec3(0.83, 0.88, 0.95), up_here * 0.92);
	if (kind < 0.25) {
		EMISSION = col * mix(0.7, 2.2, night);
	} else if (kind < 0.75) {
		ROUGHNESS = 0.35;
		SPECULAR = 0.5;
		float lit = step(0.001, UV.x);
		vec3 warm = mix(vec3(1.0, 0.62, 0.25), vec3(1.0, 0.8, 0.5), fract(UV.x * 17.0));
		EMISSION = warm * lit * night * awake * 1.5;
	}
}
