#include "Game.h"
#include "Worldgenerator.h"
#include "Boss.h"
#include <iostream>
#include <cmath>
#include <algorithm>
#include <ctime>

// ==========================================
// CONSTRUCTEUR ET INITIALISATION
// ==========================================
Game::Game() 
    : m_camera(sf::FloatRect(0.f, 0.f, 800.f, 600.f)), 
      m_uiView(sf::FloatRect(0.f, 0.f, 800.f, 600.f)),
      m_state(GameState::Menu), 
      m_windowMode(WindowMode::Windowed), 
      m_language(Language::FR),
      m_worldIdx(0), 
      m_currentGridX(0), 
      m_currentGridY(0), 
      m_shakeTimer(0.f), 
      m_shakeIntensity(0.f), 
      m_introTimer(0.f),
      m_hitStopTimer(0.f)
{
    std::srand(static_cast<unsigned int>(std::time(nullptr)));

    loadSettings();
    applyWindowMode(); 
    initTextures(); 
    initAudio(); 
    checkSaveFile();
    loadMetaSave();

    if (sf::Shader::isAvailable()) {
        if (m_glowShader.loadFromFile("assets/shaders/glow.frag", sf::Shader::Fragment)) {
            m_glowShader.setUniform("texture", sf::Shader::CurrentTexture);
            m_glowShader.setUniform("glowIntensity", 1.8f);
        } else m_shadersEnabled = false;
    } else m_shadersEnabled = false;

    initBloom();

   // --- STATUES DU HUB ---
    m_statueKnight.setTexture(m_classTex[0]);
    m_statueKnight.setTextureRect(sf::IntRect(0, 0, 32, 32));
    m_statueKnight.setColor(sf::Color::White); 
    m_statueKnight.setPosition(250.f, 150.f); 
    m_statueKnight.setScale(2.2f, 2.2f);
    m_statueKnight.setOrigin(16.f, 16.f);

    m_statueAssassin.setTexture(m_classTex[1]);
    m_statueAssassin.setTextureRect(sf::IntRect(0, 0, 32, 32));
    m_statueAssassin.setColor(sf::Color::White); 
    m_statueAssassin.setPosition(400.f, 150.f); 
    m_statueAssassin.setScale(2.2f, 2.2f);
    m_statueAssassin.setOrigin(16.f, 16.f);

    m_statueMage.setTexture(m_classTex[2]);
    m_statueMage.setTextureRect(sf::IntRect(0, 0, 32, 32));
    m_statueMage.setColor(sf::Color::White); 
    m_statueMage.setPosition(550.f, 150.f); 
    m_statueMage.setScale(2.2f, 2.2f);
    m_statueMage.setOrigin(16.f, 16.f);

    m_player = std::make_unique<Player>(classTex(), m_selectedClass);

    auto& rmInstance = ResourceManager::getInstance();
    if (rmInstance.loadFont("main", "assets/fonts/arial.ttf")) { 
        sf::Font* f = rmInstance.getFont("main");
        m_hud.init(*f);
        m_shop.init(*f);
        m_inventory.init(*f);
        buildMenuTexts();
    }

    updateTranslations(); 
}

std::string Game::inputToString(const InputAction& action, bool isFr) {
    if (action.isMouse) {
        switch(action.code) {
            case sf::Mouse::Left: return isFr ? "CLIC G" : "L CLICK";
            case sf::Mouse::Right: return isFr ? "CLIC D" : "R CLICK";
            case sf::Mouse::Middle: return isFr ? "MOLETTE" : "MID CLICK";
            default: return isFr ? "SOURIS" : "MOUSE";
        }
    } else {
        sf::Keyboard::Key key = static_cast<sf::Keyboard::Key>(action.code);
        if (key >= sf::Keyboard::A && key <= sf::Keyboard::Z) return std::string(1, 'A' + (key - sf::Keyboard::A));
        switch (key) {
            case sf::Keyboard::Space: return isFr ? "ESPACE" : "SPACE";
            case sf::Keyboard::LShift: return isFr ? "MAJ G" : "L SHIFT";
            case sf::Keyboard::Escape: return isFr ? "ECHAP" : "ESC";
            case sf::Keyboard::Enter: return isFr ? "ENTREE" : "ENTER";
            case sf::Keyboard::Tab: return "TAB";
            default: return isFr ? "TOUCHE" : "KEY";
        }
    }
}

// --- SYSTÈME DE SAUVEGARDE HUB ---
void Game::loadMetaSave() {
    std::ifstream file("meta_save.txt");
    if (file.is_open()) { 
        file >> m_metaGold >> m_metaArmorBonus; 
        int black; if (file >> black) m_blacksmithUnlocked = (black == 1);
        file.close(); 
    }
}

void Game::saveMetaSave() {
    std::ofstream file("meta_save.txt");
    if (file.is_open()) { file << m_metaGold << "\n" << m_metaArmorBonus << "\n" << (m_blacksmithUnlocked ? 1 : 0); file.close(); }
}

void Game::initHub() {
    loadMetaSave();
    m_player = std::make_unique<Player>(classTex(), m_selectedClass);
    
    // Seul le Mage a l'attaque à distance (Guerrier & Assassin = mêlée pure).
    if (m_selectedDifficulty == 2) { m_player->setMaxBombs(3); m_player->resetBombs(); }
    
    m_player->getStats().maxArmor += m_metaArmorBonus;
    m_player->setPosition(sf::Vector2f(400.f, 400.f));

    m_hubCampfire.setTexture(m_crateTex);
    m_hubCampfire.setColor(sf::Color(255, 150, 0));
    m_hubCampfire.setScale(2.f, 2.f);
    m_hubCampfire.setOrigin(m_hubCampfire.getLocalBounds().width/2.f, m_hubCampfire.getLocalBounds().height/2.f);
    m_hubCampfire.setPosition(400.f, 250.f);

    // Porte du donjon : placée à DROITE, bien à l'écart des statues de classe (qui sont en
    // haut), pour éviter que l'interaction "changer de classe" n'intercepte l'entrée.
    // Sprite visible (door.png) pour que l'entrée soit évidente.
    if (m_hubDoorTex.getSize().x == 0) m_hubDoorTex.loadFromFile("assets/textures/door.png");
    m_hubDoorSprite.setTexture(m_hubDoorTex, true);
    {
        sf::FloatRect db = m_hubDoorSprite.getLocalBounds();
        if (db.width > 0) {
            float ds = 110.f / db.height;          // ~110 px de haut
            m_hubDoorSprite.setOrigin(db.width / 2.f, db.height / 2.f);
            m_hubDoorSprite.setScale(ds, ds);
        }
    }
    m_hubDoorSprite.setPosition(740.f, 300.f);
    {
        sf::FloatRect gb = m_hubDoorSprite.getGlobalBounds();
        m_hubDoorBounds = sf::FloatRect(gb.left - 10.f, gb.top - 10.f, gb.width + 20.f, gb.height + 20.f);
    }

    if (m_blacksmithUnlocked) {
        m_hubBlacksmith.setTexture(m_merchantTex);
        m_hubBlacksmith.setColor(sf::Color(200, 100, 100)); 
        sf::FloatRect b = m_hubBlacksmith.getLocalBounds();
        if(b.width > 0) m_hubBlacksmith.setOrigin(b.width/2.f, b.height/2.f);
        m_hubBlacksmith.setPosition(200.f, 250.f);
        m_hubBlacksmith.setScale(2.f, 2.f);
    }
    m_txtHubInteract.setFont(*ResourceManager::getInstance().getFont("main"));
    m_txtHubInteract.setCharacterSize(18);
    m_txtHubInteract.setFillColor(sf::Color::Yellow);

    setMusic("assets/sounds/music_1.ogg"); // Musique du camp / Hub
}

void Game::run() {
    sf::Clock clock;
    while (m_window.isOpen()) { float dt = clock.restart().asSeconds(); if (dt > 0.05f) dt = 0.05f; processEvents(); update(dt); render(); }
}

void Game::confirmDialogueChoice() {
    if (m_currentDialogueType == DialogueType::Merchant) {
        m_state = GameState::Shop; m_shop.setActive(true); m_shop.setLanguage(m_language==Language::FR);
        m_shop.update(m_player->getGold(), m_player->getHealth(), m_player->getStats().maxHealth, m_player->getArmor(), m_player->getStats().maxArmor, m_player->getKeys(), m_player->hasBouncingBullets(), m_player->hasFireBlade(), m_player->hasLeech(), m_player->hasMultiShot());
    } 
    else if (m_currentDialogueType == DialogueType::Boss) {
        if (m_dialogueChoice == 0) { m_currentRoom->activateBoss(); playSound("hit", 0.1f); m_shakeTimer = 0.5f; m_shakeIntensity = 20.f; } m_state = GameState::Playing;
    } 
    else if (m_currentDialogueType == DialogueType::HubBlacksmith) { 
        if (m_dialogueChoice == 0 && m_metaGold >= 150) { m_metaGold -= 150; m_player->getStats().damage += 5.f; saveMetaSave(); playSound("hit", 0.5f); } m_state = GameState::Hub;
    }
    else if (m_currentDialogueType == DialogueType::DungeonBlacksmith) {
        if (m_loopCount > 0) { 
            if (m_dialogueChoice == 0 && m_player->getGold() >= 300) { m_player->addGold(-300); m_player->setActiveItem(ActiveItemType::SoulAmulet); playSound("hit", 0.5f); } 
            else if (m_dialogueChoice == 1 && m_player->getGold() >= 200) { m_player->addGold(-200); m_player->setWeaponType(WeaponType::Laser); playSound("hit", 0.5f); } 
            else if (m_dialogueChoice == 2 && m_player->getGold() >= 150) { m_player->addGold(-150); m_player->setWeaponType(WeaponType::Boomerang); playSound("hit", 0.5f); }
        } else if (m_worldIdx >= 2) { 
            if (m_dialogueChoice == 0 && m_player->getGold() >= 150) { m_player->addGold(-150); m_player->setWeaponType(WeaponType::Shotgun); playSound("hit", 0.5f); } 
            else if (m_dialogueChoice == 1 && m_player->getGold() >= 200) { m_player->addGold(-200); m_player->setWeaponType(WeaponType::Laser); playSound("hit", 0.5f); } 
            else if (m_dialogueChoice == 2 && m_player->getGold() >= 150) { m_player->addGold(-150); m_player->setWeaponType(WeaponType::Boomerang); playSound("hit", 0.5f); }
        } else {
            if (m_dialogueChoice == 0 && m_player->getGold() >= 50 && !m_player->hasPickaxe()) { m_player->addGold(-50); m_player->unlockPickaxe(); playSound("hit", 0.5f); } 
            else if (m_dialogueChoice == 1 && m_player->getGold() >= 80) { m_player->addGold(-80); m_player->getStats().damage += 5.f; playSound("hit", 0.5f); }
        }
        m_state = GameState::Playing;
    }
    else if (m_currentDialogueType == DialogueType::Broker) {
        if (m_dialogueChoice == 0 && m_player->getStats().speed > 100.f) { m_player->getStats().speed -= 50.f; m_player->getStats().damage += 20.f; playSound("hit", 0.5f); } 
        else if (m_dialogueChoice == 1 && m_player->getStats().maxArmor >= 15) { m_player->getStats().maxArmor -= 15; m_player->getStats().critChance += 20; playSound("hit", 0.5f); } 
        else if (m_dialogueChoice == 2 && m_player->getStats().maxHealth > 40) { m_player->sacrificeMaxHealth(40); m_player->unlockHermesBoots(); playSound("hit", 0.5f); }
        m_state = GameState::Playing;
    }
    else if (m_currentDialogueType == DialogueType::Anvil) {
        if (m_dialogueChoice == 0 && m_player->getGold() >= 150 && !m_player->hasModPiercing()) { m_player->addGold(-150); m_player->unlockModPiercing(); playSound("hit", 0.5f); } 
        else if (m_dialogueChoice == 1 && m_player->getGold() >= 150 && !m_player->hasModBoomerang()) { m_player->addGold(-150); m_player->unlockModBoomerang(); playSound("hit", 0.5f); } 
        else if (m_dialogueChoice == 2 && m_player->getGold() >= 200 && !m_player->hasModSpread()) { m_player->addGold(-200); m_player->unlockModSpread(); playSound("hit", 0.5f); }
        m_state = GameState::Playing;
    }
}

