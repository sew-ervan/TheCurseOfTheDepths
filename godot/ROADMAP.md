# The Curse of the Depths — Roadmap (Godot)

Récap de ce qui est **fait**, ce qui **reste**, et les **idées bonus**. (MAJ 2026-07)

## ✅ Fait
Solo : 5 classes (Guerrier/Assassin/Mage/Berserker/Rôdeur), 7 mondes (rotation NG+),
génération de donjon, 7 ennemis + 6/7 boss + dialogues (intros uniques + paliers NG+),
butin (caisses/coffres/pièces/cœurs), marchand, forgeron (upgrades méta), **reliques passives**,
armes (fusil/laser/boomerang) + objets actifs, réglages (audio/vidéo/remap/FR-EN),
sauvegarde (run + méta), minimap, éclairage, **audio par contexte** (boss/monde/menu/victoire/défaite,
+ EQ), système d'objectif, level design (piliers/pièges), crédits.
Coop LAN : Phases 1-5 (2-4 joueurs, salles séparées, boss commun, à-terre/revive/portage/tir ami,
génération de donjon, projectiles ennemis/boss synchronisés). Steam = câblé, non intégré.

## 🔧 Reste — faisable tout de suite (sans asset)
- ✅ Bombes (F) → explosion de zone (dégâts + auto-dégât), murs cassables, salles secrètes → coffre. FAIT.
- ✅ #1 Types de salles : DevilDeal (pacte : -PV/+reliques), Cursed (élite+récompense), Treasure (piédestal relique), Challenge (récompense). FAIT.
- ✅ #2 Hazards : poison (DoT), tourelles (tir), pics mobiles (on/off), sol qui s'effondre. FAIT.
- ✅ #3 Ennemis élite : +120% PV / +50% dégât / +15% vitesse / +30% taille, aura rouge pulsante, butin garanti. Chance montante (profondeur/NG+, plafond 25%) en salles normales/défi ; imposés en salle maudite ; répliqués en coop. FAIT.
- ✅ #4 Menu pause coop (n'immobilise pas la simulation partagée, quitte proprement) + navigation manette : focus initial sur tous les menus, surlignage du bouton focalisé, survol souris = focus. Réglages accessibles depuis la pause avec retour contextuel. FAIT.
- ✅ #5 Onboarding (écran de commandes au 1er campement, persisté `tutorial_seen`, rejouable via Réglages) + écran de stats de fin de run (monde/NG+, kills+élites, salles, or, dégâts subis, temps ; suivi dans GameData.run_stats). FAIT.
- ✅ #6 Localisation FR/EN complète (gameplay) : HUD, toasts coffre/relique/pacte, boutique, noms de salles (types + biome/préfixe procéduraux), textes coop, et intros de boss (lore traduit, twist « You are the curse » préservé). FAIT.
- ✅ #7 Équilibrage + patterns de boss variés : correction majeure du scaling NG+ des boss (était ×1.4 PAR monde = exponentiel dès la 1re descente ; désormais ×1.4 par PALIER NG+). Patterns signature par boss (visé/anneau/spirale/double anneau/charge/2ᵉ forme). Textures projectile SFML réintégrées (spritesheet orbe, blend additif). FAIT. (Fine-tuning classes/économie laissé au playtest.)
- 🟡 #8 Coop robustesse : anti-softlock sur déconnexion (levier auto-tiré → porte du voisin ouverte, réanimation annulée, perso figé retiré) + message dédié « hôte parti » + visée manette. FAIT & validé (2 instances). RESTE (gros chantier, reporté) : drop-in mid-donjon (incompatible avec le layout salle-par-joueur figé au départ) et migration d'hôte transparente (impossible en ENet client-serveur sans refonte).
- ✅ **Export builds Godot (Win/Linux)** : `export_presets.cfg` (presets « Windows Desktop » +
  « Linux », PCK embarqué = fichier unique) ; templates 4.7 installés ; builds générés dans
  `dist/windows/The Curse of the Depths.exe` et `dist/linux/The Curse of the Depths.x86_64`
  (ignorés par git). Rebuild : `Godot --headless --export-release "Windows Desktop" "../dist/windows/The Curse of the Depths.exe"`
  (idem « Linux »). Build Windows testé (démarre proprement). RESTE : **packaging itch.io** (butler
  + identifiants côté user).

