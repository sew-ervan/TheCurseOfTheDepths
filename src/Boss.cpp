#include "Boss.h"
#include <cmath>
#include <algorithm>

Boss::Boss(const sf::Texture& texture, int worldIdx, const sf::Texture* minionTex)
    : Enemy(texture, EnemyType::Boss), m_worldIdx(worldIdx), p_minionTex(minionTex),
      m_phase(1), m_attackTimer(0.f), m_specialActionTimer(0.f)
{
    // Identification et statistiques de base par Monde
    switch (worldIdx) {
        case 0: m_bossName = "Le Roi Gobelin";       m_maxHealth = 400;  m_damage = 15; break;
        case 1: m_bossName = "Le Roi Liche";         m_maxHealth = 600;  m_damage = 20; break;
        case 2: m_bossName = "La Reine Demoniaque";  m_maxHealth = 900;  m_damage = 25; break;
        case 3: m_bossName = "Le Roi Golem";         m_maxHealth = 1200; m_damage = 30; break;
        case 4: m_bossName = "Aetherax l'Infini";    m_maxHealth = 2000; m_damage = 40; break;
        case 5: m_bossName = "Le Createur";          m_maxHealth = 2600; m_damage = 45; break;
        default: m_bossName = "Anomalie";            m_maxHealth = 500;  m_damage = 20; break;
    }

    m_health = m_maxHealth;
    // Boss volontairement plus mobiles dans toutes les difficultés (spec V0.7).
    m_speed = 80.f;

    // Détection du format : planche 7x4 animée (frames ~carrées, comme Boss_1/Boss_2)
    // ou image unique statique (gros monstre). Permet d'utiliser n'importe quel sprite.
    sf::Vector2u tsz = texture.getSize();
    int fw = static_cast<int>(tsz.x) / SHEET_COLS;
    int fh = static_cast<int>(tsz.y) / SHEET_ROWS;
    float ratio = (fh > 0) ? static_cast<float>(fw) / fh : 0.f;
    if (fw >= 48 && fh >= 48 && ratio > 0.7f && ratio < 1.4f) {
        m_isSheet = true;  m_frameW = fw; m_frameH = fh;
    } else {
        m_isSheet = false; m_frameW = static_cast<int>(tsz.x); m_frameH = static_cast<int>(tsz.y);
    }
    m_sprite.setTextureRect(sf::IntRect(0, 0, m_frameW, m_frameH));
    m_sprite.setOrigin(m_frameW / 2.f, m_frameH / 2.f);
    // Échelle homogène : tous les boss ramenés à ~230px à l'écran, quelle que soit
    // la résolution de la frame (Gobelin 84-91px, Liche 176-178px, dragons...).
    int big = std::max(m_frameW, m_frameH);
    m_baseScale = (big > 0) ? 230.f / big : 2.2f;
    m_sprite.setScale(m_baseScale, m_baseScale);
}

void Boss::scaleDifficulty(int difficulty) {
    if (difficulty == 0) { // Facile
        m_maxHealth = static_cast<int>(m_maxHealth * 0.7f);
        m_damage = static_cast<int>(m_damage * 0.7f);
        m_speed *= 0.9f;
    } else if (difficulty == 2) { // Difficile
        m_maxHealth = static_cast<int>(m_maxHealth * 1.5f);
        m_damage = static_cast<int>(m_damage * 1.3f);
        m_speed *= 1.25f; // Encore plus agressif en difficile
    }
    m_health = m_maxHealth;
}

void Boss::scaleLoop(int loop) {
    // Chaque boucle NG+ renforce nettement le boss (vie, dégâts, vitesse).
    for (int i = 0; i < loop; ++i) {
        m_maxHealth = static_cast<int>(m_maxHealth * 1.4f);
        m_damage = static_cast<int>(m_damage * 1.25f);
        m_speed *= 1.1f;
    }
    m_health = m_maxHealth;
}

void Boss::takeDamage(int dmg, const sf::Vector2f& kb) {
    // Les Boss ont une résistance naturelle au recul (knockback réduit)
    Enemy::takeDamage(dmg, kb * 0.2f);

    // Transition de phase à 50% de vie
    if (m_phase == 1 && m_health < m_maxHealth / 2) {
        m_phase = 2;
        m_sprite.setColor(sf::Color::Red);
    }

    // Cas spécial du Créateur (Monde 6, boss final) : il a une deuxième forme !
    if (m_worldIdx == 5 && m_health <= 0 && !m_secondFormStarted) {
        m_health = m_maxHealth; // Se soigne entièrement
        m_secondFormStarted = true;
        m_bossName = "Le Createur (Forme Finale)";
        m_sprite.setColor(sf::Color::Magenta);
        m_baseScale *= 1.6f; // grandit pour la forme finale (l'anim procédurale s'en sert)
        m_shouldTalk = true; // Déclenche un dialogue de mi-combat
    }
}

