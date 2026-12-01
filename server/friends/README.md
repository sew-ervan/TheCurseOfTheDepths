# Service d'amis — The Curse of the Depths

Service **indépendant de Steam** : comptes, amis, demandes, présence en ligne,
invitations, blocage. Écrit en **Go** (bibliothèque standard uniquement → compile
hors-ligne, aucune dépendance). Le client Godot est `godot/autoload/FriendsClient.gd`.

> ⚠️ **Ce service NE tourne PAS en ligne tout seul.** Il faut l'héberger (voir
> « Déploiement »). Par défaut, le jeu a les amis en ligne **désactivés** (aucune
> URL de serveur) — le multijoueur LAN existant n'est pas affecté.

## Lancer en local (test)

```sh
cd server/friends
go run .                      # écoute sur http://127.0.0.1:8080
# ou, avec persistance sur disque :
go run . --addr 127.0.0.1:8080 --data friends.json
```

Dans le jeu, configure l'URL `http://127.0.0.1:8080` (via `FriendsClient.set_server(...)`)
puis `FriendsClient.register("TonPseudo")`.

## Modèle d'authentification

- `POST /register` renvoie un **code public** (partageable, ex. `7A08C841C`) et un
  **token secret** (gardé côté client dans `user://friends.cfg`, jamais affiché).
- Toutes les actions authentifiées passent le token via l'en-tête `X-Token`.
- **Aucun mot de passe** n'est stocké ni transmis.

## Endpoints

| Méthode | Chemin       | Corps / Query                     | Rôle |
|--------:|--------------|-----------------------------------|------|
| POST    | `/register`  | `{name}`                          | Créer un compte → `{id, token}` |
| POST    | `/username`  | `{name}`                          | Renommer |
| POST    | `/presence`  | `{activity, avatar?}`             | Battement de cœur (en ligne) ; `avatar` = photo de profil choisie (entier 0..6, optionnel, borné serveur) |
| GET     | `/search`    | `?code=XXXX`                      | Chercher un joueur par code |
| POST    | `/request`   | `{code}`                          | Demande d'ami (acceptation mutuelle si réciproque) |
| POST    | `/respond`   | `{code, accept}`                  | Accepter / refuser une demande |
| POST    | `/remove`    | `{code}`                          | Retirer un ami |
| POST    | `/block`     | `{code}`                          | Bloquer |
| POST    | `/invite`    | `{code, join}`                    | Inviter un ami à rejoindre (`join` = info de session, ex. IP:port LAN) |
| GET     | `/state`     | —                                 | Tout l'état : moi, amis (+présence), demandes, invitations |
| GET     | `/health`    | —                                 | Sonde de vivacité |

Présence : « en ligne » si le joueur a appelé `/presence` ou `/state` il y a moins de 60 s.
Limitation de débit simple côté serveur (anti-spam de demandes).

Avatar : chaque joueur a un champ `avatar` (entier `0..6` : 0 = L'Ombre, 1..6 = classes). Il est
envoyé à chaque battement `/presence` (auto-réparation après reconnexion / redémarrage serveur),
borné côté serveur, et renvoyé dans `/search` et `/state` (`me`, chaque `friends[]`, chaque
`incoming[]`, et `from_avatar` de chaque `invites[]` — avatars affichés dans toutes ces UI). C'est un
simple ENTIER : aucune référence de fichier/URL ne transite, donc aucun chargement arbitraire côté
client (qui n'indexe que ses textures livrées). Un ancien profil sans ce champ vaut `0` (L'Ombre).

## Déploiement (pour un vrai usage en ligne)

Composants nécessaires — **à fournir par l'hébergeur** (non inclus, aucun service payant requis) :

1. **Un hôte accessible** (VPS gratuit/à soi, Raspberry Pi, conteneur…). Compiler :
   `go build -o friends-server .` puis lancer `./friends-server --addr 0.0.0.0:8080 --data /var/lib/curse/friends.json`.
2. **TLS** recommandé en production : placer derrière un reverse-proxy (Caddy/Nginx)
   qui termine HTTPS, ou ajouter `http.ListenAndServeTLS`. Le client accepte n'importe
   quelle URL `https://…`.
3. **Persistance** : `--data` écrit un JSON ; pour une charge réelle, remplacer le store
   mémoire par SQLite/Postgres (le code isole déjà l'accès dans `Store`).
4. **URL publique** : distribuer l'URL aux joueurs (ou la coder en dur dans un build).

Tant qu'aucun hôte réel n'existe, le service fonctionne **uniquement en local** pour les
tests — ce qui est l'état actuel. Rien ne prétend qu'il est « en ligne » sans serveur déployé.

## Limites connues / pistes

- Store en mémoire (persistance JSON basique) : suffisant pour le test, à remplacer pour l'échelle.
- Pas encore de WebSocket (présence par sondage HTTP toutes les 30 s côté client — suffisant).
- « Joueurs récemment rencontrés » : déjà géré en LAN par l'autoload `Social` du jeu ;
  peut être relié au service plus tard.
