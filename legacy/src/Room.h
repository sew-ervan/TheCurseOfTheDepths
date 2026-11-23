#pragma once
#include <SFML/Graphics.hpp>
#include <vector>
#include <memory>
#include <string>

#include "Worldgenerator.h"
#include "Enemy.h"
#include "Boss.h"
#include "TileMap.h"
#include "Crate.h"
#include "Spike.h"
#include "Chest.h"
#include "ParticleSystem.h"
#include "Projectile.h"
#include "Player.h" 

// --- STRUCTURES DE DONNÉES VISUELLES ET INTERACTIVES ---

struct DamageText { 
    sf::Text text; 
    float timer; 
    sf::Vector2f velocity; 
};

struct BloodStain { 
    sf::CircleShape shape; 
};

enum class DropType { Heal, Gold };

struct ItemDrop { 
    sf::Sprite sprite; 
    DropType type; 
    int value; 
    float lifeTime; 
};

struct SecretWall { 
    sf::FloatRect bounds; 
    bool broken = false; 
};

struct CasinoMachine { 
    sf::FloatRect bounds; 
    sf::Sprite sprite; 
};

struct PoisonPuddle { 
    sf::Vector2f pos; 
    float radius; 
};

struct Turret { 
    sf::FloatRect bounds; 
    sf::Vector2f dir; 
    float cooldown; 
};

struct Footprint { 
    sf::Vector2f pos; 
    float lifeTime; 
};

// --- MÉCANIQUES AVANCÉES ---

enum class ArtifactType { HermesBoots, DemonHeart };

struct ArtifactPedestal { 
    sf::FloatRect bounds; 
    sf::Sprite sprite; 
    ArtifactType type; 
    bool isTaken = false; 
};

// Le Cristal à détruire pour fuir la Dimension Sombre
struct VoidCrystal { 
    sf::FloatRect bounds; 
    sf::Sprite sprite; 
    int hp = 100; 
    bool active = false; 
};

class Room {
public:
    struct Door { 
        sf::FloatRect bounds; 
        std::string direction; 
    };
    
    struct Altar { 
        sf::Sprite sprite; 
        bool isUsed = false; 
        int passiveType = 0; 
        sf::FloatRect getBounds() const { return sprite.getGlobalBounds(); } 
    };

    Room() = default;

    // Charge la salle (décors, entités, PNJ) en fonction des données du générateur
    void load(const RoomData& data, const sf::Texture& walkerTex, const sf::Texture& chaserTex, 
              const sf::Texture& shooterTex, const sf::Texture& bossTex, const sf::Texture& coinTex, 
              const sf::Texture& heartTex, const sf::Texture& chestTex, const sf::Texture& crateTex, 
              const sf::Texture& floorTex, const sf::Texture& merchantTex, 
              int worldIdx, int difficulty, int loopCount);

    // Mise à jour de la logique de la salle (collisions, IA, durée de vie des entités)
    void update(float dt, Player* player);
    
    // Affichage de tous les éléments de la salle
    void draw(sf::RenderTarget& window, const sf::Vector2f& playerPos);

    // Fonctions d'interface flottante (Feedback)
    void spawnDamageText(const sf::Vector2f& pos, int amount, sf::Color color);
    void spawnText(const sf::Vector2f& pos, const std::string& text, sf::Color color);

    // Options graphiques
    void setHighParticles(bool v) { m_highParticles = v; }
    void setDarkRoom(bool v) { m_isDarkRoom = v; } 
    void setFootprintsEnabled(bool v) { m_optFootprints = v; }
    void setDynamicLightsEnabled(bool v) { m_optDynamicLights = v; }

    // --- Accesseurs (Getters) ---
    const std::vector<Door>& getDoors() const { return m_doors; }
    std::vector<std::unique_ptr<Enemy>>& getEnemies() { return m_enemies; }
    std::vector<std::unique_ptr<Crate>>& getCrates() { return m_crates; }
    std::vector<std::unique_ptr<Chest>>& getChests() { return m_chests; }
    std::vector<SecretWall>& getSecretWalls() { return m_secretWalls; }
    std::vector<CasinoMachine>& getCasinos() { return m_casinos; }
    std::vector<Altar>& getAltars() { return m_altars; }
    std::vector<ArtifactPedestal>& getArtifacts() { return m_artifacts; }
    
    void clearArtifacts() { for (auto& a : m_artifacts) a.isTaken = true; }
    // Portail de sortie (centre-haut de la salle de boss), apparaît une fois le boss vaincu.
    sf::FloatRect getExitPortalBounds() const { return sf::FloatRect(768.f, 268.f, 64.f, 64.f); }
    
    std::string getName() const { return m_roomData.name; }
    bool isBossRoom() const { return m_roomData.type == RoomType::Boss; }
    
