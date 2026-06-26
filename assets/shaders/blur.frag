// Flou gaussien séparable (1 passe horizontale + 1 passe verticale).
// 'dir' contient le pas d'échantillonnage sur un seul axe (l'autre vaut 0).
uniform sampler2D texture;
uniform vec2 dir;

void main() {
    vec2 uv = gl_TexCoord[0].xy;
    vec4 sum = vec4(0.0);
    sum += texture2D(texture, uv - 4.0 * dir) * 0.05;
    sum += texture2D(texture, uv - 3.0 * dir) * 0.09;
    sum += texture2D(texture, uv - 2.0 * dir) * 0.12;
    sum += texture2D(texture, uv - 1.0 * dir) * 0.15;
    sum += texture2D(texture, uv)             * 0.18;
    sum += texture2D(texture, uv + 1.0 * dir) * 0.15;
    sum += texture2D(texture, uv + 2.0 * dir) * 0.12;
    sum += texture2D(texture, uv + 3.0 * dir) * 0.09;
    sum += texture2D(texture, uv + 4.0 * dir) * 0.05;
    gl_FragColor = sum;
}
