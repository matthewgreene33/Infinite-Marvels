shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Moves every piece of a power look. One draw call per layer, and nothing to compute on the processor.
// INSTANCE_CUSTOM holds three fixed random numbers and the number of the piece.
uniform float age;
uniform float life = 0.0;    // 0 stays on
uniform float wait = 0.0;
uniform float period = 1.0;
uniform bool once = false;   // all pieces together, instead of a steady flow
uniform int mode;
uniform int turn;
uniform vec3 from;
uniform vec3 to;
uniform float radius;
uniform float tall;
uniform float piece = 1.0;
uniform float amount = 1.0;  // the last piece is only partly grown, so one more point always shows
uniform float total = 1.0;
uniform float spin = 0.0;
uniform float drop = 0.0;
uniform float arc = 0.0;
uniform float widen = 0.0;
uniform float jitter = 0.0;
uniform float wave = 0.0;
uniform float seed = 0.0;
uniform float lean = 0.0;
uniform float clear = 1.0;
uniform float nearer = 0.0;
uniform bool line = false;
uniform bool half = false;
uniform bool hoop = false;
uniform vec2 side;
uniform vec3 facing = vec3(1.0, 0.0, 0.0);
uniform vec3 ca;
uniform vec3 cb;
uniform vec3 cc;
uniform float bright = 1.0;
uniform float glow = 0.0;
varying float tone;
varying float facet;
varying float shown;

float rnd(float n) { return fract(sin(n * 78.233 + seed * 3.7) * 43758.5453); }

vec3 ball(float i, float n) {
	float y = 1.0 - 2.0 * (i + 0.5) / n;
	float a = i * 2.39996;
	return vec3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y));
}

vec3 knot(float i, float n) {
	float x = i / n;
	float ends = sin(x * PI);
	float beat = floor(age * 15.0);
	vec3 off = vec3(rnd(i + beat * 7.0), rnd(i + 31.0 + beat * 5.0), rnd(i + 57.0 + beat * 3.0)) - 0.5;
	vec3 p = mix(from, to, x) + off * jitter * 2.0 * ends;
	p.y += sin(x * 9.0 + age * 5.0 + seed) * wave * ends;
	p.z += cos(x * 7.0 + age * 4.0 + seed * 2.0) * wave * ends;
	return p;
}

vec3 place(float t, vec3 r, float i) {
	float a = r.x * TAU;
	if (mode == 0) return from + vec3(cos(a) * sqrt(r.y) * radius * (1.0 - 0.45 * t), t * tall * (0.6 + 0.4 * r.z), sin(a) * sqrt(r.y) * radius * (1.0 - 0.45 * t));
	if (mode == 1) return from + ball(i, total) * radius * (1.0 - pow(1.0 - t, 2.5)) * (0.6 + 0.4 * r.z) - vec3(0.0, drop * t * t, 0.0);
	if (mode == 2) return from + vec3(cos(a) * sqrt(r.y) * radius, (1.0 - t) * tall, sin(a) * sqrt(r.y) * radius);
	if (mode == 3) { float b = a + t * 9.0; return from + vec3(cos(b), 0.0, sin(b)) * radius * (0.35 + 0.65 * t) + vec3(0.0, t * tall, 0.0); }
	if (mode == 4) { vec3 d = ball(i, total); float b = t * 2.5; d.xz = mat2(vec2(cos(b), sin(b)), vec2(-sin(b), cos(b))) * d.xz; return from + d * radius * (1.0 - t * t); }
	if (mode == 5) return from + vec3(cos(i / total * TAU), 0.0, sin(i / total * TAU)) * radius * (1.0 - pow(1.0 - t, 2.0));
	if (mode == 6) {
		vec3 d = normalize(to - from + vec3(0.0001));
		vec3 x = normalize(cross(d, vec3(0.0, 1.0, 0.01)));
		vec3 y = cross(x, d);
		float w = radius * sqrt(r.y) * max(0.0, 1.0 + widen * t);
		return mix(from, to, t) + (x * cos(a) + y * sin(a)) * w + vec3(0.0, arc * 4.0 * t * (1.0 - t), 0.0);
	}
	if (mode == 8) {
		if (line) return from + vec3((r.y - 0.5) * 0.5, 0.0, (i / max(1.0, total - 1.0) * 2.0 - 1.0) * radius);
		float b = i * 2.39996;
		return from + vec3(cos(b), 0.0, sin(b)) * radius * sqrt((i + 0.5) / total);
	}
	if (mode == 9) { vec3 d = ball(i, total); if (half) d.y = abs(d.y); float b = age * spin; d.xz = mat2(vec2(cos(b), sin(b)), vec2(-sin(b), cos(b))) * d.xz; return from + d * vec3(1.0, half ? 1.0 : 1.15, 1.0) * radius; }
	if (mode == 10) { float b = i / total * TAU + age * spin; return from + vec3(cos(b) * radius, tall + sin(age * 3.0 + i * 1.7) * 0.05, sin(b) * radius); }
	if (mode == 11) return from + vec3(0.0, tall + sin(age * 3.0) * 0.06, 0.0);
	if (mode == 12) {
		float h = fract((i + 0.5) / total + age / period);
		if (side.x > 0.0) return from + facing * -(i + 1.0) * (side.x + side.y * piece) - vec3(0.0, 0.0, 0.1);
		return from + vec3(0.0, h * tall, 0.0);
	}
	if (mode == 13) return from + vec3(cos(a + age * 0.35), 0.0, sin(a + age * 0.35)) * sqrt(r.y) * radius + vec3(0.0, (r.z * 2.0 - 1.0) * tall + sin(age * 1.5 + r.x * 20.0) * 0.08, 0.0);
	return from;
}

