// Outil de découpe + suppression de fond (chroma key) vers de la transparence.
// Usage : spritekey <src.png> <x> <y> <w> <h> <out.png> [keyR keyG keyB] [tol]
// Si keyR/G/B sont omis, la couleur de fond est échantillonnée au pixel (0,0).
// tol = tolérance (distance max par canal) ; défaut 60.
#include <SFML/Graphics.hpp>
#include <cstdlib>
#include <cmath>

int main(int argc, char** argv) {
    if (argc < 7) return 2;
    sf::Image src;
    if (!src.loadFromFile(argv[1])) return 1;

    int x = std::atoi(argv[2]), y = std::atoi(argv[3]);
    int w = std::atoi(argv[4]), h = std::atoi(argv[5]);

    sf::Color key = src.getPixel(0, 0); // couleur de fond par défaut = coin haut-gauche
    int tol = 60;
    if (argc >= 10) key = sf::Color(std::atoi(argv[7]), std::atoi(argv[8]), std::atoi(argv[9]));
    if (argc >= 11) tol = std::atoi(argv[10]);

    sf::Image dst; dst.create(w, h, sf::Color::Transparent);
    sf::Vector2u sz = src.getSize();
    for (int j = 0; j < h; ++j) {
        for (int i = 0; i < w; ++i) {
            int sx = x + i, sy = y + j;
            if (sx < 0 || sy < 0 || sx >= (int)sz.x || sy >= (int)sz.y) continue;
            sf::Color c = src.getPixel(sx, sy);
            int dr = std::abs((int)c.r - (int)key.r);
            int dg = std::abs((int)c.g - (int)key.g);
            int db = std::abs((int)c.b - (int)key.b);
            if (dr <= tol && dg <= tol && db <= tol) continue; // fond -> transparent
            dst.setPixel(i, j, c);
        }
    }
    return dst.saveToFile(argv[6]) ? 0 : 3;
}