// ==========================================
// GESTION DES INPUTS ET ÉVÉNEMENTS
// ==========================================
void Game::processEvents() {
    sf::Event event;
    while (m_window.pollEvent(event)) {
        if (event.type == sf::Event::Closed) m_window.close();
        if (event.type == sf::Event::Resized) applyDynamicView(event.size.width, event.size.height);

        if (m_waitingForKey) {
            if (event.type == sf::Event::KeyPressed) { m_actionToBind->isMouse = false; m_actionToBind->code = event.key.code; m_waitingForKey = false; m_actionToBind = nullptr; updateTranslations(); } 
            else if (event.type == sf::Event::MouseButtonPressed) { m_actionToBind->isMouse = true; m_actionToBind->code = event.mouseButton.button; m_waitingForKey = false; m_actionToBind = nullptr; updateTranslations(); }
            continue; 
        }

        sf::Vector2f uiMouse = m_window.mapPixelToCoords(sf::Mouse::getPosition(m_window), m_uiView);

        // Slider audio : glissement continu tant que le bouton est maintenu, puis relâchement.
        if (event.type == sf::Event::MouseMoved && m_draggingSlider != 0) {
            float cx = m_uiView.getSize().x / 2.f, x0 = cx - 160.f, w = 320.f;
            float v = (uiMouse.x - x0) / w * 100.f; v = v < 0.f ? 0.f : (v > 100.f ? 100.f : v);
            if (m_draggingSlider == 1) { m_musicVol = v; m_music.setVolume(m_musicVol); }
            else { m_sfxVol = v; }
        }
        if (event.type == sf::Event::MouseButtonReleased && m_draggingSlider != 0) {
            m_draggingSlider = 0; saveSettings(); updateTranslations(); // fige la valeur + met à jour l'affichage %
        }

        if (m_state == GameState::Dialogue) {
            if (event.type == sf::Event::MouseButtonPressed && event.mouseButton.button == sf::Mouse::Left) { float stepX = m_uiView.getSize().x / m_dialogueOptions.size(); m_dialogueChoice = std::clamp((int)(uiMouse.x / stepX), 0, (int)m_dialogueOptions.size() - 1); confirmDialogueChoice(); }
            if (event.type == sf::Event::KeyPressed) {
                if (event.key.code == sf::Keyboard::Left || event.key.code == sf::Keyboard::Q || event.key.code == sf::Keyboard::A) { m_dialogueChoice--; if(m_dialogueChoice < 0) m_dialogueChoice = 0; }
                if (event.key.code == sf::Keyboard::Right || event.key.code == sf::Keyboard::D) { m_dialogueChoice++; if(m_dialogueChoice >= (int)m_dialogueOptions.size()) m_dialogueChoice = m_dialogueOptions.size()-1; }
                if (event.key.code == sf::Keyboard::Enter) confirmDialogueChoice();
            }
        }

        if (event.type == sf::Event::MouseButtonPressed && event.mouseButton.button == sf::Mouse::Left) {
            if (m_state == GameState::Menu) {
                if (m_txtPlay && m_txtPlay->getGlobalBounds().contains(uiMouse)) m_state = GameState::Difficulty; 
                else if (m_hasSave && m_txtContinue && m_txtContinue->getGlobalBounds().contains(uiMouse)) loadGame(); 
                else if (m_txtSettings && m_txtSettings->getGlobalBounds().contains(uiMouse)) m_state = GameState::Settings; 
                else if (m_txtCreditsBtn && m_txtCreditsBtn->getGlobalBounds().contains(uiMouse)) m_state = GameState::Credits; 
                else if (m_txtQuit && m_txtQuit->getGlobalBounds().contains(uiMouse)) m_window.close();
            }
            else if (m_state == GameState::Paused) {
                float cx = m_uiView.getSize().x / 2.f;
                if (std::abs(uiMouse.x - cx) < 220.f) {
                    if (uiMouse.y > 282.f && uiMouse.y < 320.f) m_state = GameState::Playing;               // Reprendre
                    else if (uiMouse.y > 337.f && uiMouse.y < 375.f) { saveGame(); m_pauseSaveFlash = 1.5f; } // Sauvegarder
                    else if (uiMouse.y > 392.f && uiMouse.y < 430.f) m_state = GameState::Menu;              // Retour au menu
                }
            }
            else if (m_state == GameState::Difficulty) {
                if (m_txtDiffEasy && m_txtDiffEasy->getGlobalBounds().contains(uiMouse)) m_selectedDifficulty = 0; 
                else if (m_txtDiffMedium && m_txtDiffMedium->getGlobalBounds().contains(uiMouse)) m_selectedDifficulty = 1; 
                else if (m_txtDiffHard && m_txtDiffHard->getGlobalBounds().contains(uiMouse)) m_selectedDifficulty = 2; 
                if (m_txtDiffEasy->getGlobalBounds().contains(uiMouse) || m_txtDiffMedium->getGlobalBounds().contains(uiMouse) || m_txtDiffHard->getGlobalBounds().contains(uiMouse)) {
                    m_loopCount = 0; initHub(); m_state = GameState::Hub;
                }
            } 
            else if (m_state == GameState::Settings) {
                bool settingsUpdated = false; // On ajoute un marqueur

                if (m_txtTabVideo && m_txtTabVideo->getGlobalBounds().contains(uiMouse)) { m_settingsTab = SettingsTab::Video; settingsUpdated = true; } 
                else if (m_txtTabAudio && m_txtTabAudio->getGlobalBounds().contains(uiMouse)) { m_settingsTab = SettingsTab::Audio; settingsUpdated = true; } 
                else if (m_txtTabGameplay && m_txtTabGameplay->getGlobalBounds().contains(uiMouse)) { m_settingsTab = SettingsTab::Gameplay; settingsUpdated = true; }

                if (m_settingsTab == SettingsTab::Video) {
                    if (m_txtOptResolution && m_txtOptResolution->getGlobalBounds().contains(uiMouse)) { m_displayModeIdx = (m_displayModeIdx + 1) % 4; applyWindowMode(); settingsUpdated = true; }
                    else if (m_txtOptVsync && m_txtOptVsync->getGlobalBounds().contains(uiMouse)) { m_vsync = !m_vsync; applyWindowMode(); settingsUpdated = true; } 
                    else if (m_txtOptFps && m_txtOptFps->getGlobalBounds().contains(uiMouse)) { m_fpsLimitIdx = (m_fpsLimitIdx + 1) % 4; applyWindowMode(); settingsUpdated = true; } 
                    else if (m_txtOptShaders && m_txtOptShaders->getGlobalBounds().contains(uiMouse)) { m_shadersEnabled = !m_shadersEnabled; settingsUpdated = true; } 
                    else if (m_txtOptParticles && m_txtOptParticles->getGlobalBounds().contains(uiMouse)) { m_highParticles = !m_highParticles; settingsUpdated = true; } 
                    else if (m_txtOptLighting && m_txtOptLighting->getGlobalBounds().contains(uiMouse)) { m_darkRoom = !m_darkRoom; if (m_currentRoom) m_currentRoom->setDarkRoom(m_darkRoom); settingsUpdated = true; } 
                    else if (m_txtOptDynLights && m_txtOptDynLights->getGlobalBounds().contains(uiMouse)) { m_optDynamicLights = !m_optDynamicLights; settingsUpdated = true; }
                } 
                else if (m_settingsTab == SettingsTab::Audio) {
                    // Sliders draggables : on clique/glisse sur la barre pour régler le volume.
                    float cx = m_uiView.getSize().x / 2.f, x0 = cx - 160.f, w = 320.f;
                    auto onBar = [&](float y) { return uiMouse.x >= x0 - 14.f && uiMouse.x <= x0 + w + 14.f && uiMouse.y >= y - 14.f && uiMouse.y <= y + 30.f; };
                    auto volFromX = [&]() { float v = (uiMouse.x - x0) / w * 100.f; return v < 0.f ? 0.f : (v > 100.f ? 100.f : v); };
                    if (onBar(222.f)) { m_draggingSlider = 1; m_musicVol = volFromX(); m_music.setVolume(m_musicVol); settingsUpdated = true; }
                    else if (onBar(297.f)) { m_draggingSlider = 2; m_sfxVol = volFromX(); playSound("shoot"); settingsUpdated = true; }
                } 
                else if (m_settingsTab == SettingsTab::Gameplay) {
                    if (m_txtLanguageBtn && m_txtLanguageBtn->getGlobalBounds().contains(uiMouse)) { m_language = (m_language == Language::FR) ? Language::EN : Language::FR; settingsUpdated = true; } 
                    else if (m_txtOptShake && m_txtOptShake->getGlobalBounds().contains(uiMouse)) { m_screenShakeEnabled = !m_screenShakeEnabled; settingsUpdated = true; } 
                    else if (m_txtOptHitStop && m_txtOptHitStop->getGlobalBounds().contains(uiMouse)) { m_optHitStop = !m_optHitStop; settingsUpdated = true; } 
                    else if (m_txtOptFootprints && m_txtOptFootprints->getGlobalBounds().contains(uiMouse)) { m_optFootprints = !m_optFootprints; settingsUpdated = true; }
                    
                    auto promptKeyBind = [&](std::unique_ptr<sf::Text>& txt, InputAction* actionPtr) { if(!txt) return; m_waitingForKey = true; m_actionToBind = actionPtr; txt->setString("[ ... ]"); sf::FloatRect b = txt->getLocalBounds(); txt->setOrigin(b.width / 2.f, b.height / 2.f); };
                    if (m_txtBindUp && m_txtBindUp->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindUp, &m_bindUp); 
                    else if (m_txtBindDown && m_txtBindDown->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindDown, &m_bindDown); 
                    else if (m_txtBindLeft && m_txtBindLeft->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindLeft, &m_bindLeft); 
                    else if (m_txtBindRight && m_txtBindRight->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindRight, &m_bindRight); 
                    else if (m_txtBindDash && m_txtBindDash->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindDash, &m_bindDash); 
                    else if (m_txtBindAttack && m_txtBindAttack->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindAttack, &m_bindAttack); 
                    else if (m_txtBindShoot && m_txtBindShoot->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindShoot, &m_bindShoot); 
                    else if (m_txtBindInteract && m_txtBindInteract->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindInteract, &m_bindInteract); 
                    else if (m_txtBindBomb && m_txtBindBomb->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindBomb, &m_bindBomb); 
                    else if (m_txtBindActive && m_txtBindActive->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindActive, &m_bindActiveItem); 
                    else if (m_txtBindInv && m_txtBindInv->getGlobalBounds().contains(uiMouse)) promptKeyBind(m_txtBindInv, &m_bindInv);
                }
                
                if (settingsUpdated) {
                    updateTranslations();
                }

                if (m_txtSettingsBackBtn && m_txtSettingsBackBtn->getGlobalBounds().contains(uiMouse)) { saveSettings(); m_state = GameState::Menu; updateTranslations(); }
            }
            else if (m_state == GameState::Credits) { if (m_txtCreditsBackBtn && m_txtCreditsBackBtn->getGlobalBounds().contains(uiMouse)) m_state = GameState::Menu; }
            else if (m_state == GameState::GameOver || m_state == GameState::Victory) { if (m_txtGameOverRestart && m_txtGameOverRestart->getGlobalBounds().contains(uiMouse)) { m_loopCount = 0; initHub(); m_state = GameState::Hub; } else if (m_txtGameOverMenu && m_txtGameOverMenu->getGlobalBounds().contains(uiMouse)) m_state = GameState::Menu; } 
            else if (m_state == GameState::Shop) {
                int action = m_shop.handleClick(uiMouse);
                if (action == 1 && m_player->getGold() >= Shop::HEALTH_PRICE) { m_player->addGold(-Shop::HEALTH_PRICE); m_player->heal(20); } 
                else if (action == 2 && m_player->getGold() >= Shop::ARMOR_PRICE) { m_player->addGold(-Shop::ARMOR_PRICE); m_player->getStats().maxArmor+=5; m_player->getStats().maxArmor = std::min(m_player->getStats().maxArmor, 25); } 
                else if (action == 3) { m_state = GameState::Playing; m_shop.setActive(false); } 
                else if (action >= 4 && action <= 7 && m_player->getGold() >= Shop::PASSIVE_PRICE) { m_player->addGold(-Shop::PASSIVE_PRICE); if(action==4) m_player->unlockBouncingBullets(); if(action==5) m_player->unlockFireBlade(); if(action==6) m_player->unlockLeech(); if(action==7) m_player->unlockMultiShot(); } 
                else if (action == 8 && m_player->getGold() >= Shop::KEY_PRICE) { m_player->addGold(-Shop::KEY_PRICE); m_player->addKeys(1); } 
                else if (action == 9 && m_player->getGold() >= Shop::BOMB_PRICE) { m_player->addGold(-Shop::BOMB_PRICE); m_player->addBomb(); } 
                else if (action == 10 && m_player->getGold() >= 60) { m_player->addGold(-60); m_player->setActiveItem(ActiveItemType::Medkit); } 
                else if (action == 11 && m_player->getGold() >= 60) { m_player->addGold(-60); m_player->setActiveItem(ActiveItemType::ShieldGen); } 
                else if (action == 12 && m_player->getGold() >= 80) { m_player->addGold(-80); m_player->setActiveItem(ActiveItemType::Overdrive); }
                if (action != 0 && action != 3) m_shop.update(m_player->getGold(), m_player->getHealth(), m_player->getStats().maxHealth, m_player->getArmor(), m_player->getStats().maxArmor, m_player->getKeys(), m_player->hasBouncingBullets(), m_player->hasFireBlade(), m_player->hasLeech(), m_player->hasMultiShot());
            }
        }

        auto isActionTriggered = [](const InputAction& action, sf::Event& ev) { if (action.isMouse && ev.type == sf::Event::MouseButtonPressed) return ev.mouseButton.button == static_cast<sf::Mouse::Button>(action.code); if (!action.isMouse && ev.type == sf::Event::KeyPressed) return ev.key.code == static_cast<sf::Keyboard::Key>(action.code); return false; };

        if (event.type == sf::Event::KeyPressed && event.key.code == sf::Keyboard::Escape) { if (m_state == GameState::Playing) m_state = GameState::Paused; else if (m_state == GameState::Paused) m_state = GameState::Playing; else if (m_state == GameState::Shop) { m_state = GameState::Playing; m_shop.setActive(false); } else if (m_state == GameState::Inventory) m_state = GameState::Playing; else if (m_state == GameState::Credits) m_state = GameState::Menu; }
        if (isActionTriggered(m_bindActiveItem, event)) { if (m_state == GameState::Playing && m_player) m_player->useActiveItem(); }
        if (isActionTriggered(m_bindInv, event)) { if (m_state == GameState::Playing) m_state = GameState::Inventory; else if (m_state == GameState::Inventory) m_state = GameState::Playing; }
        else if (isActionTriggered(m_bindInteract, event)) {
            if (m_state == GameState::Dialogue) { confirmDialogueChoice(); }
            else if (m_state == GameState::Hub) {
                if (m_player->getBounds().intersects(m_statueKnight.getGlobalBounds()) && m_selectedClass != PlayerClass::Knight) { m_selectedClass = PlayerClass::Knight; m_player = std::make_unique<Player>(classTex(), m_selectedClass); m_player->setPosition(m_statueKnight.getPosition() + sf::Vector2f(0, 50.f)); playSound("hit"); } 
                else if (m_player->getBounds().intersects(m_statueAssassin.getGlobalBounds()) && m_selectedClass != PlayerClass::Assassin) { m_selectedClass = PlayerClass::Assassin; m_player = std::make_unique<Player>(classTex(), m_selectedClass); m_player->setPosition(m_statueAssassin.getPosition() + sf::Vector2f(0, 50.f)); playSound("hit"); } 
                else if (m_player->getBounds().intersects(m_statueMage.getGlobalBounds()) && m_selectedClass != PlayerClass::Mage) { m_selectedClass = PlayerClass::Mage; m_player = std::make_unique<Player>(classTex(), m_selectedClass); m_player->setPosition(m_statueMage.getPosition() + sf::Vector2f(0, 50.f)); playSound("hit"); } 
                else if (m_player->getBounds().intersects(m_hubCampfire.getGlobalBounds()) && m_metaGold >= 100) { m_metaGold -= 100; m_metaArmorBonus+=5; m_player->getStats().maxArmor+=5; saveMetaSave(); playSound("hit", 0.5f); } 
                else if (m_player->getBounds().intersects(m_hubDoorBounds)) { m_worldIdx = 0; initWorld(); } 
                else if (m_blacksmithUnlocked && m_player->getBounds().intersects(m_hubBlacksmith.getGlobalBounds())) { m_state = GameState::Dialogue; m_currentDialogueType = DialogueType::HubBlacksmith; m_dialogueSpeaker = m_language == Language::FR ? "Maitre Forgeron" : "Master Blacksmith"; m_dialogueText = m_language == Language::FR ? "Je peux forger ton arme de facon permanente." : "I can forge your weapon permanently."; m_dialogueOptions = { (m_language == Language::FR) ? "Degats +5 (150 Meta-Or)" : "Damage +5 (150 Meta-Gold)", (m_language == Language::FR) ? "Rien" : "Nothing" }; m_dialogueChoice = 0; }
            }
            else if (m_state == GameState::Playing && m_currentRoom) {
                bool interacted = false;
                
                if (!interacted && m_currentRoom->hasAnvil() && m_player->getBounds().intersects(m_currentRoom->getAnvilBounds())) {
                    m_state = GameState::Dialogue; m_currentDialogueType = DialogueType::Anvil; m_dialogueSpeaker = m_language == Language::FR ? "Enclume du Chaos" : "Chaos Anvil"; m_dialogueText = m_language == Language::FR ? "Fusionne tes armes pour des synergies devastatrices." : "Merge your weapons for devastating synergies."; m_dialogueOptions = { (m_language == Language::FR) ? "Transpercant (150 Or)" : "Piercing (150 G)", (m_language == Language::FR) ? "Boomerang (150 Or)" : "Boomerang (150 G)", (m_language == Language::FR) ? "Eclat (200 Or)" : "Spread (200 G)", (m_language == Language::FR) ? "Rien" : "Nothing" }; m_dialogueChoice = 0; interacted = true;
                }

                if (!interacted && m_currentRoom->hasBroker() && m_player->getBounds().intersects(m_currentRoom->getBrokerBounds())) {
                    m_state = GameState::Dialogue; m_currentDialogueType = DialogueType::Broker; m_dialogueSpeaker = m_language == Language::FR ? "Le Courtier" : "The Broker"; m_dialogueText = m_language == Language::FR ? "L'or n'a aucune valeur ici.\nQue vas-tu sacrifier pour le pouvoir ?" : "Gold has no value here.\nWhat will you sacrifice for power?"; m_dialogueOptions = { m_language == Language::FR ? "Force (-50 Vit -> +20 Degats)" : "Strength (-50 Spd -> +20 Dmg)", m_language == Language::FR ? "Verre (-15 Armure Max -> +20% Crit)" : "Glass (-15 Max Arm -> +20% Crit)", m_language == Language::FR ? "Sang (-40 PV Max -> +1 Dash)" : "Blood (-40 Max HP -> +1 Dash)", m_language == Language::FR ? "Rien" : "Nothing" }; m_dialogueChoice = 0; interacted = true;
                }

                for (auto& casino : m_currentRoom->getCasinos()) {
                    if (!interacted && m_player->getBounds().intersects(casino.bounds)) { if (m_player->getGold() >= 10) { m_player->addGold(-10); int r = std::rand() % 100; bool dummy; if (r < 25) { m_player->takeDamage(20, {0,0}, dummy); m_currentRoom->spawnText(m_player->getPosition(), "AIE !", sf::Color::Red); } else if (r < 50) m_currentRoom->spawnText(m_player->getPosition(), "RIEN...", sf::Color::White); else if (r < 85) { m_player->addGold(30); m_currentRoom->spawnText(m_player->getPosition(), "JACKPOT !", sf::Color::Yellow); } else { m_player->heal(30); m_currentRoom->spawnText(m_player->getPosition(), "SOIN !", sf::Color::Green); } playSound("hit"); } interacted = true; break; }
                }

                if (!interacted) {
                    for (auto& a : m_currentRoom->getArtifacts()) { if (!a.isTaken && m_player->getBounds().intersects(a.bounds)) { if (a.type == ArtifactType::HermesBoots) m_player->unlockHermesBoots(); else if (a.type == ArtifactType::DemonHeart) m_player->unlockDemonHeart(); m_currentRoom->clearArtifacts(); playSound("hit"); m_currentRoom->spawnText(m_player->getPosition(), "ARTEFACT OBTENU !", sf::Color::Yellow); interacted = true; break; } }
                }

                if (!interacted) {
                    for (auto& altar : m_currentRoom->getAltars()) { if (!altar.isUsed && m_player->getBounds().intersects(altar.getBounds())) { if (m_player->getStats().maxHealth > 20) { m_player->sacrificeMaxHealth(20); if (altar.passiveType == 0) { m_player->getStats().damage *= 2.f; m_currentRoom->spawnText(m_player->getPosition(), "DEGATS x2 !", sf::Color::Red); } else { m_player->unlockLeech(); m_currentRoom->spawnText(m_player->getPosition(), "VAMPIRISME !", sf::Color::Red); } altar.isUsed = true; playSound("hit"); } else { m_currentRoom->spawnText(m_player->getPosition(), "PV INSUFFISANTS", sf::Color(100,100,100)); } interacted = true; break; } }
                }

                // (La progression de monde / New Game+ est gérée par le portail de sortie dans update().)
                if (!interacted && m_player->hasPickaxe()) { for (int i=0; i < (int)m_currentRoom->getSecretWalls().size(); ++i) { if (!m_currentRoom->getSecretWalls()[i].broken && m_player->getBounds().intersects(m_currentRoom->getSecretWalls()[i].bounds)) { m_currentRoom->breakSecretWall(i); playSound("hit"); m_shakeTimer = 0.3f; m_shakeIntensity = 15.f; interacted = true; break; } } }
                if (!interacted) { for (auto& chest : m_currentRoom->getChests()) { if (!chest->isOpen() && m_player->getBounds().intersects(chest->getBounds())) { chest->open(); m_player->addGold(chest->getGold()); m_currentRoom->spawnText(chest->getPosition() + sf::Vector2f(0, -30.f), "+" + std::to_string(chest->getGold()) + " Or", sf::Color::Yellow); playSound("hit", 0.5f); interacted = true; break; } } }
                if (!interacted && m_currentRoom->hasMerchant() && m_player->getBounds().intersects(m_currentRoom->getMerchantBounds())) { m_state = GameState::Dialogue; m_currentDialogueType = DialogueType::Merchant; m_dialogueSpeaker = m_language == Language::FR ? "Marchand" : "Merchant"; m_dialogueText = m_language == Language::FR ? "Salutations, aventurier.\nLa route est longue... jette un oeil a mes marchandises." : "Greetings, adventurer.\nThe road is long... take a look at my wares."; m_dialogueOptions = {m_language == Language::FR ? "Voir la boutique" : "Open shop"}; m_dialogueChoice = 0; interacted = true; }
                if (!interacted && m_currentRoom->hasBlacksmith() && m_player->getBounds().intersects(m_currentRoom->getBlacksmithBounds())) { 
                    m_state = GameState::Dialogue; m_currentDialogueType = DialogueType::DungeonBlacksmith; m_dialogueSpeaker = m_language == Language::FR ? "Forgeron du Donjon" : "Dungeon Blacksmith"; 
                    if (m_loopCount > 0) { m_dialogueText = m_language == Language::FR ? "Je sens une aura sombre... prends ceci." : "I sense a dark aura... take this."; m_dialogueOptions = { (m_language == Language::FR) ? "Amulette des Ames (300 Or)" : "Soul Amulet (300 G)", (m_language == Language::FR) ? "Laser (200 Or)" : "Laser (200 G)", (m_language == Language::FR) ? "Boomerang (150 Or)" : "Boomerang (150 G)", (m_language == Language::FR) ? "Rien" : "Nothing" }; }
                    else if (m_worldIdx >= 2) { m_dialogueText = m_language == Language::FR ? "J'ai forge de nouvelles armes puissantes." : "I crafted some powerful new weapons."; m_dialogueOptions = { (m_language == Language::FR) ? "Fusil (150 Or)" : "Shotgun (150 G)", (m_language == Language::FR) ? "Laser (200 Or)" : "Laser (200 G)", (m_language == Language::FR) ? "Boomerang (150 Or)" : "Boomerang (150 G)", (m_language == Language::FR) ? "Rien" : "Nothing" }; } 
                    else { m_dialogueText = m_language == Language::FR ? "Mon equipement t'aidera pour cette descente !" : "My gear will help you for this run!"; m_dialogueOptions = { (m_language == Language::FR) ? "Acheter Pioche (50 Or)" : "Buy Pickaxe (50 Gold)", (m_language == Language::FR) ? "Degats +5 (80 Or)" : "Damage +5 (80 Gold)", (m_language == Language::FR) ? "Rien" : "Nothing" }; } 
                    m_dialogueChoice = 0; interacted = true; 
                }
                if (!interacted && m_currentRoom->isBossReadyToTalk() && m_player->getBounds().intersects(m_currentRoom->getBossBounds())) {
                    bool fr = (m_language == Language::FR);
                    m_state = GameState::Dialogue; m_currentDialogueType = DialogueType::Boss;
                    m_dialogueSpeaker = m_currentRoom->getBossName();
                    m_dialogueText = getBossIntro(m_worldIdx, m_loopCount, fr); // Lore évolutif selon la boucle
                    m_dialogueOptions = { fr ? "Accepter le duel" : "Accept duel", fr ? "Fuir (Refuser)" : "Flee (Decline)" };
                    m_dialogueChoice = 0; interacted = true;
                }
            }
        }
        else if (isActionTriggered(m_bindBomb, event)) { 
            if (m_state == GameState::Playing && m_player->tryUseBomb()) { 
                m_shakeTimer = 0.5f; m_shakeIntensity = 25.f; playSound("hit"); 
                if (m_currentRoom) { 
                    for (auto& e : m_currentRoom->getEnemies()) { 
                        if (e->isAlive()) { 
                            if (e->getType() == EnemyType::Boss && m_currentRoom->isBossReadyToTalk()) continue; 
                            int dmg = (e->getType() == EnemyType::Boss) ? (e->getMaxHealth() / 3) : 50; 
                            sf::Vector2f kb = e->getPosition() - m_player->getPosition(); float len = std::sqrt(kb.x*kb.x + kb.y*kb.y); if (len > 0) kb /= len; 
                            e->takeDamage(dmg, kb * 400.f); m_currentRoom->spawnDamageText(e->getPosition(), dmg, sf::Color(255, 100, 0)); 
                        } 
                    } 
                } 
            } 
        }
    }
}

