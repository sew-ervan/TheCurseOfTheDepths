shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Marques au sol NEXT (œuvre originale), lues d'un coup d'œil :
// mode 0 : zone de danger. Bord net AU RAYON EXACT des dégâts, front qui grandit jusqu'au bord à l'impact.
// mode 1 : flaque toxique. Surface trouble et vivante, bulles, écume au bord.
uniform int mode = 0;
uniform vec4 tint : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform float fill = 0.0;        // 0..1 : temps écoulé
uniform float px = 1.0;          // rayon en mètres (traits d'épaisseur constante)

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float w = fwidth(r) + 0.0005;
	if (mode == 0) {
		float inside = 1.0 - smoothstep(1.0 - w, 1.0 + w, r);
		float edge = smoothstep(1.0 - 0.075 / px - w, 1.0 - 0.075 / px + w, r) * inside;
		float halo = pow(clamp(r, 0.0, 1.0), 5.0) * 0.45;
		float front = exp(-abs(r - fill) * px * 5.0) * 0.55;
		// Crans du cadran : tournent lentement, se resserrent quand l'impact approche.
		float n = floor(px * 5.0) + 6.0;
		float tick = smoothstep(0.42, 0.46, abs(fract((a / 6.2832 + TIME * 0.04) * n) - 0.5)) * smoothstep(0.80, 0.83, r) * (1.0 - smoothstep(0.90, 0.92, r));
		float body = (0.10 + 0.22 * fill) * step(r, fill) + 0.07;
		float pulse = 0.85 + 0.15 * sin(TIME * (7.0 + 20.0 * fill));
		ALBEDO = mix(tint.rgb, vec3(1.0), 0.35 * edge + 0.25 * front * fill);
		ALPHA = clamp((edge * 0.95 + halo + front + tick * 0.6) * pulse + body, 0.0, 1.0) * inside * tint.a;
	} else {
		vec2 q = p * px;
		float wob = (vn(q * 1.3 + 4.0) - 0.5) * 0.10;
		float d = r + wob * smoothstep(0.5, 1.0, r);      // rive irrégulière, jamais au-delà du rayon
		float inside = 1.0 - smoothstep(0.93, 0.97, d);
		vec2 f = vec2(vn(q * 1.1 + TIME * 0.12), vn(q * 1.1 - TIME * 0.10 + 9.0));
		float s = vn(q * 1.8 + f * 2.2);
		float foam = smoothstep(0.80, 0.94, d) * (0.5 + 0.5 * vn(q * 7.0 + TIME * 0.2));
		vec2 c = floor(q * 2.4);                            // bulles : naissent, gonflent, éclatent
		float k = h1(c);
		float life = fract(TIME * (0.25 + 0.3 * k) + k * 7.0);
		float br = length(fract(q * 2.4) - 0.5 - 0.2 * vec2(k - 0.5, h1(c + 3.0) - 0.5)) / (0.10 + 0.22 * life);
		float bub = step(0.62, k) * (smoothstep(0.65, 0.95, br) - smoothstep(0.95, 1.1, br)) * (1.0 - life * life);
		vec3 deep = tint.rgb * 0.07;
		ALBEDO = mix(deep, tint.rgb * 0.34, smoothstep(0.35, 0.85, s)) + tint.rgb * (foam * 0.38 + bub * 0.55) + vec3(0.10) * smoothstep(0.80, 0.84, s);
		ALPHA = inside * (0.82 - 0.25 * smoothstep(0.5, 0.0, r) * 0.3);
	}
}
