#include "Inventory.h"
#include <sstream>

Inventory::Inventory() {
    m_background.setSize({400.f, 450.f});
    m_background.setFillColor(sf::Color(10, 10, 20, 230));
    m_background.setOutlineColor(sf::Color::White);
    m_background.setOutlineThickness(2.f);
    m_background.setPosition(200.f, 75.f);
}

void Inventory::init(const sf::Font& font) {
    m_font = font;
    m_title.setFont(m_font);
    m_title.setCharacterSize(30);
    m_title.setFillColor(sf::Color::Yellow);
    m_title.setPosition(300.f, 90.f);

    m_txtStats.setFont(m_font);
    m_txtStats.setCharacterSize(18);
    m_txtStats.setFillColor(sf::Color::White);
    m_txtStats.setPosition(230.f, 150.f);

    m_txtPassives.setFont(m_font);
    m_txtPassives.setCharacterSize(18);
    m_txtPassives.setFillColor(sf::Color::Cyan);
    m_txtPassives.setPosition(230.f, 300.f);
}

void Inventory::update(const PlayerStats& stats, int keys, int bombs, bool bounce, bool fire, bool leech, bool multi) {
    m_title.setString(m_isFr ? "INVENTAIRE" : "INVENTORY");

    // Stats de combat
    std::stringstream ss;
    ss << (m_isFr ? "DEGATS : " : "DAMAGE : ") << (int)stats.damage << "\n";
    ss << (m_isFr ? "VITESSE : " : "SPEED : ") << (int)stats.speed << "\n";
    ss << (m_isFr ? "CHANCE CRIT : " : "CRIT CHANCE : ") << stats.critChance << "%\n";
    ss << (m_isFr ? "ARMURE MAX : " : "MAX ARMOR : ") << stats.maxArmor << "\n";
    ss << "-------------------\n";
    ss << (m_isFr ? "CLES : " : "KEYS : ") << keys << " | " << (m_isFr ? "BOMBES : " : "BOMBS : ") << bombs;
    m_txtStats.setString(ss.str());

    // Liste des passifs débloqués
    std::stringstream ps;
    ps << (m_isFr ? "COMPETENCES :\n" : "SKILLS :\n");
    if (bounce) ps << "- " << (m_isFr ? "Balles Rebondissantes\n" : "Bouncing Bullets\n");
    if (fire)   ps << "- " << (m_isFr ? "Lame de Feu\n" : "Fire Blade\n");
    if (leech)  ps << "- " << (m_isFr ? "Vampirisme (Soin)\n" : "Life Leech\n");
    if (multi)  ps << "- " << (m_isFr ? "Tir Multiple\n" : "Multi-Shot\n");
    if (!bounce && !fire && !leech && !multi) ps << (m_isFr ? "(Aucune)" : "(None)");
    
    m_txtPassives.setString(ps.str());
}

void Inventory::draw(sf::RenderWindow& window) {
    window.draw(m_background);
    window.draw(m_title);
    window.draw(m_txtStats);
    window.draw(m_txtPassives);
}