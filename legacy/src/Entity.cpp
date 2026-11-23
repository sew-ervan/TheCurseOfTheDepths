#include "Entity.h"
#include <cmath>

// ==========================================
// LOGIQUE COMMUNE AUX ENTITÉS
// ==========================================

/**
 * @brief Met à jour la position physique et graphique de l'entité.
 * Cette fonction est optimisée en utilisant des références constantes pour la direction.
 * * @param dt Temps écoulé depuis la dernière image (DeltaTime)
 * @param speed Vitesse de déplacement actuelle
 * @param direction Vecteur de direction (doit être normalisé)
 */
void Entity::updateBasePosition(float dt, float speed, const sf::Vector2f& direction) {
    // Une entité morte ne devrait pas pouvoir se déplacer
    if (m_health > 0) {
        // Mise à jour de la position mathématique
        m_position += direction * speed * dt;
        
        // Mise à jour immédiate de la position du Sprite SFML pour éviter
        // les décalages visuels lors du rendu.
        m_sprite.setPosition(m_position);
    }
}

/**
 * @brief Vérifie si l'entité est dans un état critique.
 * @return true si les points de vie sont inférieurs à 25% du maximum.
 */
bool Entity::isCritical() const {
    return m_health > 0 && m_health <= (m_maxHealth * 0.25f);
}

/**
 * @brief Méthode utilitaire pour calculer la distance vers une autre position.
 * @param target Position cible
 * @return Distance sous forme de float
 */
float Entity::getDistanceTo(const sf::Vector2f& target) const {
    sf::Vector2f diff = target - m_position;
    return std::sqrt(diff.x * diff.x + diff.y * diff.y);
}