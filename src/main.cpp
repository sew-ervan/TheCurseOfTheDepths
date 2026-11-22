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
#elif defined(__linux__)
#include <unistd.h>
#include <limits.h>
#include <cstring>
// Équivalent Linux : place le répertoire de travail sur le dossier de l'exécutable
// (via /proc/self/exe), pour que "assets/..." et les sauvegardes se trouvent toujours.
static void setWorkingDirToExe() {
    char path[PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", path, sizeof(path) - 1);
    if (n <= 0) return;
    path[n] = '\0';
    char* slash = std::strrchr(path, '/');
    if (slash) { *slash = '\0'; if (chdir(path) != 0) { /* ignore */ } }
}
#endif

int main() {
#if defined(_WIN32) || defined(__linux__)
    setWorkingDirToExe(); // chemins fiables quel que soit le mode de lancement
#endif

    // On crée l'objet Game qui contient tout le moteur
    Game game;

    // On lance la boucle de jeu
    game.run();

    return 0;
}
