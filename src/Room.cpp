#include "Room.h"
#include "ResourceManager.h" 
#include <cstdlib>
#include <algorithm>
#include <cmath>

sf::FloatRect Room::getBossBounds() const {
    for (const auto& e : m_enemies) { 
        if (e->getType() == EnemyType::Boss) return e->getBounds(); 
    } 
    return sf::FloatRect();
}

std::string Room::getBossName() const {
    for (const auto& e : m_enemies) {
        if (e->getType() == EnemyType::Boss) {
            return static_cast<Boss*>(e.get())->getName(); // type déjà garanti par getType()
        }
    } 
    return "Boss";
}

void Room::load(const RoomData& data, const sf::Texture& walkerTex, const sf::Texture& chaserTex, 
                const sf::Texture& shooterTex, const sf::Texture& bossTex, const sf::Texture& coinTex, 
                const sf::Texture& heartTex, const sf::Texture& chestTex, const sf::Texture& crateTex, 
                const sf::Texture& floorTex, const sf::Texture& merchantTex, 
                int worldIdx, int difficulty, int loopCount) 
{
    m_roomData = data;
    p_walkerTex = &walkerTex; 
    p_chaserTex = &chaserTex; 
    p_shooterTex = &shooterTex; 
    p_chestTex = &chestTex; 
    p_coinTex = &coinTex; 
    p_heartTex = &heartTex; 
    p_crateTex = &crateTex;
    p_merchantTex = &merchantTex; 
    m_worldIdx = worldIdx;
    
    p_floorTex = &floorTex;

    // --- SOL VARIÉ : grille texturée avec teinte de biome + détails procéduraux ---
    sf::Color biome(120, 120, 130);
    sf::Color accent(80, 90, 80, 120); // Teinte des détails (herbe / lave / éclat)
    if (m_worldIdx == 0)      { biome = sf::Color(165, 165, 175); accent = sf::Color(90, 90, 105, 110); } // Pierre
    else if (m_worldIdx == 1) { biome = sf::Color(110, 165, 105); accent = sf::Color(60, 150, 70, 120); } // Forêt (herbe)
    else if (m_worldIdx == 2) { biome = sf::Color(185, 105, 95);  accent = sf::Color(210, 80, 40, 120); } // Enfer (lave)
    else                      { biome = sf::Color(135, 100, 165); accent = sf::Color(100, 60, 170, 120); } // Abîme

    auto cl = [](int v) { return static_cast<sf::Uint8>(v < 0 ? 0 : (v > 255 ? 255 : v)); };

    sf::Vector2u fts = p_floorTex->getSize();
    if (fts.x == 0 || fts.y == 0) fts = sf::Vector2u(64, 64);
    const float tile = 64.f;
    const int cols = static_cast<int>(1600.f / tile) + 1;
    const int rows = static_cast<int>(1216.f / tile) + 1;

    m_floorVerts.setPrimitiveType(sf::Quads);
    m_floorVerts.clear();
    m_floorDecor.setPrimitiveType(sf::Quads);
    m_floorDecor.clear();

    auto addDecorQuad = [&](float x, float y, float w, float h, sf::Color col) {
        m_floorDecor.append(sf::Vertex(sf::Vector2f(x, y), col));
        m_floorDecor.append(sf::Vertex(sf::Vector2f(x + w, y), col));
        m_floorDecor.append(sf::Vertex(sf::Vector2f(x + w, y + h), col));
        m_floorDecor.append(sf::Vertex(sf::Vector2f(x, y + h), col));
    };

    for (int r = 0; r < rows; ++r) {
        for (int c = 0; c < cols; ++c) {
            float x = c * tile, y = r * tile;
            int n = (std::rand() % 25) - 12; // Variation de teinte par tuile (casse la répétition)
            sf::Color t(cl(biome.r + n), cl(biome.g + n), cl(biome.b + n));

            // Tuile texturée (une tuile complète de la texture de sol par cellule).
            m_floorVerts.append(sf::Vertex(sf::Vector2f(x, y), t, sf::Vector2f(0.f, 0.f)));
            m_floorVerts.append(sf::Vertex(sf::Vector2f(x + tile, y), t, sf::Vector2f((float)fts.x, 0.f)));
            m_floorVerts.append(sf::Vertex(sf::Vector2f(x + tile, y + tile), t, sf::Vector2f((float)fts.x, (float)fts.y)));
            m_floorVerts.append(sf::Vertex(sf::Vector2f(x, y + tile), t, sf::Vector2f(0.f, (float)fts.y)));

            // Détails occasionnels : fissures et accents de biome.
            int feat = std::rand() % 100;
            if (feat < 7) {
                float fx = x + 10.f + std::rand() % 30, fy = y + 10.f + std::rand() % 30;
                addDecorQuad(fx, fy, 18.f + std::rand() % 14, 3.f, sf::Color(0, 0, 0, 70)); // Fissure
            } else if (feat < 14) {
                float fx = x + 8.f + std::rand() % 30, fy = y + 8.f + std::rand() % 30;
                float s = 8.f + std::rand() % 12;
                addDecorQuad(fx, fy, s, s, accent); // Touffe d'herbe / flaque / éclat
            }
        }
    }

    m_currentWave = 0; 
    m_challengeStarted = false; 
    m_lastPlayerPos = sf::Vector2f(800.f, 600.f); // Nouveau centre
    
    m_doors.clear(); m_enemies.clear(); m_spawningEnemies.clear(); 
    m_crates.clear(); m_spikes.clear(); m_chests.clear(); 
    m_altars.clear(); m_damageTexts.clear(); m_enemyProjectiles.clear(); 
    m_drops.clear(); m_bloodStains.clear(); m_secretWalls.clear();
    m_enemyProjectiles.reserve(128); m_bloodStains.reserve(64); // évite les réallocations en combat
    m_casinos.clear(); m_puddles.clear(); m_turrets.clear(); 
    m_footprints.clear(); m_artifacts.clear(); 
    
    m_voidCrystal.active = false; 
    m_wasInDarkDimension = false;

    // --- GENERATION NOUVELLE MAP (1600x1216 -> 50x38 cases de 32px) ---
    std::vector<std::string> layout(38, std::string(50, ' '));
    for (int r = 0; r < 38; ++r) { 
        for (int c = 0; c < 50; ++c) { 
            if (r == 0 || r == 37 || c == 0 || c == 49) layout[r][c] = '#'; 
        } 
    }
    
    // Perçage des murs (au milieu)
    if (data.hasNorthDoor) { layout[0][24] = ' '; layout[0][25] = ' '; layout[0][26] = ' '; }
    if (data.hasSouthDoor) { layout[37][24] = ' '; layout[37][25] = ' '; layout[37][26] = ' '; }
    if (data.hasEastDoor)  { layout[18][49] = ' '; layout[19][49] = ' '; layout[20][49] = ' '; }
    if (data.hasWestDoor)  { layout[18][0] = ' '; layout[19][0] = ' '; layout[20][0] = ' '; }
    m_tileMap.loadFromData(layout);

    auto addDoor = [&](float x, float y, float w, float h, const std::string& dir) { 
        m_doors.push_back({sf::FloatRect(x, y, w, h), dir}); 
    };
    
    // Nouvelles dimensions des portes
    if (data.hasNorthDoor) addDoor(768.f, 0.f, 96.f, 32.f, "North");
    if (data.hasSouthDoor) addDoor(768.f, 1184.f, 96.f, 32.f, "South");
    if (data.hasEastDoor)  addDoor(1568.f, 576.f, 32.f, 96.f, "East");
    if (data.hasWestDoor)  addDoor(0.f, 576.f, 32.f, 96.f, "West");

    m_hasMerchant = false; m_hasBlacksmith = false; m_hasBroker = false; m_hasAnvil = false;

    // --- NOUVEAU CENTRE DE SALLE : 800, 600 ---
    if (data.type == RoomType::Shop) {
        m_hasMerchant = true; 
        m_merchantSprite.setTexture(merchantTex);
        sf::FloatRect b = m_merchantSprite.getLocalBounds(); 
        if(b.width > 0) m_merchantSprite.setOrigin(b.width/2.f, b.height/2.f);
        m_merchantSprite.setPosition(800.f, 600.f);
        // Echelle adaptative : on vise ~70 px de haut quelle que soit la taille
        // source du sprite (marchand 84x84, ou carre de secours 32x32).
        float mScale = (b.height > 0.f) ? (70.f / b.height) : 2.f;
        m_merchantSprite.setScale(mScale, mScale);
    }
    else if (data.type == RoomType::Start) {
        m_hasBlacksmith = true;
        m_blacksmithSprite.setTexture(merchantTex);
        m_blacksmithSprite.setColor(sf::Color(200, 100, 100)); 
        sf::FloatRect b = m_blacksmithSprite.getLocalBounds(); 
        if(b.width > 0) m_blacksmithSprite.setOrigin(b.width/2.f, b.height/2.f);
        m_blacksmithSprite.setPosition(600.f, 600.f); 
        m_blacksmithSprite.setScale(2.f, 2.f);

        m_hasAnvil = true;
        m_anvilSprite.setTexture(crateTex);
        m_anvilSprite.setColor(sf::Color(120, 20, 20)); 
        sf::FloatRect ab = m_anvilSprite.getLocalBounds();
        if(ab.width > 0) m_anvilSprite.setOrigin(ab.width/2.f, ab.height/2.f);
        m_anvilSprite.setPosition(600.f, 500.f); 
        m_anvilSprite.setScale(1.5f, 1.5f);

        CasinoMachine cm; 
        cm.sprite.setTexture(crateTex); 
        cm.sprite.setColor(sf::Color(255, 215, 0));
        cm.sprite.setPosition(1000.f, 600.f); 
        cm.sprite.setScale(1.5f, 1.5f);
        cm.bounds = cm.sprite.getGlobalBounds(); 
        m_casinos.push_back(cm);
    }
    else if (data.type == RoomType::Treasure) {
        ArtifactPedestal a1; a1.type = ArtifactType::HermesBoots;
        a1.sprite.setTexture(*p_chestTex); a1.sprite.setColor(sf::Color(100, 200, 255));
        a1.sprite.setOrigin(12.f, 12.f); a1.sprite.setPosition(700.f, 600.f); 
        a1.sprite.setScale(1.5f, 1.5f); a1.bounds = a1.sprite.getGlobalBounds();
        
        ArtifactPedestal a2; a2.type = ArtifactType::DemonHeart;
        a2.sprite.setTexture(*p_heartTex); a2.sprite.setColor(sf::Color(150, 0, 0));
        a2.sprite.setOrigin(8.f, 8.f); a2.sprite.setPosition(900.f, 600.f); 
        a2.sprite.setScale(2.f, 2.f); a2.bounds = a2.sprite.getGlobalBounds();
        
        m_artifacts.push_back(a1); m_artifacts.push_back(a2);
    }
    else if (data.type == RoomType::Cursed) {
        m_chests.push_back(std::make_unique<Chest>(chestTex, sf::Vector2f(800.f, 600.f), 100));
    }
    else if (data.type == RoomType::DevilDeal) {
        Altar altar; altar.sprite.setTexture(chestTex); 
        sf::FloatRect b = altar.sprite.getLocalBounds();
        if(b.width > 0) { altar.sprite.setOrigin(b.width/2.f, b.height/2.f); altar.sprite.setScale(48.f / b.width, 48.f / b.height); } 
        altar.sprite.setColor(sf::Color(255, 0, 0)); 
        altar.sprite.setPosition(800.f, 600.f); 
        altar.passiveType = std::rand() % 2; 
        m_altars.push_back(altar);
    }
    else if (data.type != RoomType::Shop && data.type != RoomType::Start && data.type != RoomType::Boss) {
        if (!data.hasNorthDoor && std::rand() % 100 < 10) m_secretWalls.push_back({sf::FloatRect(768.f, 0.f, 96.f, 32.f), false});
        
        for (int i = 0; i < 8; ++i) { // Plus de caisses vu la taille
            float rx = 150.f + (std::rand() % 1300); 
            float ry = 150.f + (std::rand() % 900); 
            m_crates.push_back(std::make_unique<Crate>(crateTex, (std::rand() % 100 < 30))); 
            m_crates.back()->setPosition({rx, ry}); 
        }
        for (int i = 0; i < 5; ++i) { // Plus de pieux
            m_spikes.push_back(std::make_unique<Spike>(heartTex, sf::Vector2f(200.f + (std::rand() % 1200), 200.f + (std::rand() % 800)))); 
        }
        if (difficulty >= 1) { 
            for(int i = 0; i < 2 + std::rand() % 4; i++) {
                m_puddles.push_back({sf::Vector2f(200.f + std::rand() % 1200, 200.f + std::rand() % 800), 30.f + static_cast<float>(std::rand() % 30)}); 
            }
        }
        if (difficulty == 2) { 
            if (std::rand() % 100 < 60) m_turrets.push_back({sf::FloatRect(784.f, 32.f, 32.f, 32.f), sf::Vector2f(0.f, 1.f), 2.0f}); 
            if (std::rand() % 100 < 40) m_turrets.push_back({sf::FloatRect(32.f, 584.f, 32.f, 32.f), sf::Vector2f(1.f, 0.f), 2.5f}); 
        }
    }

    m_spawnTimer = 1.0f; m_bossActivated = false;

    // --- Génération des Ennemis (Répartis sur 1600x1200) ---
    if (!data.isCleared) {
        if (data.type == RoomType::Boss) {
            auto boss = std::make_unique<Boss>(bossTex, worldIdx, &chaserTex);
            boss->setPosition({800.f, 600.f}); 
            m_enemies.push_back(std::move(boss));
        } 
        else if (data.type == RoomType::Normal) { 
            int n = 5 + (worldIdx * 3) + (std::rand() % 4); // Légèrement plus d'ennemis
            for (int i = 0; i < n; ++i) {
                int rt = std::rand() % 100; 
                std::unique_ptr<Enemy> e;
                
                if (rt < 20) e = std::make_unique<Enemy>(walkerTex, EnemyType::Walker);
                else if (rt < 40) e = std::make_unique<Enemy>(chaserTex, EnemyType::Chaser);
                else if (rt < 55) e = std::make_unique<Enemy>(shooterTex, EnemyType::Shooter);
                else if (rt < 70) e = std::make_unique<Enemy>(walkerTex, EnemyType::Kamikaze); 
                else if (rt < 80) e = std::make_unique<Enemy>(walkerTex, EnemyType::Slime);    
                else if (rt < 90) e = std::make_unique<Enemy>(shooterTex, EnemyType::Necromancer);          
                else e = std::make_unique<Enemy>(shooterTex, EnemyType::Sorcerer); 
                
                if (difficulty == 2) { 
                    if (std::rand() % 100 < 15) e->makeElite(); 
                    if (std::rand() % 100 < 15 && e->getType() == EnemyType::Chaser) e->makeStealth(); 
                }
                e->scaleLoop(loopCount); // Difficulté croissante en New Game+
                
                e->setPosition({100.f + (float)(std::rand() % 1400), 100.f + (float)(std::rand() % 1000)});
                m_spawningEnemies.push_back(std::move(e));
            }
        }
    }
}

