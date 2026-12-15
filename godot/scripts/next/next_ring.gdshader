shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Onde au sol (œuvre originale). L'ancien tore montrait un contour découpé et une épaisseur constante ;
// ici le front est un dégradé qui s'amincit en s'étendant, suivi d'un voile qui s'éteint.
uniform vec4 tint : source_color = vec4(1.0);
uniform float p = 0.0;          // avancement, 0 à 1
uniform float seed = 0.0;       // irrégularité du front, différente à chaque onde

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float at = 0.9 + 0.01 * sin(a * 3.0 + seed) + 0.005 * sin(a * 7.0 - seed * 2.0);
	float w = mix(0.11, 0.045, p);                                  // le front s'amincit
	float front = exp(-pow((r - at) / w, 2.0));
	float veil = smoothstep(at, at - 0.55, r) * smoothstep(0.0, at - 0.1, r) * 0.16;   // traîne intérieure, cœur vide
	float v = (front + veil) * pow(1.0 - p, 1.4) * smoothstep(1.0, 0.94, r);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(front - 0.75, 0.0, 0.3)) * 1.6;
	ALPHA = clamp(v, 0.0, 1.0) * tint.a;
}
