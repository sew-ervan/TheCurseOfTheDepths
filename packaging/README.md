# Packaging Forsaken Depths

## Windows (dossier dist/)
`dist/` contient l'exe + les DLL + les assets. A valider sur une machine Windows
PROPRE (sans MSYS2). Si une erreur "entry point" apparait, regenerer le bundle DLL
depuis un seul snapshot ucrt64 a jour (cf. memoire build-environment).

## Linux (.deb)
Le binaire doit etre compile SUR LINUX (le .exe Windows ne peut pas etre package en .deb) :
1. `sudo apt install g++ make libsfml-dev`
2. `make`  (produit le binaire ELF 'ForsakenDepthsV1')
3. `bash packaging/build-deb.sh`  (produit forsaken-depths_0.8.0_amd64.deb)

Note: le jeu lit/ecrit ses sauvegardes dans le dossier courant (src/save.txt ...).
Pour une vraie installation systeme, prevoir un chemin par utilisateur (~/.local/share).