void Room::spawnWave() {
    if (!p_walkerTex || !p_chaserTex || !p_shooterTex) return;
    int numEnemies = 4 + m_worldIdx + m_currentWave + (std::rand() % 4);
    m_spawnTimer = 1.0f;
    for (int i = 0; i < numEnemies; ++i) {
        int rt = std::rand() % 100; std::unique_ptr<Enemy> e;
        if (rt < 40) e = std::make_unique<Enemy>(*p_walkerTex, EnemyType::Walker);
        else if (rt < 70) e = std::make_unique<Enemy>(*p_chaserTex, EnemyType::Chaser);
        else e = std::make_unique<Enemy>(*p_shooterTex, EnemyType::Shooter);
        e->setPosition({100.f + (float)(std::rand() % 1400), 100.f + (float)(std::rand() % 1000)});
        m_spawningEnemies.push_back(std::move(e));
    }
}

void Room::breakSecretWall(int index) {
    if (index >= 0 && index < (int)m_secretWalls.size()) {
        m_secretWalls[index].broken = true;
        m_particles.emit({m_secretWalls[index].bounds.left + 32.f, m_secretWalls[index].bounds.top + 32.f}, sf::Color(100, 100, 100), 30, 150.f);
        
        if (std::rand() % 100 < 50 && p_merchantTex) {
            m_hasBroker = true; m_brokerSprite.setTexture(*p_merchantTex);
            m_brokerSprite.setColor(sf::Color(100, 0, 150)); 
            sf::FloatRect b = m_brokerSprite.getLocalBounds();
            m_brokerSprite.setOrigin(b.width/2.f, b.height/2.f);
            m_brokerSprite.setPosition(m_secretWalls[index].bounds.left + 32.f, m_secretWalls[index].bounds.top + 32.f);
            m_brokerSprite.setScale(2.f, 2.f);
        } else if (p_chestTex) {
            m_chests.push_back(std::make_unique<Chest>(*p_chestTex, sf::Vector2f(m_secretWalls[index].bounds.left + 32.f, m_secretWalls[index].bounds.top + 32.f), 150));
        }
    }
}

