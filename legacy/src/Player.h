#pragma once
#include "Entity.h"
#include "Projectile.h"
#include <vector>
#include <memory>
#include <string>

// Enumérations pour les différentes mécaniques du joueur
enum class PlayerClass { Knight, Assassin, Mage };
enum class WeaponType { Basic = 0, Shotgun = 1, Laser = 2, Boomerang = 3 };
enum class ActiveItemType { None = 0, Medkit = 1, ShieldGen = 2, Overdrive = 3, SoulAmulet = 4 };

// Structure regroupant les statistiques principales
struct PlayerStats {
    int maxHealth;
    float damage;
    float speed;
    int maxArmor;
    int critChance; // Pourcentage (0-100)
};

class Player : public Entity {
public:
    // Constructeur avec UNE SEULE texture (Spritesheet)
    Player(const sf::Texture& texture, PlayerClass pClass);

    // --- Boucle Principale ---
    void update(float dt, bool up, bool down, bool left, bool right, bool dash);
    void draw(sf::RenderTarget& window) const override;

    // Surcharge de update() pure virtuelle de Entity
    void update(float dt) override { (void)dt; } 

    // --- Actions Offensives ---
    void attack(const sf::Vector2f& target);
    void shoot(const sf::Vector2f& target);
    bool canShoot() const;

    // --- Hitboxes et Collisions ---
    sf::FloatRect getBounds() const; 
    sf::FloatRect getMeleeBounds() const;

    // --- Système de Dégâts et Soins ---
    void takeDamage(int dmg, const sf::Vector2f& kb, bool& parried);
    void heal(int amount);
    void restoreArmor(int amount);
    void applyPoison(float duration);
    void sacrificeMaxHealth(int amount);

    // --- Inventaire et Ressources ---
    void addGold(int amount);
    int getGold() const { return m_gold; }

    void addKeys(int amount);
    int getKeys() const { return m_keys; }
    void useKey();
    void setKeys(int amount) { m_keys = amount; }

    void addBomb();
    int getBombCount() const { return m_bombs; }
    bool tryUseBomb();
    void setBombs(int amount) { m_bombs = amount; }
    void setMaxBombs(int max) { m_maxBombs = max; }
    void resetBombs() { m_bombs = m_maxBombs; }

    // --- Getters & Setters ---
    PlayerStats& getStats() { return m_stats; }
    const PlayerStats& getStats() const { return m_stats; }
    
    int getArmor() const { return m_armor; }
    void setArmor(int amount) { m_armor = amount; }
    void setHealth(int amount) { m_health = amount; }

    bool isAttacking() const { return m_isAttacking; }
    bool isDashing() const { return m_isDashing; }
    bool isInvincible() const { return m_invincibilityTimer > 0.f || m_isDashing; }

    // Seul l'Assassin possède l'esquive (dash).
    bool canEverDash() const { return m_class == PlayerClass::Assassin; }

    // Ratio de recharge du dash (1 = prêt à l'emploi, 0 = vient d'être utilisé).
    float getDashReadyRatio() const {
        if (m_dashMaxCooldown <= 0.f) return 1.f;
        float r = 1.f - (m_dashCooldown / m_dashMaxCooldown);
        return r < 0.f ? 0.f : (r > 1.f ? 1.f : r);
    }

    std::vector<std::unique_ptr<Projectile>>& getProjectiles() { return m_projectiles; }

    // --- Compétences Passives ---
    void unlockBouncingBullets() { m_hasBouncingBullets = true; }
    bool hasBouncingBullets() const { return m_hasBouncingBullets; }

    void unlockFireBlade() { m_hasFireBlade = true; }
    bool hasFireBlade() const { return m_hasFireBlade; }

    void unlockLeech() { m_hasLeech = true; }
    bool hasLeech() const { return m_hasLeech; }

    void unlockMultiShot() { m_hasMultiShot = true; }
    bool hasMultiShot() const { return m_hasMultiShot; }

    void unlockPickaxe() { m_hasPickaxe = true; }
    bool hasPickaxe() const { return m_hasPickaxe; }

    void unlockHermesBoots() { m_hasHermesBoots = true; m_stats.speed += 50.f; }
    bool hasHermesBoots() const { return m_hasHermesBoots; }

