uniform sampler2D texture;
uniform float glowIntensity;

void main() {
    vec4 pixel = texture2D(texture, gl_TexCoord[0].xy);
    vec4 color = pixel * gl_Color;
    
    // Si le pixel est assez brillant, on multiplie sa couleur
    if (color.r > 0.6 || color.g > 0.6 || color.b > 0.4) {
        gl_FragColor = color * glowIntensity;
    } else {
        gl_FragColor = color;
    }
}