## 🎨 Reste — bloqué par de l'art (câblage prêt)
- ✅ Sprites Berserker/Rôdeur/Paladin + monstre mage (Sorcier) : basés sur du VRAI
  pixel-art (pack gratuit « Tiny RPG Character Asset Pack » de LuizMelo, Soldier & Orc).
  Sprites recadrés/mis au format 32×32 du jeu et différenciés par accessoire de
  silhouette (Berserker = cornes, Rôdeur = arc+flèche, Paladin = halo doré) + teinte.
  Sorcier = Orc (bâton-cristal + étincelles arcanes). Attribution ajoutée à CREDITS.txt.
  Statues du hub + forgeron + feu de camp = vraies textures. Classes rééquilibrées. FAIT.
- (Optionnel) full anim states (idle/attack/hurt/death du pack) ; tilesets sol/mur,
  icônes reliques/objets.

## 💸 Bloqué par des fonds
- Intégration Steam (lobbies online) — voir STEAM_INTEGRATION.md (GodotSteam + App ID).

## 💎 Améliorations confort (retours user)
- [x] Barre de vie de boss ; réveil de boss ressenti (secousse + vibration + son).
- [x] Vibration manette (dégâts, explosions, réveil boss) + réglage On/Off.
- [x] Vignette rouge « PV bas » (pulsante, discrète, bords seulement).
- [x] Assistance de visée à la manette (biais vers l'ennemi le plus proche dans l'axe).
- [x] Son de navigation de menu ; « Recommencer la run » dans la pause (solo).
- [x] Fondu de transition entre salles ; feedback « Salle nettoyée » (son + toast) ; poussière d'ambiance.
- [x] HUD : monde courant (Monde N/7 — biome), objet équipé (R) + recharge.

## 🐛 Polish & correctifs demandés (retours user, 2026-07)
- [x] Manette **configurable** : colonne manette dans l'écran Contrôles (remap boutons + persistance).
- [x] Textures pièces/caisses/clé **régénérées proprement en moteur** (nettes, comme les cœurs).
- [x] **Explication approfondie des classes** : panneau contextuel au campement (près des statues).
- [x] Parité SFML : **texte de combat flottant** (dégâts, +or, +soin) + **bandit manchot** (casino, salle boutique) portés.
- [x] **Coffre** : 2 frames (fermé/ouvert) → n'affiche plus les 2 ; passe au sprite ouvert à l'ouverture.
- [x] **Portes de salle** style SFML : barreaux ROUGES si bloquée, marqueur VERT au seuil si franchissable.
- [x] **Boss** : Boss_1/2 (spritesheets 8×4 fond noir) → extraction d'1 frame propre (fond retiré) ; boss 3-6 = portraits.
- [x] **Stuff conservé entre les mondes** (reliques/arme/objet/bombes/or) + **porte du spawn** (hub) remise à une taille propre + halo vert.
- [x] **Inventaire (TAB)** refait : panneau détaillé (classe+rôle, grille de stats colorée
  PV/or/dégâts/vitesse/armure/crit, équipement avec état objet actif ✓prêt/recharge,
  consommables, liste des reliques + effets). Fermeture qui marche EN PAUSE via Shortcut
  (TAB/Échap/Select) — avant, seul le bouton Fermer marchait.
- [x] **Sélection menu à la manette (PS4 & co)** : les actions `ui_*` de Godot ne recevaient
  la manette que par défaut (fragile) → le gameplay marchait mais « Sélectionner »/remap non.
  `GameData._setup_ui_nav()` (ré)ajoute explicitement, sans doublon, valider=Croix(A), annuler=Rond(B),
  directions=croix+stick gauche. + `Main` passé en `PROCESS_MODE_ALWAYS` : la capture de remap
  (`Main._input`) était morte quand l'arbre est en pause (Contrôles ouverts depuis la pause en jeu).
- [x] **Manette Switch 2 / récentes** : injection d'un mapping SDL best-effort par GUID
  (`_ensure_joy_mappings` dans GameData) pour les manettes Nintendo absentes de la base
  interne de Godot 4.7 → navigation menus + remap redeviennent possibles. Inventaire=Select,
  bombe=B ajoutés. LIMITE : la boucle de reconnexion Bluetooth (poignée de main HID) est
  côté moteur/SDL, non corrigeable en jeu → contournement = shim XInput (Steam Input / BetterJoy).
- [x] **HUD défilants** (options coupées corrigées) : helper `GameData.build_menu_panel`
  (panneau stylé, titre + Fermer fixes, ScrollContainer plafonné à l'écran + `follow_focus`
  manette). Appliqué au **forgeron**, à la **boutique**, aux **contrôles** et aux **réglages**
  (débordaient surtout en gros texte / daltonisme).
