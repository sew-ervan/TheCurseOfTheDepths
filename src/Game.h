#pragma once
#include <SFML/Graphics.hpp>
#include <SFML/Audio.hpp>
#include <vector>
#include <memory>
#include <string>
#include <fstream>

#include "Player.h"
#include "Room.h"
#include "Worldgenerator.h"
#include "ResourceManager.h"
#include "HUD.h"
#include "Inventory.h"
#include "Shop.h"

// États possibles du jeu
enum class GameState { 
    Menu, Difficulty, Settings, Hub, WorldIntro, Playing, 
    Paused, Shop, Inventory, GameOver, Victory, Credits, Dialogue 
};

enum class WindowMode { Windowed, Fullscreen };
enum class Language { FR, EN };
enum class Difficulty { Easy = 0, Medium = 1, Hard = 2 };
enum class SettingsTab { Video, Audio, Gameplay };

// Types de dialogues
enum class DialogueType { 
    Merchant, Boss, HubBlacksmith, DungeonBlacksmith, Broker, Anvil 
}; 

struct InputAction {
    bool isMouse;
    int code; 
    bool isPressed() const {
        if (isMouse) return sf::Mouse::isButtonPressed(static_cast<sf::Mouse::Button>(code));
        else return sf::Keyboard::isKeyPressed(static_cast<sf::Keyboard::Key>(code));
    }
};

class Game {
public:
    Game();
    void run(); 

private:
    // --- Gestion du Monde ---
    WorldGenerator m_worldGen;
    std::vector<RoomData> m_worldMap;
    int m_currentGridX;
    int m_currentGridY;

    void initWorld();
    void loadRoom(int x, int y);
    int getRoomIndexAt(int x, int y);
    void checkDoorCollisions(); 
    
    // --- Meta-Progression (Hub) ---
    int m_metaGold = 0;
    int m_metaArmorBonus = 0;
    bool m_blacksmithUnlocked = false; 
    
    void loadMetaSave();
    void saveMetaSave();
    void initHub();
    
    sf::Sprite m_hubCampfire;
    sf::FloatRect m_hubDoorBounds;
    sf::Texture m_hubDoorTex;     // porte visible d'entrée du donjon (Hub)
    sf::Sprite m_hubDoorSprite;
    sf::Sprite m_hubBlacksmith;
    sf::Text m_txtHubInteract;

    // Statues pour le choix des classes
    sf::Sprite m_statueKnight;
    sf::Sprite m_statueAssassin;
    sf::Sprite m_statueMage;

    // --- Graphismes et Système ---
    sf::Shader m_glowShader;
    bool m_shadersEnabled = true;

    // Post-traitement Bloom (halo lumineux sur tirs / coffres / explosions).
    sf::RenderTexture m_sceneRT;     // Scène complète rendue hors-écran
    sf::RenderTexture m_bloomRT[2];  // Ping-pong pour le flou (demi-résolution)
    sf::Shader m_brightShader;       // Extraction des zones lumineuses
    sf::Shader m_blurShader;         // Flou gaussien séparable
    bool m_bloomAvailable = false;
    unsigned int m_rtW = 0, m_rtH = 0;
    void initBloom();
    void ensureBloomTargets(unsigned int w, unsigned int h);
    void renderWorldBloom();         // Pipeline complet : scène -> bloom -> composition

    void loadSettings();
    void saveSettings();
    void checkSaveFile();
    void saveGame();
    void loadGame();

    void applyWindowMode();
    void applyDynamicView(unsigned int windowWidth, unsigned int windowHeight);
    void updateCamera();

    // --- Cœur du Gameplay ---
    void processEvents();
    void update(float dt);
    void render();
    void checkCollisions();
    
    void nextLevel();
    void restart();
    void triggerGameOver(); // Centralise la mort du joueur (toutes sources de dégâts)

    // Utilitaires
    sf::Texture makeColorTexture(sf::Vector2u size, sf::Color fill, sf::Color border, int bt);
    void initTextures();
    void initAudio(); 
    void playSound(const std::string& name, float pitchVar = 0.0f); 

    // --- Interface et Textes ---
    void buildMenuTexts();
    void updateTranslations();
    std::string inputToString(const InputAction& action, bool isFr);

    void drawMenu();
    void drawDifficultySelect();
    void drawSettings();
    void drawGameOver();
    void drawCredits();
    void drawDialogue(); 

    void confirmDialogueChoice();

    // Texte d'introduction d'un boss selon le monde et la boucle NG+ (lore évolutif)
    std::string getBossIntro(int worldIdx, int loop, bool fr) const;

    // --- Membres SFML ---
    sf::RenderWindow m_window;
    sf::View m_camera;
    sf::View m_uiView;
    sf::Vector2f m_camCenter{0.f, 0.f}; // centre lissé de la caméra (suivi doux du joueur)

    GameState m_state;
    WindowMode m_windowMode;
    Language m_language;
    Difficulty m_difficulty;
    int m_selectedDifficulty = 1;

    PlayerClass m_selectedClass = PlayerClass::Knight;
    int m_loopCount = 0; 

    SettingsTab m_settingsTab = SettingsTab::Video;

    DialogueType m_currentDialogueType;
    std::string m_dialogueSpeaker;
    std::string m_dialogueText;
    std::vector<std::string> m_dialogueOptions;
    int m_dialogueChoice = 0;