void Room::spawnDamageText(const sf::Vector2f& pos, int amount, sf::Color color) { spawnText(pos, std::to_string(amount), color); }
void Room::spawnText(const sf::Vector2f& pos, const std::string& str, sf::Color color) {
    DamageText dt; sf::Font* f = ResourceManager::getInstance().getFont("main");
    if (f) dt.text.setFont(*f);
    dt.text.setString(str); dt.text.setCharacterSize(22);
    dt.text.setFillColor(color); dt.text.setOutlineColor(sf::Color::Black); dt.text.setOutlineThickness(2.f);
    dt.text.setPosition(pos); dt.timer = 1.5f; 
    dt.velocity = sf::Vector2f((std::rand() % 100 - 50) * 0.5f, -50.f); 
    m_damageTexts.push_back(dt);
}

void Room::triggerCrateExplosion(const sf::Vector2f& pos, Player* player) {
    m_particles.emit(pos, sf::Color(255, 100, 0), m_highParticles ? 60 : 15, 200.f); 
    float expRadius = 120.f; 

    for (auto& e : m_enemies) {
        if (e->isAlive()) {
            if (e->getType() == EnemyType::Boss && !m_bossActivated) continue;
            sf::Vector2f diff = e->getPosition() - pos; 
            float dist = std::sqrt(diff.x*diff.x + diff.y*diff.y);
            if (dist <= expRadius) { e->takeDamage(10, (diff / dist) * 300.f); spawnDamageText(e->getPosition(), 10, sf::Color::Red); }
        }
    }
    if (player) {
        sf::Vector2f diff = player->getPosition() - pos; float dist = std::sqrt(diff.x*diff.x + diff.y*diff.y);
        bool parried; if (dist <= expRadius) player->takeDamage(10, (diff / dist) * 300.f, parried);
    }
}