// ==========================================
// MISE A JOUR (UPDATE)
// ==========================================
void Game::update(float dt) {
    // Fondu de transition de salle : décroît vers 0 (indépendant de l'état).
    if (m_roomFade > 0.f) m_roomFade -= dt * 4.f;
    if (m_pauseSaveFlash > 0.f) m_pauseSaveFlash -= dt;

    // --- CORRECTION : Le timer de l'écran noir de transition ---
    if (m_state == GameState::WorldIntro) {
        m_introTimer -= dt;
        if (m_introTimer <= 0.f) {
            m_state = GameState::Playing;
        }
    }
    else if (m_state == GameState::Playing) {
        // Hit-stop : bref gel de toute l'action à l'impact d'un coup d'épée (sensation de
        // frappe « jeux modernes »). On saute la mise à jour tant que le timer court.
        if (m_optHitStop && m_hitStopTimer > 0.f) { m_hitStopTimer -= dt; return; }

        m_player->update(dt, m_bindUp.isPressed(), m_bindDown.isPressed(), m_bindLeft.isPressed(), m_bindRight.isPressed(), m_bindDash.isPressed());

        // L'attaque et le tir se dirigent vers le curseur de la souris.
        if (m_bindAttack.isPressed()) {
            sf::Vector2f mousePos = m_window.mapPixelToCoords(sf::Mouse::getPosition(m_window), m_camera);
            bool wasAttacking = m_player->isAttacking();
            m_player->attack(mousePos);
            if (!wasAttacking && m_player->isAttacking()) playSound("attack", 0.15f);
        }
        if (m_bindShoot.isPressed()) {
            sf::Vector2f mousePos = m_window.mapPixelToCoords(sf::Mouse::getPosition(m_window), m_camera);
            if (m_player->canShoot()) playSound("shoot", 0.2f); // Pitch variable pour éviter la fatigue auditive
            m_player->shoot(mousePos);
        }

        m_currentRoom->update(dt, m_player.get());
        // Un coup d'épée a porté cette frame -> on arme le hit-stop (gel de ~45 ms).
        if (m_optHitStop && m_currentRoom->consumeMeleeHit()) m_hitStopTimer = 0.045f;

        // Dégâts de contact, explosion du Kamikaze et déclenchement du Game Over.
        checkCollisions();
        // Mort par toute autre source (poison, pics, casino, explosion...).
        if (m_player->getHealth() <= 0) triggerGameOver();
        if (m_state != GameState::Playing) return; // Le joueur est mort : on arrête la mise à jour.

        checkDoorCollisions();

        // Progression : un portail de sortie apparaît une fois le boss vaincu.
        if (m_currentRoom->isBossRoom() && m_currentRoom->isCleared() &&
            m_player->getBounds().intersects(m_currentRoom->getExitPortalBounds())) {
            playSound("victory");
            if (m_worldIdx < 5) { nextLevel(); }
            else { m_loopCount++; m_worldIdx = 0; initWorld(); } // Le Createur vaincu : boucle New Game+ (plus difficile)
            return;
        }
        
        // La caméra suit le joueur avec un lissage (suivi doux façon jeux modernes). Au
        // changement de salle le joueur se téléporte : on détecte le grand saut et on recale
        // instantanément pour éviter un panoramique disgracieux à travers la salle.
        sf::Vector2f pPos = m_player->getPosition();
        sf::Vector2f target(std::clamp(pPos.x, 400.f, 1600.f - 400.f),
                            std::clamp(pPos.y, 300.f, 1216.f - 300.f));
        sf::Vector2f delta = target - m_camCenter;
        if (delta.x * delta.x + delta.y * delta.y > 500.f * 500.f) m_camCenter = target; // snap (téléport)
        else m_camCenter += delta * std::min(1.f, dt * 9.f);                              // suivi doux

        float shX = 0.f, shY = 0.f;
        if (m_shakeTimer > 0.f) {
            m_shakeTimer -= dt;
            if (m_screenShakeEnabled) { // Option d'accessibilité : désactivable dans les réglages
                shX = (std::rand() % 100 - 50) / 50.f * m_shakeIntensity;
                shY = (std::rand() % 100 - 50) / 50.f * m_shakeIntensity;
            }
        }
        m_camera.setCenter(m_camCenter.x + shX, m_camCenter.y + shY);

        // Mise à jour du HUD
        m_hud.update(m_player->getHealth(), m_player->getStats().maxHealth, m_player->getArmor(), m_player->getStats().maxArmor, m_player->getGold(), m_player->getKeys(), m_worldIdx, 0, m_currentRoom->getName(), m_player->getCurrentWeaponIdx(), false, false, false, m_player->getBombCount(), m_selectedDifficulty, 0, 100, m_currentRoom->getBossName(), 1.f / dt, m_uiView.getSize().x, m_uiView.getSize().y);
    } 
    else if (m_state == GameState::Hub) {
        if (m_bindAttack.isPressed() || m_bindShoot.isPressed()) {
            sf::Vector2f mousePos = m_window.mapPixelToCoords(sf::Mouse::getPosition(m_window), m_camera);
            if (m_bindAttack.isPressed()) m_player->attack(mousePos);
            else m_player->shoot(mousePos);
        }
        m_player->update(dt, m_bindUp.isPressed(), m_bindDown.isPressed(), m_bindLeft.isPressed(), m_bindRight.isPressed(), m_bindDash.isPressed());
        m_camera.setCenter(400.f, 300.f); // Le Hub reste de taille standard
    }
}

