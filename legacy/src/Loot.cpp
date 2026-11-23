#include "Loot.h"
#include <cmath>

Loot::Loot(const sf::Texture& tex, sf::Vector2f pos) : m_lifeTime(10.f), m_bobTimer(0.f) {
    m_sprite.setTexture(tex);
    m_sprite.setOrigin(tex.getSize().x / 2.f, tex.getSize().y / 2.f);
    m_sprite.setPosition(pos);
}

void Loot::update(float dt) {
    m_lifeTime -= dt;
    m_bobTimer += dt;
    // Petit effet de lévitation mathématique (Sinus)
    m_sprite.move(0.f, std::sin(m_bobTimer * 5.f) * 0.2f);
}

void Loot::draw(sf::RenderWindow& window) {
    // Clignotement quand l'objet va disparaître
    if (m_lifeTime > 3.f || static_cast<int>(m_lifeTime * 10) % 2 == 0) {
        window.draw(m_sprite);
    }
}