    void unlockDemonHeart() { m_hasDemonHeart = true; m_stats.maxHealth += 50; m_health += 50; }
    bool hasDemonHeart() const { return m_hasDemonHeart; }

    void unlockModPiercing() { m_hasModPiercing = true; }
    bool hasModPiercing() const { return m_hasModPiercing; }

    void unlockModBoomerang() { m_hasModBoomerang = true; }
    bool hasModBoomerang() const { return m_hasModBoomerang; }

    void unlockModSpread() { m_hasModSpread = true; }
    bool hasModSpread() const { return m_hasModSpread; }

    void setHasRangedWeapon(bool val) { m_hasRangedWeapon = val; }

    // --- Gestion des Armes et Objets Actifs ---
    void setWeaponType(WeaponType t) { m_weaponType = t; m_hasRangedWeapon = true; }
    WeaponType getWeaponType() const { return m_weaponType; }
    int getCurrentWeaponIdx() const { return static_cast<int>(m_weaponType); }

    void setActiveItem(ActiveItemType t) { m_activeItem = t; m_activeItemCooldown = 0.f; }
    ActiveItemType getActiveItem() const { return m_activeItem; }
    void useActiveItem();
    float getItemCooldownRatio() const;

    // --- Mécaniques Spéciales ---
    bool isInDarkDimension() const { return m_madnessLevel >= 100.f; }
    void purifyMadness() { m_madnessLevel = 0.f; }
    
    void possessEnemy(int enemyType, int originalHp);
    bool isPossessing() const { return m_isPossessing; }

private:
    PlayerClass m_class;
    PlayerStats m_stats;

    int m_gold = 0;
    int m_keys = 0;
    int m_bombs = 1;
    int m_maxBombs = 1;
    int m_armor = 0;

    sf::Vector2f m_velocity;
    sf::Vector2f m_lastMovementDir;
    sf::Vector2f m_knockback;
    bool m_isMoving = false;
    bool m_facingLeft = false;

    float m_invincibilityTimer = 0.f;
    float m_attackTimer = 0.f;
    float m_shootTimer = 0.f;
    float m_dashTimer = 0.f;
    float m_dashCooldown = 0.f;
    float m_dashMaxCooldown = 10.f; // Rechargement du dash (spec : 10 secondes)
    float m_poisonTimer = 0.f;

    bool m_isAttacking = false;
    bool m_isDashing = false;

    std::vector<std::unique_ptr<Projectile>> m_projectiles;

    bool m_hasBouncingBullets = false;
    bool m_hasFireBlade = false;
    bool m_hasLeech = false;
    bool m_hasMultiShot = false;
    bool m_hasPickaxe = false;
    bool m_hasHermesBoots = false;
    bool m_hasDemonHeart = false;
    bool m_hasRangedWeapon = false;
    
    bool m_hasModPiercing = false;
    bool m_hasModBoomerang = false;
    bool m_hasModSpread = false;

    WeaponType m_weaponType = WeaponType::Basic;
    ActiveItemType m_activeItem = ActiveItemType::None;
    float m_activeItemCooldown = 0.f;
    float m_activeItemMaxCooldown = 15.f;

    float m_shieldTimer = 0.f;
    float m_overdriveTimer = 0.f;

    float m_madnessLevel = 0.f; 
    bool m_isPossessing = false;
    float m_possessionTimer = 0.f;
    int m_possessedType = -1;

    // --- ANIMATIONS ET VISUELS ---
    // Convention : bande horizontale de frames carrées (comme les monstres).
    // Le nombre de frames est déduit du ratio largeur/hauteur de la texture.
    static constexpr float PLAYER_SCALE = 2.2f; // Agrandissement du sprite (pixel art)
    int m_frameW = 32;
    int m_frameH = 32;
    int m_frameCount = 1;

    sf::RectangleShape m_meleeHitbox;
    int m_currentFrame = 0;
    float m_animationTimer = 0.f;

    // Effet visuel de coup d'épée (slash) : texture orientée vers la cible, dessinée en
    // additif et estompée sur la durée du coup.
    sf::Texture m_slashTex;
    sf::Sprite m_slashSprite;
    bool m_hasSlash = false;
    float m_attackDuration = 0.4f;
};