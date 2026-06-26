#pragma once
#include "Loot.h"

class HeartDrop : public Loot {
public:
    HeartDrop(const sf::Texture& tex, sf::Vector2f pos, int healAmount = 15);

    int getHealAmount() const { return m_healAmount; }

private:
    int m_healAmount;
};