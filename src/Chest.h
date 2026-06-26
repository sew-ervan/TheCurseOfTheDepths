#pragma once
#include <SFML/Graphics.hpp>

class Chest {
public:
    // Constructeur : définit la texture, la position et le montant d'or contenu
    Chest(const sf::Texture& texture, const sf::Vector2f& pos, int goldAmount);

    // Ouvre le coffre
    void open();

    // Dessine le coffre (change d'apparence s'il est ouvert)
    void draw(sf::RenderTarget& window);

    // --- Accesseurs ---
    bool isOpen() const { return m_isOpen; }
    int getGold() const { return m_goldAmount; }
    sf::FloatRect getBounds() const { return m_sprite.getGlobalBounds(); }
    const sf::Vector2f& getPosition() const { return m_sprite.getPosition(); }

private:
    sf::Sprite m_sprite;
    bool m_isOpen;
    int m_goldAmount;
};