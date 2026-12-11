# The Curse of the Depths — Patchnote du portage Godot

**Version Godot 4.7 — refonte complète (2026)**
*Conception, code et game design : Ervan34*

---

Cette version marque la **renaissance complète** de *The Curse of the Depths* : le jeu,
initialement écrit en C++/SFML, a été **entièrement reconstruit sous Godot 4.7**. Au-delà d'un
simple portage, c'est une refonte en profondeur qui apporte un mode **coopératif en réseau**, une
**méta-progression**, des dizaines de systèmes de jeu, une accessibilité complète et un immense
travail de finition. Voici le détail.

---

## ⚔️ Contenu solo

### Classes jouables (6)
Chaque classe a sa propre texture, ses statistiques et son style de jeu :

| Classe | Rôle | Signature |
|--------|------|-----------|
| **Guerrier** | Polyvalent robuste | Encaisse bien, idéal pour débuter |
| **Assassin** | Canon de verre mobile | Seul à avoir l'**esquive** (dash), gros critiques |
| **Mage** | Attaquant à distance | Tir dès le départ, très fragile |
| **Berserker** | Bruiser agressif | Gros dégâts de mêlée + **régénération** |
| **Rôdeur** | Archer mobile | **Volée de 3 flèches**, rapide |
| **Paladin** | Tank sacré | Grosse vie, armure ET régénération |

Toutes les classes ont été **rééquilibrées** pour que le jeu reste exigeant, et bénéficient de
**vraies textures pixel-art** différenciées (silhouettes uniques, pas de simples recolorations).

### Armes & objets
- **5 armes** : attaque de base, Fusil à pompe (éventail), Laser (rapide/précis), Boomerang
  (ricochets muraux), Perceur (traverse les ennemis). Les tirs du Rôdeur affichent désormais de
  **vraies flèches**.
- **4 objets actifs** (touche R) : Trousse de soin, Bouclier, Overdrive, Clignotement (téléport).
- **Reliques passives** cumulables (vitesse, PV, dégâts, critique, armure, multi-tir, vol de vie).
- **Bombes** (F) : explosion de zone, murs cassables menant à des **salles secrètes**.

### Exploration
- **7 mondes** aux biomes distincts, avec **rotation en New Game+**.
- Génération procédurale du donjon, **minimap**, éclairage dynamique.
- **Types de salles variés** : normale, trésor (relique au piédestal), pacte du diable
  (−PV max / +reliques), salle maudite (élites + récompense garantie), défi.
- **Pièges & dangers** : pics, poison (dégâts sur la durée), tourelles, pics mobiles, sols qui
  s'effondrent.
- **Ennemis élite** : plus costauds, plus rapides, plus gros, aura rouge pulsante, butin garanti.

### Ennemis & boss
- **7 types d'ennemis** (dont slimes divisibles, nécromancien, sorcier-mage).
- **6 boss** aux **patterns signature** (tir visé, anneaux, spirales, charges, deuxième forme…),
  chacun avec des **dialogues d'intro uniques** et des paliers de difficulté en NG+.
- Le combat de boss ne se déclenche plus automatiquement : il faut **défier le Gardien** (E), avec
  intro et barre de vie dédiée.

---

## 🌀 Systèmes de progression

- **Forgeron (méta-progression)** : améliorations permanentes de stats + **arbre de déblocages**
  à prérequis (bombes, aimant à or, esquive pour tous, critique, relique de départ, renaissance).
