#include "ResourceManager.h"

ResourceManager& ResourceManager::getInstance() {
    static ResourceManager instance;
    return instance;
}

bool ResourceManager::loadFont(const std::string& name, const std::string& path) {
    auto font = std::make_unique<sf::Font>();
    if (font->loadFromFile(path)) {
        m_fonts[name] = std::move(font);
        return true;
    }
    return false;
}

sf::Font* ResourceManager::getFont(const std::string& name) {
    if (m_fonts.count(name)) return m_fonts[name].get();
    return nullptr;
}

bool ResourceManager::loadSoundBuffer(const std::string& name, const std::string& path) {
    auto buffer = std::make_unique<sf::SoundBuffer>();
    if (buffer->loadFromFile(path)) {
        m_soundBuffers[name] = std::move(buffer);
        return true;
    }
    return false;
}

sf::SoundBuffer* ResourceManager::getSoundBuffer(const std::string& name) {
    if (m_soundBuffers.count(name)) return m_soundBuffers[name].get();
    return nullptr;
}