// ==========================================
// AFFICHAGE (RENDER)
// ==========================================

void Game::render() {
    m_window.clear();

    // 1. DESSINER LE JEU (Avec la caméra dynamique)
    if (m_state == GameState::Playing && m_shadersEnabled && m_bloomAvailable && m_currentRoom) {
        // Rendu hors-écran de la scène puis post-traitement Bloom, composé dans la fenêtre.
        renderWorldBloom();
    }
    else {
    m_window.setView(m_camera);
    if (m_state == GameState::Playing || m_state == GameState::Paused || m_state == GameState::Shop || m_state == GameState::Dialogue || m_state == GameState::Inventory) {
        if (m_currentRoom) m_currentRoom->draw(m_window, m_player ? m_player->getPosition() : sf::Vector2f(800.f, 600.f));
        if (m_player) m_player->draw(m_window);
    }
    else if (m_state == GameState::Hub) {
        m_window.draw(m_hubDoorSprite); // porte d'entrée du donjon (visible)
        m_window.draw(m_hubCampfire);
        if (m_blacksmithUnlocked) m_window.draw(m_hubBlacksmith);
        m_window.draw(m_statueKnight);
        m_window.draw(m_statueAssassin);
        m_window.draw(m_statueMage);
        if (m_player) m_player->draw(m_window);
        
        // --- CORRECTION : Textes d'interaction multiples dans le HUB ---
        if (m_player) {
            if (m_player->getBounds().intersects(m_hubCampfire.getGlobalBounds())) {
                m_txtHubInteract.setString(m_language == Language::FR ? "Ameliorer Armure (100 Or)" : "Upgrade Armor (100 G)");
                m_txtHubInteract.setPosition(m_hubCampfire.getPosition().x - m_txtHubInteract.getGlobalBounds().width/2.f, m_hubCampfire.getPosition().y - 50.f);
                m_window.draw(m_txtHubInteract);
            }
            // Texte pour entrer dans le Donjon remis en place !
            else if (m_player->getBounds().intersects(m_hubDoorBounds)) {
                m_txtHubInteract.setString(m_language == Language::FR ? "Entrer dans le Donjon" : "Enter Dungeon");
                m_txtHubInteract.setPosition(m_hubDoorBounds.left + m_hubDoorBounds.width/2.f - m_txtHubInteract.getGlobalBounds().width/2.f, m_hubDoorBounds.top - 20.f);
                m_window.draw(m_txtHubInteract);
            }
            else if (m_blacksmithUnlocked && m_player->getBounds().intersects(m_hubBlacksmith.getGlobalBounds())) {
                m_txtHubInteract.setString(m_language == Language::FR ? "Forgeron" : "Blacksmith");
                m_txtHubInteract.setPosition(m_hubBlacksmith.getPosition().x - m_txtHubInteract.getGlobalBounds().width/2.f, m_hubBlacksmith.getPosition().y - 50.f);
                m_window.draw(m_txtHubInteract);
            }
        }
    }
    } // fin du bloc "monde sans Bloom"

    // 2. DESSINER L'INTERFACE UI (Vue fixe pour ne pas que ça bouge avec la caméra)
    m_window.setView(m_uiView);
    
    if (m_state == GameState::Playing) {
        m_hud.draw(m_window);
        m_hud.drawMinimap(m_window, m_worldMap, m_currentGridX, m_currentGridY, m_uiView.getSize().x);

        // Indicateur de recharge du dash (cyan plein = prêt) — uniquement pour l'Assassin.
        if (m_player->canEverDash()) {
            float dr = m_player->getDashReadyRatio();
            sf::RectangleShape dashBg({120.f, 8.f}); dashBg.setPosition(20.f, 92.f); dashBg.setFillColor(sf::Color(40, 40, 40, 200)); m_window.draw(dashBg);
            sf::RectangleShape dashFg({120.f * dr, 8.f}); dashFg.setPosition(20.f, 92.f); dashFg.setFillColor(dr >= 1.f ? sf::Color(0, 220, 255) : sf::Color(0, 110, 140)); m_window.draw(dashFg);
        }
    }
    else if (m_state == GameState::Paused) {
        m_hud.update(m_player->getHealth(), m_player->getStats().maxHealth, m_player->getArmor(), m_player->getStats().maxArmor, m_player->getGold(), m_player->getKeys(), m_worldIdx, 0, m_currentRoom->getName(), m_player->getCurrentWeaponIdx(), true, false, false, m_player->getBombCount(), m_selectedDifficulty, 0, 100, m_currentRoom->getBossName(), 60, m_uiView.getSize().x, m_uiView.getSize().y);
        m_hud.draw(m_window);
        // Menu de pause interactif (cliquable).
        sf::RectangleShape dim(m_uiView.getSize()); dim.setFillColor(sf::Color(0, 0, 0, 150)); m_window.draw(dim);
        if (sf::Font* pf = ResourceManager::getInstance().getFont("main")) {
            float cx = m_uiView.getSize().x / 2.f;
            bool fr = (m_language == Language::FR);
            auto opt = [&](const std::string& s, float y, unsigned sz, sf::Color c) {
                sf::Text t(s, *pf, sz); t.setFillColor(c); t.setOutlineColor(sf::Color::Black); t.setOutlineThickness(2.f);
                sf::FloatRect b = t.getLocalBounds(); t.setOrigin(b.left + b.width / 2.f, b.top + b.height / 2.f);
                t.setPosition(cx, y); m_window.draw(t);
            };
            opt("PAUSE", 210.f, 54, sf::Color::Yellow);
            opt(fr ? "Reprendre  (Echap)" : "Resume  (Esc)", 300.f, 32, sf::Color::White);
            opt(fr ? "Sauvegarder" : "Save", 355.f, 32, m_pauseSaveFlash > 0.f ? sf::Color(80, 255, 120) : sf::Color::White);
            opt(fr ? "Retour au menu" : "Back to menu", 410.f, 32, sf::Color::White);
            if (m_pauseSaveFlash > 0.f) opt(fr ? "Partie sauvegardee !" : "Game saved!", 460.f, 22, sf::Color(80, 255, 120));
        }
    }
    else if (m_state == GameState::Shop) {
        m_hud.draw(m_window);
        m_shop.draw(m_window);
    } 
    else if (m_state == GameState::Inventory) {
        m_hud.draw(m_window);
        m_inventory.update(m_player->getStats(), m_player->getKeys(), m_player->getBombCount(), m_player->hasBouncingBullets(), m_player->hasFireBlade(), m_player->hasLeech(), m_player->hasMultiShot());
        m_inventory.draw(m_window);
    } 
    else if (m_state == GameState::Dialogue) {
        m_hud.draw(m_window);
        drawDialogue();
    } 
    // --- CORRECTION : Dessiner le texte de l'écran noir de transition ---
    else if (m_state == GameState::WorldIntro) {
        if (m_txtWorldIntro) {
            // Centrage robuste : origine au centre réel du texte (en tenant compte du décalage
            // localBounds), puis position au centre exact de l'écran.
            sf::FloatRect lb = m_txtWorldIntro->getLocalBounds();
            m_txtWorldIntro->setOrigin(lb.left + lb.width / 2.f, lb.top + lb.height / 2.f);
            m_txtWorldIntro->setPosition(m_uiView.getSize().x / 2.f, m_uiView.getSize().y / 2.f);
            m_window.draw(*m_txtWorldIntro);
        }
    }
    else if (m_state == GameState::Menu) drawMenu();
    else if (m_state == GameState::Difficulty) drawDifficultySelect();
    else if (m_state == GameState::Settings) drawSettings();
    else if (m_state == GameState::Credits) drawCredits();
    else if (m_state == GameState::GameOver || m_state == GameState::Victory) drawGameOver();

    // Fondu noir de transition de salle (par-dessus le jeu, sous le curseur).
    if (m_roomFade > 0.f) {
        m_window.setView(m_uiView);
        sf::RectangleShape fade(m_uiView.getSize());
        fade.setFillColor(sf::Color(0, 0, 0, static_cast<sf::Uint8>(std::min(1.f, m_roomFade) * 255.f)));
        m_window.draw(fade);
    }

    drawCrosshair();
    m_window.display();
}  

// ==========================================
// OUTILS ET GESTION VUE DYNAMIQUE
// ==========================================

// ==========================================
// POST-TRAITEMENT BLOOM
// ==========================================

void Game::initBloom() {
    // Le Bloom nécessite le support des shaders ET des RenderTexture.
    if (sf::Shader::isAvailable()
        && m_brightShader.loadFromFile("assets/shaders/bright.frag", sf::Shader::Fragment)
        && m_blurShader.loadFromFile("assets/shaders/blur.frag", sf::Shader::Fragment)) {
        m_bloomAvailable = true;
    } else {
        m_bloomAvailable = false;
    }
}

void Game::ensureBloomTargets(unsigned int w, unsigned int h) {
    if (w == 0 || h == 0) return;
    if (w == m_rtW && h == m_rtH && m_sceneRT.getSize().x == w) return; // déjà à la bonne taille
    m_rtW = w; m_rtH = h;
    // Scène en pleine résolution, flou en demi-résolution (perf + halo plus doux).
    m_sceneRT.create(w, h);
    unsigned int hw = std::max(1u, w / 2), hh = std::max(1u, h / 2);
    m_bloomRT[0].create(hw, hh);
    m_bloomRT[1].create(hw, hh);
    m_sceneRT.setSmooth(true);
    m_bloomRT[0].setSmooth(true);
    m_bloomRT[1].setSmooth(true);
}

void Game::renderWorldBloom() {
    sf::Vector2u ws = m_window.getSize();
    ensureBloomTargets(ws.x, ws.y);

    // 1. Rendu de la scène (vue caméra) dans la texture hors-écran.
    m_sceneRT.setView(m_camera);
    m_sceneRT.clear(sf::Color(8, 8, 12));
    if (m_currentRoom) m_currentRoom->draw(m_sceneRT, m_player ? m_player->getPosition() : sf::Vector2f(800.f, 600.f));
    if (m_player) m_player->draw(m_sceneRT);
    m_sceneRT.display();

    // 2. Extraction des zones lumineuses vers la demi-résolution.
    m_brightShader.setUniform("texture", sf::Shader::CurrentTexture);
    m_brightShader.setUniform("threshold", 0.6f);
    {
        sf::Sprite s(m_sceneRT.getTexture());
        s.setScale(static_cast<float>(m_bloomRT[0].getSize().x) / ws.x,
                   static_cast<float>(m_bloomRT[0].getSize().y) / ws.y);
        m_bloomRT[0].setView(m_bloomRT[0].getDefaultView());
        m_bloomRT[0].clear(sf::Color::Black);
        m_bloomRT[0].draw(s, &m_brightShader);
        m_bloomRT[0].display();
    }

    // 3. Flou gaussien séparable : passe horizontale puis verticale (ping-pong).
    sf::Vector2u bs = m_bloomRT[0].getSize();
    m_blurShader.setUniform("texture", sf::Shader::CurrentTexture);
    {
        m_blurShader.setUniform("dir", sf::Glsl::Vec2(1.f / bs.x, 0.f));
        sf::Sprite s(m_bloomRT[0].getTexture());
        m_bloomRT[1].clear(sf::Color::Black);
        m_bloomRT[1].draw(s, &m_blurShader);
        m_bloomRT[1].display();
    }
    {
        m_blurShader.setUniform("dir", sf::Glsl::Vec2(0.f, 1.f / bs.y));
        sf::Sprite s(m_bloomRT[1].getTexture());
        m_bloomRT[0].clear(sf::Color::Black);
        m_bloomRT[0].draw(s, &m_blurShader);
        m_bloomRT[0].display();
    }

    // 4. Composition dans la fenêtre : scène nette + halo lumineux additif.
    // Vue explicite à la taille RÉELLE de la fenêtre (getDefaultView() peut être périmé
    // après un agrandissement / maximize -> sinon l'image composée est étirée).
    m_window.setView(sf::View(sf::FloatRect(0.f, 0.f, static_cast<float>(ws.x), static_cast<float>(ws.y))));
    m_window.draw(sf::Sprite(m_sceneRT.getTexture()));
    sf::Sprite bloomSpr(m_bloomRT[0].getTexture());
    bloomSpr.setScale(static_cast<float>(ws.x) / bs.x, static_cast<float>(ws.y) / bs.y);
    m_window.draw(bloomSpr, sf::BlendAdd);
}