void Room::update(float dt, Player* player) {
    m_particles.update(dt);
    sf::Vector2f playerPos = player ? player->getPosition() : m_lastPlayerPos;
    sf::Vector2f playerVel = (playerPos - m_lastPlayerPos) / dt;
    
    if (player) {
        // 1. L'épée du Joueur blesse les ennemis
        if (player->isAttacking()) {
            static float meleeHitCooldown = 0.f;
            if (meleeHitCooldown > 0.f) meleeHitCooldown -= dt;
            
            if (meleeHitCooldown <= 0.f) {
                bool hit = false;
                for (auto& e : m_enemies) {
                    if (e->isAlive() && player->getMeleeBounds().intersects(e->getBounds())) {
                        if (e->getType() == EnemyType::Boss && !m_bossActivated) continue;
                        
                        sf::Vector2f kb = e->getPosition() - player->getPosition(); 
                        float len = std::sqrt(kb.x*kb.x + kb.y*kb.y); if (len > 0) kb /= len;
                        
                        bool isCrit = (std::rand() % 100 < player->getStats().critChance);
                        int dmg = player->getStats().damage * (isCrit ? 2 : 1);
                        e->takeDamage(dmg, kb * 300.f);
                        if (player->hasFireBlade()) e->applyFire(); 
                        spawnDamageText(e->getPosition(), dmg, isCrit ? sf::Color::Yellow : sf::Color::Red);
                        if (player->hasLeech() && std::rand() % 100 < 10) player->heal(1); 
                        
                        m_particles.emit(e->getPosition(), sf::Color::Red, 10, 50.f);
                        hit = true;
                        m_meleeHitOccurred = true; // déclenche le hit-stop côté Game
                    }
                }
                // La mêlée casse aussi les caisses -> toutes les classes peuvent les ouvrir.
                for (auto& crate : m_crates) {
                    if (!crate->isDestroyed() && player->getMeleeBounds().intersects(crate->getBounds())) {
                        crate->destroy(); hit = true;
                        if (crate->isExplosive()) triggerCrateExplosion(crate->getPosition(), player);
                        else m_particles.emit(crate->getPosition(), sf::Color(139, 69, 19), m_highParticles ? 15 : 5, 60.f);
                    }
                }
                if (hit) meleeHitCooldown = 0.3f; // Empêche de toucher 60 fois par seconde
            }
        }
        // 2. Les dégâts de contact ennemi -> joueur (avec dégâts réels, explosion du
        //    Kamikaze et déclenchement du Game Over) sont gérés par Game::checkCollisions().
    }
    
    if (m_optFootprints && player && (playerVel.x != 0.f || playerVel.y != 0.f) && !player->isDashing()) {
        static float stepTimer = 0.f; stepTimer += dt;
        if (stepTimer > 0.15f) { stepTimer = 0.f; m_footprints.push_back({player->getPosition() + sf::Vector2f(0.f, 12.f), 3.0f}); }
    }
    for (auto it = m_footprints.begin(); it != m_footprints.end(); ) { it->lifeTime -= dt; if (it->lifeTime <= 0.f) it = m_footprints.erase(it); else ++it; }

    if (std::abs(playerVel.x) > 20.f || std::abs(playerVel.y) > 20.f) { if (std::rand() % 100 < (m_highParticles ? 15 : 5)) m_particles.emit(playerPos + sf::Vector2f(0.f, 12.f), sf::Color(150, 150, 150, 100), 1, 15.f); }
    m_lastPlayerPos = playerPos;

    if (m_spawnTimer > 0.f) {
        m_spawnTimer -= dt;
        if (m_spawnTimer <= 0.f) {
            for (auto& e : m_spawningEnemies) { m_particles.emit(e->getPosition(), sf::Color::Red, m_highParticles ? 20 : 5, 120.f); m_enemies.push_back(std::move(e)); }
            m_spawningEnemies.clear();
        }
    }

    for (auto& t : m_turrets) { 
        t.cooldown -= dt; 
        if (t.cooldown <= 0.f) { t.cooldown = 2.0f; m_enemyProjectiles.push_back(std::make_unique<Projectile>(sf::Vector2f(t.bounds.left + 16.f, t.bounds.top + 16.f), t.dir, 150.f, 15)); } 
    }
    if (player) { for (auto& p : m_puddles) { sf::Vector2f diff = player->getPosition() - p.pos; if (std::sqrt(diff.x*diff.x + diff.y*diff.y) < p.radius) player->applyPoison(1.5f); } }

    if (player) {
        for (auto& p : player->getProjectiles()) {
            if (p->isDestroyed()) continue;
            sf::Vector2f pos = p->getPosition();
            
            // On agrandit les limites de destructions des balles pour 1600x1200
            if (pos.x < 32.f || pos.x > 1568.f || pos.y < 32.f || pos.y > 1184.f) { 
                p->destroy(); m_particles.emit(pos, sf::Color::Cyan, m_highParticles ? 4 : 1, 40.f); continue; 
            }

            bool hitSomething = false;
            if (m_voidCrystal.active && m_voidCrystal.bounds.contains(pos)) {
                p->destroy(); hitSomething = true; m_voidCrystal.hp -= p->getDamage();
                m_particles.emit(pos, sf::Color(255, 0, 255), 10, 60.f);
                if (m_voidCrystal.hp <= 0) player->purifyMadness();
                break;
            }
            for (auto& crate : m_crates) {
                if (!crate->isDestroyed() && crate->getBounds().contains(pos)) {
                    p->destroy(); crate->destroy(); hitSomething = true;
                    if (crate->isExplosive()) triggerCrateExplosion(crate->getPosition(), player); 
                    else m_particles.emit(crate->getPosition(), sf::Color(139, 69, 19), m_highParticles ? 15 : 5, 60.f);
                    break;
                }
            }
            if (hitSomething) continue;

            for (auto& e : m_enemies) {
                if (e->isAlive() && e->getBounds().contains(pos)) {
                    if (e->getType() == EnemyType::Boss && !m_bossActivated) continue;
                    if (p->isSoul()) {
                        player->possessEnemy(static_cast<int>(e->getType()), e->getHealth());
                        e->takeDamage(9999, {0.f, 0.f}); p->destroy(); continue;
                    }

                    p->destroy();
                    sf::Vector2f kb = e->getPosition() - player->getPosition(); float len = std::sqrt(kb.x*kb.x + kb.y*kb.y); if (len > 0) kb /= len;
                    bool isCrit = (std::rand() % 100 < player->getStats().critChance);
                    int dmg = p->getDamage() * (isCrit ? 2 : 1);
                    e->takeDamage(dmg, kb * 200.f);
                    if (player->hasFireBlade()) e->applyFire(); 
                    spawnDamageText(e->getPosition(), dmg, isCrit ? sf::Color::Yellow : sf::Color::Red);
                    if (player->hasLeech() && std::rand() % 100 < 10) player->heal(1); 
                    m_particles.emit(pos, sf::Color::Red, m_highParticles ? 10 : 3, 50.f);
                    break; 
                }
            }
        }
        if (m_voidCrystal.active && player->isAttacking() && player->getMeleeBounds().intersects(m_voidCrystal.bounds)) {
            m_voidCrystal.hp -= player->getStats().damage;
            spawnDamageText(sf::Vector2f(m_voidCrystal.bounds.left, m_voidCrystal.bounds.top), player->getStats().damage, sf::Color::Magenta);
            if (m_voidCrystal.hp <= 0) player->purifyMadness();
        }
    }

    for (auto it = m_drops.begin(); it != m_drops.end(); ) {
        it->lifeTime -= dt; it->sprite.move(0.f, std::sin(it->lifeTime * 8.f) * 0.3f); 
        if (it->lifeTime <= 0.f) { it = m_drops.erase(it); continue; }
        
        if (player && player->getBounds().intersects(it->sprite.getGlobalBounds())) {
            int mult = player->isInDarkDimension() ? 3 : 1; 
            if (it->type == DropType::Gold) { player->addGold(it->value * mult); spawnText(it->sprite.getPosition(), "+" + std::to_string(it->value * mult) + " Or", sf::Color::Yellow); } 
            else if (it->type == DropType::Heal) { player->heal(it->value); spawnText(it->sprite.getPosition(), "+" + std::to_string(it->value) + " PV", sf::Color::Green); }
            m_particles.emit(it->sprite.getPosition(), sf::Color::White, 5, 40.f); 
            it = m_drops.erase(it);
        } else ++it;
    }

    std::vector<std::unique_ptr<Enemy>> pendingEnemies;
    for (auto it = m_enemies.begin(); it != m_enemies.end(); ) {
        auto& e = *it;
        if (e->isAlive()) {
            if (e->getType() == EnemyType::Boss && !m_bossActivated) { } else {
                e->update(dt, playerPos);
                if (e->isReadyToRevive() && p_walkerTex) {
                    e->resetReviveFlag(); auto zombie = std::make_unique<Enemy>(*p_walkerTex, EnemyType::Walker);
                    zombie->setPosition(e->getPosition() + sf::Vector2f((std::rand()%60)-30, (std::rand()%60)-30));
                    m_particles.emit(zombie->getPosition(), sf::Color::Magenta, m_highParticles ? 15 : 5, 80.f); 
                    pendingEnemies.push_back(std::move(zombie));
                }
                if (e->getType() == EnemyType::Boss) {
                    Boss* boss = static_cast<Boss*>(e.get()); // type déjà garanti par getType()
                    {
                        auto& bProj = boss->getPendingProjectiles(); for (auto& bp : bProj) m_enemyProjectiles.push_back(std::move(bp)); bProj.clear();
                        auto& bEnemies = boss->getPendingEnemies();
                        for (auto& be : bEnemies) { m_particles.emit(be->getPosition(), sf::Color::Red, m_highParticles ? 20 : 5, 100.f); pendingEnemies.push_back(std::move(be)); }
                        bEnemies.clear();
                    }
                }
            }
            ++it;
        } else {
            if (e->isReadyToSplit() && p_walkerTex) {
                e->resetSplitFlag();
                for(int i = 0; i < 2; i++) {
                    auto smallSlime = std::make_unique<Enemy>(*p_walkerTex, EnemyType::SmallSlime);
                    smallSlime->setPosition(e->getPosition() + sf::Vector2f(i==0 ? -20.f : 20.f, 0.f)); 
                    pendingEnemies.push_back(std::move(smallSlime));
                }
            }
            BloodStain stain; stain.shape.setRadius(8.f + (std::rand() % 12)); 
            if (e->getType() == EnemyType::Slime || e->getType() == EnemyType::SmallSlime) stain.shape.setFillColor(sf::Color(0, 150, 50, 150));
            else if (e->getType() == EnemyType::Necromancer) stain.shape.setFillColor(sf::Color(100, 0, 150, 150));
            else stain.shape.setFillColor(sf::Color(130, 0, 0, 180));
            stain.shape.setOrigin(stain.shape.getRadius(), stain.shape.getRadius());
            stain.shape.setPosition(e->getPosition()); stain.shape.setScale(1.f, 0.6f); m_bloodStains.push_back(stain);

            int dropRoll = std::rand() % 100;
            if (dropRoll < 35 && p_coinTex) { 
                ItemDrop drop; drop.sprite.setTexture(*p_coinTex); drop.sprite.setOrigin(7.f, 7.f);
                drop.sprite.setPosition(e->getPosition()); drop.type = DropType::Gold; drop.value = 5 + (std::rand() % 15); drop.lifeTime = 12.f; m_drops.push_back(drop);
            } else if (dropRoll < 50 && p_heartTex) { 
                ItemDrop drop; drop.sprite.setTexture(*p_heartTex); drop.sprite.setOrigin(8.f, 8.f);
                drop.sprite.setPosition(e->getPosition()); drop.type = DropType::Heal; drop.value = 15; drop.lifeTime = 12.f; m_drops.push_back(drop);
            }
            if (std::rand() % 100 < 2) { if (player && player->getArmor() < player->getStats().maxArmor) { player->restoreArmor(1); spawnText(e->getPosition(), "+1 Armure", sf::Color(0, 150, 255)); } }
            it = m_enemies.erase(it); 
        }
    }
    for (auto& pe : pendingEnemies) m_enemies.push_back(std::move(pe));

    for (auto it = m_enemyProjectiles.begin(); it != m_enemyProjectiles.end(); ) {
        (*it)->update(dt); sf::Vector2f p = (*it)->getPosition();
        // Modification des murs de destruction des balles
        bool hitWall = (p.x < 32.f || p.x > 1568.f || p.y < 32.f || p.y > 1184.f);
        bool hitCrate = false;
        
        for (auto& crate : m_crates) {
            if (!crate->isDestroyed() && crate->getBounds().contains(p)) {
                hitCrate = true; crate->destroy();
                if (crate->isExplosive()) triggerCrateExplosion(crate->getPosition(), player); else m_particles.emit(crate->getPosition(), sf::Color(139, 69, 19), m_highParticles ? 15 : 5, 60.f);
                break;
            }
        }
        bool hitPlayer = false;
        if (player && player->getBounds().contains(p)) {
            bool parried = false; player->takeDamage((*it)->getDamage(), {0,0}, parried);
            if (parried) { spawnText(player->getPosition(), "PARADE !", sf::Color::Cyan); } else { if ((*it)->isPoisonous()) player->applyPoison(4.0f); }
            hitPlayer = true;
        }

        if ((*it)->isDestroyed() || hitWall || hitCrate || hitPlayer) {
            m_particles.emit(p, sf::Color::Yellow, m_highParticles ? 5 : 1, 40.f);
            it = m_enemyProjectiles.erase(it);
        } else ++it;
    }

    for (auto& crate : m_crates) crate->update(dt);
    for (auto& spike : m_spikes) {
        spike->update(dt);
        // Les pics sortis blessent le joueur (l'invincibilité gère le rythme des dégâts).
        if (player && spike->isActive() && !player->isInvincible() &&
            spike->getBounds().intersects(player->getBounds())) {
            bool parried = false;
            player->takeDamage(10, sf::Vector2f(0.f, 0.f), parried);
        }
    }

    for (auto& dtText : m_damageTexts) {
        dtText.timer -= dt; dtText.text.move(dtText.velocity * dt);
        sf::Color c = dtText.text.getFillColor(); c.a = static_cast<sf::Uint8>(std::max(0.f, 255.f * (dtText.timer / 1.5f))); dtText.text.setFillColor(c); 
        sf::Color oc = dtText.text.getOutlineColor(); oc.a = c.a; dtText.text.setOutlineColor(oc);
    }
    m_damageTexts.erase(std::remove_if(m_damageTexts.begin(), m_damageTexts.end(), [](const DamageText& d){ return d.timer <= 0.f; }), m_damageTexts.end());
    m_crates.erase(std::remove_if(m_crates.begin(), m_crates.end(), [](const std::unique_ptr<Crate>& c){ return c->isDestroyed(); }), m_crates.end());

    if (m_roomData.type == RoomType::Boss && isCleared()) m_roomData.isCleared = true; 
    if (!m_roomData.isCleared && m_roomData.type == RoomType::Challenge) {
        if (!m_challengeStarted) {
            m_challengeStarted = true; m_currentWave = 1; spawnWave(); spawnText(sf::Vector2f(800.f, 400.f), "DEFI : VAGUE 1", sf::Color::Red);
        } else if (isCleared() && m_currentWave > 0) {
            if (m_currentWave < m_maxWaves) { m_currentWave++; spawnWave(); spawnText(sf::Vector2f(800.f, 400.f), "VAGUE " + std::to_string(m_currentWave), sf::Color::Red); } 
            else if (m_currentWave == m_maxWaves) { m_currentWave++; spawnText(sf::Vector2f(800.f, 400.f), "DEFI TERMINE !", sf::Color::Yellow); if (p_chestTex) m_chests.push_back(std::make_unique<Chest>(*p_chestTex, sf::Vector2f(800.f, 600.f), 150)); }
        }
    }
}

