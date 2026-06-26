#include "Door.h"

Door::Door(sf::Vector2f pos, sf::Vector2f size, std::string direction)
    : m_direction(direction) 
{
    m_bounds = sf::FloatRect(pos, size);
    
    // Configuration d'un rectangle pour visualiser la porte si besoin
    m_shape.setPosition(pos);
    m_shape.setSize(size);
    m_shape.setFillColor(sf::Color::Transparent);
    m_shape.setOutlineThickness(1.f);
}

void Door::draw(sf::RenderWindow& window, bool isOpen) {
    // On change la couleur de contour selon l'état de la salle
    m_shape.setOutlineColor(isOpen ? sf::Color::Green : sf::Color::Red);
    window.draw(m_shape);
}