void Game::applyWindowMode() {
    // Modes d'affichage sélectionnables dans les réglages vidéo.
    static const struct { unsigned int w, h; bool full; } modes[] = {
        {1280, 720, false}, {1600, 900, false}, {1920, 1080, false}, {0, 0, true}
    };
    int idx = std::clamp(m_displayModeIdx, 0, 3);

    if (modes[idx].full) {
        sf::VideoMode desktop = sf::VideoMode::getDesktopMode();
        m_window.create(desktop, "The Curse of the Depths", sf::Style::Fullscreen);
        applyDynamicView(desktop.width, desktop.height);
        m_windowMode = WindowMode::Fullscreen;
    } else {
        m_window.create(sf::VideoMode(modes[idx].w, modes[idx].h), "The Curse of the Depths", sf::Style::Default);
        applyDynamicView(modes[idx].w, modes[idx].h);
        m_windowMode = WindowMode::Windowed;
    }
    m_window.setFramerateLimit((m_fpsLimitIdx == 0) ? 30 : (m_fpsLimitIdx == 1 ? 60 : (m_fpsLimitIdx == 2 ? 144 : 0)));
    m_window.setVerticalSyncEnabled(m_vsync);
}

void Game::applyDynamicView(unsigned int windowWidth, unsigned int windowHeight) {
    // Surface de jeu "virtuelle" de référence, en 16:9. Tout le jeu (monde, Hub,
    // HUD, menus) est conçu pour cette surface. On l'affiche TOUJOURS en entier,
    // quelle que soit la résolution réelle de la fenêtre : si le ratio de l'écran
    // diffère du 16:9, on ajoute des bandes noires (letterbox/pillarbox) au lieu
    // d'étirer ou de couper l'image. C'est le comportement des jeux modernes.
    const float baseHeight = 600.f;
    const float baseWidth  = baseHeight * 16.f / 9.f; // ~1066.67 -> 16:9

    // La TAILLE des vues reste fixe (= surface de jeu de référence). Ainsi le HUD,
    // le Hub et les menus gardent exactement la même mise en page à toute résolution.
    // Seul le VIEWPORT (zone d'affichage dans la fenêtre) s'adapte au ratio écran.
    m_camera.setSize(baseWidth, baseHeight);
    m_uiView.setSize(baseWidth, baseHeight);

    // IMPORTANT : on NE réinitialise PAS le centre de la caméra ici. Il est piloté chaque
    // frame par le gameplay (suivi du joueur) / le Hub. Le remettre à (400,300) lors d'un
    // changement de résolution (ex. depuis la pause) décentrait toute la scène sur le joueur.
    m_uiView.setCenter(baseWidth / 2.f, baseHeight / 2.f);

    // Viewport "letterbox" : on conserve le 16:9 centré dans la fenêtre réelle.
    const float targetRatio = baseWidth / baseHeight; // 16:9
    const float windowRatio = static_cast<float>(windowWidth) / static_cast<float>(windowHeight);
    float vpW = 1.f, vpH = 1.f, vpX = 0.f, vpY = 0.f;
    if (windowRatio > targetRatio) {
        // Écran plus large que le 16:9 -> bandes verticales (gauche / droite).
        vpW = targetRatio / windowRatio;
        vpX = (1.f - vpW) / 2.f;
    } else if (windowRatio < targetRatio) {
        // Écran plus haut que le 16:9 -> bandes horizontales (haut / bas).
        vpH = windowRatio / targetRatio;
        vpY = (1.f - vpH) / 2.f;
    }
    const sf::FloatRect viewport(vpX, vpY, vpW, vpH);
    m_camera.setViewport(viewport);
    m_uiView.setViewport(viewport);
}

void Game::updateCamera() {
    m_camera.setCenter(400.f, 300.f); 
    if (m_shakeTimer > 0.f && m_screenShakeEnabled) { 
        float offsetX = ((std::rand() % 100) - 50) / 50.f * m_shakeIntensity;
        float offsetY = ((std::rand() % 100) - 50) / 50.f * m_shakeIntensity;
        m_camera.move(offsetX, offsetY); 
    }
}

// ==========================================
// UI ET TRADUCTIONS (3 COLONNES)
// ==========================================

void Game::drawMenu() {
    float cx = m_uiView.getSize().x / 2.f;
    if (m_hasLogo) {
        // Le logo remplace le titre texte. On le redimensionne pour rester lisible.
        float maxW = 520.f;
        float sc = std::min(1.f, maxW / static_cast<float>(m_logoTex.getSize().x));
        m_logoSprite.setScale(sc, sc);
        m_logoSprite.setPosition(cx, 120.f);
        m_window.draw(m_logoSprite);
    } else if (m_txtTitle) { m_txtTitle->setPosition(cx - m_txtTitle->getGlobalBounds().width / 2.f, 80); m_window.draw(*m_txtTitle); }
    if (m_hasSave && m_txtContinue) m_window.draw(*m_txtContinue); 
    if (m_txtPlay) m_window.draw(*m_txtPlay); 
    if (m_txtSettings) m_window.draw(*m_txtSettings); 
    if (m_txtCreditsBtn) m_window.draw(*m_txtCreditsBtn); 
    if (m_txtQuit) m_window.draw(*m_txtQuit); 
}

void Game::drawCredits() {
    if (m_txtCreditsTitle) m_window.draw(*m_txtCreditsTitle); 
    if (m_txtCreditsContent) m_window.draw(*m_txtCreditsContent); 
    if (m_txtCreditsBackBtn) m_window.draw(*m_txtCreditsBackBtn);
}

void Game::drawDifficultySelect() { 
    if (m_txtDiffEasy) m_window.draw(*m_txtDiffEasy); 
    if (m_txtDiffMedium) m_window.draw(*m_txtDiffMedium); 
    if (m_txtDiffHard) m_window.draw(*m_txtDiffHard); 
}

void Game::drawSettings() { 
    m_txtTabVideo->setFillColor(m_settingsTab == SettingsTab::Video ? sf::Color::Cyan : sf::Color(100, 100, 100));
    m_txtTabAudio->setFillColor(m_settingsTab == SettingsTab::Audio ? sf::Color::Green : sf::Color(100, 100, 100));
    m_txtTabGameplay->setFillColor(m_settingsTab == SettingsTab::Gameplay ? sf::Color::Magenta : sf::Color(100, 100, 100));

    m_window.draw(*m_txtTabVideo); m_window.draw(*m_txtTabAudio); m_window.draw(*m_txtTabGameplay);

    if (m_settingsTab == SettingsTab::Video) {
        if(m_txtOptResolution) m_window.draw(*m_txtOptResolution); if(m_txtOptVsync) m_window.draw(*m_txtOptVsync); if(m_txtOptFps) m_window.draw(*m_txtOptFps); if(m_txtOptShaders) m_window.draw(*m_txtOptShaders); if(m_txtOptParticles) m_window.draw(*m_txtOptParticles); if(m_txtOptLighting) m_window.draw(*m_txtOptLighting); if(m_txtOptDynLights) m_window.draw(*m_txtOptDynLights);
    } 
    else if (m_settingsTab == SettingsTab::Audio) {
        if(m_txtOptMusic) m_window.draw(*m_txtOptMusic); if(m_txtOptSfx) m_window.draw(*m_txtOptSfx);
        // Sliders draggables (Musique / Bruitages).
        float cx = m_uiView.getSize().x / 2.f;
        auto slider = [&](float y, float vol, sf::Color fill) {
            const float x0 = cx - 160.f, w = 320.f, h = 16.f;
            sf::RectangleShape bg({w, h}); bg.setPosition(x0, y); bg.setFillColor(sf::Color(40, 40, 50, 220)); bg.setOutlineThickness(2.f); bg.setOutlineColor(sf::Color(90, 100, 130)); m_window.draw(bg);
            sf::RectangleShape fl({w * (vol / 100.f), h}); fl.setPosition(x0, y); fl.setFillColor(fill); m_window.draw(fl);
            sf::CircleShape knob(10.f); knob.setOrigin(10.f, 10.f); knob.setPosition(x0 + w * (vol / 100.f), y + h / 2.f); knob.setFillColor(sf::Color::White); knob.setOutlineThickness(2.f); knob.setOutlineColor(sf::Color::Black); m_window.draw(knob);
        };
        slider(222.f, m_musicVol, sf::Color(80, 200, 120));
        slider(297.f, m_sfxVol, sf::Color(80, 160, 220));
    }
    else if (m_settingsTab == SettingsTab::Gameplay) {
        if(m_txtLanguageBtn) m_window.draw(*m_txtLanguageBtn); if(m_txtOptShake) m_window.draw(*m_txtOptShake); if(m_txtOptHitStop) m_window.draw(*m_txtOptHitStop); if(m_txtOptFootprints) m_window.draw(*m_txtOptFootprints);
        m_window.draw(*m_txtBindUp); m_window.draw(*m_txtBindDown); m_window.draw(*m_txtBindLeft); m_window.draw(*m_txtBindRight); m_window.draw(*m_txtBindDash); m_window.draw(*m_txtBindAttack); m_window.draw(*m_txtBindShoot); m_window.draw(*m_txtBindInteract); m_window.draw(*m_txtBindBomb); m_window.draw(*m_txtBindActive); m_window.draw(*m_txtBindInv); 
    }
    if(m_txtSettingsBackBtn) m_window.draw(*m_txtSettingsBackBtn); 
}

void Game::drawGameOver() { 
    float vw = m_uiView.getSize().x;
    float vh = m_uiView.getSize().y;
    sf::RectangleShape overlay({vw, vh}); overlay.setFillColor(sf::Color(0, 0, 0, 200)); m_window.draw(overlay); 

    if (m_txtGameOverTitle) { 
        bool isVictory = (m_state == GameState::Victory);
        m_txtGameOverTitle->setString(isVictory ? (m_language == Language::FR ? "VICTOIRE !" : "VICTORY !") : "GAME OVER"); 
        m_txtGameOverTitle->setFillColor(isVictory ? sf::Color::Yellow : sf::Color::Red); 
        sf::FloatRect b = m_txtGameOverTitle->getLocalBounds(); m_txtGameOverTitle->setOrigin(b.width/2.f, b.height/2.f); m_txtGameOverTitle->setPosition(vw/2.f, 200.f); m_window.draw(*m_txtGameOverTitle); 
    } 
    if (m_txtGameOverRestart) m_window.draw(*m_txtGameOverRestart); 
    if (m_txtGameOverMenu) m_window.draw(*m_txtGameOverMenu); 
}

