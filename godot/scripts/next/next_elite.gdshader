shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Cercle d'élite au sol (œuvre originale) : deux filets d'or usé, des crans entre eux, une lueur fondue
// vers l'intérieur. Un anneau plein et uni se confondait avec une zone de danger.
uniform vec4 gold : source_color = vec4(1.0, 0.72, 0.28, 1.0);

float line(float r, float at, float w) {
	float aa = fwidth(r);
	return 1.0 - smoothstep(w, w + aa * 1.5, abs(r - at));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * 0.35;
	// usure : l'or manque par endroits, la même chose à chaque tour
	float worn = 0.72 + 0.28 * sin(a * 5.0 + 1.3) * sin(a * 3.0);
	float outer = line(r, 0.93, 0.014) * worn;
	float inner = line(r, 0.77, 0.008) * 0.75;
	// douze crans, un long sur trois
	float k = fract(a / TAU * 12.0) - 0.5;
	float big = step(mod(floor(a / TAU * 12.0), 3.0), 0.5);
	float tick = (1.0 - smoothstep(0.03, 0.05, abs(k))) * step(0.79, r) * step(r, mix(0.86, 0.92, big));
	float glow = smoothstep(0.35, 0.93, r) * (1.0 - smoothstep(0.93, 1.0, r)) * 0.2;
	ALBEDO = gold.rgb;
	ALPHA = clamp(max(max(outer, inner), tick) * 0.85 + glow, 0.0, 1.0) * gold.a;
}