void Room::draw(sf::RenderTarget& window, const sf::Vector2f& playerPos) {
    // Culling cosmétique : on ne dessine les décals (empreintes, sang) que s'ils sont près
    // du joueur (donc à l'écran). Rayon généreux pour ne jamais couper un décal visible.
    auto inView = [&](const sf::Vector2f& p) {
        float dx = p.x - playerPos.x, dy = p.y - playerPos.y;
        return dx * dx + dy * dy < 820.f * 820.f;
    };

    window.draw(m_floorVerts, sf::RenderStates(p_floorTex)); // Sol texturé varié
    window.draw(m_floorDecor);                               // Fissures / herbes / flaques
    if (m_optFootprints) {
        sf::CircleShape foot(4.f); foot.setScale(1.f, 0.6f); foot.setOrigin(4.f, 4.f);
        for (const auto& fp : m_footprints) { if (!inView(fp.pos)) continue; foot.setPosition(fp.pos); sf::Color c = sf::Color(20, 20, 20); c.a = static_cast<sf::Uint8>(std::min(255.f, fp.lifeTime * 85.f)); foot.setFillColor(c); window.draw(foot); }
    }
    for (const auto& p : m_puddles) { sf::CircleShape c(p.radius); c.setOrigin(p.radius, p.radius); c.setPosition(p.pos); c.setFillColor(sf::Color(0, 200, 0, 80)); window.draw(c); }
    
    window.draw(m_tileMap);
    
    for (const auto& w : m_secretWalls) {
        if (!w.broken) { sf::RectangleShape r(sf::Vector2f(w.bounds.width, w.bounds.height)); r.setPosition(w.bounds.left, w.bounds.top); r.setFillColor(sf::Color(50, 50, 60)); window.draw(r); }
    }
    
    for (const auto& stain : m_bloodStains) { if (!inView(stain.shape.getPosition())) continue; window.draw(stain.shape); }
    for (const auto& spike : m_spikes) spike->draw(window); 
    
    if (!isDoorsOpen()) {
        // Portes verrouillées tant que la salle n'est pas nettoyée : champ de force rouge.
        sf::RectangleShape forceField; forceField.setFillColor(sf::Color(255, 0, 0, 100)); forceField.setOutlineColor(sf::Color::Red); forceField.setOutlineThickness(1.f);
        for (const auto& d : m_doors) { forceField.setPosition(d.bounds.left, d.bounds.top); forceField.setSize(sf::Vector2f(d.bounds.width, d.bounds.height)); window.draw(forceField); }
    } else {
        // Portes ouvertes : encadrement vert lumineux pour indiquer clairement les sorties.
        sf::RectangleShape exitDoor; exitDoor.setFillColor(sf::Color(40, 220, 120, 80)); exitDoor.setOutlineColor(sf::Color(90, 255, 160)); exitDoor.setOutlineThickness(2.f);
        for (const auto& d : m_doors) { exitDoor.setPosition(d.bounds.left, d.bounds.top); exitDoor.setSize(sf::Vector2f(d.bounds.width, d.bounds.height)); window.draw(exitDoor); }
    }
    for (const auto& c : m_crates) { if (c->isExplosive()) { sf::CircleShape aura(24.f); aura.setOrigin(24.f, 24.f); aura.setPosition(c->getPosition()); aura.setFillColor(sf::Color(255, 50, 0, 100)); window.draw(aura); } c->draw(window); }
    for (const auto& t : m_turrets) { sf::RectangleShape r(sf::Vector2f(t.bounds.width, t.bounds.height)); r.setPosition(t.bounds.left, t.bounds.top); r.setFillColor(sf::Color(100, 100, 100)); r.setOutlineColor(sf::Color::Red); r.setOutlineThickness(2.f); window.draw(r); }
    for (const auto& chest : m_chests) chest->draw(window);
    for (const auto& altar : m_altars) window.draw(altar.sprite);
    for (const auto& casino : m_casinos) window.draw(casino.sprite);
    for (const auto& drop : m_drops) window.draw(drop.sprite);
    for (const auto& a : m_artifacts) { if (!a.isTaken) window.draw(a.sprite); }

    if (m_hasMerchant) window.draw(m_merchantSprite);
    if (m_hasBlacksmith) window.draw(m_blacksmithSprite);
    if (m_hasBroker) window.draw(m_brokerSprite);
    if (m_hasAnvil) window.draw(m_anvilSprite);
    if (m_voidCrystal.active) window.draw(m_voidCrystal.sprite);

    for (const auto& e : m_spawningEnemies) { sf::CircleShape spawnMark(20.f); spawnMark.setOrigin(20.f, 20.f); spawnMark.setPosition(e->getPosition()); sf::Color c = sf::Color(255, 0, 0); c.a = static_cast<sf::Uint8>(255.f * (1.0f - m_spawnTimer)); spawnMark.setFillColor(c); spawnMark.setOutlineColor(sf::Color::White); spawnMark.setOutlineThickness(2.f); window.draw(spawnMark); }

    // Ombres portées sous les ennemis (ancrage au sol). Forme construite une seule fois
    // puis réutilisée (évite une allocation par ennemi à chaque frame).
    sf::CircleShape shadow; shadow.setScale(1.f, 0.4f); shadow.setFillColor(sf::Color(0, 0, 0, 80));
    for (const auto& e : m_enemies) {
        sf::FloatRect b = e->getBounds();
        float w = b.width * 0.35f;
        shadow.setRadius(w); shadow.setOrigin(w, w);
        shadow.setPosition(e->getPosition().x, b.top + b.height - 6.f);
        window.draw(shadow);
    }
    for (const auto& e : m_enemies) e->draw(window);

    m_particles.draw(window);
    for (const auto& dtText : m_damageTexts) window.draw(dtText.text);

    if (m_roomData.type == RoomType::Boss && isCleared()) {
        sf::CircleShape portal(32.f); portal.setOrigin(32.f, 32.f); portal.setPosition(800.f, 300.f);
        sf::Uint8 pulse = static_cast<sf::Uint8>(150.f + std::abs(std::sin(m_lastPlayerPos.x * 0.01f)) * 80.f);
        if (m_worldIdx >= 5) portal.setFillColor(sf::Color(150, 0, 255, pulse)); // Violet : boucle New Game+ (après Le Createur)
        else portal.setFillColor(sf::Color(0, 200, 255, pulse));                 // Cyan : monde suivant
        portal.setOutlineColor(sf::Color::White); portal.setOutlineThickness(3.f); window.draw(portal);
    }

    if (m_optDynamicLights) {
        sf::CircleShape glow(30.f); glow.setOrigin(30.f, 30.f);
        for (const auto& e : m_enemies) { if (e->getType() == EnemyType::Boss) { sf::CircleShape bossGlow(80.f); bossGlow.setOrigin(80.f, 80.f); bossGlow.setPosition(e->getPosition()); bossGlow.setFillColor(sf::Color(255, 50, 50, 40)); window.draw(bossGlow, sf::BlendAdd); } }
        for (const auto& p : m_enemyProjectiles) { glow.setPosition(p->getPosition()); if (p->isPoisonous()) glow.setFillColor(sf::Color(0, 255, 0, 80)); else glow.setFillColor(sf::Color(255, 100, 0, 80)); window.draw(glow, sf::BlendAdd); }
    }

    if (m_isDarkRoom) {
        // Éclairage d'ambiance : halo doux autour du joueur avec un dégradé radial (au lieu
        // d'un cercle à bord net), puis tout l'extérieur du halo en noir. Plus joli ET moins
        // coûteux que l'ancien gros contour unique.
        const float rIn = 150.f, rOut = 360.f;
        const int N = 40;
        const sf::Color inner(0, 0, 0, 0), outer(0, 0, 0, 235);
        sf::VertexArray grad(sf::TriangleStrip, (N + 1) * 2);
        for (int i = 0; i <= N; ++i) {
            float a = (static_cast<float>(i) / N) * 6.2831853f;
            sf::Vector2f dir(std::cos(a), std::sin(a));
            grad[i * 2]     = sf::Vertex(playerPos + dir * rIn,  inner);
            grad[i * 2 + 1] = sf::Vertex(playerPos + dir * rOut, outer);
        }
        window.draw(grad);
        sf::CircleShape outside(rOut); outside.setOrigin(rOut, rOut); outside.setPosition(playerPos);
        outside.setFillColor(sf::Color::Transparent);
        outside.setOutlineThickness(2000.f); outside.setOutlineColor(outer);
        window.draw(outside);
    }
}