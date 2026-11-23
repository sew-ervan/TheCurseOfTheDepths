#include "HUD.h"
#include <sstream>
#include <algorithm>
#include <cstdlib>
#include <cmath>

HUD::HUD() {}

void HUD::init(const sf::Font& font) {
    m_font = font;

    auto setupText = [&](sf::Text& t, int size, sf::Color color) {
        t.setFont(m_font);
        t.setCharacterSize(size);
        t.setFillColor(color);
        t.setOutlineColor(sf::Color::Black);
        t.setOutlineThickness(1.5f);
    };

    setupText(m_txtStats, 16, sf::Color::White); // Taille légèrement réduite pour l'horizontale
    setupText(m_txtWorldInfo, 18, sf::Color::Yellow);
    setupText(m_txtWeapon, 16, sf::Color::Cyan);
    setupText(m_txtStatus, 50, sf::Color::Red);
    setupText(m_txtBossName, 20, sf::Color::White);
    setupText(m_txtFPS, 14, sf::Color(150, 150, 150));

    m_barHPBack.setFillColor(sf::Color(50, 0, 0, 200));
    m_barHPFront.setFillColor(sf::Color(255, 30, 30));
    m_barArmorBack.setFillColor(sf::Color(0, 0, 50, 200));
    m_barArmorFront.setFillColor(sf::Color(50, 150, 255));
    m_barBossBack.setFillColor(sf::Color(30, 30, 30, 200));
    m_barBossFront.setFillColor(sf::Color(200, 0, 0));
}

void HUD::update(int hp, int maxHp, int armor, int maxArmor, int gold, int keys, 
                int world, int roomIdx, const std::string& roomName, int weaponIdx, 
                bool paused, bool gameOver, bool victory, int bombs, int difficulty,
                int bossHp, int bossMaxHp, const std::string& bossName, int fps,
                float viewWidth, float viewHeight) 
{
    // --- CORRECTION DU CHEVAUCHEMENT : Ligne Horizontale ---
    // Au lieu de mettre des '\n', on espace avec des espaces pour tout mettre sur une ligne !
    if (gold != m_lastGold || keys != m_lastKeys || bombs != m_lastBombs) {
        std::stringstream ss;
        ss << (m_isFr ? "OR : " : "GOLD : ") << gold << "   |   ";
        ss << (m_isFr ? "CLES : " : "KEYS : ") << keys << "   |   ";
        ss << (m_isFr ? "BOMBES : " : "BOMBS : ") << bombs;
        m_txtStats.setString(ss.str());
        m_lastGold = gold; m_lastKeys = keys; m_lastBombs = bombs;
    }
    
    // Positionné juste en dessous de l'armure (qui est à Y=45)
    m_txtStats.setPosition(20.f, 65.f); 

    // Info du monde
    m_txtWorldInfo.setString(roomName);
    m_txtWorldInfo.setPosition(viewWidth / 2.f - m_txtWorldInfo.getGlobalBounds().width / 2.f, 20.f);

    // Arme (reconstruite seulement si elle change)
    if (weaponIdx != m_lastWeaponIdx) {
        static const std::string wNames[] = {"DE BASE", "FUSIL", "LASER", "BOOMERANG"};
        m_txtWeapon.setString((m_isFr ? "ARME : " : "WEAPON : ") + wNames[weaponIdx]);
        m_lastWeaponIdx = weaponIdx;
    }
    m_txtWeapon.setPosition(20.f, viewHeight - 40.f);

    // Textes de statut (Pause/Mort)
    if (gameOver) m_txtStatus.setString("GAME OVER");
    else if (victory) m_txtStatus.setString(m_isFr ? "VICTOIRE !" : "VICTORY !");
    else if (paused) m_txtStatus.setString("PAUSE");
    else m_txtStatus.setString("");
    
    if (m_txtStatus.getString() != "") {
        m_txtStatus.setPosition(viewWidth / 2.f - m_txtStatus.getGlobalBounds().width / 2.f, viewHeight / 2.f - 50.f);
    }

    // FPS
    m_txtFPS.setString("FPS: " + std::to_string(fps));
    m_txtFPS.setPosition(viewWidth - 100.f, viewHeight - 30.f);

    // Boss
    if (bossHp > 0) {
        m_txtBossName.setString(bossName);
        m_txtBossName.setPosition(viewWidth / 2.f - m_txtBossName.getGlobalBounds().width / 2.f, viewHeight - 75.f);
        
        m_barBossBack.setSize({400.f, 15.f});
        m_barBossBack.setPosition(viewWidth / 2.f - 200.f, viewHeight - 40.f);
        m_barBossFront.setSize({(float)bossHp / bossMaxHp * 400.f, 15.f});
        m_barBossFront.setPosition(viewWidth / 2.f - 200.f, viewHeight - 40.f);
    } else {
        m_txtBossName.setString("");
    }

    // Mise à jour des barres
    m_barHPBack.setSize({200.f, 20.f});
    m_barHPFront.setSize({(float)hp / maxHp * 200.f, 20.f});
    m_barArmorBack.setSize({150.f, 12.f});
    m_barArmorFront.setSize({(float)armor / maxArmor * 150.f, 12.f});
}