void Boss::update(float dt, const sf::Vector2f& playerPos) {
    if (!isAlive()) return;

    // IA générique du Boss
    m_attackTimer += dt;
    executeAttackPattern(dt, playerPos);

    // Déplacement lent vers le joueur si trop loin
    sf::Vector2f dir = playerPos - m_position;
    float dist = std::sqrt(dir.x*dir.x + dir.y*dir.y);
    if (dist > 200.f) {
        m_position += (dir / dist) * m_speed * dt;
    }

    m_sprite.setPosition(m_position);

    // Animation (planches uniquement) : ligne de marche, ou ligne d'attaque en phase enragée.
    if (m_isSheet) {
        m_animTimer += dt;
        if (m_animTimer >= 0.10f) {
            m_animTimer = 0.f;
            m_animFrame = (m_animFrame + 1) % 8;
            int row = (m_phase >= 2) ? 2 : 3; // 3 = marche (phase 1), 2 = attaque (phase 2)
            m_sprite.setTextureRect(sf::IntRect(m_animFrame * m_frameW, row * m_frameH, m_frameW, m_frameH));
        }
    } else {
        // Boss en IMAGE UNIQUE (dragons / reine...) : animation procédurale pour les rendre
        // vivants sans planche de frames. Flottement vertical + "respiration" (pulsation
        // d'échelle) + regard tourné vers le joueur. Plus rapide/ample en phase enragée.
        m_idleTimer += dt;
        float rage = (m_phase >= 2) ? 1.8f : 1.f;
        float bob   = std::sin(m_idleTimer * 2.2f * rage) * 6.f * rage;        // lévitation (px)
        float breath = 1.f + std::sin(m_idleTimer * 1.6f * rage) * 0.035f;     // respiration
        float faceX = (playerPos.x < m_position.x) ? -1.f : 1.f;               // face au joueur
        m_sprite.setPosition(m_position.x, m_position.y + bob);
        m_sprite.setScale(faceX * m_baseScale * breath, m_baseScale * breath);
    }

    // Nettoyage visuel de la brûlure hérité d'Enemy
    if (m_fireTimer > 0.f) {
        m_fireTimer -= dt;
        m_fireTickTimer += dt;
        if (m_fireTickTimer >= 1.0f) { takeDamage(10, {0.f, 0.f}); m_fireTickTimer = 0.f; }
    }
}

void Boss::executeAttackPattern(float dt, const sf::Vector2f& playerPos) {
    sf::Vector2f dir = playerPos - m_position;
    float dist = std::sqrt(dir.x*dir.x + dir.y*dir.y);
    if (dist > 0) dir /= dist;

    // Pattern 1 : Tir de projectiles en cercle
    if (m_attackTimer > (m_phase == 1 ? 3.0f : 1.5f)) {
        int count = (m_phase == 1) ? 8 : 16;
        for (int i = 0; i < count; ++i) {
            float angle = (360.f / count) * i * (3.14159f / 180.f);
            sf::Vector2f pDir(std::cos(angle), std::sin(angle));
            m_pendingProjectiles.push_back(std::make_unique<Projectile>(m_position, pDir, 250.f, m_damage));
        }
        m_attackTimer = 0.f;
    }

    // Pattern 2 : Invocation (Spécifique à certains mondes)
    m_specialActionTimer += dt;
    if (m_specialActionTimer > 7.0f) {
        if (m_worldIdx == 1 || m_worldIdx == 4) {
            spawnMinion(m_position + sf::Vector2f(100, 0));
            spawnMinion(m_position + sf::Vector2f(-100, 0));
        }
        m_specialActionTimer = 0.f;
    }
}

void Boss::spawnMinion(const sf::Vector2f& pos) {
    if (p_minionTex) {
        auto minion = std::make_unique<Enemy>(*p_minionTex, EnemyType::Chaser);
        minion->setPosition(pos);
        m_pendingEnemies.push_back(std::move(minion));
    }
}