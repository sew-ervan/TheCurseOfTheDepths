#pragma once
#include <SFML/Graphics.hpp>
#include <vector>
#include <string>

class Shop {
public:
    Shop();
    void init(const sf::Font& font);
    
    // Met à jour les prix et l'état (vendu ou non)
    void update(int playerGold, int hp, int maxHp, int arm, int maxArm, int keys, 
                bool hasB, bool hasF, bool hasL, bool hasM);
    
    void draw(sf::RenderWindow& window);
    
    // Retourne un ID d'action si un bouton est cliqué (0 sinon)
    int handleClick(sf::Vector2f mousePos);
    
    void setActive(bool v) { m_active = v; }
    void setLanguage(bool isFr) { m_isFr = isFr; }

    // Constantes de prix
    static const int HEALTH_PRICE = 30;
    static const int ARMOR_PRICE = 50;
    static const int PASSIVE_PRICE = 100;
    static const int KEY_PRICE = 25;
    static const int BOMB_PRICE = 40;

private:
    sf::Font m_font;
    bool m_active = false;
    bool m_isFr = true;

    sf::RectangleShape m_bg;
    sf::Text m_txtTitle;
    sf::Text m_txtGold;
    
    struct ShopItem {
        sf::RectangleShape box;
        sf::Text label;
        int price;
        int id; // ID renvoyé au Game pour savoir quoi donner
        bool soldOut = false;
    };
    std::vector<ShopItem> m_items;

    void addItem(const std::string& name, int price, int id, sf::Vector2f pos);
};