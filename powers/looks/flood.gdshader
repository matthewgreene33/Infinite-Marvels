shader_type spatial;
// Water rushing over a street: low waves in flat facets, with foam on the crests and along the edge.
render_mode cull_disabled, shadows_disabled;
uniform vec4 colour : source_color = vec4(0.16, 0.42, 0.62, 0.86);
uniform vec4 foam : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform vec2 way = vec2(1.0, 0.0);
varying float crest;
varying vec3 seen;

void vertex() {
	vec2 p = VERTEX.xz;
	float a = dot(p, way);
	float b = dot(p, vec2(-way.y, way.x));
	float wave = sin(a * 1.3 - TIME * 5.0 + sin(b * 0.7) * 1.2) * 0.6 + sin(a * 2.6 - TIME * 7.5 + b * 1.1) * 0.4;
	VERTEX.y += wave * 0.14 * (1.0 - COLOR.r * 0.7);
	crest = max(wave, COLOR.r * (0.86 + 0.2 * sin(TIME * 3.0 + b)));
	seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(seen), dFdy(seen)));
	NORMAL = n.z < 0.0 ? -n : n;
	float white = step(0.72, crest);
	ALBEDO = mix(colour.rgb, foam.rgb, white);
	ALPHA = mix(colour.a, 0.95, white);
	ROUGHNESS = mix(0.12, 0.8, white);
	SPECULAR = 0.7;
}
