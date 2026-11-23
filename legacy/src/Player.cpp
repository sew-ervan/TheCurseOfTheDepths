#include "Player.h"
#include <cmath>
#include <algorithm>

Player::Player(const sf::Texture& texture, PlayerClass pClass)
    : m_class(pClass)
{
    m_sprite.setTexture(texture);

    // Bande horizontale de frames carrées (nb de frames = largeur / hauteur).
    sf::Vector2u tsz = texture.getSize();
    m_frameCount = (tsz.y > 0 && tsz.x > tsz.y) ? static_cast<int>(tsz.x / tsz.y) : 1;
    if (m_frameCount < 1) m_frameCount = 1;
    m_frameW = static_cast<int>(tsz.x) / m_frameCount;
    m_frameH = static_cast<int>(tsz.y);
    m_sprite.setTextureRect(sf::IntRect(0, 0, m_frameW, m_frameH));
    m_sprite.setOrigin(m_frameW / 2.f, m_frameH / 2.f); // Centre du sprite
    m_sprite.setScale(PLAYER_SCALE, PLAYER_SCALE);

    // Initialisation des stats selon la classe
    if (m_class == PlayerClass::Knight) {
        // Guerrier : tank. Beaucoup de vie et d'armure, un peu plus lent.
        // PAS de dash (voir canEverDash) ni d'attaque à distance.
        m_stats = {220, 25.f, 165.f, 25, 5};
        m_hasRangedWeapon = false;
    }
    else if (m_class == PlayerClass::Assassin) {
        m_stats = {80, 15.f, 260.f, 5, 25};  
        m_hasRangedWeapon = false;
    } 
    else if (m_class == PlayerClass::Mage) {
        m_stats = {60, 20.f, 200.f, 0, 10};  
        m_hasRangedWeapon = true;
    }

    m_health = m_stats.maxHealth;
    m_maxHealth = m_stats.maxHealth;

    // Configuration visuelle de l'attaque au corps à corps
    m_meleeHitbox.setFillColor(sf::Color(255, 255, 255, 150));
    m_meleeHitbox.setSize(sf::Vector2f(40.f, 40.f));
    m_meleeHitbox.setOrigin(20.f, 20.f);

    // Effet de coup d'épée : texture dédiée si présente, sinon croissant blanc généré.
    if (!m_slashTex.loadFromFile("assets/textures/slash.png")) {
        const int W = 56, H = 56;
        sf::Image img; img.create(W, H, sf::Color(0, 0, 0, 0));
        const float bx = 30.f, by = 28.f, bR = 25.f;  // grand disque
        const float sx = 16.f, sy = 28.f, sR = 24.f;  // petit disque soustrait -> croissant
        for (int y = 0; y < H; ++y) for (int x = 0; x < W; ++x) {
            float dBig   = std::sqrt((x - bx) * (x - bx) + (y - by) * (y - by));
            float dSmall = std::sqrt((x - sx) * (x - sx) + (y - sy) * (y - sy));
            float edge = std::min(bR - dBig, dSmall - sR); // >0 = dans le croissant
            if (edge > 0.f) {
                float a = std::min(1.f, edge / 3.f);       // bords adoucis
                img.setPixel(x, y, sf::Color(255, 255, 255, static_cast<sf::Uint8>(a * 235.f)));
            }
        }
        m_slashTex.loadFromImage(img);
    }
    m_slashTex.setSmooth(true);
    m_slashSprite.setTexture(m_slashTex);
    sf::Vector2u ss = m_slashTex.getSize();
    m_slashSprite.setOrigin(ss.x / 2.f, ss.y / 2.f);
    sf::Color slashTint = sf::Color::White;                       // teinte par classe
    if (m_class == PlayerClass::Assassin) slashTint = sf::Color(150, 240, 255);
    else if (m_class == PlayerClass::Mage) slashTint = sf::Color(220, 170, 255);
    m_slashSprite.setColor(slashTint);
    m_hasSlash = true;

    m_projectiles.reserve(64); // évite les réallocations de tir en tir
}

sf::FloatRect Player::getBounds() const {
    sf::FloatRect bounds = m_sprite.getGlobalBounds();
    // Hitbox recentrée au milieu du corps (ignorant les espaces vides de l'image 85x85)
    bounds.left += bounds.width * 0.25f;
    bounds.width *= 0.5f;
    bounds.top += bounds.height * 0.3f;
    bounds.height *= 0.7f;
    return bounds;
}

sf::FloatRect Player::getMeleeBounds() const {
    return m_meleeHitbox.getGlobalBounds();
}