- **New Game+** : difficulté croissante, **modificateurs** cumulatifs par palier (rapides,
  coriaces, avares, plus d'élites…).
- **Le Twist** : dès le 2ᵉ cycle NG+, la nature du héros bascule — les ennemis le **fuient**, une
  aura de corruption l'entoure, et seul son reflet (le boss) ose l'affronter.
- **Run quotidienne** : graine du jour, scorée, avec **classement local**.
- **Succès** (8) avec bannière de déblocage.
- **Sauvegarde** de la run en cours ET de la méta-progression.

---

## 🤝 Coopératif en réseau (LAN)

Nouveauté majeure absente de la version d'origine :
- **2 à 4 joueurs** en réseau local (hébergement / rejoindre par IP, salon avec choix de classe
  et statut « prêt »).
- Architecture **hôte-autoritaire** (l'hôte simule, les clients interpolent) pour ennemis, boss et
  projectiles synchronisés.
- **Salles séparées par joueur** reliées par un couloir commun, avec **énigmes croisées** :
  chaque joueur ouvre les portes de son voisin via des interrupteurs.
- Mécaniques d'équipe : **à-terre / réanimation / portage** d'un allié, **tir ami** optionnel.
- **Robustesse** : anti-softlock à la déconnexion (leviers auto-tirés, réanimation annulée),
  message dédié si l'hôte quitte, menu pause qui ne fige pas la simulation partagée.
- **Correctif « donjon partagé »** : l'équipe n'est plus projetée dans la salle voisine dès son
  apparition (départ trop près de la porte sud) ni renvoyée en arrière en entrant dans une salle
  sûre aux portes ouvertes : une porte ne s'active qu'après que tout le monde s'en est éloigné.

---

## ♿ Accessibilité & confort

- **Localisation FR / EN complète** (menus, HUD, dialogues, lore).
- **Taille du texte** ajustable (85 → 140 %) sur tous les menus et le HUD.
- **Filtre daltonien** plein écran (protanopie / deutéranopie / tritanopie).
- **Vibration** manette (dégâts, explosions, réveil de boss) réglable.
- **Vignette « PV bas »** discrète, **assistance de visée** à la manette, **secousse d'écran** et
  **arrêt sur image** à l'impact (réglables).
- **Tutoriel** au premier campement (rejouable), **écran de stats de fin de run**.

---

## 🎛️ Interface & contrôles

- **HUD refait** : monde courant, objectif, objet équipé (R) avec état de recharge, barre de vie
  de boss, texte de combat flottant (dégâts / soins / or).
- **Inventaire détaillé** (TAB) : classe, statistiques colorées, équipement, reliques, et
  **descriptions d'armes/objets**.
- **Menus défilants** : forgeron, boutique, contrôles et réglages ne coupent plus les options,
  quelle que soit la taille du texte.
- **Manette entièrement configurable** (remap clavier ET manette), détection automatique du type
  de manette (Xbox / PlayStation / Nintendo) avec icône, **navigation manette** complète dans les
  menus.
- **Téléphone (Android)** : interface (menus, HUD, dialogues) tenue hors de l'encoche et de la barre
  gestuelle, boutons de menu à taille de doigt (48 dp), listes longues défilantes, 30 i/s dans les
  menus et en pause pour économiser la batterie ; on fait défiler forge, inventaire et réglages en
  glissant le doigt (même en partant d'un bouton).
- **HUD** : les lignes (salle, PV, objectif, objet) ne se chevauchent plus avec un texte agrandi ou un
  défi du jour affiché ; le compteur FPS passe en bas à gauche.

---

## 🔊 Audio

- **11 pistes** contextuelles (menu, hub, exploration, boss par monde, victoire, défaite) avec
  égalisation (moins d'agressivité dans les aigus, plus de basses).
- Effets sonores dédiés (attaque, impact, collecte, navigation de menu…).

---

## 🎨 Finitions récentes

- **Textures régénérées proprement en moteur** : pièces, caisses, clés, coffre (ouvert/fermé),
  portes (vertes franchissables / rouges bloquées), portails, statues du hub.
- **Sprites de personnages** basés sur du vrai pixel-art (classes avancées + monstre mage).
- **Hitbox rééquilibrées** : les dégâts au contact et les tirs suivent désormais la taille réelle
  des ennemis (les gros ennemis touchent avec tout leur corps, les projectiles ne touchent plus
  « dans le vide »), et les gros ennemis ne traversent plus les murs.
- Conservation du stuff (arme, objet, reliques, or, bombes) **entre les mondes**.
- Passe de **sécurité et de correction de bugs** sur l'ensemble du code.

---

## 🛠️ Mise à jour « Interface & correctifs » (décembre 2026)

- **Nouvelle interface de jeu** : barre de vie « 750 / 1 000 PV » animée (la perte s'efface en
  traînée, pulsation quand la vie est basse), médaillon de classe, ressources en icônes, effets
  actifs avec leur durée ; emplacements d'action (objet, bombe, esquive) avec recharge visible ;
  **barre de boss** avec repères de phase, phases en chiffres romains et alerte de rage ; en
  coopératif, **carte de chaque équipier** (vie, à terre, déconnecté, latence). Même interface en
  2D et en 3D, en solo et en coop ; elle ne masque ni les personnages, ni les portes, ni les zones
  d'attaque.
- **Bombes** entièrement animées : rebond, mèche, cercle d'avertissement à la portée exacte,
  explosion avec onde, éclats, fumée et brûlure au sol ; synchronisées en coop.
- **Mode coop « Énigmes »** repensé : leviers, herses et sceaux illustrés ; chaque levier et la
  herse qu'il ouvre partagent une couleur et une rune, avec le nom du joueur concerné ; objectif
  qui guide pas à pas ; alerte quand un équipier t'ouvre la voie.
- Correctifs : dialogues de boss qui se chevauchaient, mur secret inachevé, portail de fin de
  monde qui disparaissait, boutique (fermeture → pause, manette comprise), marchand traversable,
  portes invisibles en coop 3D, monde vide au lancement, chiffres de dégâts géants en 3D.

- Combat : attaque dirigée au clavier, bouclier (garde, parade parfaite), curseur caché en jeu.
- Boss : plusieurs formes à partir du monde 4, salle de boss toujours éloignée du départ.
- NG+ : cinq armes propres aux boucles, plafonds d'amélioration 10, 20, 30…
- Inventaire défilant par catégories ; retour de menu unique ; 3D plus vive (impacts, esquive, caméra) ; nouveaux sons.

---

## 🙏 Crédits

- **Conception, code et game design** : Ervan34
- **Musiques** : mintodog (OpenGameArt.org)
- **Graphismes personnages** : LuizMelo — *Tiny RPG Character Asset Pack* (itch.io)
- **Moteur** : Godot Engine 4.7

*Merci d'avoir plongé dans les profondeurs. La malédiction n'attend que vous.*
