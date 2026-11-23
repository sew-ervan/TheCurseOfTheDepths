#include "Crate.h"

Crate::Crate(const sf::Texture& texture, bool explosive)
    : m_isDestroyed(false), m_isExplosive(explosive) 
{
    m_sprite.setTexture(texture);
    m_sprite.setOrigin(14.f, 14.f);
    
    if (m_isExplosive) {
        m_sprite.setColor(sf::Color(255, 100, 100)); // Teinte rouge pour les caisses explosives
    }
}

void Crate::update(float dt) {
    // Logique d'animation ou de tremblement si nécessaire
    (void)dt;
}

void Crate::draw(sf::RenderTarget& window) {
    if (!m_isDestroyed) {
        window.draw(m_sprite);
    }
}