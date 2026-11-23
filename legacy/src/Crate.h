#pragma once
#include <SFML/Graphics.hpp>

class Crate {
public:
    // Constructeur : une caisse peut être explosive ou normale
    Crate(const sf::Texture& texture, bool explosive = false);

    void update(float dt);
    void draw(sf::RenderTarget& window);

    // Marque la caisse comme détruite
    void destroy() { m_isDestroyed = true; }

    // --- Accesseurs ---
    bool isDestroyed() const { return m_isDestroyed; }
    bool isExplosive() const { return m_isExplosive; }
    sf::FloatRect getBounds() const { return m_sprite.getGlobalBounds(); }
    const sf::Vector2f& getPosition() const { return m_sprite.getPosition(); }
    
    void setPosition(const sf::Vector2f& pos) { m_sprite.setPosition(pos); }

private:
    sf::Sprite m_sprite;
    bool m_isDestroyed;
    bool m_isExplosive;
};