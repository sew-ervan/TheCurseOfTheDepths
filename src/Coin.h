#pragma once
#include "Loot.h"

class Coin : public Loot {
public:
    // Une pièce a une valeur aléatoire entre min et max
    Coin(const sf::Texture& tex, sf::Vector2f pos, int value);

    int getValue() const { return m_value; }

private:
    int m_value;
};