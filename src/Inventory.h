#pragma once
#include <SFML/Graphics.hpp>
#include "Player.h"

class Inventory {
public:
    Inventory();
    void init(const sf::Font& font);
    
    // Met à jour les textes de l'inventaire avec les stats actuelles
    void update(const PlayerStats& stats, int keys, int bombs, bool bounce, bool fire, bool leech, bool multi);
    
    // Affiche le menu d'inventaire
    void draw(sf::RenderWindow& window);
    
    void setLanguage(bool isFr) { m_isFr = isFr; }

private:
    sf::Font m_font;
    bool m_isFr = true;
    
    sf::RectangleShape m_background;
    sf::Text m_title;
    sf::Text m_txtStats;
    sf::Text m_txtPassives;
};