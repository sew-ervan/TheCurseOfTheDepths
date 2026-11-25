shader_type canvas_item;
// Post-traitement plein écran du « Laboratoire » (Secret Settings).
// Purement visuel : lit l'écran déjà rendu et applique des effets absurdes.
// N'affecte ni le gameplay, ni les entrées, ni les sauvegardes.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float invert   : hint_range(0.0, 1.0) = 0.0;   // couleurs inversées (négatif)
uniform float hue      : hint_range(0.0, 1.0) = 0.0;    // rotation de teinte (0..1 = 0..360°)
uniform float wobble   : hint_range(0.0, 1.0) = 0.0;    // distorsion ondulante
uniform float chroma   : hint_range(0.0, 1.0) = 0.0;    // aberration chromatique
uniform float desat    : hint_range(0.0, 1.0) = 0.0;    // désaturation (monochrome)
uniform float t        = 0.0;                            // temps (animation)

vec3 hue_rotate(vec3 c, float a) {
	const vec3 k = vec3(0.57735);           // axe de rotation (1,1,1 normalisé)
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (wobble > 0.001) {
		uv += vec2(sin(uv.y * 24.0 + t * 3.0), cos(uv.x * 24.0 + t * 2.2)) * 0.008 * wobble;
	}
	vec3 col;
	if (chroma > 0.001) {
		float o = chroma * 0.012;
		col.r = texture(screen_tex, uv + vec2(o, 0.0)).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - vec2(o, 0.0)).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	if (hue > 0.001) {
		col = hue_rotate(col, hue * 6.2831853);
	}
	if (desat > 0.001) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(l), desat);
	}
	if (invert > 0.001) {
		col = mix(col, vec3(1.0) - col, invert);
	}
	COLOR = vec4(col, 1.0);
}
