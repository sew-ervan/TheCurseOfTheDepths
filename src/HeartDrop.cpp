#include "HeartDrop.h"

HeartDrop::HeartDrop(const sf::Texture& tex, sf::Vector2f pos, int healAmount)
    : Loot(tex, pos), m_healAmount(healAmount) 
{
    m_sprite.setColor(sf::Color::Red);
    // On peut imaginer un battement de coeur via le bobTimer dans Loot.cpp
}