std::string Game::getBossIntro(int worldIdx, int loop, bool fr) const {
    // 3 paliers : première descente (0), 1re boucle (1), boucles suivantes (2+).
    int tier = (loop <= 0) ? 0 : (loop == 1 ? 1 : 2);
    switch (worldIdx) {
        case 0: // Le Roi Gobelin
            if (tier == 0) return fr ? "Encore un fou venu chercher fortune...\nLes Profondeurs adorent les fous. Descends, petit.\nTu les nourriras comme les autres."
                                     : "Another fool come for fortune...\nThe Depths love fools. Go down, little one.\nYou will feed them like the rest.";
            if (tier == 1) return fr ? "Toi ? Deja revenu ?\nJe t'ai pourtant vu tomber, la derniere fois...\nLes Profondeurs ne te lachent pas, on dirait."
                                     : "You? Back already?\nI saw you fall, last time...\nThe Depths won't release you, it seems.";
            return fr ? "Encore et encore. Combien de fois, errant ?\nLe Createur sourit a chacun de tes retours."
                      : "Again and again. How many times, wanderer?\nThe Creator smiles at each of your returns.";
        case 1: // Le Roi Liche
            if (tier == 0) return fr ? "La mort ? Un concept que j'ai depasse voila des siecles.\nToi aussi tu la depasseras... pas par choix.\nIci, rien ne finit jamais."
                                     : "Death? A notion I outgrew centuries ago.\nYou will outgrow it too... not by choice.\nHere, nothing ever ends.";
            if (tier == 1) return fr ? "Ton ame a deja l'odeur de la mienne.\nTu commences a comprendre, n'est-ce pas ?"
                                     : "Your soul already smells like mine.\nYou are starting to understand, aren't you?";
            return fr ? "Cesse de lutter.\nLa boucle est ta seule eternite, desormais."
                      : "Stop struggling.\nThe loop is your only eternity now.";
        case 2: // La Reine Demoniaque
            if (tier == 0) return fr ? "Tu te crois different des ames qui pourrissent ici ?\nTu portes deja notre marque.\nJe la sens battre dans ta poitrine."
                                     : "You think yourself different from the rotting souls here?\nYou already bear our mark.\nI feel it beating in your chest.";
            if (tier == 1) return fr ? "La marque grandit a chaque descente.\nBientot tu seras des notres, pour de bon."
                                     : "The mark grows with every descent.\nSoon you will be one of us, for good.";
            return fr ? "Mon enfant maudit...\nte revoila enfin a la maison."
                      : "My cursed child...\nwelcome home at last.";
        case 3: // Le Roi Golem
            if (tier == 0) return fr ? "Je fus faconne pour garder ce seuil.\nComme toi, je n'ai pas demande a exister ici. Mais Lui decide.\nFais demi-tour... non. Tu ne le peux deja plus."
                                     : "I was shaped to guard this threshold.\nLike you, I never asked to exist here. But He decides.\nTurn back... no. You no longer can.";
            if (tier == 1) return fr ? "Tu reviens, je reviens. Nous sommes pareils :\ndes outils que le Createur remonte sans cesse."
                                     : "You return, I return. We are the same:\ntools the Creator winds up again and again.";
            return fr ? "A quoi bon te briser ? Tu te reformeras.\nComme moi. Toujours."
                      : "Why break you? You will reform.\nLike me. Always.";
        case 4: // Aetherax l'Infini
            if (tier == 0) return fr ? "Cinq seuils franchis. Tu te crois proche de la fin.\nIl n'y a pas de fin, mortel.\nIl n'y a que Lui, et la boucle."
                                     : "Five thresholds crossed. You think the end is near.\nThere is no end, mortal.\nThere is only Him, and the loop.";
            if (tier == 1) return fr ? "Je suis l'infini, et tu en es la preuve vivante.\nChaque retour epaissit ma substance."
                                     : "I am the infinite, and you are living proof.\nEach return thickens my substance.";
            return fr ? "Tu nourris l'infini a force de revenir.\nMerci, petite chose."
                      : "You feed the infinite by returning.\nThank you, little thing.";
        case 5: // Le Createur (boss final)
            if (tier == 0) return fr ? "Te voila. Au bout. Tu attends une raison, une fin heroique.\nLa malediction s'est deja abattue sur toi, tu ne t'en rends pas encore compte c'est tout.\nTu vas me vaincre. Et tu recommenceras. Et tu me vaincras encore.\nVoila ma creation : un puits sans fond ou l'on croit monter en descendant."
                                     : "Here you are. At the end. Awaiting a reason, a hero's end.\nThe curse has already fallen upon you, you simply don't realize it yet.\nYou will defeat me. And start over. And defeat me again.\nBehold my creation: a bottomless pit where one climbs while descending.";
            if (tier == 1) return fr ? "Tu vois ? Je te l'avais dit. Tu n'as rien compris, et te revoila.\nLa malediction s'est deja abattue sur toi, tu ne t'en rends pas encore compte c'est tout."
                                     : "See? I told you. You understood nothing, and here you are again.\nThe curse has already fallen upon you, you simply don't realize it yet.";
            return fr ? "Il n'y a jamais eu de malediction *sur* toi. Tu ES la malediction. Et moi, ton reflet.\nLa malediction s'est deja abattue sur toi, tu ne t'en rends pas encore compte c'est tout."
                      : "There was never a curse *upon* you. You ARE the curse. And I, your reflection.\nThe curse has already fallen upon you, you simply don't realize it yet.";
    }
    return fr ? "Crois-tu vraiment pouvoir me vaincre ?" : "Do you really think you can defeat me?";
}

void Game::drawCrosshair() {
    // Le viseur remplace le curseur système pendant les phases de jeu.
    bool gameplay = (m_state == GameState::Playing || m_state == GameState::Hub ||
                     m_state == GameState::Dialogue || m_state == GameState::Shop ||
                     m_state == GameState::Inventory || m_state == GameState::Paused);
    if (!gameplay) { m_window.setMouseCursorVisible(true); return; }

    m_window.setView(m_uiView);
    sf::Vector2f m = m_window.mapPixelToCoords(sf::Mouse::getPosition(m_window), m_uiView);
    m_window.setMouseCursorVisible(false); // on remplace toujours le curseur système par un viseur

    if (m_hasCrosshair) { m_crosshairSprite.setPosition(m); m_window.draw(m_crosshairSprite); }

    // Point de visée haute-visibilité (TOUJOURS) : lisible sur fond clair comme sombre.
    sf::CircleShape ring(9.f);  ring.setOrigin(9.f, 9.f);  ring.setPosition(m);
    ring.setFillColor(sf::Color::Transparent); ring.setOutlineThickness(2.f); ring.setOutlineColor(sf::Color(0, 0, 0, 190));
    m_window.draw(ring);
    sf::CircleShape dot(4.f);   dot.setOrigin(4.f, 4.f);   dot.setPosition(m);
    dot.setFillColor(sf::Color(255, 60, 60)); dot.setOutlineThickness(1.5f); dot.setOutlineColor(sf::Color::White);
    m_window.draw(dot);
}

void Game::drawDialogue() {
    float vw = m_uiView.getSize().x;
    sf::RectangleShape fade({vw, m_uiView.getSize().y}); fade.setFillColor(sf::Color(0, 0, 0, 100)); m_window.draw(fade);
    sf::RectangleShape bg({vw - 100.f, 150.f}); bg.setPosition(50.f, 420.f); bg.setFillColor(sf::Color(20, 30, 40, 230)); bg.setOutlineColor(sf::Color::White); bg.setOutlineThickness(3.f); m_window.draw(bg);
    sf::RectangleShape nameBg({250.f, 40.f}); nameBg.setPosition(50.f, 380.f);
    sf::Color nColor = sf::Color(10, 80, 150);
    if (m_currentDialogueType == DialogueType::Boss) nColor = sf::Color(150, 20, 20); else if (m_currentDialogueType == DialogueType::Broker) nColor = sf::Color(100, 0, 150); else if (m_currentDialogueType == DialogueType::Anvil) nColor = sf::Color(200, 50, 0);
    nameBg.setFillColor(nColor); nameBg.setOutlineColor(sf::Color::White); nameBg.setOutlineThickness(3.f); m_window.draw(nameBg);
    sf::Font* f = ResourceManager::getInstance().getFont("main");
    sf::Text nameTxt(m_dialogueSpeaker, *f, 22); nameTxt.setFillColor(sf::Color::Yellow); nameTxt.setPosition(65.f, 385.f); m_window.draw(nameTxt);
    sf::Text contentTxt(m_dialogueText, *f, 20); contentTxt.setFillColor(sf::Color::White); contentTxt.setPosition(70.f, 440.f); m_window.draw(contentTxt);
    float startX = 70.f; float stepX = (vw - 100.f) / m_dialogueOptions.size();
    for (size_t i = 0; i < m_dialogueOptions.size(); ++i) { sf::Text optTxt((m_dialogueChoice == (int)i ? "> " : "  ") + m_dialogueOptions[i], *f, 18); optTxt.setFillColor(m_dialogueChoice == (int)i ? sf::Color::Yellow : sf::Color(150, 150, 150)); optTxt.setPosition(startX + i * stepX, 530.f); m_window.draw(optTxt); }
}

void Game::updateTranslations() {
    bool fr = (m_language == Language::FR); 
    auto setupBtn = [](std::unique_ptr<sf::Text>& t, const std::string& s, float x, float y) { 
        if (!t) return; 
        t->setString(s); 
        sf::FloatRect b = t->getLocalBounds(); 
        t->setOrigin(b.width / 2.f, b.height / 2.f); 
        t->setPosition(x, y); 
    };

    float cx = m_uiView.getSize().x / 2.f;
    float col1 = cx - 250.f; 
    float col2 = cx;         
    float col3 = cx + 250.f; 

    float menuY = m_hasSave ? 180.f : 220.f; float spacing = 70.f;
    if (m_hasSave) { setupBtn(m_txtContinue, fr?"CONTINUER":"CONTINUE", cx, menuY); setupBtn(m_txtPlay, fr?"NOUVELLE PARTIE":"NEW GAME", cx, menuY + spacing); setupBtn(m_txtSettings, fr?"OPTIONS":"SETTINGS", cx, menuY + spacing * 2); setupBtn(m_txtCreditsBtn, fr?"CREDITS":"CREDITS", cx, menuY + spacing * 3); setupBtn(m_txtQuit, fr?"QUITTER":"QUIT", cx, menuY + spacing * 4); } else { setupBtn(m_txtPlay, fr?"NOUVELLE PARTIE":"NEW GAME", cx, menuY); setupBtn(m_txtSettings, fr?"OPTIONS":"SETTINGS", cx, menuY + spacing); setupBtn(m_txtCreditsBtn, fr?"CREDITS":"CREDITS", cx, menuY + spacing * 2); setupBtn(m_txtQuit, fr?"QUITTER":"QUIT", cx, menuY + spacing * 3); }

    setupBtn(m_txtCreditsTitle, "CREDITS", cx, 100.f); setupBtn(m_txtCreditsContent, fr?"Conception & Programmation\nErvan34\n\nMoteur : C++ / SFML\n\nMusiques & graphismes : ressources libres\nCC0 / CC-BY (details dans assets/CREDITS.txt)\nCalciumtrice - Blarumyrran - Redshrike\nMemoraphile & la communaute OpenGameArt\n\nMerci d'avoir joue a The Curse of the Depths !":"Design & Programming\nErvan34\n\nEngine: C++ / SFML\n\nMusic & art: open-source assets\nCC0 / CC-BY (see assets/CREDITS.txt)\nCalciumtrice - Blarumyrran - Redshrike\nMemoraphile & the OpenGameArt community\n\nThanks for playing The Curse of the Depths !", cx, 280.f); setupBtn(m_txtCreditsBackBtn, fr?"RETOUR":"BACK", cx, 550.f);
    setupBtn(m_txtDiffEasy, fr?"FACILE":"EASY", cx, 250.f); setupBtn(m_txtDiffMedium, fr?"NORMAL":"NORMAL", cx, 320.f); setupBtn(m_txtDiffHard, fr?"DIFFICILE":"HARD", cx, 390.f);
    
    setupBtn(m_txtTabVideo, fr?"VIDEO":"VIDEO", col1, 100.f); setupBtn(m_txtTabAudio, fr?"AUDIO":"AUDIO", col2, 100.f); setupBtn(m_txtTabGameplay, fr?"JEU":"GAMEPLAY", col3, 100.f);
    
    // --- CORRECTION : MENU VIDEO EN 2 COLONNES ---
    // Colonne de gauche (col1)
    std::string dispStr;
    if (m_displayModeIdx == 0) dispStr = fr ? "AFFICHAGE : 1280x720" : "DISPLAY : 1280x720";
    else if (m_displayModeIdx == 1) dispStr = fr ? "AFFICHAGE : 1600x900" : "DISPLAY : 1600x900";
    else if (m_displayModeIdx == 2) dispStr = fr ? "AFFICHAGE : 1920x1080" : "DISPLAY : 1920x1080";
    else dispStr = fr ? "AFFICHAGE : PLEIN ECRAN" : "DISPLAY : FULLSCREEN";
    setupBtn(m_txtOptResolution, dispStr, col1, 200.f);
    setupBtn(m_txtOptVsync, m_vsync?(fr?"VSYNC : OUI":"VSYNC : ON"):(fr?"VSYNC : NON":"VSYNC : OFF"), col1, 280.f); 
    std::string fStr = "FPS MAX : "; if(m_fpsLimitIdx==0) fStr+="30"; else if(m_fpsLimitIdx==1) fStr+="60"; else if(m_fpsLimitIdx==2) fStr+="144"; else fStr+=(fr?"ILLIMITE":"UNLIMITED"); 
    setupBtn(m_txtOptFps, fStr, col1, 360.f); 
    setupBtn(m_txtOptShaders, m_shadersEnabled?(fr?"SHADERS : OUI":"SHADERS : ON"):(fr?"SHADERS : NON":"SHADERS : OFF"), col1, 440.f); 
    
    // Colonne de droite (col3)
    setupBtn(m_txtOptParticles, m_highParticles?(fr?"PARTICULES : HAUTES":"PARTICLES : HIGH"):(fr?"PARTICULES : BASSES":"PARTICLES : LOW"), col3, 200.f); 
    setupBtn(m_txtOptLighting, m_darkRoom ? (fr?"ECLAIRAGE : SOMBRE":"LIGHTING : DARK") : (fr?"ECLAIRAGE : COMPLET":"LIGHTING : FULL"), col3, 280.f); 
    setupBtn(m_txtOptDynLights, m_optDynamicLights ? (fr?"LUMIERE DYN : OUI":"DYN LIGHTS : ON") : (fr?"LUMIERE DYN : NON":"DYN LIGHTS : OFF"), col3, 360.f);

    setupBtn(m_txtOptMusic, (fr?"MUSIQUE : ":"MUSIC : ")+std::to_string((int)m_musicVol)+"%", cx, 195.f); setupBtn(m_txtOptSfx, (fr?"BRUITAGES : ":"SFX : ")+std::to_string((int)m_sfxVol)+"%", cx, 270.f);

    setupBtn(m_txtLanguageBtn, fr?"LANGUE : FR":"LANGUAGE : EN", col1, 160.f); setupBtn(m_txtOptShake, m_screenShakeEnabled?(fr?"SECOUSSES : OUI":"SHAKE : ON"):(fr?"SECOUSSES : NON":"SHAKE : OFF"), col2, 160.f); setupBtn(m_txtOptHitStop, m_optHitStop?(fr?"HIT-STOP : OUI":"HIT-STOP : ON"):(fr?"HIT-STOP : NON":"HIT-STOP : OFF"), col3, 160.f); setupBtn(m_txtOptFootprints, m_optFootprints?(fr?"TRACES : OUI":"FOOTPRINTS : ON"):(fr?"TRACES : NON":"FOOTPRINTS : OFF"), cx, 220.f);
    
    if(!m_waitingForKey || m_actionToBind != &m_bindUp) setupBtn(m_txtBindUp, (fr?"HAUT : ":"UP : ") + inputToString(m_bindUp, fr), col1, 280.f); if(!m_waitingForKey || m_actionToBind != &m_bindDown) setupBtn(m_txtBindDown, (fr?"BAS : ":"DOWN : ") + inputToString(m_bindDown, fr), col1, 340.f); if(!m_waitingForKey || m_actionToBind != &m_bindLeft) setupBtn(m_txtBindLeft, (fr?"GAUCHE : ":"LEFT : ") + inputToString(m_bindLeft, fr), col1, 400.f); if(!m_waitingForKey || m_actionToBind != &m_bindRight) setupBtn(m_txtBindRight, (fr?"DROITE : ":"RIGHT : ") + inputToString(m_bindRight, fr), col1, 460.f); if(!m_waitingForKey || m_actionToBind != &m_bindDash) setupBtn(m_txtBindDash, (fr?"ESQUIVE : ":"DASH : ") + inputToString(m_bindDash, fr), col1, 520.f);
    if(!m_waitingForKey || m_actionToBind != &m_bindAttack) setupBtn(m_txtBindAttack, (fr?"ATTAQUE : ":"ATTACK : ") + inputToString(m_bindAttack, fr), col2, 280.f); if(!m_waitingForKey || m_actionToBind != &m_bindShoot) setupBtn(m_txtBindShoot, (fr?"TIRER : ":"SHOOT : ") + inputToString(m_bindShoot, fr), col2, 340.f); if(!m_waitingForKey || m_actionToBind != &m_bindInteract) setupBtn(m_txtBindInteract, (fr?"ACTION : ":"INTERACT : ") + inputToString(m_bindInteract, fr), col2, 400.f); 
    if(!m_waitingForKey || m_actionToBind != &m_bindBomb) setupBtn(m_txtBindBomb, (fr?"BOMBE : ":"BOMB : ") + inputToString(m_bindBomb, fr), col3, 280.f); if(!m_waitingForKey || m_actionToBind != &m_bindActiveItem) setupBtn(m_txtBindActive, (fr?"OBJET ACTIF : ":"ACTIVE ITEM : ") + inputToString(m_bindActiveItem, fr), col3, 340.f); if(!m_waitingForKey || m_actionToBind != &m_bindInv) setupBtn(m_txtBindInv, (fr?"INVENTAIRE : ":"INVENTORY : ") + inputToString(m_bindInv, fr), col3, 400.f);
    
    setupBtn(m_txtSettingsBackBtn, fr?"RETOUR":"BACK", cx, 570.f); 
    setupBtn(m_txtGameOverTitle, "GAME OVER", cx, 200.f); setupBtn(m_txtGameOverRestart, fr?"RECOMMENCER":"RETRY", cx, 350.f); setupBtn(m_txtGameOverMenu, fr?"RETOUR AU MENU":"MAIN MENU", cx, 420.f);
    m_hud.setLanguage(fr); m_inventory.setLanguage(fr);
}

