# Intégration Steam (lobbies online) — Phase 5

> Le multijoueur LAN (ENet, IP directe) est **déjà fonctionnel** (Phases 1-4). Ce guide
> ajoute les **lobbies Steam** pour l'online « inviter un ami » (traversée NAT). Cette étape
> nécessite d'**installer GodotSteam** et un **App ID Steam** — impossible à faire/tester en
> headless dans cette session ; à réaliser côté toi. **Bonne nouvelle : tout le netcode du jeu
> (RPC, `NetManager`, `CoopWorld`) est agnostique au transport** — seule la création du "peer"
> change. Rien d'autre à réécrire.

## 1. Installer GodotSteam (GDExtension pour Godot 4.7)
- Télécharge **GodotSteam GDExtension** (pas la version "engine") compatible Godot 4.7 :
  https://github.com/GodotSteam/GodotSteam (release "GDExtension").
- Décompresse dans `godot/addons/godotsteam/` (le dossier doit contenir `godotsteam.gdextension`).
- Redémarre l'éditeur. Vérifie que le singleton **`Steam`** existe (Projet > alerte, ou
  `Engine.has_singleton("Steam")` → true). `NetManager.steam_available()` est déjà prêt pour ça.

## 2. App ID Steam
- Pour tester sans app publiée : crée un fichier **`steam_appid.txt`** à la racine du projet
  (et à côté de l'exe exporté) contenant `480` (Spacewar, l'app de test Steam).
- Pour la vraie sortie : obtiens un App ID via Steamworks et remplace `480`.

## 3. Initialiser Steam au lancement
Dans `GameData._ready()` (ou un autoload dédié) :
```gdscript
if Engine.has_singleton("Steam"):
    var Steam = Engine.get_singleton("Steam")
    Steam.steamInitEx()      # initialise l'API
```
Appelle `Steam.run_callbacks()` chaque frame (dans `_process`) si l'extension ne le fait pas seule.

## 4. Basculer le transport dans `NetManager`
Le jeu utilise `ENetMultiplayerPeer` (LAN). Pour l'online Steam, remplace la CRÉATION du peer par
`SteamMultiplayerPeer` + un lobby. Le reste de `NetManager` (peers, RPC, ready, start) ne change pas.

**Héberger (online)** :
```gdscript
func host_game_steam() -> void:
    var Steam = Engine.get_singleton("Steam")
    Steam.createLobby(Steam.LOBBY_TYPE_FRIENDS_ONLY, MAX_PLAYERS)   # -> callback lobby_created
    # dans le callback lobby_created(result, lobby_id):
    var peer = ClassDB.instantiate("SteamMultiplayerPeer")
    peer.create_host(0)
    multiplayer.multiplayer_peer = peer
    is_host = true
    peers = {1: {...}}                    # comme host_game() actuel
    players_changed.emit()
```

**Rejoindre (online)** :
```gdscript
func join_game_steam(lobby_id: int) -> void:
    var Steam = Engine.get_singleton("Steam")
    Steam.joinLobby(lobby_id)             # -> callback lobby_joined
    # dans lobby_joined : récupérer l'owner du lobby
    var host_steam_id = Steam.getLobbyOwner(lobby_id)
    var peer = ClassDB.instantiate("SteamMultiplayerPeer")
    peer.create_client(host_steam_id, 0)
    multiplayer.multiplayer_peer = peer
    is_host = false
```
> `ClassDB.instantiate("SteamMultiplayerPeer")` évite de référencer la classe en dur (donc pas
> d'erreur de parse quand GodotSteam est absent).

## 5. UI : LAN vs Steam
Dans l'écran **Multijoueur** de `Main`, ajoute (si `NetManager.steam_available()`) :
- « Héberger (Steam) » → `host_game_steam()`.
- « Inviter des amis » → `Steam.activateGameOverlayInviteDialog(lobby_id)`.
- Liste des lobbies d'amis → `Steam.getLobbyData` / `requestLobbyList`.
Sinon, on garde « Héberger (LAN) » / « Rejoindre (IP) » déjà en place.

## 6. Ce qui NE change PAS
- `NetManager` : liste des joueurs, `set_class`/`set_ready`/`start_game`, tous les `@rpc`.
- `CoopWorld` : spawn joueurs/ennemis/projectiles/boss, mêlée/tir, salles séparées, leviers/portes/
  clés, à-terre/revive/porter/tir ami, salle de boss. **Aucun changement** (agnostique au transport).

## 7. Export & sortie payante
- Exporter en activant le template Steam ; livrer `steam_appid.txt` + les DLL Steam (`steam_api64.dll`).
- Le multi = valeur ajoutée de l'**édition payante Steam** ; la version solo reste gratuite/don (itch.io).

## État
- LAN (ENet) : **FAIT & testé** (2-4 joueurs validés headless).
- Steam : **à intégrer côté toi** en suivant ce guide (nécessite GodotSteam + App ID + client Steam).
