#include "Projectile.h"
#include <cmath>

Projectile::Projectile(sf::Vector2f pos, sf::Vector2f dir, float speed, int damage)
    : m_pos(pos), m_dir(dir), m_speed(speed), m_damage(damage) {}

void Projectile::update(float dt) {
    if (m_isBoomerang) {
        m_returnTimer -= dt;
        if (m_returnTimer <= 0) m_dir = -m_dir; // Le projectile fait demi-tour
    }
    m_pos += m_dir * m_speed * dt;
}

void Projectile::draw(sf::RenderTarget& window) const {
    sf::CircleShape shape(m_isSoul ? 6.f : 4.f);
    shape.setOrigin(shape.getRadius(), shape.getRadius());
    shape.setPosition(m_pos);
    
    // Couleur selon l'effet
    if (m_isSoul) shape.setFillColor(sf::Color::Green);
    else if (m_isPoisonous) shape.setFillColor(sf::Color(100, 255, 100));
    else shape.setFillColor(sf::Color::Cyan);
    
    window.draw(shape);
}