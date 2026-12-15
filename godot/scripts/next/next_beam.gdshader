shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Colonne de lumière (œuvre originale). Le cylindre translucide d'avant montrait son contour et ses
// bouts coupés net ; ici les bords et les deux extrémités se fondent, des filets montent le long du fût.
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;       // extinction globale, pilotée par l'effet
uniform float height = 1.0;     // hauteur du cylindre : les UV de ses flancs ne couvrent pas 0..1
varying float hy;               // 0 au pied, 1 au sommet

void vertex() {
	hy = VERTEX.y / height + 0.5;
}

void fragment() {
	float rim = pow(abs(dot(NORMAL, VIEW)), 1.6);                      // silhouette fondue
	float along = smoothstep(0.0, 0.12, hy) * smoothstep(1.0, 0.45, hy);    // pied vif sans liseré, sommet évanoui
	float streak = 0.65 + 0.35 * sin(UV.x * TAU * 7.0 + hy * 9.0 - TIME * 7.0);
	float v = rim * along * streak * fade;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(v - 0.5, 0.0, 0.4)) * 1.4;
	ALPHA = clamp(v, 0.0, 1.0) * tint.a;
}