mat3 stand_on(vec3 up) {
	vec3 y = normalize(up + vec3(0.00001, 0.0, 0.0));
	vec3 x = normalize(cross(y, abs(y.z) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0)));
	return mat3(x, y, cross(x, y));
}

void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	float i = INSTANCE_CUSTOM.w;
	float clock = age - wait;
	float cycle = max(abs(period) * 1.5, 1.2);
	if (once && life <= 0.0) clock = mod(clock, cycle);
	float t = once ? (clock - r.x * 0.12) / period : fract(clock / period + i * 0.61803);
	if (mode == 5 && hoop) t = fract(clock / period + i / total);
	if (mode == 6 && widen != 0.0 && radius == 0.0) t = fract(clock / period + i / total);
	float size = clamp(amount - i, 0.0, 1.0) * step(0.0, clock);
	if (life > 0.0) size *= 1.0 - smoothstep(life - 0.35, life - 0.02, age);
	if (once) size *= step(0.0, t) * step(t, 1.0);
	t = clamp(t, 0.0, 1.0);
	bool moves = mode <= 6;
	if (moves) size *= smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.6, 1.0, t));
	else size *= smoothstep(0.0, 0.25, clock + (life > 0.0 ? 0.0 : 1.0));
	vec3 p;
	vec3 v = VERTEX;
	mat3 b = mat3(1.0);
	if (mode == 7) {
		vec3 p0 = knot(i, total);
		vec3 p1 = knot(i + 1.0, total);
		p = (p0 + p1) * 0.5;
		b = stand_on(p1 - p0);
		v *= vec3(piece * size, distance(p0, p1) * 1.04, piece * size);
		tone = rnd(i) * 0.5;
	} else {
		p = place(t, r, i);
		float scale = piece * (0.65 + 0.7 * r.z);
		if (mode >= 10 && mode != 13) scale = piece;
		if (mode == 12) { scale = side.x > 0.0 ? radius : radius; v.y *= side.x > 0.0 ? 1.0 : max(piece, 1.0); }
		if (mode == 14) scale = radius * piece;
		if (hoop) { p = from; scale = radius * (0.08 + 0.92 * t); }
		if (mode == 6 && radius == 0.0) scale = piece * max(0.15, widen > 0.0 ? 0.4 + widen * t : 1.0 + widen * t * 0.7);
		if (turn == 0) {
			float s = age * (1.5 + 3.0 * r.y) * (mode == 13 || mode == 14 ? 0.25 : 1.0) + r.x * 20.0;
			b = stand_on(vec3(sin(s), cos(s * 0.7), cos(s) * 0.8));
		} else if (turn == 1) {
			float s = mode == 14 ? age * spin : r.x * TAU;
			b = mat3(vec3(cos(s), 0.0, sin(s)), vec3(0.0, 1.0, 0.0), vec3(-sin(s), 0.0, cos(s)));
		} else if (turn == 2) {
			vec3 ahead = mode == 10 ? vec3(-(p - from).z, 0.0, (p - from).x) * sign(spin) : place(min(t + 0.02, 1.0), r, i) - place(max(t - 0.02, 0.0), r, i);
			b = stand_on(ahead);
		} else if (turn == 3) {
			b = mat3(INV_VIEW_MATRIX);
			if (mode == 11) { float s = sin(age * 1.6) * 0.5; b = b * mat3(vec3(cos(s), 0.0, sin(s)), vec3(0.0, 1.0, 0.0), vec3(-sin(s), 0.0, cos(s))); }
		} else {
			vec3 o = p - from;
			if (mode == 10) o.y = 0.0;
			if (mode == 8) { float a = i * 2.39996; o = vec3(cos(a) * sin(lean * (0.4 + 0.6 * (i + 0.5) / total)), cos(lean * (lean > 1.0 ? 1.0 : (i + 0.5) / total)), sin(a) * sin(lean * (0.4 + 0.6 * (i + 0.5) / total))); }
			b = stand_on(o);
		}
		if (mode == 8) size *= smoothstep(0.0, 0.35, clock * (life > 0.0 ? 1.0 : 100.0) - r.x * 0.2);
		v *= scale * size;
		tone = moves ? t : fract(r.x * 7.0);
		if (mode == 14 || mode == 11 || mode == 12) tone = 0.5;
		if (mode == 11) tone = 0.25;  // icons stay light enough to read, even for shadow and ink
		if (hoop) tone = 0.4;
	}
	p += INV_VIEW_MATRIX[2].xyz * nearer * radius;
	VERTEX = p + b * v;
	vec3 n = normalize(b * NORMAL);
	facet = 0.74 + 0.26 * dot(n, normalize(vec3(0.35, 0.8, 0.45)));
	shown = size;
	tone = clamp(tone + UV.y, 0.0, 1.0);
}

void fragment() {
	vec3 col = tone < 0.5 ? mix(ca, cb, tone * 2.0) : mix(cb, cc, tone * 2.0 - 1.0);
	col *= mix(facet, 1.0, glow * 0.75);
	float power = mix(mix(0.85, 1.05, (bright - 0.62) / 0.68), bright * 1.35, glow);
	ALBEDO = pow(col, vec3(OUTPUT_IS_SRGB ? 1.0 : 2.2)) * power;
	//CLEAR ALPHA = clear * shown * UV.x * UV.x;
}