- [x] **Explications d'armes/objets** : `weapon_desc`/`item_desc` (FR/EN) affichées dans
  l'inventaire (pleine largeur) + infobulles au survol dans la boutique + fiche `GAMEPLAY_REFERENCE.md`.
- [x] **Hitbox / collisions** : la détection de dégâts est manuelle par distance ; plusieurs
  rayons étaient FIXES et ne suivaient pas la taille des ennemis. Corrigés : dégâts au CONTACT
  ennemi→joueur (solo & coop) via `Enemy.contact_dist()` = 18 + 15·_scale (base inchangée à 48,
  mais gros slime 60, petit 39, élite 57) → un gros ennemi touche désormais avec tout son corps ;
  tir ennemi→joueur resserré 40→30 px (rayon joueur+projectile ; avant on était touché sans
  chevauchement visible) ; forme de collision murale des ennemis échelonnée (`$Collision.scale`,
  vers le haut seulement) → les gros ennemis ne traversent plus les murs. Tirs joueur→ennemi et
  mêlée utilisaient déjà `get_bounds()` (échelonné) = OK.
- [x] **Patchnote complet** du portage : `godot/PATCHNOTE.md` (FR, crédité Ervan34).
- [x] **Audit sécurité + robustesse** (voir SECURITY_AUDIT.md) : failles RPC coop colmatées
  (net_hit hôte-seul + dégâts bornés, revive/carry restreints à l'hôte/porteur, classe/pseudo/
  projectiles bornés côté serveur) ; sauvegardes (réglages + méta) durcies contre la corruption
  (coercition de type + bornes, validées par test config corrompue). Chemins de crash vérifiés
  (null-deref IA, division, accès tableau, index RPC).
- [x] **Cinématique d'entrée de boss** : à l'activation (défi du Gardien), le boss joue une
  animation d'éveil (surgit + grossit avec rebond + rugissement/tremblement, ~2.6 s) pendant
  laquelle il est INVULNÉRABLE. Le boss dormant l'est aussi désormais → impossible de le tuer
  avant qu'il puisse riposter (`Boss._in_intro`/`start_intro`/`_intro_anim`, garde dans `take_damage`).
- [x] **Multijoueur temporairement désactivé** : le bouton du menu affiche « arrive dans une
  prochaine mise à jour » (`_show_multiplayer_soon`) au lieu d'ouvrir Héberger/Rejoindre. Tout le
  code coop reste en place (rebrancher `_show_multiplayer` pour réactiver).
- [~] **Régler tous les bugs** — passe de revue principale faite ; poursuivre au fil du playtest.

## ✨ Idées bonus (nouveaux systèmes)
- ✅ #9 Arbre de déblocages au forgeron (6 perks à prérequis : bombes/aimant/esquive/crit/relique/renaissance) ; run quotidienne (graine du jour, scorée) + classement local (12 jours) ; modificateurs NG+ (swift/tough/scarce/elites/greed, 1 de plus par palier). FAIT.
- ✅ #10 Companion (familier : allié qui frappe, débloqué au forgeron) ; +classe Paladin (tank régénérant) ; +arme Perceur (perforant) + objet Clignotement (téléport) ; succès locaux (8, toast + écran, câblage Steam préparé). FAIT.
- ✅ #12 Coop approfondi : couloir à 2 CHAMBRES par joueur (2 portes internes) ouvertes par les interrupteurs correspondants du voisin → coordination cross-salle en plusieurs étapes. FAIT.
- ✅ #13 Accessibilité : taille du texte (85/100/120/140%) appliquée aux menus + HUD ; filtre daltonien plein écran (protanopie/deutéranopie/tritanopie, shader). FAIT.
- ✅ Inventaire (TAB) : panneau récap (classe, PV/or, arme, objet, bombes/clés, reliques) ; bouton Fermer. Textures dédiées Sorcier/Nécromancien câblées (repli sorcerer.png/necromancer.png). Portail de fin de boss : E pour descendre au monde suivant (plus d'enchaînement auto). FAIT.
- 🟡 #11 Twist « tu es la malédiction » : COMMENCÉ. Dès le 2e cycle NG+ (`is_curse_cycle`), les ennemis FUIENT le joueur et n'osent plus l'attaquer (seul le boss = ton reflet combat), le joueur est corrompu (aura sombre + teinte violette), et une bannière de révélation s'affiche à l'entrée. À approfondir (issue finale, corruption des salles…).
- Coop approfondi : navigation multi-salles par joueur, énigmes cross-salle riches.
- Accessibilité (taille texte, daltonisme…).
