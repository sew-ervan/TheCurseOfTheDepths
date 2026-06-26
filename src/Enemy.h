#pragma once
#include <SFML/Graphics.hpp>
#include <vector>
#include <memory>
#include "Projectile.h"

// Énumération des différents types d'ennemis présents dans le jeu
enum class EnemyType { 
    Walker, 
    Chaser, 
    Shooter, 
    Kamikaze, 
    Slime, 
    SmallSlime, 
    Necromancer, 
    Sorcerer, 
    Boss 
};

class Enemy {
public:
    Enemy(const sf::Texture& texture, EnemyType type);
    virtual ~Enemy() = default;

    // Mise à jour de la logique de l'ennemi (déplacement, attaque)
    virtual void update(float dt, const sf::Vector2f& playerPos);
    
    // Affichage de l'ennemi à l'écran
    void draw(sf::RenderTarget& window) const;

    // Méthode virtuelle permettant au Boss de surcharger et d'intercepter sa propre mort
    virtual void takeDamage(int dmg, const sf::Vector2f& kb);
    
    // Applique un effet de brûlure sur la durée
    void applyFire() { 
        m_fireTimer = 4.0f; 
        m_fireTickTimer = 0.f; 
    }

    // Transforme l'ennemi en version Élite (plus de PV, de dégâts et plus grand)
    void makeElite();

    // Renforce l'ennemi selon la boucle New Game+ (sans recolorer le sprite)
    void scaleLoop(int loop);
    
    // Rend l'ennemi semi-transparent s'il est loin du joueur
    void makeStealth();

    // --- Accesseurs (Getters) ---
    bool isAlive() const { return m_health > 0; }
    sf::FloatRect getBounds() const { return m_sprite.getGlobalBounds(); }
    const sf::Vector2f& getPosition() const { return m_position; }
    int getDamage() const { return m_damage; }
    EnemyType getType() const { return m_type; }

    int getMaxHealth() const { return m_maxHealth; }
    int getHealth() const { return m_health; }

    // Gestion de la division du Slime
    bool isReadyToSplit() const { return m_readyToSplit; }
    void resetSplitFlag() { m_readyToSplit = false; }
    
    // Gestion de la résurrection du Nécromancien
    bool isReadyToRevive() const { return m_readyToRevive; }
    void resetReviveFlag() { m_readyToRevive = false; }

    // Permet de récupérer les projectiles tirés par cet ennemi pour les gérer dans la Room
    std::vector<std::unique_ptr<Projectile>>& getPendingProjectiles() { return m_pendingProjectiles; }
    
    // Définit la position de l'ennemi
    void setPosition(const sf::Vector2f& p) { 
        m_position = p; 
        m_sprite.setPosition(p); 
    }

protected:
    sf::Sprite m_sprite;
    sf::Vector2f m_position;
    EnemyType m_type;

    int m_maxHealth;
    int m_health;
    float m_speed;
    int m_damage;

    // Force de recul (Knockback) appliquée après un coup
    sf::Vector2f m_knockback;
    float m_attackCooldown;

    // Gestion des dégâts de feu
    float m_fireTimer = 0.f;
    float m_fireTickTimer = 0.f;

    // Flags d'états spéciaux
    bool m_readyToSplit = false;
    bool m_readyToRevive = false;
    bool m_isStealth = false;
    
    // Timer polyvalent pour gérer certains comportements (Slime, Kamikaze, etc.)
    float m_stateTimer = 0.f;

    // Animation : spritesheet en bande horizontale de frames carrées.
    // Le nombre de frames est déduit du ratio largeur/hauteur (1 = image fixe).
    int m_frameCount = 1;
    int m_frameW = 0;
    int m_frameH = 0;
    int m_animFrame = 0;
    float m_animTimer = 0.f;

    // Projectiles en attente d'être ajoutés à la scène
    std::vector<std::unique_ptr<Projectile>> m_pendingProjectiles;
};