void HUD::draw(sf::RenderWindow& window) {
    m_barHPBack.setPosition(20.f, 20.f);
    window.draw(m_barHPBack);
    m_barHPFront.setPosition(20.f, 20.f);
    window.draw(m_barHPFront);

    m_barArmorBack.setPosition(20.f, 45.f);
    window.draw(m_barArmorBack);
    m_barArmorFront.setPosition(20.f, 45.f);
    window.draw(m_barArmorFront);

    // Textes
    window.draw(m_txtStats);
    window.draw(m_txtWorldInfo);
    window.draw(m_txtWeapon);
    window.draw(m_txtStatus);
    window.draw(m_txtFPS);

    if (m_txtBossName.getString() != "") {
        window.draw(m_txtBossName);
        window.draw(m_barBossBack);
        window.draw(m_barBossFront);
    }
}

void HUD::drawMinimap(sf::RenderWindow& window, const std::vector<RoomData>& worldMap, int curX, int curY, float viewWidth) {
    if (worldMap.empty()) return;
    const float size = 15.f;
    // Ancrée en haut à droite, loin des barres de vie
    const float startX = viewWidth - 150.f;
    const float startY = 20.f; // Remontée un peu pour équilibrer avec le reste

    // Petite lambda : une salle est "à proximité" si elle touche une salle déjà visitée.
    auto nearVisited = [&](int gx, int gy) {
        for (const auto& o : worldMap) {
            if (!o.visited) continue;
            int dx = std::abs(o.gridX - gx), dy = std::abs(o.gridY - gy);
            if (dx + dy == 1) return true; // voisine orthogonale d'une salle connue
        }
        return false;
    };

    // 1. FOND DE CARTE : panneau dédié derrière la minicarte (étendue de la grille + marge).
    int minGX = worldMap[0].gridX, maxGX = worldMap[0].gridX;
    int minGY = worldMap[0].gridY, maxGY = worldMap[0].gridY;
    for (const auto& r : worldMap) {
        minGX = std::min(minGX, r.gridX); maxGX = std::max(maxGX, r.gridX);
        minGY = std::min(minGY, r.gridY); maxGY = std::max(maxGY, r.gridY);
    }
    const float pad = 8.f;
    sf::RectangleShape panel;
    panel.setPosition(startX + minGX * size - pad, startY + minGY * size - pad);
    panel.setSize({ (maxGX - minGX) * size + (size - 2.f) + pad * 2.f,
                    (maxGY - minGY) * size + (size - 2.f) + pad * 2.f });
    panel.setFillColor(sf::Color(18, 20, 30, 210));   // fond sombre bleuté, distinct du jeu
    panel.setOutlineThickness(2.f);
    panel.setOutlineColor(sf::Color(90, 100, 130, 230));
    window.draw(panel);

    // 2. SALLES
    for (const auto& r : worldMap) {
        const bool isCurrent  = (r.gridX == curX && r.gridY == curY);
        const bool discovered = r.visited || nearVisited(r.gridX, r.gridY);

        sf::RectangleShape box({size - 2.f, size - 2.f});
        box.setPosition(startX + r.gridX * size, startY + r.gridY * size);

        if (isCurrent) {
            box.setFillColor(sf::Color::White);                         // salle actuelle = blanc
        } else if (discovered && r.type == RoomType::Boss) {
            box.setFillColor(sf::Color::Red);                           // repères spéciaux conservés
        } else if (discovered && r.type == RoomType::Shop) {
            box.setFillColor(sf::Color::Cyan);
        } else if (discovered && r.type == RoomType::Treasure) {
            box.setFillColor(sf::Color::Yellow);
        } else if (r.visited) {
            box.setFillColor(sf::Color(170, 170, 170));                 // visitée = gris clair
        } else if (discovered) {
            box.setFillColor(sf::Color(95, 95, 105));                   // à proximité = gris foncé
        } else {
            box.setFillColor(sf::Color(38, 40, 50, 130));               // inconnue = à peine visible
        }

        window.draw(box);
    }

    // 3. POINT LUMINEUX sur la salle actuelle : halo pulsant pour bien la repérer.
    static sf::Clock pulseClock;
    float pulse = 0.5f + 0.5f * std::sin(pulseClock.getElapsedTime().asSeconds() * 4.f);
    float cxp = startX + curX * size + (size - 2.f) / 2.f;
    float cyp = startY + curY * size + (size - 2.f) / 2.f;
    float gr = 7.f + pulse * 4.f;
    sf::CircleShape glow(gr); glow.setOrigin(gr, gr); glow.setPosition(cxp, cyp);
    glow.setFillColor(sf::Color(120, 220, 255, static_cast<sf::Uint8>(70 + pulse * 90)));
    window.draw(glow);
    sf::CircleShape core(3.f); core.setOrigin(3.f, 3.f); core.setPosition(cxp, cyp);
    core.setFillColor(sf::Color(230, 250, 255));
    window.draw(core);
}