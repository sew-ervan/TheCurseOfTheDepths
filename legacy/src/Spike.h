#pragma once
#include <SFML/Graphics.hpp>

class Spike {
public:
    Spike(const sf::Texture& texture, const sf::Vector2f& pos) {
        m_sprite.setTexture(texture);
        // Utilise une partie de la texture heart ou une texture dédiée
        m_sprite.setTextureRect(sf::IntRect(0, 0, 16, 16)); 
        m_sprite.setColor(sf::Color(150, 150, 150)); // Gris métallique
        m_sprite.setOrigin(8.f, 8.f);
        m_sprite.setPosition(pos);
    }

    void update(float dt) {
        // Cycle de 3 secondes : ~2s rétracté (inoffensif), ~1s sorti (blessant).
        m_timer += dt;
        if (m_timer >= 3.0f) m_timer = 0.f;
        m_active = (m_timer >= 2.0f);
        m_sprite.setColor(m_active ? sf::Color(210, 210, 220) : sf::Color(90, 90, 100, 160));
    }

    void draw(sf::RenderTarget& window) {
        window.draw(m_sprite);
    }

    // Les pics ne blessent que lorsqu'ils sont sortis.
    bool isActive() const { return m_active; }
    sf::FloatRect getBounds() const { return m_sprite.getGlobalBounds(); }

private:
    sf::Sprite m_sprite;
    float m_timer = 0.f;
    bool m_active = false;
};