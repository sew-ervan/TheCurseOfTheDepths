# Passerelle Discord Rich Presence — The Curse of the Depths

Affiche l'activité du jeu dans le profil Discord (« Dans le menu », « En jeu — Mage »,
« Run quotidienne », etc.). Écrit en **Go** (bibliothèque standard uniquement, compile
hors-ligne). **Aucun service payant.**

## Pourquoi une passerelle ?

Godot 4.7 n'a pas d'intégration Discord native, et GDScript ne peut pas ouvrir l'IPC
local de Discord (named pipe Windows / socket Unix). Ce petit programme Go s'en charge :

```
Jeu (Godot) --HTTP localhost--> passerelle Go --IPC--> Discord
```

- Le jeu POSTe son état sur `http://127.0.0.1:8077/presence` (autoload `DiscordPresence.gd`).
- La passerelle parle le protocole IPC de Discord et relaie l'activité.
- **Si la passerelle n'est pas lancée, le jeu n'est pas affecté** (requêtes localhost
  qui échouent en silence) — le lancement n'est jamais bloqué.

## Activer (3 étapes)

1. **Créer une application Discord GRATUITE** : https://discord.com/developers/applications
   → *New Application* → copier le **Application (Client) ID**.
   (Optionnel : *Rich Presence → Art Assets* → ajouter une image nommée `logo`.)
2. **Lancer la passerelle** (Discord doit tourner) :
   ```sh
   cd server/discord
   go run . --client-id <TON_CLIENT_ID>
   # ou build : go build -o discord-presence.exe . && ./discord-presence.exe --client-id <ID>
   ```
3. **Lancer le jeu** : l'activité apparaît automatiquement dans ton profil Discord.

`GET /health` indique l'état : `{"discord_connected":true/false,"has_client_id":...}`.

## Lancement automatique avec le jeu

Le jeu peut démarrer/arrêter la passerelle tout seul. Configuration CENTRALISÉE dans
`user://discord.cfg` (aucune valeur dans le dépôt) :

```ini
[discord]
enabled=true
client_id="TON_CLIENT_ID"       ; obligatoire pour afficher ; vide = désactivé
helper_path=""                   ; vide = cherche discord-presence(.exe) à côté du jeu
```

Au démarrage, si `enabled` et `client_id` sont renseignés, l'autoload `DiscordPresence`
lance la passerelle (`OS.create_process`), ré-émet l'état courant une fois prête, met à
jour l'activité à chaque changement d'écran (menu / salon / classe / mode / run quotidienne
/ en partie, avec durée de session), et **l'arrête proprement à la fermeture**. Si la
passerelle est introuvable ou Discord absent : no-op, le jeu n'est pas bloqué.

Pour distribuer : placer `discord-presence.exe` (build de ce dossier) à côté de l'exécutable
du jeu, ou renseigner `helper_path`.

## Vérifié / Limites

- **Transport testé** : la passerelle se connecte réellement à l'IPC Discord et complète
  la poignée de main (handshake) quand Discord tourne ; les frames SET_ACTIVITY sont
  envoyées. Avec un Client ID invalide, Discord rejette proprement (pas de plantage).
- **L'affichage réel exige TON Client ID** (gratuit) — il ne peut pas être fourni à ta
  place. Sans lui, la passerelle tourne mais n'affiche rien (dégradation propre).
- **Join / Spectate : NON implémentés** (volontairement non simulés). Ils exigent des
  « secrets » de session et des callbacks côté Discord ; à ajouter seulement si le flux
  réseau les prend réellement en charge.
- Bundle : pour distribuer, placer `discord-presence.exe` à côté du jeu et le lancer au
  démarrage (ou en tâche de fond). Non automatisé ici.
