#include "Shop.h"
#include <sstream>

Shop::Shop() {
    m_bg.setSize({600.f, 500.f});
    m_bg.setFillColor(sf::Color(20, 20, 30, 240));
    m_bg.setOutlineColor(sf::Color::Cyan);
    m_bg.setOutlineThickness(3.f);
    // Centré pour 1280x736
    m_bg.setPosition(340.f, 118.f);
}

void Shop::init(const sf::Font& font) {
    m_font = font;
    m_txtTitle.setFont(m_font);
    m_txtTitle.setCharacterSize(35);
    m_txtTitle.setFillColor(sf::Color::Yellow);
    m_txtTitle.setPosition(560.f, 138.f);

    m_txtGold.setFont(m_font);
    m_txtGold.setCharacterSize(20);
    m_txtGold.setFillColor(sf::Color::White);
    m_txtGold.setPosition(370.f, 578.f);

    m_items.clear();
    float x1 = 500.f; // Colonne Gauche
    float x2 = 780.f; // Colonne Droite
    float startY = 218.f;
    
    addItem("Soin +20 PV", Shop::HEALTH_PRICE, 1, {x1, startY});
    addItem("Armure +5", Shop::ARMOR_PRICE, 2, {x2, startY});
    addItem("Balles Rebond", Shop::PASSIVE_PRICE, 4, {x1, startY + 80});
    addItem("Lame de Feu", Shop::PASSIVE_PRICE, 5, {x2, startY + 80});
    addItem("Vampirisme", Shop::PASSIVE_PRICE, 6, {x1, startY + 160});
    addItem("Tir Multiple", Shop::PASSIVE_PRICE, 7, {x2, startY + 160});
    addItem("Cle +1", Shop::KEY_PRICE, 8, {x1, startY + 240});
    addItem("Bombe +1", Shop::BOMB_PRICE, 9, {x2, startY + 240});
}

void Shop::addItem(const std::string& name, int price, int id, sf::Vector2f pos) {
    ShopItem it;
    it.id = id;
    it.price = price;
    it.box.setSize({250.f, 60.f});
    it.box.setFillColor(sf::Color(40, 40, 60));
    it.box.setOutlineColor(sf::Color::White);
    it.box.setOutlineThickness(1.f);
    it.box.setOrigin(125.f, 30.f);
    it.box.setPosition(pos);

    it.label.setFont(m_font);
    it.label.setCharacterSize(16);
    it.label.setString(name + " (" + std::to_string(price) + ")");
    sf::FloatRect b = it.label.getLocalBounds();
    it.label.setOrigin(b.width/2.f, b.height/2.f);
    it.label.setPosition(pos);

    m_items.push_back(it);
}

void Shop::update(int gold, int hp, int maxHp, int arm, int maxArm, int keys, bool hasB, bool hasF, bool hasL, bool hasM) {
    m_txtTitle.setString(m_isFr ? "BOUTIQUE" : "MYSTIC SHOP");
    m_txtGold.setString((m_isFr ? "VOTRE OR : " : "YOUR GOLD : ") + std::to_string(gold));

    for (auto& it : m_items) {
        bool alreadyHas = false;
        if (it.id == 4) alreadyHas = hasB;
        if (it.id == 5) alreadyHas = hasF;
        if (it.id == 6) alreadyHas = hasL;
        if (it.id == 7) alreadyHas = hasM;

        it.soldOut = alreadyHas;
        if (it.soldOut) {
            it.box.setFillColor(sf::Color(20, 20, 20));
            it.label.setString(m_isFr ? "VENDU" : "SOLD OUT");
        } else if (gold < it.price) {
            it.box.setFillColor(sf::Color(60, 20, 20)); 
        } else {
            it.box.setFillColor(sf::Color(40, 60, 40)); 
        }
    }
}

int Shop::handleClick(sf::Vector2f mousePos) {
    for (auto& it : m_items) {
        if (!it.soldOut && it.box.getGlobalBounds().contains(mousePos)) {
            return it.id;
        }
    }
    return 0;
}

void Shop::draw(sf::RenderWindow& window) {
    window.draw(m_bg);
    window.draw(m_txtTitle);
    window.draw(m_txtGold);
    for (auto& it : m_items) {
        window.draw(it.box);
        window.draw(it.label);
    }
}