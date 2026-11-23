#pragma once
#include "Enemy.h"
#include <string>

// Classe héritant d'Enemy, spécialisée pour les combats de fin de monde
class Boss : public Enemy {
public:
    // Constructeur : initialise les stats selon le monde et la texture
    Boss(const sf::Texture& texture, int worldIdx, const sf::Texture* minionTex = nullptr);

    // Mise à jour de l'IA (choix des patterns d'attaque) - CORRIGÉ : const et & ajoutés
    void update(float dt, const sf::Vector2f& playerPos) override;
    
    // Surcharge de la prise de dégâts pour gérer les transitions de phases - CORRIGÉ : const et & ajoutés
    void takeDamage(int dmg, const sf::Vector2f& kb) override;

    // Mise à l'échelle de la difficulté selon le mode (Facile/Normal/Difficile)
    void scaleDifficulty(int difficulty);

    // Mise à l'échelle selon la boucle New Game+ (difficulté croissante à chaque partie terminée)
    void scaleLoop(int loop);

    // --- Getters & Dialogue ---
    const std::string& getName() const { return m_bossName; }
    
    // Flags pour déclencher les dialogues avec le Game
    bool wantsToTalk() const { return m_shouldTalk; }
    void clearTalkFlag() { m_shouldTalk = false; }

    // Pour l'invocation de sbires
    std::vector<std::unique_ptr<Enemy>>& getPendingEnemies() { return m_pendingEnemies; }

private:
    std::string m_bossName;
    int m_worldIdx;
    
    // Variables d'état de l'IA
    int m_phase;
    float m_attackTimer;
    float m_specialActionTimer;
    
    // Pour les Boss invocateurs
    const sf::Texture* p_minionTex;
    std::vector<std::unique_ptr<Enemy>> m_pendingEnemies;

    // Flags de dialogue
    bool m_shouldTalk = false;
    bool m_secondFormStarted = false;

    // Découpage et animation du spritesheet (grille 8x4 ; taille de frame déduite de la texture)
    // Lignes : 0 = trône (intro), 1 = debout, 2 = attaque, 3 = marche.
    static constexpr int SHEET_COLS = 8;
    static constexpr int SHEET_ROWS = 4;
    int m_frameW = 96;
    int m_frameH = 91;
    int m_animFrame = 0;
    float m_animTimer = 0.f;
    bool m_isSheet = true; // true = planche 7x4 animée ; false = image unique statique
    float m_baseScale = 2.2f; // échelle d'affichage de base (pour l'anim procédurale)
    float m_idleTimer = 0.f;  // horloge de l'animation procédurale (image unique)

    // Méthodes d'attaques privées pour plus de clarté
    void executeAttackPattern(float dt, const sf::Vector2f& playerPos);
    void spawnMinion(const sf::Vector2f& pos);
};