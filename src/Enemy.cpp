#include "Enemy.h"
#include <cmath>
#include <cstdlib>

Enemy::Enemy(const sf::Texture& texture, EnemyType type)
    : m_type(type), m_attackCooldown(0.f)
{
    m_sprite.setTexture(texture);

    // Détection d'un spritesheet : on suppose une bande horizontale de frames carrées
    // (nb de frames = largeur / hauteur). Une image simple donne 1 frame (statique).
    sf::Vector2u tsz = texture.getSize();
    m_frameCount = (tsz.y > 0 && tsz.x > tsz.y) ? static_cast<int>(tsz.x / tsz.y) : 1;
    if (m_frameCount < 1) m_frameCount = 1;
    m_frameW = static_cast<int>(tsz.x) / m_frameCount;
    m_frameH = static_cast<int>(tsz.y);
    m_sprite.setTextureRect(sf::IntRect(0, 0, m_frameW, m_frameH));
    m_sprite.setOrigin(m_frameW / 2.f, m_frameH / 2.f);
    m_sprite.setScale(2.0f, 2.0f); // échelle de base : ennemis lisibles (~64px, proches du joueur)

    // Initialisation des statistiques en fonction du type d'ennemi
    switch (m_type) {
        case EnemyType::Walker: 
            m_maxHealth = 40; m_speed = 70.f; m_damage = 10; 
            break;
        case EnemyType::Chaser:
            m_maxHealth = 30; m_speed = 110.f; m_damage = 15;
            // Slime bleu : on laisse ses couleurs naturelles.
            break;
        case EnemyType::Shooter:
            m_maxHealth = 25; m_speed = 50.f; m_damage = 10;
            // Sorcier : couleurs naturelles.
            break;
        case EnemyType::Kamikaze:
            m_maxHealth = 15; m_speed = 180.f; m_damage = 40;
            m_sprite.setColor(sf::Color(255, 120, 120)); // Teinte rouge : signal de danger
            break;
        case EnemyType::Slime:
            m_maxHealth = 60; m_speed = 40.f; m_damage = 10;
            m_sprite.setScale(2.8f, 2.8f); // Gros slime (couleur naturelle)
            break;
        case EnemyType::SmallSlime:
            m_maxHealth = 20; m_speed = 80.f; m_damage = 5;
            m_sprite.setScale(1.4f, 1.4f); // Petit slime issu de la division
            break;
        case EnemyType::Necromancer:
            m_maxHealth = 80; m_speed = 30.f; m_damage = 15;
            m_sprite.setColor(sf::Color(170, 90, 255)); // Sorcier teinté violet = nécromancien
            break;
        case EnemyType::Sorcerer:
            m_maxHealth = 45; m_speed = 60.f; m_damage = 15;
            m_sprite.setColor(sf::Color(120, 230, 180)); // Sorcier teinté turquoise
            break;
        default: 
            m_maxHealth = 50; m_speed = 50.f; m_damage = 10; 
            break;
    }
    m_health = m_maxHealth;
}

void Enemy::makeElite() {
    // Un ennemi Élite a ses PV doublés et des dégâts augmentés
    m_maxHealth *= 2;
    m_health = m_maxHealth;
    m_damage = static_cast<int>(m_damage * 1.5f);
    m_sprite.setScale(m_sprite.getScale().x * 1.3f, m_sprite.getScale().y * 1.3f);
    m_sprite.setColor(sf::Color(255, 50, 50)); 
}

void Enemy::scaleLoop(int loop) {
    // Difficulté croissante à chaque boucle NG+ : vie, dégâts, vitesse et taille,
    // sans recolorer le sprite (on garde l'apparence du monstre).
    if (loop <= 0) return;
    for (int i = 0; i < loop; ++i) {
        m_maxHealth = static_cast<int>(m_maxHealth * 1.6f);
        m_damage = static_cast<int>(m_damage * 1.3f);
        m_speed *= 1.08f;
    }
    m_health = m_maxHealth;
    m_sprite.setScale(m_sprite.getScale().x * 1.15f, m_sprite.getScale().y * 1.15f);
}

void Enemy::makeStealth() {
    m_isStealth = true;
}

