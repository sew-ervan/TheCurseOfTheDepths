#pragma once
#include <SFML/Graphics.hpp>
#include <string>
#include <vector>
#include "Worldgenerator.h"

class HUD {
public:
    HUD();
    
    // Initialisation avec la police de caractères
    void init(const sf::Font& font);
    
    // Mise à jour de toutes les données d'affichage (ajout de viewWidth et viewHeight pour l'ancrage)
    void update(int hp, int maxHp, int armor, int maxArmor, int gold, int keys, 
                int world, int roomIdx, const std::string& roomName, int weaponIdx, 
                bool paused, bool gameOver, bool victory, int bombs, int difficulty,
                int bossHp, int bossMaxHp, const std::string& bossName, int fps,
                float viewWidth, float viewHeight);

    // Dessine l'interface principale
    void draw(sf::RenderWindow& window);
    
    // Dessine la mini-map ancrée à droite
    void drawMinimap(sf::RenderWindow& window, const std::vector<RoomData>& worldMap, int curX, int curY, float viewWidth);

    void setLanguage(bool isFr) { m_isFr = isFr; }

private:
    sf::Font m_font;
    bool m_isFr = true;

    // Cache : évite de reconstruire les chaînes (stringstream) chaque frame si rien ne change.
    int m_lastGold = -1, m_lastKeys = -1, m_lastBombs = -1, m_lastWeaponIdx = -1;

    // Éléments de texte
    sf::Text m_txtStats;
    sf::Text m_txtWorldInfo;
    sf::Text m_txtWeapon;
    sf::Text m_txtStatus; 
    sf::Text m_txtBossName;
    sf::Text m_txtFPS;

    // Barres de vie et d'armure
    sf::RectangleShape m_barHPBack, m_barHPFront;
    sf::RectangleShape m_barArmorBack, m_barArmorFront;
    sf::RectangleShape m_barBossBack, m_barBossFront;
};