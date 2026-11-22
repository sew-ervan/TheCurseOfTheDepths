# The Curse of the Depths — Mise à jour « Donjon partagé & Le Reflet »

*Version Godot 4.7 — 2026*
*Conception, code et game design : Ervan34*

---

## 🤝 Multijoueur « Donjon partagé »

Refonte complète du coopératif vers un modèle **« solo à plusieurs »** : tous les joueurs explorent
**le même donjon généré**, salle par salle, côte à côte — exactement comme en solo, mais ensemble.
Plus simple, plus fun, plus stable. *(Un mode avec énigmes cross-salle est proposé en supplément.)*

- 2 à 4 joueurs en réseau local, tous dans la **salle courante partagée**.
- **Vrai donjon explorable** : la carte est **générée** (identique chez tous grâce à la graine
  partagée) — salles reliées par des **portes directionnelles**, types variés (combat, **trésor**,
  **défi**, **maudite**, boutique) et une **salle de boss** avec sa cinématique d'éveil (invulnérable
  le temps de l'intro : pas de mise à mort avant qu'il puisse agir) et sa barre de vie partagée.
- On **avance ensemble** : quand toute l'équipe se tient à une même porte, on passe à la salle
  voisine (les portes s'ouvrent une fois la salle nettoyée).
- Ennemis, projectiles et boss **synchronisés** (simulation autoritaire côté hôte).
- **À-terre / réanimation** entre alliés (2 s à proximité) ; défaite si toute l'équipe est à terre.
- Menu Multijoueur **réactivé**.

### Parité solo/coop (affixes, critiques, feedback)
- **Nombres de dégâts en coop** : les dégâts infligés aux ennemis (host-autoritaires)
  s'affichent désormais aussi chez **tous les clients** (nombre flottant identique, gros
  nombre orange « ! » sur critique, « BLOC » sur affixe Blindé) — avant, seul l'hôte les voyait.
- **Affixe Explosif en coop** : la détonation blesse réellement les joueurs proches (dégâts
  routés chez chaque propriétaire) et l'éclat s'affiche sur tous les postes — auparavant
  purement décoratif en réseau.
- **Affixe Vampirique en coop** : l'ennemi se soigne bien au contact (vol de vie appliqué
  côté hôte sur ses PV, cadencé) — l'effet ne fonctionnait qu'en solo.

### Équilibrage & robustesse coop
- **Mise à l'échelle des joueurs** : les ennemis (PV ×0,7+0,3·joueurs) et le boss (PV ×0,5+0,5·joueurs)
  deviennent plus **coriaces** à plusieurs — plutôt que « plus nombreux » (nombre d'ennemis
  volontairement modéré pour rester lisible).
- **Repos d'équipe** : tous les joueurs sont soignés à chaque salle nettoyée + relique offerte dans
  les salles trésor/défi/maudite.
- **Récompense de victoire** : de l'or de méta-progression à la victoire coopérative.
- **Durcissement** : RPC réseau (soin/téléport/dégâts/relique) restreints à l'hôte et bornés ;
  division de slimes et tirs d'ennemis correctement synchronisés.
- **Validation réseau** : synchro hôte↔client vérifiée (connexion, donjon généré identique,
  transitions de salle suivies par les clients, joueurs/ennemis/HUD/inventaire répliqués sans
  conflit).

## 🎨 Refonte visuelle (shaders & ambiance)

Grosse passe pour pousser le rendu vers un jeu 2D « premium », **100 % par shaders et code**
(tout basculable via les réglages *Shaders* / *Particules* / *Lumières dyn.*, pour rester fluide
partout) :

**Rendu & étalonnage**
- **Relief des sols et murs** : un shader éclaire les tuiles à partir de leur matière — fini la
  pierre plate, elle a de la profondeur.
- **Étalonnage par biome** : chaque monde a sa teinte cohérente (cavernes ambrées, glace bleutée,
  enfer rouge, éther violet, abysse sombre…), en post-traitement.
- **Vignette & grain cinématiques** : l'image est « étalonnée » comme une production commerciale.

**Éclairage & atmosphère**
- **Torche vacillante** qui projette de **vraies ombres portées** depuis les piliers et les murs.
- **Brume volumétrique 2D** sur les bords : de la profondeur et un décor vivant.
- **Particules d'ambiance par biome** : braises en enfer, neige sur la glace, spores dans l'abysse,
  poussière dans les cavernes.

**VFX de combat**
- **Dissolution des ennemis** : à la mort, l'ennemi se désagrège par blocs avec un liseré
  incandescent (shader), au lieu de disparaître d'un coup.
- **Onde de choc** : une distorsion de l'image se propage depuis les explosions et la **chute des
  boss** (qui se désagrègent aussi) — impact bien plus spectaculaire.

**Mise en scène & interface**
- **Bandes cinématographiques** (letterbox) pendant l'éveil des boss et le dialogue du Reflet.
- **Apparition en fondu** des menus (réglages, inventaire, classement) — interface plus moderne.

## 💥 Sensations & « juice »

