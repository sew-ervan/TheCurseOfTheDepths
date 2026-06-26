#include "ParticleSystem.h"
#include <cmath>

ParticleSystem::ParticleSystem(int maxParticles) {
    m_particles.reserve(maxParticles);
    m_vertices.setPrimitiveType(sf::Points);
}

void ParticleSystem::emit(sf::Vector2f pos, sf::Color color, int count, float speed) {
    for (int i = 0; i < count; ++i) {
        float angle = (std::rand() % 360) * 3.14159f / 180.f;
        float s = (std::rand() % 100) / 100.f * speed;
        
        Particle p;
        p.pos = pos;
        p.vel = sf::Vector2f(std::cos(angle) * s, std::sin(angle) * s);
        p.color = color;
        p.lifetime = 0.5f + (std::rand() % 50) / 100.f;
        p.maxLifetime = p.lifetime;
        m_particles.push_back(p);
    }
}

void ParticleSystem::update(float dt) {
    for (auto it = m_particles.begin(); it != m_particles.end();) {
        it->lifetime -= dt;
        if (it->lifetime <= 0) {
            it = m_particles.erase(it);
        } else {
            it->pos += it->vel * dt;
            // On réduit l'opacité progressivement
            float ratio = it->lifetime / it->maxLifetime;
            it->color.a = static_cast<sf::Uint8>(255 * ratio);
            ++it;
        }
    }
}

void ParticleSystem::draw(sf::RenderTarget& window) const {
    m_vertices.resize(m_particles.size());
    for (size_t i = 0; i < m_particles.size(); ++i) {
        m_vertices[i].position = m_particles[i].pos;
        m_vertices[i].color = m_particles[i].color;
    }
    window.draw(m_vertices);
}