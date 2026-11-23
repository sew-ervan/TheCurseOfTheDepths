#pragma once
#include <SFML/Graphics.hpp>

class Loot {
public:
    Loot(const sf::Texture& tex, sf::Vector2f pos);
    virtual ~Loot() = default;

    void update(float dt);
    void draw(sf::RenderWindow& window);

    sf::FloatRect getBounds() const { return m_sprite.getGlobalBounds(); }
    bool isExpired() const { return m_lifeTime <= 0.f; }

protected:
    sf::Sprite m_sprite;
    float m_lifeTime;
    float m_bobTimer; // Pour l'effet de flottement (lévitation)
};