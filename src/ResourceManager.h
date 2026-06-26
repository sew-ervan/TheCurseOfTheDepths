#pragma once
#include <SFML/Graphics.hpp>
#include <SFML/Audio.hpp>
#include <map>
#include <string>
#include <memory>

class ResourceManager {
public:
    // Accès à l'instance unique (Pattern Singleton)
    static ResourceManager& getInstance();

    // --- Gestion des Polices ---
    bool loadFont(const std::string& name, const std::string& path);
    sf::Font* getFont(const std::string& name);

    // --- Gestion des Sons ---
    bool loadSoundBuffer(const std::string& name, const std::string& path);
    sf::SoundBuffer* getSoundBuffer(const std::string& name);

    // --- Gestion des Textures (Optionnel ici car Game les gère en direct, mais propre pour le futur) ---
    bool loadTexture(const std::string& name, const std::string& path);
    sf::Texture* getTexture(const std::string& name);

private:
    ResourceManager() = default; // Constructeur privé
    ~ResourceManager() = default;

    // Tableaux de stockage (dictionnaires)
    std::map<std::string, std::unique_ptr<sf::Font>> m_fonts;
    std::map<std::string, std::unique_ptr<sf::SoundBuffer>> m_soundBuffers;
    std::map<std::string, std::unique_ptr<sf::Texture>> m_textures;
};