void Player::update(float dt, bool up, bool down, bool left, bool right, bool dash) {
    if (m_invincibilityTimer > 0.f) m_invincibilityTimer -= dt;
    if (m_attackTimer > 0.f) m_attackTimer -= dt; else m_isAttacking = false;
    if (m_shootTimer > 0.f) m_shootTimer -= dt;
    if (m_dashCooldown > 0.f) m_dashCooldown -= dt;
    if (m_activeItemCooldown > 0.f) m_activeItemCooldown -= dt;

    if (m_shieldTimer > 0.f) m_shieldTimer -= dt;
    if (m_overdriveTimer > 0.f) m_overdriveTimer -= dt;
    
    if (m_poisonTimer > 0.f) {
        m_poisonTimer -= dt;
        if (static_cast<int>(m_poisonTimer * 10) % 5 == 0) m_health -= 1;
    }

    if (m_isPossessing) {
        m_possessionTimer -= dt;
        if (m_possessionTimer <= 0.f) m_isPossessing = false; 
    }

    if (std::abs(m_knockback.x) > 1.f || std::abs(m_knockback.y) > 1.f) {
        m_position += m_knockback * dt;
        m_knockback *= 0.9f; 
    }

    // --- LOGIQUE DE MOUVEMENT ---
    sf::Vector2f dir(0.f, 0.f);
    if (up) dir.y -= 1.f;
    if (down) dir.y += 1.f;
    if (left) dir.x -= 1.f;
    if (right) dir.x += 1.f;

    if (dir.x != 0.f || dir.y != 0.f) {
        float len = std::sqrt(dir.x * dir.x + dir.y * dir.y);
        dir /= len;
        m_lastMovementDir = dir;
        m_isMoving = true;
        if (!m_isDashing) m_facingLeft = (dir.x < 0.f); // Ne change pas de direction en plein dash
    } else {
        m_isMoving = false;
    }

    // --- DÉCLENCHEMENT DU DASH (Assassin uniquement) ---
    // Le dash offre 0.3s d'invincibilité (via isDashing) et se recharge en 10s.
    if (dash && canEverDash() && m_dashCooldown <= 0.f && !m_isDashing) {
        m_isDashing = true;
        m_dashTimer = 0.3f;                  // Durée du dash = fenêtre d'invincibilité (0.3s)
        m_dashCooldown = m_dashMaxCooldown;
        if (m_hasHermesBoots) m_dashCooldown *= 0.5f;         // Bottes d'Hermès : recharge deux fois plus vite
        if (m_class == PlayerClass::Assassin) m_dashCooldown *= 0.7f; // L'assassin garde l'avantage à l'esquive
        // Si on dash à l'arrêt, on dash vers l'avant
        if (!m_isMoving) {
            m_lastMovementDir = m_facingLeft ? sf::Vector2f(-1.f, 0.f) : sf::Vector2f(1.f, 0.f);
        }
    }

    // --- APPLICATION DU MOUVEMENT ---
    if (m_isDashing) {
        m_dashTimer -= dt;
        m_position += m_lastMovementDir * (m_stats.speed * 3.5f) * dt;
        if (m_dashTimer <= 0.f) m_isDashing = false;
    } else {
        float currentSpeed = m_stats.speed * (m_overdriveTimer > 0.f ? 1.5f : 1.0f);
        m_position += dir * currentSpeed * dt;

        // --- ANIMATION (Seulement si on ne dash pas) ---
        if (m_isMoving) {
            // Course : défilement de la bande horizontale.
            m_animationTimer += dt;
            if (m_animationTimer >= 0.08f) {
                m_animationTimer = 0.f;
                m_currentFrame = (m_currentFrame + 1) % m_frameCount;
            }
            m_sprite.setTextureRect(sf::IntRect(m_currentFrame * m_frameW, 0, m_frameW, m_frameH));
        } else {
            // Repos : première frame. (Le geste d'attaque est figuré par la hitbox de mêlée.)
            m_currentFrame = 0;
            m_sprite.setTextureRect(sf::IntRect(0, 0, m_frameW, m_frameH));
        }
    }

    // Limites des murs
    if (m_position.x < 40.f) m_position.x = 40.f;
    if (m_position.x > 1560.f) m_position.x = 1560.f; // 1600 - 40
    if (m_position.y < 40.f) m_position.y = 40.f;
    if (m_position.y > 1160.f) m_position.y = 1160.f; // 1200 - 40

    m_sprite.setPosition(m_position);
    
    // --- GESTION DES COULEURS ET DE LA DIRECTION ---
    if (m_facingLeft) m_sprite.setScale(-PLAYER_SCALE, PLAYER_SCALE);
    else m_sprite.setScale(PLAYER_SCALE, PLAYER_SCALE);

    if (m_isDashing) {
        m_sprite.setColor(sf::Color(150, 150, 255, 180)); // Effet Fantôme bleu
    } else if (m_invincibilityTimer > 0.f) {
        m_sprite.setColor((static_cast<int>(m_invincibilityTimer * 10) % 2 == 0) ? sf::Color(255, 100, 100, 150) : sf::Color::White);
    } else if (m_shieldTimer > 0.f) {
        m_sprite.setColor(sf::Color(100, 200, 255));
    } else if (m_overdriveTimer > 0.f) {
        m_sprite.setColor(sf::Color(255, 100, 50));
    } else if (m_poisonTimer > 0.f) {
        m_sprite.setColor(sf::Color(100, 255, 100));
    } else {
        m_sprite.setColor(sf::Color::White);
    }

    for (auto it = m_projectiles.begin(); it != m_projectiles.end(); ) {
        (*it)->update(dt);
        if ((*it)->isDestroyed()) it = m_projectiles.erase(it);
        else ++it;
    }
}

