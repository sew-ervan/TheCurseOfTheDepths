shader_type spatial;
// Sol de l'arène NEXT : dalles de pierre PROCÉDURALES (création originale, aucune texture externe).
// Joints sombres, légère variation par dalle, usure au centre des dalles.
uniform vec4 stone : source_color = vec4(0.42, 0.4, 0.36, 1.0);
uniform vec2 tiles = vec2(15.0, 12.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * tiles;
	vec2 cell = floor(uv);
	// Rangs décalés (appareillage en quinconce).
	uv.x += mod(cell.y, 2.0) * 0.5;
	cell = floor(uv);
	vec2 f = fract(uv);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float joint = smoothstep(0.02, 0.06, edge);
	float v = hash(cell);
	vec3 col = stone.rgb * (0.82 + 0.3 * v);
	float wear = 1.0 - 0.12 * (1.0 - smoothstep(0.05, 0.5, length(f - 0.5)));
	col *= wear;
	col = mix(stone.rgb * 0.28, col, joint);
	ALBEDO = col;
	ROUGHNESS = 0.92 - 0.2 * v;
}
