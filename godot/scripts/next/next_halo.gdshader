shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
// Halo de lumière (œuvre originale) : plein au centre, fondu avant le contour. Une matière unie donnait
// des disques et des cônes à bord net, comme découpés dans du papier.
uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.3, 0.6);

void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * pow(f, 2.2);
}