- **Étincelles d'impact** : chaque projectile (joueur comme ennemi) projette une gerbe de
  particules quand il touche un ennemi ou un mur — les tirs « claquent » enfin.
- **Traînée de dash** : le dash laisse une **traînée d'images rémanentes** (surtout gratifiant
  pour l'Assassin).
- **Éclat de tir au canon** : un bref flash lumineux part du personnage à chaque tir.
- **Pop à l'impact** : les ennemis touchés ont un léger **rebond d'échelle** (en plus du flash
  rouge) — les coups se sentent mieux, solo comme en coop.

## 📜 Conformité & licences

- **Écran « Licences »** (depuis les Crédits) affichant les licences du moteur **Godot** et de ses
  composants tiers, en plus des attributions du jeu — comme l'exige la distribution d'un jeu Godot.
- **Renforcement réseau** : les scores échangés entre joueurs sont désormais bornés (anti-triche
  local sur le classement d'amis).

## ⚙️ Réglages modernes (listes déroulantes)

Refonte des réglages au standard des jeux actuels :
- **Mode d'affichage** (liste déroulante) : Fenêtré / Sans bordure / Plein écran (exclusif).
- **Résolution** (liste déroulante) : 1280×720 → 2560×1440, séparée du mode d'affichage.
- **FPS max**, **Particules**, **Éclairage** en listes déroulantes ; **VSync**, **Shaders**,
  **Lumières dynamiques** en interrupteurs.
- **Langue**, **Taille du texte** et **Daltonisme** en listes déroulantes.
- Les anciens réglages sont **migrés automatiquement** (aucune perte de préférences).

## 🏆 Classement dynamique & amis (codes d'ami)

- **Classement dynamique** à trois onglets : **Amis** (toi + tes amis, triés par score), **Perso**
  (l'historique de tes meilleures runs) et **Quotidien** (le défi du jour). Il se rafraîchit à chaque
  ouverture et à chaque fin de run.
- **Codes d'ami** : chaque joueur a un **code partageable** (« XXXX-XXXX »). On ajoute un ami en
  collant son code (bouton *Copier* pour partager le tien) et on gère sa **liste d'amis** (pseudo
  éditable, suppression).
- **Scores d'amis en réseau** : quand tu joues en LAN avec quelqu'un, vos meilleurs scores
  **s'échangent automatiquement** — la liste d'amis se remplit toute seule au fil des parties.
- **Prêt pour Steam** : toute la logique passe par une couche d'abstraction ; dès que l'intégration
  Steam sera branchée, le classement deviendra **mondial** sans rien changer au reste du jeu.

## 🌑 « Le Reflet » — le monde nocturne (fin de boucle)

À la **fin de la première boucle** (les 7 mondes vaincus une fois), le ciel se brise : un **monde
nocturne** s'ouvre, sans étoiles. En son centre t'attend **Le Reflet** — toi, ta propre classe,
corrompue. Le twist du jeu prend corps : *« Aucune malédiction ne t'a frappé. Tu ES la malédiction.
Et voilà qu'elle a un corps — le mien. Le tien. »*

- **Phase de dialogue ouverte** avant le combat : un échange où le Reflet te met face à ce que tu es
  devenu, avec un **choix libre** de réplique.
- **Combat en 3 phases** : le Reflet se bat comme un joueur poussé à l'extrême (volées visées, anneaux
  denses, échos invoqués, charges) — de plus en plus vite à chaque phase, avec une **réplique** à
  chaque bascule.
- **De plus en plus fort à CHAQUE boucle, jusqu'à l'impossible** : ses PV, ses dégâts et sa vitesse
  grimpent à chaque cycle complété. Le vaincre une fois ne suffira jamais.

## 🖥️ Parité d'interface solo ↔ multi

Objectif : **la même expérience en solo et en coop**, seule la difficulté (et les énigmes) changent.
Le donjon partagé affiche désormais **tout le HUD du solo** :

- **PV / or / clés / bombes / reliques** du joueur local, en continu (comme en solo).
- **Inventaire complet** (même touche) : stats, arme, objet actif, consommables, reliques — c'est
  **exactement le même écran** que le solo (code unique partagé, aucune divergence possible).
- **Minimap spatiale** (haut-droite) : la vraie carte du donjon exploré (brouillard sur l'inconnu,
  salles colorées par type), **identique au solo**.
- **Objet actif** (prêt / recharge), **vignette « PV bas »** pulsante et **flash rouge** de dégât.
- **Combo d'ÉQUIPE** : les éliminations de tous les joueurs alimentent un compteur commun ; au
  palier (tous les 10), **toute l'équipe** reçoit un petit soin et un bandeau s'affiche.

## ⚖️ Difficulté & énigmes selon le nombre de joueurs

- **Combat** : à plusieurs, les ennemis ne sont pas seulement plus coriaces (PV) — les **élites et
  affixes deviennent plus fréquents** (menaces plus variées) proportionnellement à la taille de
  l'équipe.
- **Énigmes (mode Énigmes)** : l'interdépendance **grandit avec l'équipe**. À 2, dépendance simple
  entre voisins ; à **3+**, les deux portes d'une salle dépendent de **deux coéquipiers différents**
  — la coordination requise s'élargit avec le nombre de joueurs.

