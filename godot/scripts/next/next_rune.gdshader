shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Cercle runique sous les boss (œuvre originale). Le tore d'avant dessinait un anneau épais à bord net ;
// ici une bande fondue des deux côtés, ponctuée de marques, posée à plat sur un quad.
uniform vec4 tint : source_color = vec4(1.0);
uniform float energy = 1.4;     // piloté par NextActor (désespoir, attaque)

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float band = exp(-pow((r - 0.86) / 0.035, 2.0));                // trait principal, fondu
	float inner = exp(-pow((r - 0.72) / 0.02, 2.0)) * 0.45;         // second trait, plus fin
	float a = atan(p.y, p.x);
	float marks = smoothstep(0.82, 1.0, sin(a * 12.0)) * smoothstep(0.11, 0.0, abs(r - 0.79));   // runes entre les traits
	float v = (band + inner + marks * 0.8) * smoothstep(1.0, 0.95, r);
	ALBEDO = tint.rgb * energy * 0.6;
	ALPHA = clamp(v, 0.0, 1.0) * tint.a;
}
