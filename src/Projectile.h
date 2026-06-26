#pragma once
#include <SFML/Graphics.hpp>

class Projectile {
public:
    Projectile(sf::Vector2f pos, sf::Vector2f dir, float speed, int damage);

    void update(float dt);
    void draw(sf::RenderTarget& window) const;

    // Getters/Setters pour les effets de Forge et Possession
    sf::Vector2f getPosition() const { return m_pos; }
    int getDamage() const { return m_damage; }
    bool isDestroyed() const { return m_destroyed; }
    void destroy() { m_destroyed = true; }

    void setMaxBounces(int b) { m_maxBounces = b; }
    void setPiercing(bool v) { m_isPiercing = v; }
    void setBoomerang(bool v) { m_isBoomerang = v; m_returnTimer = 0.5f; }
    void setPoisonous(bool v) { m_isPoisonous = v; }
    void setSoul(bool v) { m_isSoul = v; }
    
    bool isSoul() const { return m_isSoul; }
    bool isPoisonous() const { return m_isPoisonous; }

private:
    sf::Vector2f m_pos, m_dir;
    float m_speed, m_returnTimer = 0.f;
    int m_damage, m_bounces = 0, m_maxBounces = 0;
    bool m_destroyed = false, m_isPiercing = false, m_isBoomerang = false, m_isPoisonous = false, m_isSoul = false;
};