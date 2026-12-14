shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Éclat de contact (œuvre originale), toujours face à la caméra. La sphère translucide d'avant montrait ses
// facettes et un bord net ; ici tout se fond avant le contour.
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float p = 0.0;          // avancement, 0 à 1
uniform float seed = 0.0;       // orientation et longueur des pointes
uniform bool bubble = false;    // bulle d'arcane : anneau doux au lieu de l'étoile

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].z += 0.35;      // devant le corps touché, sinon l'éclat est coupé par lui
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float v;
	if (bubble) {
		float at = 0.3 + 0.5 * p;
		v = exp(-pow((r - at) / 0.09, 2.0)) + 0.25 * smoothstep(at, 0.0, r);
	} else {
		float a = atan(q.y, q.x) + seed;
		// quatre longues pointes inégales, des courtes entre elles
		float big = pow(abs(cos(a * 2.0)), 26.0) * (0.78 + 0.22 * sin(a + seed * 5.0));
		float small = pow(abs(sin(a * 2.0 + 0.35)), 18.0) * (0.42 + 0.14 * sin(a * 3.0 + seed * 2.0));
		float reach = mix(0.24, 1.0, max(big, small));
		v = pow(max(0.0, 1.0 - r / reach), 1.2) * 2.4;
		v *= smoothstep(p * 0.75 - 0.5, p * 0.75 - 0.1, r);       // le cœur se vide pendant que les pointes filent
	}
	v *= (1.0 - p * p) * smoothstep(1.0, 0.8, r);
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(v - 0.6, 0.0, 0.8)) * 1.5;
	ALPHA = clamp(v, 0.0, 1.0) * tint.a;
}
