#include "TileMap.h"

bool TileMap::loadFromData(const std::vector<std::string>& data) {
    if (data.empty()) return false;

    unsigned int width = data[0].size();
    unsigned int height = data.size();
    const float ts = 32.f;

    // Hors-carte = considéré comme mur (évite de biseauter vers l'extérieur).
    auto isWall = [&](int c, int r) -> bool {
        if (r < 0 || c < 0 || r >= (int)height || c >= (int)width) return true;
        return data[r][c] == '#';
    };

    m_vertices.setPrimitiveType(sf::Quads);
    m_vertices.resize(width * height * 4);
    m_edges.setPrimitiveType(sf::Quads);
    m_edges.clear();

    // Palette des murs (ardoise) avec biseaux clairs (sommet) et sombres (ombre).
    const sf::Color base(48, 52, 64);
    const sf::Color baseDark(32, 35, 44);
    const sf::Color topCap(96, 104, 126);   // Sommet du mur : face éclairée
    const sf::Color hiLeft(110, 118, 142);   // Bordure gauche : reflet
    const sf::Color shadow(16, 18, 24);      // Pied/droite : ombre portée

    auto addEdge = [&](float x, float y, float w, float h, sf::Color col) {
        m_edges.append(sf::Vertex(sf::Vector2f(x, y), col));
        m_edges.append(sf::Vertex(sf::Vector2f(x + w, y), col));
        m_edges.append(sf::Vertex(sf::Vector2f(x + w, y + h), col));
        m_edges.append(sf::Vertex(sf::Vector2f(x, y + h), col));
    };

    const float bevel = 6.f; // Épaisseur du biseau

    for (unsigned int j = 0; j < height; ++j) {
        for (unsigned int i = 0; i < width; ++i) {
            if (data[j][i] != '#') continue;

            float x = i * ts, y = j * ts;
            sf::Vertex* quad = &m_vertices[(i + j * width) * 4];
            quad[0].position = sf::Vector2f(x, y);
            quad[1].position = sf::Vector2f(x + ts, y);
            quad[2].position = sf::Vector2f(x + ts, y + ts);
            quad[3].position = sf::Vector2f(x, y + ts);
            // Léger dégradé vertical (haut plus clair, bas plus sombre) pour le volume.
            quad[0].color = base;     quad[1].color = base;
            quad[2].color = baseDark; quad[3].color = baseDark;

            // Autotiling : on biseaute uniquement les faces donnant sur le vide.
            bool openUp    = !isWall((int)i, (int)j - 1);
            bool openDown  = !isWall((int)i, (int)j + 1);
            bool openLeft  = !isWall((int)i - 1, (int)j);
            bool openRight = !isWall((int)i + 1, (int)j);

            if (openUp)    addEdge(x, y, ts, bevel, topCap);
            if (openDown)  addEdge(x, y + ts - bevel, ts, bevel, shadow);
            if (openLeft)  addEdge(x, y, bevel, ts, hiLeft);
            if (openRight) addEdge(x + ts - bevel, y, bevel, ts, shadow);
        }
    }
    return true;
}

void TileMap::draw(sf::RenderTarget& target, sf::RenderStates states) const {
    states.transform *= getTransform();
    target.draw(m_vertices, states);
    target.draw(m_edges, states);
}
