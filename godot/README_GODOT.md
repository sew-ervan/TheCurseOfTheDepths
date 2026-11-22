# The Curse of the Depths — version Godot 4.7 (portage en cours)

Portage du jeu C++/SFML (`../src`) vers Godot 4.7. Ce dossier est un projet Godot
autonome ; ouvre-le avec l'éditeur (`project.godot`).

## Lancer
- Éditeur : ouvrir `godot/project.godot`, puis F5 (ou bouton ▶).
- Ligne de commande : `Godot_v4.7-stable_win64.exe --path godot`

## Contrôles (identiques au C++)
ZQSD / flèches / WASD = déplacement · Espace = dash (Assassin) · clic gauche =
mêlée · clic droit = tir (Mage) · E = interagir · Échap = pause.

## Architecture (correspondance avec le C++)
| C++ (`src/`)            | Godot (`godot/`)                     |
|-------------------------|--------------------------------------|
| `Game` (state + boucle) | `autoload/GameData.gd` + `scripts/Main.gd` |
| `Player`                | `scenes/Player.tscn` + `scripts/Player.gd` |
| `Enemy` / `Boss`        | `scenes/enemies/Enemy.tscn` + `scripts/Enemy.gd` |
| `Room`                  | `scenes/Room.tscn` + `scripts/Room.gd` |
| `WorldGenerator`        | `scripts/WorldGenerator.gd`          |
| `Projectile`            | `scenes/Projectile.tscn` + `scripts/Projectile.gd` |
| keybinds `InputAction`  | `InputMap` créé au runtime dans `GameData` |

## Flux d'écrans
`Main.gd` = machine à états : Menu → Difficulté → Hub → Donjon → Mort/Victoire.
- Hub (`Hub.tscn`) : 3 statues (E pour choisir Guerrier/Assassin/Mage) + porte (E pour descendre).
- Donjon (`World.tscn`) : une run ; boss vaincu → Victoire → monde suivant (NG+ via `loop_count`).
- Échap = pause. Menus construits en code (process_mode ALWAYS pour marcher en pause).

## État du portage
FAIT :
- Tranche verticale jouable : déplacement 8 dir, dash Assassin, mêlée, tir Mage, stats classes.
- Génération de monde fidèle (marche aléatoire + salles spéciales + portes).
- Salles : sol/murs avec ouvertures, apparition d'ennemis, passage de salle.
- 3 ennemis (Chaser/Walker/Shooter), dégâts mêlée & projectiles, PV/armure.
- Front-end : menu, choix difficulté, hub + choix de classe aux statues, écrans mort/victoire, pause.
- 6 boss (`Boss.gd`, étend Enemy) : stats par monde, 2 phases, salve circulaire, invocation
  (Liche/Aetherax), forme finale du Créateur. Dialogues (lore final) affichés à l'entrée.
- Ennemis complets : Chaser, Walker, Shooter, Kamikaze, Slime (+division), Necromancer
  (invoque), Sorcerer (tir empoisonné). Pool d'apparition élargi aux mondes profonds.
- Portes : déclenchement front montant + grilles physiques verrouillant les salles non
  nettoyées (corrige la boucle infinie « on retourne toujours dans la même salle »).
- Butin : caisses (cassables au corps-à-corps), coffres (E → arme/objet/or), pièces & cœurs
  ramassables, drops d'ennemis/boss. Armes (fusil/laser/boomerang) et objets actifs (R).
- Marchand (salles boutique) : boutique en overlay pour acheter soin/armes/objets avec l'or.
- Réglages (menu) : sliders Musique/SFX + plein écran, sauvegardés (`user://settings.cfg`).
- Musique de fond selon le contexte (menu/hub = music_1, monde = music_2, boss = music_boss).
- Sauvegarde méta (`user://meta.cfg`) : or accumulé + boucle max, cumulés en fin de run,
  affichés au menu principal.
- Minimap (haut-droite) : salle actuelle (blanc), visitées (gris), boutique (jaune), boss (rouge).
- Polish visuel : sols/murs texturés procéduraux (tuile générée par biome, mise en cache),
  vignette d'ambiance, particules de mort (ennemis & boss).
- Audio EQ natif : bus « Music » avec AudioEffectEQ10 (basses boostées / aigus atténués →
  règle le « son qui casse les oreilles ») ; volumes pilotés par bus (Music/SFX).
