#pragma once
#include <vector>
#include <string>

// Types de salles possibles
enum class RoomType { Normal, Start, Boss, Shop, Treasure, Challenge, Cursed, DevilDeal };

// Données brutes d'une salle pour la construction par le Game
struct RoomData {
    int gridX, gridY;
    RoomType type;
    std::string name;
    bool hasNorthDoor, hasSouthDoor, hasEastDoor, hasWestDoor;
    bool isCleared = false;
    bool visited = false; // true dès que le joueur est entré dans la salle (pour la minicarte)
};

class WorldGenerator {
public:
    WorldGenerator() = default;

    // Génère une liste de salles connectées pour un monde spécifique
    std::vector<RoomData> generateWorld(int worldIdx, int difficulty);

private:
    // Utilitaires de génération
    bool isPosOccupied(int x, int y, const std::vector<RoomData>& world);
    std::string generateRoomName(int worldIdx, RoomType type);
};