void Player::attack(const sf::Vector2f& target) {
    if (m_isDashing) return; // Pas d'attaque en dashant

    if (m_attackTimer <= 0.f) {
        m_isAttacking = true;
        float attackSpeed = (m_class == PlayerClass::Assassin) ? 0.2f : 0.4f;
        if (m_overdriveTimer > 0.f) attackSpeed *= 0.5f;
        m_attackTimer = attackSpeed;

        sf::Vector2f dir = target - m_position;
        float len = std::sqrt(dir.x * dir.x + dir.y * dir.y);
        if (len > 0) dir /= len;

        m_meleeHitbox.setPosition(m_position + dir * 30.f);

        // Oriente l'effet de slash vers la cible.
        m_attackDuration = attackSpeed;
        if (m_hasSlash) {
            float ang = std::atan2(dir.y, dir.x) * 180.f / 3.14159265f;
            m_slashSprite.setPosition(m_position + dir * 30.f);
            m_slashSprite.setRotation(ang);
        }
    }
}

bool Player::canShoot() const { return m_hasRangedWeapon && m_shootTimer <= 0.f; }

void Player::shoot(const sf::Vector2f& target) {
    if (m_isDashing || !canShoot()) return; // Pas de tir en dashant

    sf::Vector2f dir = target - m_position;
    float len = std::sqrt(dir.x * dir.x + dir.y * dir.y);
    if (len > 0) dir /= len;

    int dmg = m_stats.damage * (m_overdriveTimer > 0.f ? 1.5f : 1.0f);
    float speed = 400.f;
    float cooldown = 0.5f;

    auto fireProjectile = [&](sf::Vector2f pDir, bool isSoul = false) {
        auto p = std::make_unique<Projectile>(m_position, pDir, speed, dmg);
        if (m_hasBouncingBullets) p->setMaxBounces(3);
        if (m_hasModPiercing) p->setPiercing(true);
        if (m_hasModBoomerang) p->setBoomerang(true);
        if (isSoul) p->setSoul(true);
        m_projectiles.push_back(std::move(p));
    };

    if (m_activeItem == ActiveItemType::SoulAmulet && m_activeItemCooldown > 0.f && m_activeItemCooldown > m_activeItemMaxCooldown - 2.f) {
        fireProjectile(dir, true);
        m_shootTimer = 2.0f;
        return;
    }

    if (m_weaponType == WeaponType::Basic) {
        fireProjectile(dir);
        if (m_hasMultiShot) {
            fireProjectile(sf::Vector2f(dir.x * std::cos(0.2f) - dir.y * std::sin(0.2f), dir.x * std::sin(0.2f) + dir.y * std::cos(0.2f)));
            fireProjectile(sf::Vector2f(dir.x * std::cos(-0.2f) - dir.y * std::sin(-0.2f), dir.x * std::sin(-0.2f) + dir.y * std::cos(-0.2f)));
        }
    } 
    else if (m_weaponType == WeaponType::Shotgun) {
        cooldown = 0.8f;
        int pellets = m_hasModSpread ? 7 : 4;
        for (int i = 0; i < pellets; ++i) {
            float spread = ((std::rand() % 100) - 50) / 100.f * 0.5f;
            sf::Vector2f pDir(dir.x * std::cos(spread) - dir.y * std::sin(spread), dir.x * std::sin(spread) + dir.y * std::cos(spread));
            fireProjectile(pDir);
        }
    } 
    else if (m_weaponType == WeaponType::Laser) {
        speed = 800.f; cooldown = 0.3f;
        fireProjectile(dir);
        if (m_hasModSpread) fireProjectile(sf::Vector2f(-dir.x, -dir.y)); 
    } 
    else if (m_weaponType == WeaponType::Boomerang) {
        cooldown = 0.6f;
        auto p = std::make_unique<Projectile>(m_position, dir, 300.f, dmg);
        p->setBoomerang(true);
        m_projectiles.push_back(std::move(p));
    }

    if (m_overdriveTimer > 0.f) cooldown *= 0.5f;
    m_shootTimer = cooldown;
}

