// Outil de découpe générique : extrait une sous-image (strip) d'une planche.
// Usage : spritecut <src.png> <x> <y> <w> <h> <out.png>
#include <SFML/Graphics.hpp>
#include <cstdlib>
int main(int argc, char** argv) {
    if (argc < 7) return 2;
    sf::Image src;
    if (!src.loadFromFile(argv[1])) return 1;
    int x = std::atoi(argv[2]), y = std::atoi(argv[3]);
    int w = std::atoi(argv[4]), h = std::atoi(argv[5]);
    sf::Image dst; dst.create(w, h, sf::Color::Transparent);
    dst.copy(src, 0, 0, sf::IntRect(x, y, w, h), true);
    return dst.saveToFile(argv[6]) ? 0 : 3;
}
