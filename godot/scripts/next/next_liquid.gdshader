shader_type spatial;
// Étendue liquide autour des salles (lac gelé, lave, marais) — procédurale, animée.
uniform vec4 deep : source_color = vec4(0.03, 0.1, 0.07, 1.0);
uniform vec4 crest : source_color = vec4(0.2, 0.4, 0.25, 1.0);
uniform float glow = 0.0;
uniform float speed = 1.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float t = TIME * 0.35 * speed;
	vec2 p = wp.xz * 0.45;
	float a = noise(p + vec2(t, t * 0.6)) + 0.5 * noise(p * 2.3 - vec2(t * 0.8, -t));
	float b = abs(noise(p * 1.2 + a * 1.6 - t) - 0.5) * 2.0;
	float line = 1.0 - smoothstep(0.0, 0.22, b);
	ALBEDO = mix(deep.rgb, crest.rgb, a * 0.22 + line * 0.55);
	ROUGHNESS = mix(0.08, 0.3, line);
	EMISSION = crest.rgb * glow * (line + a * 0.12);
}