// ==========================================
// TRANSITIONS ET COLLISIONS
// ==========================================

void Game::checkCollisions() {
    if (!m_currentRoom || !m_player) return;
    sf::FloatRect pb = m_player->getBounds();

    for (auto& e : m_currentRoom->getEnemies()) {
        if (e->isAlive() && e->getBounds().intersects(pb) && !m_player->isInvincible()) {
            if (e->getType() == EnemyType::Boss && m_currentRoom->isBossReadyToTalk()) continue;
            sf::Vector2f kb = m_player->getPosition() - e->getPosition(); float len = std::sqrt(kb.x*kb.x + kb.y*kb.y);
            bool parried = false;
            m_player->takeDamage(e->getDamage(), (len > 0) ? (kb / len) * 500.f : sf::Vector2f(0.f, 0.f), parried);
            
            if (parried) { playSound("hit", 0.5f); m_currentRoom->spawnText(m_player->getPosition(), "PARADE !", sf::Color::Cyan); } 
            else {
                playSound("hit", 0.1f); m_shakeTimer = 0.3f; m_shakeIntensity = (e->getType() == EnemyType::Kamikaze) ? 25.f : 10.f;
                if (e->getType() == EnemyType::Kamikaze) e->takeDamage(999, {0.f, 0.f}); // Le Kamikaze explose au contact
                if (m_player->getHealth() <= 0) triggerGameOver();
            }
        }
    }
}

void Game::checkDoorCollisions() {
    if (!m_currentRoom || !m_player) return;
    sf::FloatRect pBounds = m_player->getBounds();
    const auto& doors = m_currentRoom->getDoors();

    for (const auto& door : doors) {
        if (pBounds.intersects(door.bounds) && m_currentRoom->isCleared()) {
            int nx = m_currentGridX;
            int ny = m_currentGridY;

            // CORRECTION: On utilise la position de la porte (top/left) au lieu de "dir"
            if (door.bounds.top <= 50.f) { // Porte Nord
                ny -= 1; loadRoom(nx, ny);
                m_player->setPosition(sf::Vector2f(816.f, 1100.f)); 
            } else if (door.bounds.top >= 1100.f) { // Porte Sud
                ny += 1; loadRoom(nx, ny);
                m_player->setPosition(sf::Vector2f(816.f, 100.f)); 
            } else if (door.bounds.left >= 1500.f) { // Porte Est
                nx += 1; loadRoom(nx, ny);
                m_player->setPosition(sf::Vector2f(100.f, 624.f)); 
            } else if (door.bounds.left <= 50.f) { // Porte Ouest
                nx -= 1; loadRoom(nx, ny);
                m_player->setPosition(sf::Vector2f(1500.f, 624.f)); 
            }
            m_player->getProjectiles().clear();
            return; 
        }
    }
}

void Game::initWorld() {
    // (La musique est choisie par loadRoom : piste de monde ou de boss selon la salle.)
    m_worldMap = m_worldGen.generateWorld(m_worldIdx, static_cast<int>(m_difficulty));
    for (const auto& r : m_worldMap) { if (r.type == RoomType::Start) { m_currentGridX = r.gridX; m_currentGridY = r.gridY; break; } }
    int rIdx = getRoomIndexAt(m_currentGridX, m_currentGridY);
    if (rIdx != -1) { m_state = GameState::WorldIntro; m_introTimer = 2.0f; std::string introName = (m_language == Language::FR ? "Monde " : "World ") + std::to_string(m_worldIdx + 1) + " : " + m_worldMap[rIdx].name; m_txtWorldIntro->setString(introName); sf::FloatRect b = m_txtWorldIntro->getLocalBounds(); m_txtWorldIntro->setOrigin(b.width/2.f, b.height/2.f); m_txtWorldIntro->setPosition(m_uiView.getSize().x/2.f, m_uiView.getSize().y/2.f); }
    loadRoom(m_currentGridX, m_currentGridY); saveGame(); 
}

int Game::getRoomIndexAt(int x, int y) { for (int i = 0; i < (int)m_worldMap.size(); ++i) { if (m_worldMap[i].gridX == x && m_worldMap[i].gridY == y) return i; } return -1; }

void Game::loadRoom(int x, int y) {
    int rIdx = getRoomIndexAt(x, y); if (rIdx == -1) return;
    m_worldMap[rIdx].visited = true; // salle decouverte -> apparait sur la minicarte
    m_roomFade = 1.f;                 // démarre un fondu noir (révèle la nouvelle salle en douceur)
    m_currentRoom = std::make_unique<Room>();
    m_currentRoom->setHighParticles(m_highParticles); m_currentRoom->setDarkRoom(m_darkRoom); m_currentRoom->setFootprintsEnabled(m_optFootprints); m_currentRoom->setDynamicLightsEnabled(m_optDynamicLights);
    m_currentRoom->load(m_worldMap[rIdx], m_walkerTex, m_chaserTex, m_shooterTex, m_bossTextures[m_worldIdx], m_coinTex, m_heartTex, m_chestTex, m_crateTex, m_floorTex, m_merchantTex, m_worldIdx, static_cast<int>(m_difficulty), m_loopCount); 
    for (auto& e : m_currentRoom->getEnemies()) { if (e->getType() == EnemyType::Boss) { Boss* b = static_cast<Boss*>(e.get()); b->scaleDifficulty(static_cast<int>(m_difficulty)); b->scaleLoop(m_loopCount); } }

    // Musique par CONTEXTE : boss dédiée ; sinon musique de donjon (distincte du menu/hub,
    // qui utilisent music_1). Les mondes utilisent music_2 (ambiance sombre).
    if (m_worldMap[rIdx].type == RoomType::Boss) setMusic("assets/sounds/music_boss.ogg");
    else setMusic("assets/sounds/music_2.ogg");

    updateCamera();
}

void Game::nextLevel() {
    // Progression sur 6 mondes (le 6e étant Le Createur). La boucle est sans fin.
    m_worldIdx++;
    if (m_worldIdx == 1) { m_blacksmithUnlocked = true; saveMetaSave(); }
    initWorld();
}

void Game::restart() { m_runSeed = static_cast<unsigned int>(std::time(nullptr)); std::srand(m_runSeed); /* graine de partie : donjons variés à chaque lancement, et reproductibles via la graine */ m_player = std::make_unique<Player>(classTex(), m_selectedClass); m_worldIdx = 0; m_loopCount = 0; m_difficulty = static_cast<Difficulty>(m_selectedDifficulty); if (m_selectedDifficulty >= 1 && m_selectedClass != PlayerClass::Mage) m_player->setHasRangedWeapon(true); if (m_selectedDifficulty == 2) { m_player->setMaxBombs(3); m_player->resetBombs(); } initWorld(); }

void Game::triggerGameOver() {
    if (m_state != GameState::Playing) return;
    playSound("gameover");
    m_metaGold += static_cast<int>(m_player->getGold() * 0.20f); // On conserve 20% de l'or pour le Hub
    saveMetaSave();
    m_state = GameState::GameOver;
    std::ofstream f("save.txt"); f.close(); // On efface la sauvegarde en cours
    m_hasSave = false;
    updateTranslations();
}

// ==========================================
// UTILITAIRES ET RESSOURCES
// ==========================================

void Game::loadSettings() { std::ifstream file("settings.txt"); if (!file.is_open()) return; int lang, vsync, fps, shake, volM, volS, darkR, hitS, foot, dynL; if (file >> lang >> vsync >> fps >> shake >> volM >> volS) { m_language = static_cast<Language>(lang); m_vsync = (vsync == 1); m_fpsLimitIdx = fps; m_screenShakeEnabled = (shake == 1); m_musicVol = volM; m_sfxVol = volS; auto readBind = [&](InputAction& b) { int m, c; file >> m >> c; b.isMouse = (m == 1); b.code = c; }; readBind(m_bindUp); readBind(m_bindDown); readBind(m_bindLeft); readBind(m_bindRight); readBind(m_bindDash); readBind(m_bindInteract); readBind(m_bindBomb); readBind(m_bindActiveItem); readBind(m_bindInv); readBind(m_bindAttack); readBind(m_bindShoot);
        // SÉCURITÉ : un fichier de réglages d'un ancien format peut désaligner les touches
        // (doublons). Si on détecte deux actions liées à la MÊME touche, on réinitialise tout
        // aux touches par défaut (évite de se retrouver bloqué : ne plus pouvoir interagir...).
        { InputAction* kb[] = {&m_bindUp,&m_bindDown,&m_bindLeft,&m_bindRight,&m_bindDash,&m_bindInteract,&m_bindBomb,&m_bindActiveItem,&m_bindInv,&m_bindAttack,&m_bindShoot}; bool corrupt=false; for(int i=0;i<11&&!corrupt;++i) for(int j=i+1;j<11;++j){ if(kb[i]->isMouse==kb[j]->isMouse && kb[i]->code==kb[j]->code){ corrupt=true; break; } } if(corrupt){ m_bindUp={false,sf::Keyboard::Z}; m_bindDown={false,sf::Keyboard::S}; m_bindLeft={false,sf::Keyboard::Q}; m_bindRight={false,sf::Keyboard::D}; m_bindDash={false,sf::Keyboard::Space}; m_bindInteract={false,sf::Keyboard::E}; m_bindBomb={false,sf::Keyboard::F}; m_bindInv={false,sf::Keyboard::Tab}; m_bindAttack={true,sf::Mouse::Left}; m_bindShoot={true,sf::Mouse::Right}; m_bindActiveItem={false,sf::Keyboard::A}; } }
        if (file >> darkR) m_darkRoom = (darkR == 1); if (file >> hitS) m_optHitStop = (hitS == 1); if (file >> foot) m_optFootprints = (foot == 1); if (file >> dynL) m_optDynamicLights = (dynL == 1); int dispIdx; if (file >> dispIdx) m_displayModeIdx = dispIdx; } file.close(); }