void Enemy::update(float dt, const sf::Vector2f& playerPos) {
    if (!isAlive()) return;

    // Animation du spritesheet (uniquement si la texture contient plusieurs frames).
    if (m_frameCount > 1) {
        m_animTimer += dt;
        if (m_animTimer >= 0.12f) {
            m_animTimer = 0.f;
            m_animFrame = (m_animFrame + 1) % m_frameCount;
            m_sprite.setTextureRect(sf::IntRect(m_animFrame * m_frameW, 0, m_frameW, m_frameH));
        }
    }

    // Gestion des dégâts de feu sur le temps
    if (m_fireTimer > 0.f) {
        m_fireTimer -= dt;
        m_fireTickTimer += dt;
        
        // Toutes les secondes, l'ennemi prend des dégâts de brûlure
        if (m_fireTickTimer >= 1.0f) {
            takeDamage(5, {0.f, 0.f}); 
            m_fireTickTimer = 0.f;
        }
        
        // Clignotement orange pour montrer que l'ennemi brûle
        if (static_cast<int>(m_fireTimer * 10) % 2 == 0) {
            m_sprite.setColor(sf::Color(255, 100, 0));
        } else {
            m_sprite.setColor(sf::Color::White);
        }
    } 

    // Gestion du recul (Knockback) : l'ennemi ne bouge pas de lui-même pendant le recul
    if (m_knockback.x != 0.f || m_knockback.y != 0.f) {
        m_position += m_knockback * dt;
        m_knockback *= 0.85f; // Friction du recul
        
        // Arrêt du recul s'il devient très faible
        if (std::abs(m_knockback.x) < 5.f && std::abs(m_knockback.y) < 5.f) {
            m_knockback = sf::Vector2f(0.f, 0.f);
        }
        m_sprite.setPosition(m_position);
        return; 
    }

    // Calcul du vecteur de direction vers le joueur
    sf::Vector2f dir = playerPos - m_position;
    float dist = std::sqrt(dir.x * dir.x + dir.y * dir.y);

    // Comportement furtif (invisibilité à distance)
    if (m_isStealth) {
        sf::Color c = m_sprite.getColor();
        if (dist < 150.f) c.a = 255; 
        else c.a = 40;
        m_sprite.setColor(c);
    }

    if (m_attackCooldown > 0.f) m_attackCooldown -= dt;

    // --- Comportements spécifiques par type d'ennemi ---

    // Chaser / Walker / SmallSlime : Poursuivent bêtement le joueur
    if (m_type == EnemyType::Chaser || m_type == EnemyType::Walker || m_type == EnemyType::SmallSlime) {
        if (dist > 0) dir /= dist;
        m_position += dir * m_speed * dt;
    } 
    // Kamikaze : Marche lentement puis charge très rapidement
    else if (m_type == EnemyType::Kamikaze) {
        m_stateTimer += dt;
        if (dist > 0) dir /= dist;
        if (m_stateTimer > 2.0f) {
            m_position += dir * (m_speed * 1.5f) * dt; 
        } else {
            m_position += dir * (m_speed * 0.5f) * dt;
        }
    }
    // Slime : Se déplace par à-coups (sauts)
    else if (m_type == EnemyType::Slime) {
        m_stateTimer += dt;
        if (m_stateTimer > 1.5f) {
            if (dist > 0) dir /= dist;
            m_knockback = dir * 300.f; // Impulsion de saut
            m_stateTimer = 0.f;
        }
    }
    // Shooter : Reste à distance et tire des projectiles
    else if (m_type == EnemyType::Shooter) {
        if (dist > 250.f) {
            if (dist > 0) dir /= dist;
            m_position += dir * m_speed * dt;
        }
        if (m_attackCooldown <= 0.f && dist < 400.f) {
            if (dist > 0) dir /= dist;
            m_pendingProjectiles.push_back(std::make_unique<Projectile>(m_position, dir, 200.f, m_damage));
            m_attackCooldown = 2.0f;
        }
    }
    // Necromancer : Fuit le joueur et fait réapparaître des Walker
    else if (m_type == EnemyType::Necromancer) {
        if (dist < 300.f) {
            if (dist > 0) dir /= dist;
            m_position -= dir * m_speed * dt; 
        }
        if (m_attackCooldown <= 0.f) {
            m_readyToRevive = true; 
            m_attackCooldown = 4.0f;
        }
    }
    // Sorcerer : Maintient une distance moyenne et tire des projectiles empoisonnés
    else if (m_type == EnemyType::Sorcerer) {
        if (dist < 200.f) {
            if (dist > 0) dir /= dist;
            m_position -= dir * m_speed * dt; 
        } else if (dist > 300.f) {
            if (dist > 0) dir /= dist;
            m_position += dir * m_speed * dt; 
        }

        if (m_attackCooldown <= 0.f && dist < 350.f) {
            if (dist > 0) dir /= dist;
            auto proj = std::make_unique<Projectile>(m_position, dir, 180.f, m_damage);
            proj->setPoisonous(true); 
            m_pendingProjectiles.push_back(std::move(proj));
            m_attackCooldown = 2.5f;
        }
    }

    // Limitation aux bords de la SALLE (1600x1216). Auparavant clampé à l'ancienne taille
    // d'écran 800x600 -> des ennemis étaient téléportés hors-champ dans le coin haut-gauche
    // et la salle ne se vidait jamais (softlock). On aligne sur les limites du joueur.
    if (m_position.x < 40.f)   m_position.x = 40.f;
    if (m_position.x > 1560.f) m_position.x = 1560.f;
    if (m_position.y < 40.f)   m_position.y = 40.f;
    if (m_position.y > 1160.f) m_position.y = 1160.f;

    m_sprite.setPosition(m_position);
}

void Enemy::takeDamage(int dmg, const sf::Vector2f& kb) {
    m_health -= dmg;
    m_knockback = kb;
    
    // Si c'est un Slime et qu'il meurt, on active le drapeau pour qu'il se divise
    if (m_health <= 0 && m_type == EnemyType::Slime) {
        m_readyToSplit = true;
    }
}

void Enemy::draw(sf::RenderTarget& window) const {
    window.draw(m_sprite);
}