void Player::takeDamage(int dmg, const sf::Vector2f& kb, bool& parried) {
    parried = false;
    if (isInvincible()) return;

    if (m_isAttacking && m_attackTimer > 0.2f) { parried = true; return; }

    if (m_shieldTimer > 0.f) {
        m_shieldTimer = 0.f; 
        m_invincibilityTimer = 1.0f;
        return;
    }

    int finalDmg = dmg;
    if (m_armor > 0) {
        int mitigated = std::min(finalDmg, m_armor * 5);
        m_armor -= std::max(1, mitigated / 5);
        finalDmg -= mitigated;
    }

    if (finalDmg > 0) {
        m_health -= finalDmg;
        m_knockback = kb;
    }
    m_invincibilityTimer = 1.0f;
}

void Player::heal(int amount) { m_health = std::min(m_health + amount, m_stats.maxHealth); }
void Player::restoreArmor(int amount) { m_armor = std::min(m_armor + amount, m_stats.maxArmor); }
void Player::applyPoison(float duration) { if (m_shieldTimer <= 0.f) m_poisonTimer = duration; }
void Player::sacrificeMaxHealth(int amount) { m_stats.maxHealth -= amount; if (m_health > m_stats.maxHealth) m_health = m_stats.maxHealth; }

void Player::addGold(int amount) { m_gold = std::max(0, m_gold + amount); }
void Player::addKeys(int amount) { m_keys += amount; }
void Player::useKey() { if (m_keys > 0) m_keys--; }
void Player::addBomb() { m_bombs++; }
bool Player::tryUseBomb() { if (m_bombs > 0) { m_bombs--; return true; } return false; }

void Player::useActiveItem() {
    if (m_activeItemCooldown > 0.f || m_activeItem == ActiveItemType::None) return;

    if (m_activeItem == ActiveItemType::Medkit) { heal(40); m_activeItemMaxCooldown = 20.f; } 
    else if (m_activeItem == ActiveItemType::ShieldGen) { m_shieldTimer = 5.0f; m_activeItemMaxCooldown = 15.f; } 
    else if (m_activeItem == ActiveItemType::Overdrive) { m_overdriveTimer = 4.0f; m_activeItemMaxCooldown = 25.f; }
    else if (m_activeItem == ActiveItemType::SoulAmulet) { m_activeItemMaxCooldown = 30.f; }

    m_activeItemCooldown = m_activeItemMaxCooldown;
}

float Player::getItemCooldownRatio() const {
    if (m_activeItem == ActiveItemType::None) return 0.f;
    return m_activeItemCooldown / m_activeItemMaxCooldown;
}

void Player::possessEnemy(int enemyType, int originalHp) {
    m_isPossessing = true;
    m_possessionTimer = 15.0f; 
    m_possessedType = enemyType;
    heal(originalHp); 
    m_stats.damage += 10.f; 
}

void Player::draw(sf::RenderTarget& window) const {
    // Ombre portée (ellipse) sous les pieds, dimensionnée selon la taille du sprite.
    float feet = m_frameH * 0.5f * PLAYER_SCALE;
    float r = m_frameW * 0.5f * PLAYER_SCALE * 0.5f;
    sf::CircleShape shadow(r);
    shadow.setOrigin(r, r);
    shadow.setScale(1.f, 0.4f);
    shadow.setFillColor(sf::Color(0, 0, 0, 90));
    shadow.setPosition(m_position.x, m_position.y + feet - 4.f);
    window.draw(shadow);

    window.draw(m_sprite);
    if (m_isAttacking && m_hasSlash) {
        // Slash visible surtout au début du coup (flash rapide), estompé et légèrement agrandi.
        float dur = (m_attackDuration > 0.f) ? m_attackDuration : 0.4f;
        float win = 0.4f * dur;                       // fenêtre visible = 40 % initiaux du coup
        if (m_attackTimer > dur - win) {
            float lp = (m_attackTimer - (dur - win)) / win; // 1 -> 0 sur la fenêtre
            sf::Sprite s = m_slashSprite;
            sf::Color c = s.getColor();
            c.a = static_cast<sf::Uint8>(std::min(1.f, lp) * 230.f);
            s.setColor(c);
            float sc = 1.f + (1.f - lp) * 0.45f;
            s.setScale(sc, sc);
            window.draw(s, sf::BlendAdd);
        }
    }
    for (const auto& p : m_projectiles) p->draw(window);
}