    // --- Contrôles (Keybinds) ---
    InputAction m_bindUp{false, sf::Keyboard::Z};
    InputAction m_bindDown{false, sf::Keyboard::S};
    InputAction m_bindLeft{false, sf::Keyboard::Q};
    InputAction m_bindRight{false, sf::Keyboard::D};
    InputAction m_bindDash{false, sf::Keyboard::Space};
    InputAction m_bindInteract{false, sf::Keyboard::E};
    InputAction m_bindBomb{false, sf::Keyboard::F};
    InputAction m_bindInv{false, sf::Keyboard::Tab};
    InputAction m_bindAttack{true, sf::Mouse::Left};
    InputAction m_bindShoot{true, sf::Mouse::Right};
    InputAction m_bindActiveItem{false, sf::Keyboard::A};

    bool m_waitingForKey = false;
    InputAction* m_actionToBind = nullptr;

    // --- Paramètres Utilisateur ---
    int m_fpsLimitIdx = 1;
    int m_displayModeIdx = 0; // 0:1280x720  1:1600x900  2:1920x1080  3:Plein écran
    bool m_vsync = false;
    bool m_screenShakeEnabled = true;
    bool m_highParticles = true;
    bool m_darkRoom = false; // Éclairage complet par défaut (option "sombre" dans les réglages)
    bool m_optHitStop = true;
    bool m_optFootprints = true;
    bool m_optDynamicLights = true;

    float m_musicVol = 50.f;
    float m_sfxVol = 50.f;

    // --- Entités et UI ---
    std::unique_ptr<Player> m_player;
    std::unique_ptr<Room> m_currentRoom;
    HUD m_hud;
    Inventory m_inventory;
    Shop m_shop;

    std::vector<sf::Sound> m_activeSounds;
    sf::Music m_music;          // Musique de fond (streaming)
    std::string m_currentMusic; // Piste actuellement chargée (évite de la relancer)
    void setMusic(const std::string& file); // Change la piste de fond (boucle, volume)

    // --- TEXTURES ---
    // Spritesheets par classe (Chevalier / Assassin / Mage). Permet d'avoir des
    // apparences différentes ; chaque fichier retombe sur player.png s'il est absent.
    sf::Texture m_classTex[3];
    const sf::Texture& classTex() const { return m_classTex[static_cast<int>(m_selectedClass)]; }
    
    sf::Texture m_walkerTex, m_chaserTex, m_shooterTex;
    sf::Texture m_bossTextures[6];
    sf::Texture m_coinTex, m_heartTex, m_chestTex, m_crateTex;
    sf::Texture m_floorTex;
    sf::Texture m_merchantTex;

    // Curseur personnalisé (viseur Twin-Stick)
    sf::Texture m_crosshairTex;
    sf::Sprite m_crosshairSprite;
    bool m_hasCrosshair = false;
    void drawCrosshair();

    // Logo du jeu (affiché dans le menu principal s'il est présent)
    sf::Texture m_logoTex;
    sf::Sprite m_logoSprite;
    bool m_hasLogo = false;
    
    int m_worldIdx;
    bool m_hasSave = false;

    // Timers visuels
    float m_introTimer;
    float m_shakeTimer;
    float m_shakeIntensity;
    float m_hitStopTimer = 0.f;
    float m_roomFade = 0.f;      // fondu noir au changement de salle (1 -> 0)
    float m_pauseSaveFlash = 0.f; // confirmation "sauvegardé" dans le menu pause
    int m_draggingSlider = 0;     // slider audio en cours de drag (0=aucun, 1=musique, 2=sfx)
    unsigned int m_runSeed = 0;  // graine RNG de la partie (runs variés + reproductibles)

    // Textes UI
    std::unique_ptr<sf::Text> m_txtTitle, m_txtPlay, m_txtContinue, m_txtSettings, m_txtQuit;
    std::unique_ptr<sf::Text> m_txtDiffEasy, m_txtDiffMedium, m_txtDiffHard;
    std::unique_ptr<sf::Text> m_txtLanguageBtn, m_txtSettingsBackBtn;
    std::unique_ptr<sf::Text> m_txtWorldIntro, m_txtGameOverTitle, m_txtGameOverRestart, m_txtGameOverMenu;
    std::unique_ptr<sf::Text> m_txtOptResolution, m_txtOptVsync, m_txtOptFps, m_txtOptShake, m_txtOptShaders;
    std::unique_ptr<sf::Text> m_txtOptMusic, m_txtOptSfx, m_txtOptParticles, m_txtOptLighting; 
    std::unique_ptr<sf::Text> m_txtOptHitStop, m_txtOptFootprints, m_txtOptDynLights;
    std::unique_ptr<sf::Text> m_txtTabVideo, m_txtTabAudio, m_txtTabGameplay;
    std::unique_ptr<sf::Text> m_txtBindUp, m_txtBindDown, m_txtBindLeft, m_txtBindRight, m_txtBindDash;
    std::unique_ptr<sf::Text> m_txtBindInteract, m_txtBindBomb, m_txtBindInv;
    std::unique_ptr<sf::Text> m_txtBindAttack, m_txtBindShoot, m_txtBindActive; 
    std::unique_ptr<sf::Text> m_txtCreditsBtn, m_txtCreditsTitle, m_txtCreditsContent, m_txtCreditsBackBtn;
};