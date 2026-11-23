#pragma once
#include <SFML/Graphics.hpp>
#include <vector>
#include <string>

class TileMap : public sf::Drawable, public sf::Transformable {
public:
    // Charge la carte à partir d'un tableau de caractères ('#' pour mur, ' ' pour vide)
    bool loadFromData(const std::vector<std::string>& data);

    // Dessin optimisé de la carte
    void draw(sf::RenderTarget& target, sf::RenderStates states) const override;

private:
    // VertexArray permet de dessiner tous les tiles en un seul appel GPU (très performant)
    sf::VertexArray m_vertices; // Corps des murs
    sf::VertexArray m_edges;    // Biseaux/bordures d'autotiling (relief des murs)
    sf::Texture m_tileset;
};