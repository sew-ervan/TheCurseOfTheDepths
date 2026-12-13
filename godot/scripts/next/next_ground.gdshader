shader_type spatial;
// Sols et murs des biomes NEXT : pierre PROCÉDURALE en coordonnées monde (aucune texture externe),
// avec relief (normale déduite de la hauteur) et veines lumineuses animées selon le biome.
// style : 0 caverne · 1 crypte gelée · 2 enfers · 3 ruines moussues · 4 abysse · 5 sanctuaire · 6 néant
uniform int style = 0;
uniform vec4 col_a : source_color = vec4(0.4, 0.36, 0.3, 1.0);
uniform vec4 col_b : source_color = vec4(0.26, 0.23, 0.2, 1.0);
uniform vec4 col_glow : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float glow = 0.0;
uniform float relief = 0.05;
uniform float scale = 1.0;
uniform bool cheap = false;
uniform bool carved = false;     // pans sculptés : les joints sont dans le volume, pas dans la peinture
// Ondes de choc et pas : xy = position (x, z), z = âge (s), w = force.
uniform vec4 waves[6];
uniform float wet = 0.0;         // part de flaques (sol seulement)

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

vec2 hash2(vec2 p) {
	// Hachage sans sinus : la version « sin × 43758 » donnait des valeurs différentes d'une case à
	// l'autre selon l'optimisation du compilateur (coupures droites dans les dalles et les flaques).
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);     // raccord du second ordre : aucune case visible au relief
	return mix(mix(hash2(i).x, hash2(i + vec2(1, 0)).x, f.x), mix(hash2(i + vec2(0, 1)).x, hash2(i + vec2(1, 1)).x, f.x), f.y);
}
float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 19.0) * 0.17;
}
// Grandes taches naturelles (mousse, glace, flaques) : bruit déformé par lui-même et tourné entre octaves,
// sinon la grille du bruit se lit en carrés sur le sol.
float blob(vec2 p) {
	p += 0.9 * vec2(noise(p * 1.4 + 3.7), noise(p * 1.4 + 17.1));
	const mat2 R = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float v = noise(p) * 0.5;
	p = R * p * 2.03;
	v += noise(p) * 0.28;
	p = R * p * 2.11;
	v += noise(p) * 0.15;
	p = R * p * 2.3;
	return v + noise(p) * 0.07;
}
// Pavage irrégulier : x = distance au joint, y = identifiant de dalle.
vec2 cells(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = 0.2 + 0.6 * hash2(n + g);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; id = o.x; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}
// Dalles rectangulaires en quinconce.
vec2 slabs(vec2 p, vec2 size) {
	vec2 uv = p / size;
	uv.x += mod(floor(uv.y), 2.0) * 0.5;
	vec2 f = fract(uv);
	vec2 e = min(f, 1.0 - f) * size;
	return vec2(min(e.x, e.y), hash2(floor(uv)).x);
}

