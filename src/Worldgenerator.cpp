#include "Worldgenerator.h"
#include <cstdlib>
#include <algorithm>
#include <cmath>

bool WorldGenerator::isPosOccupied(int x, int y, const std::vector<RoomData>& world) {
    for (const auto& r : world) { if (r.gridX == x && r.gridY == y) return true; }
    return false;
}

std::vector<RoomData> WorldGenerator::generateWorld(int worldIdx, int difficulty) {
    std::vector<RoomData> world;
    
    // 1. Salle de départ au centre (0,0)
    RoomData start;
    start.gridX = 0; start.gridY = 0;
    start.type = RoomType::Start;
    start.name = (worldIdx == 0) ? "Campement de Fortune" : "Entree Securisee";
    start.isCleared = true;
    start.visited = true; // la salle de depart est connue d'emblee
    world.push_back(start);

    // 2. Salles normales
    int numRooms = 6 + (worldIdx * 2) + (difficulty * 2);
    int curX = 0, curY = 0;

    for (int i = 0; i < numRooms; ++i) {
        int dir = std::rand() % 4;
        if (dir == 0) curY--;      else if (dir == 1) curY++; 
        else if (dir == 2) curX++; else curX--;

        if (!isPosOccupied(curX, curY, world)) {
            RoomData r;
            r.gridX = curX; r.gridY = curY;
            r.type = RoomType::Normal;
            r.name = generateRoomName(worldIdx, r.type);
            world.push_back(r);
        } else { i--; } 
    }

    // 3. Placement des salles spéciales
    // Ajout d'un paramètre 'forceFar' pour éloigner le Boss
    auto addSpecialRoom = [&](RoomType type, bool forceFar = false) {
        bool placed = false;
        int attempts = 0;
        
        while (!placed) {
            int targetIdx = std::rand() % world.size();
            int nx = world[targetIdx].gridX, ny = world[targetIdx].gridY;
            
            // Si c'est le Boss, on calcule la distance par rapport au spawn (0,0)
            if (forceFar && attempts < 100) {
                int distFromStart = std::abs(nx) + std::abs(ny);
                if (distFromStart < 3) { 
                    attempts++; 
                    continue; 
                }
            }

            int dir = std::rand() % 4;
            if(dir==0) ny--; else if(dir==1) ny++; else if(dir==2) nx++; else nx--;

            if (!isPosOccupied(nx, ny, world)) {
                RoomData s;
                s.gridX = nx; s.gridY = ny; s.type = type;
                s.name = generateRoomName(worldIdx, type);
                world.push_back(s);
                placed = true;
            }
            attempts++;
        }
    };

    addSpecialRoom(RoomType::Shop);
    addSpecialRoom(RoomType::Treasure);
    if (std::rand() % 100 < 30) addSpecialRoom(RoomType::Challenge);
    if (std::rand() % 100 < 20) addSpecialRoom(RoomType::DevilDeal);

    // 4. On place le Boss et on le force à être loin ! (true)
    addSpecialRoom(RoomType::Boss, true);

    // 5. Calcul des portes
    for (auto& r : world) {
        r.hasNorthDoor = isPosOccupied(r.gridX, r.gridY - 1, world);
        r.hasSouthDoor = isPosOccupied(r.gridX, r.gridY + 1, world);
        r.hasEastDoor = isPosOccupied(r.gridX + 1, r.gridY, world);
        r.hasWestDoor = isPosOccupied(r.gridX - 1, r.gridY, world);
    }

    return world;
}

std::string WorldGenerator::generateRoomName(int worldIdx, RoomType type) {
    if (type == RoomType::Shop) return "Echoppe Mysterieuse";
    if (type == RoomType::Treasure) return "Chambre des Reliques";
    if (type == RoomType::Boss) return "Antre de la Bete";
    if (type == RoomType::Challenge) return "Arene Sanglante";
    if (type == RoomType::DevilDeal) return "Pacte Obscur";

    std::string biomes[] = {"Caves", "Foret", "Enfer", "Abime", "Noyau", "Neant"};
    std::string prefixes[] = {"Couloir des", "Ruines de", "Tombe de", "Fosse aux"};
    int bi = (worldIdx >= 0 && worldIdx < 6) ? worldIdx : 5; // Sécurité bornes
    return prefixes[std::rand() % 4] + " " + biomes[bi];
}