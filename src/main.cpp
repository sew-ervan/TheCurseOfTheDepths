#include "Game.h"

#ifdef _WIN32
#include <windows.h>
// Place le répertoire de travail sur le dossier de l'exécutable. Indispensable pour une
// distribution grand public : sans ça, lancer le jeu via un raccourci (ou depuis un autre
// dossier) casse le chargement des "assets/..." et la lecture/écriture des sauvegardes.
static void setWorkingDirToExe() {
    wchar_t path[MAX_PATH];
    DWORD n = GetModuleFileNameW(nullptr, path, MAX_PATH);
    if (n == 0 || n >= MAX_PATH) return;
    for (DWORD i = n; i > 0; --i) {            // tronque au dernier séparateur
        if (path[i - 1] == L'\\' || path[i - 1] == L'/') { path[i - 1] = L'\0'; break; }
    }
    SetCurrentDirectoryW(path);
}
#endif

int main() {
#ifdef _WIN32
    setWorkingDirToExe(); // chemins fiables quel que soit le mode de lancement
#endif

    // On crée l'objet Game qui contient tout le moteur
    Game game;

    // On lance la boucle de jeu
    game.run();

    return 0;
}
