#include "Chest.h"

Chest::Chest(const sf::Texture& texture, const sf::Vector2f& pos, int goldAmount)
    : m_isOpen(false), m_goldAmount(goldAmount) 
{
    m_sprite.setTexture(texture);
    
    // La texture contient deux frames 32x32 : fermé (gauche) et ouvert (droite).
    m_sprite.setTextureRect(sf::IntRect(0, 0, 32, 32));
    m_sprite.setOrigin(16.f, 16.f);
    m_sprite.setPosition(pos);
    m_sprite.setScale(1.4f, 1.4f); // ~45 px à l'écran
}

void Chest::open() {
    if (!m_isOpen) {
        m_isOpen = true;
        // Change le rectangle de texture pour afficher l'état ouvert
        m_sprite.setTextureRect(sf::IntRect(32, 0, 32, 32));
        m_sprite.setColor(sf::Color(200, 200, 200)); // Légère désaturation
    }
}

void Chest::draw(sf::RenderTarget& window) {
    window.draw(m_sprite);
}