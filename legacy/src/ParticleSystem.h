#pragma once
#include <SFML/Graphics.hpp>
#include <vector>

class ParticleSystem {
public:
    ParticleSystem(int maxParticles = 1000);

    // Émet une gerbe de particules
    void emit(sf::Vector2f pos, sf::Color color, int count, float speed);
    
    // Mise à jour physique (gravité, fading)
    void update(float dt);
    
    // Rendu optimisé via VertexArray
    void draw(sf::RenderTarget& window) const;

private:
    struct Particle {
        sf::Vector2f pos;
        sf::Vector2f vel;
        sf::Color color;
        float lifetime;
        float maxLifetime;
    };

    std::vector<Particle> m_particles;
    mutable sf::VertexArray m_vertices; // Utilisé pour dessiner tout d'un coup
};