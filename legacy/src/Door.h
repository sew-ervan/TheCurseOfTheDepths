#pragma once
#include <SFML/Graphics.hpp>
#include <string>

class Door {
public:
    // Constructeur : définit la position, la taille et la direction (North, South, etc.)
    Door(sf::Vector2f pos, sf::Vector2f size, std::string direction);

    // Dessine la zone de la porte (utile pour le debug ou des effets visuels)
    void draw(sf::RenderWindow& window, bool isOpen);

    // --- Accesseurs ---
    sf::FloatRect getBounds() const { return m_bounds; }
    const std::string& getDirection() const { return m_direction; }

private:
    sf::FloatRect m_bounds;
    std::string m_direction;
    sf::RectangleShape m_shape; // Représentation visuelle optionnelle
};