## 🤝 Multijoueur — deux modes

Le menu Multijoueur propose désormais **deux modes** (choisis par l'hôte dans le salon, synchronisé) :
- **Donjon partagé** (défaut) : « solo à plusieurs » — tous ensemble, salle par salle, jusqu'au boss.
- **Énigmes (salles croisées)** : chacun sa salle, les leviers de l'un ouvrent les portes de l'autre —
  coordination obligatoire jusqu'au boss commun.

## ✨ Confort & « juice »

- **Pop-up de relique** : à l'acquisition, une carte affiche le nom et l'effet de la relique.
- **Flash de dégâts** : un bref éclair rouge aux bords de l'écran quand le joueur est touché.
- **Salles obscures** (monde 3+) : certaines salles normales sont assombries — atmosphère + la
  torche du joueur reprend de l'importance.
- **Salles embrumées** (monde 2+) : un voile de brume baisse le contraste et l'horizon visuel
  (exclusif avec « salle obscure »). Encore un peu plus de variété d'ambiance.
- **Nouvelles reliques** : *Ankh Régénérant* (régén lente pour toute classe) et *Bourse du
  Gredin* (+50 % d'or ramassé) — deux nouveaux butins de coffre/trésor.
- **Aimant à or attractif** : avec le déblocage Aimant, les pièces et cœurs proches **glissent
  désormais vers le joueur** (au lieu d'un simple ramassage à distance) — un feedback bien plus
  gratifiant.
- **Chute de boss cinématique** : un bref ralenti (slow-mo) souligne l'instant où le boss tombe.
- **Paliers de combo** : tous les 10 kills enchaînés, un petit bonus (léger soin, son marqué,
  pulsation du compteur) récompense l'agressivité maîtrisée — sans trivialiser (le soin reste
  modeste et le combo se brise si on est touché).

- **Invites adaptatives** : les touches affichées dans les prompts (interagir, objet actif, campement)
  suivent le **périphérique utilisé** — clavier (E, R…) ou manette (X, Y…).
- **Confirmation avant de quitter** le jeu (évite les sorties accidentelles, surtout à la manette).
- **Coups critiques** (enfin actifs !) : la chance de critique doublait… rien du tout — c'est corrigé.
  Un critique inflige le **double** de dégâts avec un **gros nombre orange « ! »** et un son marqué,
  sur les ennemis comme sur les boss (qui affichent désormais aussi leurs dégâts).
- **Télégraphe d'attaque** : les ennemis à distance marquent un bref temps de préparation (ils
  clignotent et se figent) avant de tirer — on peut réagir.
- **Fondu de transition** entre les salles en coop (plus de téléport sec).
- **Carte plein écran** (M) : vue d'ensemble du donjon exploré, salles colorées par type.

## ⚔️ Difficulté & variété

- **Affixes d'ennemis** : à partir du monde 2, un ennemi peut porter un trait spécial (halo coloré) —
  **Véloce** (bien plus rapide), **Blindé** (absorbe les premiers coups), **Explosif** (détone à sa
  mort, dégâts de zone), **Vampirique** (se soigne en frappant). La probabilité monte avec la
  profondeur et le New Game+. Combats plus variés et exigeants (solo et coop).
- **Combo de kills** : enchaîner des éliminations rapides fait monter un compteur (× croissant) qui
  s'affiche à l'écran ; se faire toucher le brise. Le meilleur combo est suivi dans les stats de run.
- **Boss enragé** : après un temps de combat, le boss vire au rouge et **accélère ses attaques et ses
  déplacements** — impossible de temporiser indéfiniment.
- **Énigme « Simon »** (salles trésor, monde 1+) : la relique peut être verrouillée derrière une
  séquence de dalles colorées à mémoriser puis reproduire. La longueur croît avec la profondeur.
- **Feedback de dégâts** : les dégâts subis par le joueur s'affichent (nombre rouge) — meilleure
  lecture des échanges.

## 🚀 Optimisation & stabilité

- **Profilage** : sur un scénario extrême (150 ennemis + 200 projectiles), le temps de calcul par
  image reste à ~3 ms (budget 60 fps = 16,6 ms). Le jeu est **léger et fluide**, y compris sur des
  configurations modestes.
- **Correction d'un crash coop** : les nouvelles étincelles d'impact pouvaient perturber la boucle
  de combat en réseau (effet visuel confondu avec un projectile) — corrigé à la source, avec une
  garde supplémentaire.
- **Nettoyage** au démarrage/fermeture d'une session réseau (plus de messages parasites) et
  suppression de code mort.

## 🐛 Corrections

- **Collisions du joueur revues** : le personnage utilisait une capsule verticale haute (peu
  adaptée à une vue de dessus, elle accrochait les coins des piliers et rendait le déplacement
  asymétrique). Il utilise désormais une **collision circulaire** — déplacement fluide et
  symétrique dans toutes les directions, cohérent avec les ennemis. *(Suite aux réglages de
  hitbox de dégâts déjà effectués : contact et tirs qui suivent la taille réelle des ennemis.)*
