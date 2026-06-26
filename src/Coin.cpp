#include "Coin.h"

Coin::Coin(const sf::Texture& tex, sf::Vector2f pos, int value)
    : Loot(tex, pos), m_value(value) 
{
    // Teinte dorée pour être sûr qu'on la voit bien
    m_sprite.setColor(sf::Color(255, 255, 100));
    m_sprite.setScale(1.2f, 1.2f);
}