    // Accesseurs PNJ
    bool hasMerchant() const { return m_hasMerchant; }
    sf::FloatRect getMerchantBounds() const { return m_merchantSprite.getGlobalBounds(); }
    
    bool hasBlacksmith() const { return m_hasBlacksmith; }
    sf::FloatRect getBlacksmithBounds() const { return m_blacksmithSprite.getGlobalBounds(); }

    bool hasBroker() const { return m_hasBroker; }
    sf::FloatRect getBrokerBounds() const { return m_brokerSprite.getGlobalBounds(); }

    bool hasAnvil() const { return m_hasAnvil; }
    sf::FloatRect getAnvilBounds() const { return m_anvilSprite.getGlobalBounds(); }

    // État de la salle
    bool isDoorsOpen() const {
        if (m_voidCrystal.active) return false; // On ne peut pas fuir la dimension sombre
        if (isBossRoom() && !m_bossActivated) return true; 
        return m_enemies.empty() && m_spawningEnemies.empty();
    }
    bool isCleared() const { return m_enemies.empty() && m_spawningEnemies.empty(); }

    // Hit-stop : renvoie true (et réarme) si un coup à l'épée a porté pendant la frame.
    bool consumeMeleeHit() { bool h = m_meleeHitOccurred; m_meleeHitOccurred = false; return h; }

    // Boss
    bool isBossReadyToTalk() const { return isBossRoom() && !m_bossActivated && !m_enemies.empty(); }
    void activateBoss() { m_bossActivated = true; }
    sf::FloatRect getBossBounds() const;
    std::string getBossName() const;
    
    void breakSecretWall(int index);

private:
    TileMap m_tileMap;
    std::vector<Door> m_doors;
    std::vector<SecretWall> m_secretWalls;
    std::vector<CasinoMachine> m_casinos;
    std::vector<ArtifactPedestal> m_artifacts; 
    
    std::vector<PoisonPuddle> m_puddles;
    std::vector<Turret> m_turrets;
    std::vector<Footprint> m_footprints; 
    
    std::vector<std::unique_ptr<Enemy>> m_enemies;
    std::vector<std::unique_ptr<Enemy>> m_spawningEnemies; 
    
    std::vector<std::unique_ptr<Crate>> m_crates;
    std::vector<std::unique_ptr<Spike>> m_spikes;
    std::vector<std::unique_ptr<Chest>> m_chests;
    std::vector<Altar> m_altars;
    
    std::vector<std::unique_ptr<Projectile>> m_enemyProjectiles;
    std::vector<ItemDrop> m_drops;
    std::vector<DamageText> m_damageTexts;
    std::vector<BloodStain> m_bloodStains; 
    ParticleSystem m_particles;

    RoomData m_roomData;
    sf::Vector2f m_lastPlayerPos; 
    
    VoidCrystal m_voidCrystal;
    bool m_wasInDarkDimension = false;
    
    bool m_highParticles = true;
    bool m_isDarkRoom = false;
    bool m_meleeHitOccurred = false; // mis à true quand un coup d'épée touche un ennemi (hit-stop)
    bool m_optFootprints = true;
    bool m_optDynamicLights = true;

    // Pointeurs vers les textures chargées dans le Game (optimisation mémoire)
    const sf::Texture* p_walkerTex = nullptr;
    const sf::Texture* p_chaserTex = nullptr;
    const sf::Texture* p_shooterTex = nullptr;
    const sf::Texture* p_chestTex = nullptr;
    const sf::Texture* p_coinTex = nullptr;
    const sf::Texture* p_heartTex = nullptr;
    const sf::Texture* p_crateTex = nullptr;
    const sf::Texture* p_merchantTex = nullptr; 
    const sf::Texture* p_floorTex = nullptr;
    
    sf::Sprite m_floorSprite;        // Conservé pour compatibilité (plus dessiné directement)
    sf::VertexArray m_floorVerts;    // Sol : grille texturée avec variation de teinte par tuile
    sf::VertexArray m_floorDecor;    // Détails de sol procéduraux (fissures, herbes, flaques)

    // Sprites des PNJs
    bool m_hasMerchant = false;
    sf::Sprite m_merchantSprite;

    bool m_hasBlacksmith = false;
    sf::Sprite m_blacksmithSprite;

    bool m_hasBroker = false;
    sf::Sprite m_brokerSprite;
    
    bool m_hasAnvil = false;
    sf::Sprite m_anvilSprite;
    
    int m_worldIdx = 0;
    int m_currentWave = 0;
    int m_maxWaves = 3;
    bool m_challengeStarted = false;
    float m_spawnTimer = 0.f;
    bool m_bossActivated = false;

    void spawnWave();
    void triggerCrateExplosion(const sf::Vector2f& pos, Player* player);
};