void Game::saveSettings() { std::ofstream file("settings.txt"); if (!file.is_open()) return; file << (int)m_language << " " << (m_vsync?1:0) << " " << m_fpsLimitIdx << " " << (m_screenShakeEnabled?1:0) << " " << m_musicVol << " " << m_sfxVol << " "; auto writeBind = [&](const InputAction& b) { file << (b.isMouse?1:0) << " " << b.code << " "; }; writeBind(m_bindUp); writeBind(m_bindDown); writeBind(m_bindLeft); writeBind(m_bindRight); writeBind(m_bindDash); writeBind(m_bindInteract); writeBind(m_bindBomb); writeBind(m_bindActiveItem); writeBind(m_bindInv); writeBind(m_bindAttack); writeBind(m_bindShoot); file << (m_darkRoom?1:0) << " " << (m_optHitStop?1:0) << " " << (m_optFootprints?1:0) << " " << (m_optDynamicLights?1:0) << " " << m_displayModeIdx; file.close(); }
void Game::saveGame() { std::ofstream file("save.txt"); if (file.is_open() && m_player) { file << m_worldIdx << " " << m_selectedDifficulty << " " << m_player->getGold() << " " << m_player->getKeys() << " " << m_player->getBombCount() << " " << m_player->getHealth() << " " << m_player->getArmor() << " " << m_player->hasBouncingBullets() << " " << m_player->hasFireBlade() << " " << m_player->hasLeech() << " " << m_player->hasMultiShot() << " " << m_player->hasPickaxe() << " " << (int)m_player->getWeaponType() << " " << (int)m_player->getActiveItem() << " " << m_loopCount << " " << (int)m_selectedClass << " " << m_player->hasHermesBoots() << " " << m_player->hasDemonHeart() << " " << m_player->hasModPiercing() << " " << m_player->hasModBoomerang() << " " << m_player->hasModSpread() << "\n"; file.close(); } }
void Game::loadGame() { std::ifstream file("save.txt"); if (!file.is_open()) return; int wIdx, diff, gold, keys, bombs, hp, armor, wType, aType, lCount, pClass; bool b1, b2, b3, b4, pick, hHermes, hDemon, mPierc, mBoom, mSprd; if (file >> wIdx >> diff >> gold >> keys >> bombs >> hp >> armor >> b1 >> b2 >> b3 >> b4 >> pick >> wType >> aType >> lCount >> pClass >> hHermes >> hDemon >> mPierc >> mBoom >> mSprd) { m_worldIdx = wIdx; m_selectedDifficulty = diff; m_difficulty = static_cast<Difficulty>(diff); m_loopCount = lCount; m_selectedClass = static_cast<PlayerClass>(pClass); m_player = std::make_unique<Player>(classTex(), m_selectedClass); m_player->getStats().maxArmor += m_metaArmorBonus; m_player->addGold(gold); m_player->setKeys(keys); m_player->setBombs(bombs); m_player->setHealth(hp); m_player->setArmor(armor); if (b1) m_player->unlockBouncingBullets(); if (b2) m_player->unlockFireBlade(); if (b3) m_player->unlockLeech(); if (b4) m_player->unlockMultiShot(); if (pick) m_player->unlockPickaxe(); m_player->setWeaponType((WeaponType)wType); m_player->setActiveItem((ActiveItemType)aType); if (hHermes) m_player->unlockHermesBoots(); if (hDemon) m_player->unlockDemonHeart(); if (mPierc) m_player->unlockModPiercing(); if (mBoom) m_player->unlockModBoomerang(); if (mSprd) m_player->unlockModSpread(); initWorld(); } file.close(); }
void Game::checkSaveFile() { std::ifstream file("save.txt"); int check; if (file >> check) { m_hasSave = true; } else { m_hasSave = false; } file.close(); }

void Game::initTextures() { 
    auto loadTex = [&](sf::Texture& tex, const std::string& path, sf::Vector2u size, sf::Color fill, sf::Color border, int bt) { if (!tex.loadFromFile(path)) tex = this->makeColorTexture(size, fill, border, bt); };
    // Variante avec suppression d'un fond plein (chroma key) : certains assets CC0 (coffre,
    // marchand) sont enregistres en palette opaque avec un fond uni. On le rend transparent
    // au chargement via createMaskFromColor (l'exe du jeu fait le traitement, pas d'outil tiers).
    auto loadTexKeyed = [&](sf::Texture& tex, const std::string& path, sf::Color key, sf::Vector2u size, sf::Color fill, sf::Color border, int bt) {
        sf::Image img;
        if (img.loadFromFile(path)) { img.createMaskFromColor(key); tex.loadFromImage(img); }
        else tex = this->makeColorTexture(size, fill, border, bt);
    };
    std::string bFiles[6] = {"Boss_1_Le_Roi_Gobelin.png", "Boss_2_Le_Roi_Liche.png",
                             "Boss_3_La_Reine_Demoniaque.png", "Boss_4_Le_Roi_Golem.png",
                             "Boss_5_Aetherax.png", "Boss_6_Le_Createur.png"};
    for (int i = 0; i < 6; ++i) { if (!m_bossTextures[i].loadFromFile("assets/textures/" + bFiles[i])) m_bossTextures[i] = makeColorTexture({96, 91}, sf::Color(120 + i*22, 0, 40), sf::Color::Yellow, 3); m_bossTextures[i].setSmooth(true); /* downscale propre des gros sprits (1500px -> ~230px) */ }

    // Spritesheets par classe : fichier dédié -> player.png -> carré coloré (dernier recours).
    const char* classFiles[3] = {"assets/textures/player_knight.png",
                                 "assets/textures/player_assassin.png",
                                 "assets/textures/player_mage.png"};
    sf::Color classFallback[3] = {sf::Color(70, 130, 180), sf::Color(60, 179, 113), sf::Color(147, 112, 219)};
    for (int i = 0; i < 3; ++i) {
        if (!m_classTex[i].loadFromFile(classFiles[i]) &&
            !m_classTex[i].loadFromFile("assets/textures/player.png")) {
            m_classTex[i] = makeColorTexture({96, 88}, classFallback[i], sf::Color::Black, 2);
        }
    }

    loadTex(m_walkerTex, "assets/textures/walker.png", {24, 24}, sf::Color(255,0,0), sf::Color::Black, 2); 
    loadTex(m_chaserTex, "assets/textures/chaser.png", {22, 22}, sf::Color(255,0,255), sf::Color::Black, 2); 
    loadTex(m_shooterTex,"assets/textures/shooter.png",{24, 24}, sf::Color(255, 165, 0), sf::Color::Black, 2); 
    loadTex(m_coinTex, "assets/textures/coin.png", {14, 14}, sf::Color(255,255,0), sf::Color(200, 150, 0), 2); 
    loadTex(m_heartTex, "assets/textures/heart.png", {16, 16}, sf::Color::Red, sf::Color::White, 1); 
    loadTexKeyed(m_chestTex, "assets/textures/chest.png", sf::Color::Black, {24, 24}, sf::Color(218, 165, 32), sf::Color::Black, 2);
    loadTex(m_crateTex, "assets/textures/crate.png", {28, 28}, sf::Color(160, 82, 45), sf::Color::Black, 2);
    loadTexKeyed(m_merchantTex, "assets/textures/merchant.png", sf::Color::Black, {32, 32}, sf::Color(0, 150, 255), sf::Color::White, 2);

    // Curseur personnalisé (viseur) : chargé s'il est présent.
    if (m_crosshairTex.loadFromFile("assets/textures/crosshair.png")) {
        m_hasCrosshair = true;
        sf::Vector2u cs = m_crosshairTex.getSize();
        m_crosshairSprite.setTexture(m_crosshairTex);
        m_crosshairSprite.setOrigin(cs.x / 2.f, cs.y / 2.f);
        m_crosshairSprite.setScale(0.13f, 0.13f);
    }

    // Logo du jeu : affiché dans le menu principal s'il est présent (sinon, titre texte).
    if (m_logoTex.loadFromFile("assets/textures/logo.png")) {
        m_hasLogo = true;
        m_logoTex.setSmooth(true);
        sf::Vector2u ls = m_logoTex.getSize();
        m_logoSprite.setTexture(m_logoTex);
        m_logoSprite.setOrigin(ls.x / 2.f, ls.y / 2.f);
    }

    if (!m_floorTex.loadFromFile("assets/textures/floor.png")) {
        // Sol procédural façon dalles de pierre : une tuile de 64px (= taille de case, pas
        // d'écrasement), base CLAIRE avec grain doux et joints discrets sur 2 bords. La base
        // claire est ensuite teintée par la couleur de biome (multipliée par-dessus), ce qui
        // donne une vraie couleur de sol visible au lieu d'un quasi-noir.
        auto C = [](int v){ return static_cast<sf::Uint8>(v < 0 ? 0 : (v > 255 ? 255 : v)); };
        sf::Image fImg; fImg.create(64, 64, sf::Color(140, 140, 148));
        for (int x = 0; x < 64; ++x) for (int y = 0; y < 64; ++y) {
            int n = (std::rand() % 24) - 12;            // grain de pierre (plus discret)
            int r = 140 + n, g = 140 + n, b = 148 + n;
            if (x == 0 || y == 0)        { r -= 42; g -= 42; b -= 40; } // joint de dalle (bord)
            else if (x == 1 || y == 1)   { r -= 18; g -= 18; b -= 16; } // adoucissement du joint
            fImg.setPixel(x, y, sf::Color(C(r), C(g), C(b)));
        }
        m_floorTex.loadFromImage(fImg);
    }
    m_floorTex.setRepeated(true);
}
void Game::initAudio() {
    ResourceManager& rm = ResourceManager::getInstance();
    // Bruitages : les fichiers se trouvent dans assets/sounds/ (chemins corrigés).
    rm.loadSoundBuffer("hit", "assets/sounds/hit.wav");
    rm.loadSoundBuffer("attack", "assets/sounds/attack.wav");
    rm.loadSoundBuffer("shoot", "assets/sounds/attack.wav"); // Réutilise le son d'attaque pour les tirs
    rm.loadSoundBuffer("collect", "assets/sounds/collect.wav");
    rm.loadSoundBuffer("gameover", "assets/sounds/gameover.wav");
    rm.loadSoundBuffer("victory", "assets/sounds/victory.wav");

    m_activeSounds.reserve(64);

    // Musique de fond du menu (piste mélodique). setMusic gère boucle/volume/présence.
    setMusic("assets/sounds/music_1.ogg");
}

void Game::setMusic(const std::string& file) {
    // Ne relance pas la piste si c'est déjà celle qui joue.
    if (file == m_currentMusic && m_music.getStatus() == sf::Music::Playing) return;
    if (m_music.openFromFile(file)) {
        m_music.setLoop(true);
        m_music.setVolume(m_musicVol);
        m_music.play();
        m_currentMusic = file;
    }
}
void Game::playSound(const std::string& name, float pitchVar) {
    if (m_sfxVol <= 0.f) return;
    sf::SoundBuffer* buf = ResourceManager::getInstance().getSoundBuffer(name);
    if (!buf) return;
    // Purge des sons déjà terminés pour borner la taille du vecteur.
    m_activeSounds.erase(std::remove_if(m_activeSounds.begin(), m_activeSounds.end(),
        [](const sf::Sound& s){ return s.getStatus() == sf::Sound::Stopped; }), m_activeSounds.end());
    m_activeSounds.push_back(sf::Sound(*buf));
    sf::Sound& snd = m_activeSounds.back();
    snd.setVolume(m_sfxVol);
    // Variation de pitch légère pour éviter la saturation auditive sur les sons répétés.
    if (pitchVar > 0.0f) snd.setPitch(1.0f + ((std::rand() % 100) / 100.f * pitchVar - (pitchVar / 2.f)));
    snd.play();
}
sf::Texture Game::makeColorTexture(sf::Vector2u size, sf::Color fill, sf::Color border, int bt) { sf::Image img; img.create(size.x, size.y, fill); if (bt > 0) { for (unsigned int x = 0; x < size.x; ++x) { for (unsigned int y = 0; y < size.y; ++y) { if (x < (unsigned int)bt || x >= size.x - bt || y < (unsigned int)bt || y >= size.y - bt) img.setPixel(x, y, border); } } } sf::Texture tex; tex.loadFromImage(img); return tex; }
void Game::buildMenuTexts() { sf::Font* f = ResourceManager::getInstance().getFont("main"); if (!f) return; auto setup = [&](std::unique_ptr<sf::Text>& t, int sz, sf::Color c) { t = std::make_unique<sf::Text>("", *f, sz); t->setFillColor(c); t->setOutlineColor(sf::Color::Black); t->setOutlineThickness(2.f); }; setup(m_txtTitle, 70, sf::Color::Yellow); m_txtTitle->setString("THE CURSE OF THE DEPTHS"); setup(m_txtPlay, 36, sf::Color::White); setup(m_txtContinue, 36, sf::Color::White); setup(m_txtSettings, 32, sf::Color::White); setup(m_txtQuit, 32, sf::Color::Red); setup(m_txtCreditsBtn, 32, sf::Color::White); setup(m_txtCreditsTitle, 50, sf::Color::Yellow); setup(m_txtCreditsContent, 24, sf::Color::White); setup(m_txtCreditsBackBtn, 30, sf::Color::Yellow); setup(m_txtDiffEasy, 30, sf::Color::Green); setup(m_txtDiffMedium, 30, sf::Color::White); setup(m_txtDiffHard, 30, sf::Color::Red); setup(m_txtOptResolution, 30, sf::Color::Cyan); setup(m_txtOptVsync, 30, sf::Color::Cyan); setup(m_txtOptFps, 30, sf::Color::Cyan); setup(m_txtOptShaders, 30, sf::Color::Cyan); setup(m_txtOptParticles, 30, sf::Color::Cyan); setup(m_txtOptLighting, 30, sf::Color::Cyan); setup(m_txtOptDynLights, 30, sf::Color::Cyan); setup(m_txtOptMusic, 30, sf::Color::Green); setup(m_txtOptSfx, 30, sf::Color::Green); setup(m_txtSettingsBackBtn, 30, sf::Color::Yellow); setup(m_txtTabVideo, 30, sf::Color::White); setup(m_txtTabAudio, 30, sf::Color::White); setup(m_txtTabGameplay, 30, sf::Color::White); setup(m_txtLanguageBtn, 18, sf::Color::Magenta); setup(m_txtOptShake, 18, sf::Color::Magenta); setup(m_txtOptHitStop, 18, sf::Color::Magenta); setup(m_txtOptFootprints, 18, sf::Color::Magenta); setup(m_txtBindUp, 18, sf::Color::Magenta); setup(m_txtBindDown, 18, sf::Color::Magenta); setup(m_txtBindLeft, 18, sf::Color::Magenta); setup(m_txtBindRight, 18, sf::Color::Magenta); setup(m_txtBindDash, 18, sf::Color::Magenta); setup(m_txtBindInteract, 18, sf::Color::Magenta); setup(m_txtBindBomb, 18, sf::Color::Magenta); setup(m_txtBindActive, 18, sf::Color::Magenta); setup(m_txtBindInv, 18, sf::Color::Magenta); setup(m_txtBindAttack, 18, sf::Color::Magenta); setup(m_txtBindShoot, 18, sf::Color::Magenta); setup(m_txtWorldIntro, 60, sf::Color::White); setup(m_txtGameOverTitle, 60, sf::Color::Red); setup(m_txtGameOverRestart, 30, sf::Color::White); setup(m_txtGameOverMenu, 30, sf::Color::White); }
