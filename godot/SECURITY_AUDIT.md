# Audit sécurité & robustesse — The Curse of the Depths (Godot)

Passe de revue de fin de projet. Modèle de menace principal : **partie coop LAN**, où un
**client malveillant** peut envoyer des RPC forgés à l'hôte / aux autres joueurs. Second axe :
**robustesse** (fichiers de sauvegarde corrompus, valeurs hors plage) pour éviter les crashs.

## Failles réseau corrigées (RPC)

Le modèle est **hôte-autoritaire** : seul l'hôte (peer 1) doit piloter les dégâts et l'état de
jeu. Les RPC `@rpc("authority", …)` sont déjà protégés par Godot (l'appelant DOIT être l'autorité).
Le risque venait des `@rpc("any_peer", …)`, appelables par n'importe quel client.

| RPC | Avant | Après |
|-----|-------|-------|
| `Player.net_hit` | **tout client pouvait infliger des dégâts arbitraires à n'importe qui** (instakill) | n'accepte que l'hôte (sender ≤ 1) + **dégâts bornés** (0–500) |
| `Player.net_revive` | tout client pouvait relever n'importe qui | réservé à l'hôte |
| `Player.net_carried_pos` | tout client pouvait téléporter n'importe quel joueur | réservé au **porteur** réel (ou local) |
| `Player.net_set_carried_by` / `net_set_carrying` | état de portage falsifiable | réservé à l'hôte |
| `NetManager._register_me` / `_set_class_rpc` | classe/pseudo non bornés (classe hors plage = joueur à 0 PV ; pseudo géant) | **classe bornée** [0–5], **pseudo tronqué** (24 car.) |
| `CoopWorld.request_projectile` | dégâts/vitesse/rebonds contrôlés par le client, non bornés | **bornés** côté serveur (dmg ≤ 500, spd ≤ 2000, rebonds ≤ 8) |

Déjà sûrs (vérifiés) : `request_pull_lever` / `net_set_lever` / `net_collect_key` / `net_set_gates`
(index validés, boucles bornées par `mini`), `request_carry` (`get_node_or_null`, états vérifiés).

## Robustesse des sauvegardes

Les fichiers `settings.cfg` / `meta.cfg` (locaux) peuvent être corrompus ou édités à la main.
Un type ou un index invalide utilisé pour indexer un tableau planterait le jeu.

- **Réglages** : coercition de type (`int` / `float` / `bool`) + **bornes** sur tous les champs
  qui indexent des tableaux (résolution, FPS, daltonisme, taille du texte, langue, volumes) ;
  les dictionnaires de binds retombent sur `{}` si corrompus. *Validé par un test à config
  volontairement corrompue : aucune plantée, toutes les valeurs bornées.*
- **Méta-progression** : or/boucle max coercés en entiers ≥ 0 ; `unlocks` / `daily_scores` /
  `achievements` retombent sur `{}` si ce ne sont pas des dictionnaires ; niveaux d'upgrade ≥ 0.

## Chemins de crash vérifiés (OK)

- IA ennemie : cible `null` gérée, division par la distance protégée (`dist > 0`).
- Accès `[0]` / `pop_back` : tous précédés d'un test de vacuité.
- `gamepad_family` / `rumble` : `pads.is_empty()` vérifié avant `pads[0]`.
- Collisions de projectiles : arrêt net sur mur (requête ponctuelle physique), pas de traversée.

## Notes / hors périmètre

- **Migration d'hôte transparente** impossible en ENet client-serveur (le serveur EST parti) :
  géré proprement par un retour au menu avec message dédié.
- Un **client malveillant** reste limité au périmètre d'une partie LAN qu'il a rejointe (pas
  d'exécution de code distante : les RPC n'appellent que des méthodes déclarées `@rpc`). Le
  durcissement ci-dessus empêche le grief (dégâts/téléport) et les plantées par données forgées.
