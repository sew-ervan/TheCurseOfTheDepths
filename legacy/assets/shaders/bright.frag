// Extraction des zones lumineuses pour le Bloom.
// Seuls les pixels dont la luminance dépasse le seuil sont conservés.
uniform sampler2D texture;
uniform float threshold;

void main() {
    vec4 c = texture2D(texture, gl_TexCoord[0].xy) * gl_Color;
    float luma = max(c.r, max(c.g, c.b));
    if (luma > threshold) {
        // On accentue légèrement les zones très lumineuses.
        gl_FragColor = vec4(c.rgb * (luma - threshold + 1.0), 1.0);
    } else {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 1.0);
    }
}