- Forgeron (hub) : améliorations PERMANENTES (Vitalité/Puissance/Armure/Célérité) achetées
  avec l'or méta, appliquées au joueur à chaque run. Sauvegardées dans meta.cfg.
- Réglages : Langue FR/EN (bascule) + remap clavier (Contrôles : clic sur une action puis
  une touche). Persistés dans settings.cfg.
- Sauvegarde de RUN (run.cfg) : auto-save à chaque salle ; « Reprendre la partie » au menu
  régénère le monde (même graine) + restaure salles nettoyées/visitées + stats joueur.
- Éclairage dynamique : ambiance sombre (CanvasModulate) + torche portée par le joueur (PointLight2D).
- SFX branchés sur le bus SFX : attaque, coup, ramassage, mort, victoire.
- Manette : stick gauche/croix = déplacement, boutons = actions, stick droit = visée
  (twin-stick). Le remap clavier préserve les mappings manette.

- Multijoueur coop LAN — **Phase 1 TERMINÉE** : `NetManager` (héberger/rejoindre par IP),
  menu Multijoueur → Salon (classes + prêt), `CoopWorld` (arène partagée). Joueurs + ennemis +
  projectiles synchronisés (hôte-autoritaire), mêlée & tirs résolus par l'hôte, contact côté
  client, difficulté auto (3 + 2×joueurs). Le Mage joue en coop. Voir `MULTIPLAYER_DESIGN.md`.

- Multijoueur Phase 2 FAITE : salles séparées (salles juxtaposées, salle déduite de x) +
  caméra par joueur + ennemis/ciblage par salle. `CoopWorld` bâtit N salles, 1 joueur + 5 ennemis chacune.
- Multijoueur Phase 3 FAITE (cœur Triforce Heroes) : levier de ta salle ouvre la PORTE du
  voisin, clés partagées (compteur d'équipe), objectif coop (tous à leur zone verte = victoire).
  Tout host-autoritaire et synchronisé.

- Multijoueur Phase 4 COMPLÈTE : salle de boss commune (les joueurs convergent, boss synchronisé,
  vaincu = victoire coop → menu) ; à-terre + réanimation par un allié ; porter un allié ;
  défaite d'équipe ; tir ami On/Off (option de salon). Caméra qui suit le changement de salle.
- Multijoueur Phase 5 : **3-4 joueurs validés** (tests headless 3 et 4 instances). Lobbies **Steam** :
  guide d'intégration prêt (`STEAM_INTEGRATION.md`) — à brancher côté user (GodotSteam + App ID).

- Coop : **génération de donjon branchée** (WorldGenerator + graine de session → mêmes salles
  partout, noms réels par salle, pool d'ennemis élargi par monde, boss du monde courant) ;
  **projectiles ennemis + boss synchronisés** (tireurs/sorciers/boss jouables en coop).

Le multijoueur coop est fonctionnellement complet en LAN et prêt pour Steam.

## Classes (5)
Guerrier (tank mêlée), Assassin (rapide + dash), Mage (distance), **Berserker** (bruiser :
gros dégâts + régénération passive), **Rôdeur** (archer : volée de 3 flèches, mobile).
Choix : statues du hub (solo) ou salon (coop). NB : Berserker/Rôdeur = sprites placeholder + teinte.

## Objectif (solo)
Panneau HUD dynamique : Explore (compteur salles) → Rejoins la salle du Gardien (rouge sur la
carte) → Affronte le Gardien → Monde vaincu. Guide le joueur vers le boss.

## Level design & mondes
- Salles enrichies : **piliers/obstacles** (4 dispositions) qui forcent la navigation +
  **pièges à pics** (dégâts au contact). Déterministe par salle (même graine).
- **7 mondes** en rotation NG+ (ajout du 7e : L'Abysse, boss « L'Ombre Primordiale »).
- Intros de boss : chaque Gardien montre son intro unique à la 1re descente, puis des
  répliques New Game+ aux cycles suivants (jusqu'au twist « tu es la malédiction »).
- Sprites Berserker/Rôdeur : placeholders + teinte ; déposer `player_berserker.png` /
  `player_ranger.png` dans `assets/textures/` pour les remplacer (chargement auto).

À FAIRE (optionnel) :
- Brancher le transport Steam (suivre `STEAM_INTEGRATION.md`, côté user, quand les fonds le permettront).
- (Mobile mis de côté sur choix du user.)
