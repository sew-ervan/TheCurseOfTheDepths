#pragma once
#include <SFML/Graphics.hpp>
#include <algorithm>

/**
 * @brief Classe de base abstraite pour toutes les entités vivantes (Joueur et Ennemis).
 * Elle centralise les données communes comme la vie, la position et le sprite.
 */
class Entity {
public:
    Entity() : m_health(100), m_maxHealth(100) {}
    virtual ~Entity() = default;

    // Fonctions virtuelles pures (doivent être implémentées par Player et Enemy)
    virtual void update(float dt) = 0;
    virtual void draw(sf::RenderTarget& window) const = 0;

    // --- Fonctions communes implémentées dans Entity.cpp ---
    
    // Met à jour la position en fonction d'une direction et d'une vitesse
    void updateBasePosition(float dt, float speed, const sf::Vector2f& direction);
    
    // Vérifie si l'entité est proche de la mort (moins de 25% PV)
    bool isCritical() const;
    
    // Calcule la distance vers une cible
    float getDistanceTo(const sf::Vector2f& target) const;

    // --- Getters / Setters basiques ---
    const sf::Vector2f& getPosition() const { return m_position; }
    void setPosition(const sf::Vector2f& pos) { 
        m_position = pos; 
        m_sprite.setPosition(pos);
    }
    
    int getHealth() const { return m_health; }
    int getMaxHealth() const { return m_maxHealth; }
    
    void heal(int amount) { 
        m_health = std::min(m_health + amount, m_maxHealth); 
    }

protected:
    sf::Vector2f m_position;
    sf::Sprite m_sprite;
    int m_health;
    int m_maxHealth;
};