void fragment() {
	vec3 an = abs(wn);
	vec2 p = an.y > 0.6 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	p *= scale;
	bool wall = an.y <= 0.6;
	float joint = 1.0;
	float id = 0.5;
	float n = cheap ? noise(p * 1.7) : fbm(p * 1.6);
	float h = 0.0;
	float vein = 0.0;
	float rough = 0.9;
	float metal = 0.0;
	vec3 col;
	if (style == 0 || style == 3) {
		vec2 c = style == 0 && !wall ? cells(p * 0.75 + n * 0.25) : slabs(p + n * 0.05, wall ? vec2(1.1, 0.5) : vec2(1.5, 1.1));
		if (carved) c = vec2(1.0, n);
		joint = smoothstep(0.02, 0.09, c.x);
		id = c.y;
		h = joint * 0.7 + n * 0.5;
		col = mix(col_b.rgb, col_a.rgb, 0.35 + 0.4 * id + 0.35 * n) * mix(0.35, 1.0, joint);
		if (!cheap) {          // arêtes polies par les pas, fissures et gravillons
			col *= 1.0 + 0.35 * (smoothstep(0.05, 0.10, c.x) - smoothstep(0.10, 0.20, c.x)) * (0.4 + n);
			float cr = abs(noise(p * 1.1 + id * 40.0) - 0.5) + 0.02 * noise(p * 14.0);
			float crack = (1.0 - smoothstep(0.004, 0.022, cr)) * step(0.45, id);
			col *= 1.0 - 0.5 * crack;
			h -= 0.35 * crack;
			float grit = smoothstep(0.80, 0.9, noise(p * 13.0));
			col = mix(col, col_a.rgb * 1.15, grit * 0.35);
			h += grit * 0.12;
			rough = mix(0.95, 0.62, smoothstep(0.45, 0.8, id) * joint);
		}
		if (style == 3) {      // mousse : tapis irrégulier, plus dense dans les joints
			float m = smoothstep(wall ? 0.5 : 0.58, wall ? 0.68 : 0.74, blob(p * 0.45 + 31.0) * 0.8 + n * 0.25 + (1.0 - joint) * 0.12);
			col = mix(col, (wall ? vec3(0.12, 0.22, 0.08) : vec3(0.12, 0.17, 0.07)) * (0.7 + 0.7 * noise(p * 9.0)), m * (wall ? 0.75 : 0.9));
			h += m * 0.35;
		}
	} else if (style == 1) {
		vec2 c = slabs(p, wall ? vec2(0.9, 0.9) : vec2(2.0, 2.0));
		if (carved) c = vec2(1.0, n);
		joint = smoothstep(0.02, 0.06, c.x);
		id = c.y;
		float ice = smoothstep(0.48, 0.66, blob(p * 0.5 + 11.0) * 0.9 + n * 0.12);
		vec2 k = cells(p * 1.3 + 3.0);
		col = mix(col_b.rgb, col_a.rgb, 0.3 + 0.45 * id + 0.3 * n) * mix(0.4, 1.0, joint);
		col = mix(col, vec3(0.55, 0.78, 0.92) * (0.75 + 0.35 * n), ice * 0.8);
		col += ice * (1.0 - smoothstep(0.0, 0.05, k.x)) * vec3(0.3, 0.4, 0.45);
		rough = mix(0.85, 0.15, ice);
		h = joint * 0.6 * (1.0 - ice) + n * 0.25;
	} else if (style == 2) {
		vec2 c = cells(p * 0.55 + n * 0.3);
		joint = smoothstep(0.03, 0.14, c.x);
		id = c.y;
		h = joint + n * 0.4;
		col = mix(col_b.rgb, col_a.rgb, 0.3 + 0.4 * id + 0.4 * n) * mix(0.25, 1.0, joint);
		float flow = noise(p * 0.8 + vec2(TIME * 0.12, -TIME * 0.07));
		vein = (1.0 - smoothstep(0.0, 0.11, c.x)) * smoothstep(0.35, 0.75, flow + (wall ? -0.15 : 0.0));
	} else if (style == 4) {
		vec2 c = cells(p * 0.6);
		joint = smoothstep(0.01, 0.05, c.x);
		id = c.y;
		h = joint * 0.4 + id * 0.5 + n * 0.15;
		col = mix(col_b.rgb, col_a.rgb, id * 0.8 + 0.2 * n);
		vein = (1.0 - smoothstep(0.0, 0.035, c.x)) * (0.45 + 0.55 * sin(TIME * 1.3 + id * 20.0 + p.x));
		vec2 sc = floor(p * 5.0);
		vec2 so = hash2(sc);
		float star = step(0.955, so.x) * smoothstep(0.13, 0.0, length(fract(p * 5.0) - 0.5)) * (0.5 + 0.5 * sin(TIME * 2.0 + so.y * 30.0));
		vein += star * 1.6;
		rough = 0.3;
		metal = 0.2;
	} else if (style == 5) {
		vec2 c = slabs(p, wall ? vec2(1.6, 0.8) : vec2(2.0, 2.0));
		if (carved) c = vec2(1.0, n);
		float chk = mod(floor(p.x * 0.5) + floor(p.y * 0.5), 2.0);
		float v = abs(sin(p.x * 1.3 + p.y * 0.7 + fbm(p * 1.1) * 7.0));
		joint = smoothstep(0.03, 0.05, c.x);
		col = mix(col_a.rgb, col_b.rgb, wall ? 0.2 : chk * 0.75) * (0.86 + 0.2 * n);
		col = mix(col * 0.78, col, smoothstep(0.0, 0.16, v));
		col = mix(vec3(0.85, 0.62, 0.22), col, joint);
		metal = (1.0 - joint) * 0.8;
		rough = mix(0.3, 0.35, joint);
		h = joint * 0.3;
	} else {
		float w = noise(p * 0.7 + vec2(noise(p * 0.5 + TIME * 0.03), noise(p * 0.5 - TIME * 0.025)) * 2.4) * 0.75 + n * 0.25;
		vec2 c = cells(p * 0.5 + w * 0.4);
		joint = smoothstep(0.02, 0.1, c.x);
		h = w * 0.8 + joint * 0.5;
		col = mix(col_b.rgb, col_a.rgb, w * 0.9 + 0.2 * c.y) * mix(0.5, 1.0, joint);
		vein = (1.0 - smoothstep(0.0, 0.022, abs(w - 0.5))) * (0.5 + 0.5 * sin(TIME * 0.9 + w * 18.0));
		rough = 0.6;
	}
	// Ondes : anneau qui s'étend — il ride les flaques et embrase les veines.
	float ring = 0.0;
	if (!wall) {
		for (int i = 0; i < 6; i++) {
			float r = distance(wp.xz, waves[i].xy);
			float front = waves[i].z * (3.0 + 4.0 * waves[i].w);
			float band = exp(-abs(r - front) * 2.6) * max(0.0, 1.0 - waves[i].z / 1.6);
			ring += band * min(1.0, waves[i].w * 1.4) * (0.65 + 0.35 * sin((r - front) * 14.0));
		}
		if (wet > 0.0) {    // flaques : sombres, lisses, vivantes
			float mask = smoothstep(1.0 - wet, 1.0 - wet + 0.05, blob(wp.xz * 0.38 + 5.0));
			float rip = sin(wp.x * 7.0 + TIME * 1.7) * sin(wp.z * 6.0 - TIME * 1.3) * 0.05 + ring * 0.9;
			col = mix(col, col * vec3(0.32, 0.42, 0.45) + vec3(0.01, 0.03, 0.035) + ring * 0.25, mask);
			rough = mix(rough, 0.07, mask);
			h = mix(h, rip, mask);
		}
		vein = vein * (1.0 + 3.0 * ring) + ring * step(0.001, glow) * 0.12;
	}
	if (!cheap) {       // relief : pente de la hauteur, projetée dans l'espace de la vue
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		float hx = dFdx(h) * relief;
		float hy = dFdy(h) * relief;
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 g = sign(det) * (hx * r1 + hy * r2);
		NORMAL = normalize(abs(det) * NORMAL - g);
	}
	float base_ao = wall ? mix(0.55, 1.0, smoothstep(0.0, 0.9, wp.y)) : 1.0;   // pied de mur plus sombre
	ALBEDO = col * base_ao * COLOR.rgb;      // COLOR : peinture des pans sculptés (blanc sinon)
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = col_glow.rgb * vein * glow * (wall ? 1.0 : 0.4);   // sol : discret (les zones de danger priment)
}
