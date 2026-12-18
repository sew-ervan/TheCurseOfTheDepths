# Checklist de validation EN JEU (tâches 🟡 de la ROADMAP)

Ces tâches sont **implémentées et testées en headless**. Il reste à les **jouer** pour les clore.
Les durées et TTK cités dans la ROADMAP sont des **estimations (sim)** : c'est ton ressenti en
partie réelle qui tranche. Coche une case seulement si tu l'as vue en jeu.

## Raccourcis de test (build debug uniquement)

Lance le jeu **depuis l'éditeur Godot** (F5) ou un **export debug**. Au menu principal, appuie
sur **F10**. Tu arrives sur l'écran « DEV — accès direct ». Clique sur une ligne pour faire défiler
ses valeurs :

| Réglage | Valeurs |
|---------|---------|
| Classe | les 6 classes |
| Monde | 1 à 7 |
| Cycle | 1re descente, NG+1, NG+2 (cycle-malédiction), NG+3 |
| Équipement | **nu** · **moyen** (forge à moitié + 2 reliques) · **max** (forge au plafond + crit + 6 reliques) |
| Arme | de base, fusil à pompe, laser, boomerang, perceur |
| Difficulté | facile, normal, difficile |

Ensuite, quatre lancements possibles : **▶ Début du monde**, **▶ Devant le boss** (tu apparais à
l'entrée de la salle du boss, les autres salles restent accessibles), **▶ Le Reflet** (au moins NG+1),
**▶ Écran de fin « LA BOUCLE »** (aperçu direct de la fin du cycle-malédiction).

## Correctifs de la passe bugs (à confirmer en jeu)
- [ ] Passer du monde 1 au monde 3 avec le perk « relique » : le nombre de reliques n'augmente
      que de ce que tu ramasses (plus de reliques gratuites à chaque monde).
- [ ] Quitter en pleine run avec des reliques/bombes, relancer, « Reprendre » : elles sont toujours là.
- [ ] Coop LAN (2 instances) : le client voit bien « GARDE » et « DÉSESPOIR » sur les boss finaux.
      (La transmission réseau est déjà vérifiée automatiquement par `tools/test_coop_net.gd` ;
      reste le ressenti : est-ce lisible pour l'invité en plein combat ?)

**Tes sauvegardes ne sont pas touchées.** Pendant une run de test, rien n'est écrit : ni la méta
(or, forge, succès, stats), ni la run reprenable, ni le classement. Au retour au menu principal,
tout l'état réel est rechargé (y compris le monde/cycle de ta vraie partie). Ces raccourcis
n'existent pas dans un export **release** (celui que tu distribuerais). Vérifié par
`tools/test_devjump.gd` (fichiers de sauvegarde identiques octet pour octet avant/après).

---

## P1 — Salle bloquée (mondes 3+, nécromancien)
Le nécromancien n'apparaît qu'à partir du **monde 3**.
- [ ] Solo, monde 3, début du monde : nettoyer plusieurs salles avec nécromancien. Les portes
      s'ouvrent à chaque fois, même quand il se téléporte près d'un mur ou invoque des sbires.
- [ ] Même chose au monde 4 et au monde 6 (2-3 runs différentes = graines différentes).
- [ ] Coop (si tu réactives le multijoueur) : idem, aucune salle ne reste verrouillée.
- Attendu : aucun ennemi « hors écran » qui empêche la salle de se nettoyer.

## P2 — Boss : résistance + garde + désespoir
Lancer **▶ Devant le boss**, équipement **max**, puis **moyen**.
- [ ] Monde 1-4, plusieurs classes : combats qui durent sans s'éterniser (cible sim : 8 à 19 s
      en équipement max). Note le temps réel si possible.
- [ ] Monde 6 (Le Créateur) et 7 (L'Ombre) : à partir de la phase 2, halo bleu + « GARDE »
      bien lisible ; tu comprends qu'il faut frapper pendant les ouvertures.
- [ ] Les ouvertures te semblent assez longues (2,4 s en phase 2, 1,7 s en phase 3).
- [ ] Sous 15 % de PV : patterns nettement plus denses, garde coupée → final tendu mais juste.
- [ ] Le boss final reste tuable en équipement **moyen** (pas de mur infranchissable).
- [ ] Impossible de tuer un boss final « en quelques secondes » en équipement **max** (cible sim : 40 à 68 s).
- [ ] Le Reflet (**▶ Le Reflet**) : même logique de garde ; combat long mais pas un sac à PV.

## P3 — Plafonds de stats
Équipement **max**, plusieurs classes.
- [ ] L'Assassin (crit élevé) ne critique pas à chaque coup (plafond 60 %).
- [ ] La vitesse reste contrôlable avec Bottes d'Hermès + forge max (plafond 360).
- [ ] Au forgeron (vraie partie), une stat au maximum affiche « MAX » et refuse l'achat.
- [ ] La progression reste exigeante : en équipement **nu**, le monde 5+ est difficile.

## P4 — Armes
**▶ Début du monde**, monde 3-5, change l'arme à chaque essai.
- [ ] Le fusil à pompe reste satisfaisant au contact sans écraser les autres armes.
- [ ] Laser, perceur et boomerang ont chacun un usage où ils sont le meilleur choix.
- [ ] Œil Multiple (inclus dans l'équipement max) : tirs latéraux visibles sur chaque arme ;
      un 2ᵉ exemplaire (coffre) élargit l'éventail.
- [ ] Objets actifs (boutique) : Overdrive, Bouclier, Trousse et Clignotement ont un effet clair.

## P5 — Résistance des monstres
- [ ] Monde 1 : plus de one-shot, mais le nettoyage reste rapide.
- [ ] Monde 5-7 : les hordes tiennent un peu plus longtemps sans devenir pénibles.
- [ ] Élites (aura rouge) : nettement plus costauds, toujours abordables.
- [ ] Coop : les PV multipliés par le nombre de joueurs restent équilibrés.

## #11 — Twist « tu es la malédiction »
Cycle **NG+2**, **▶ Début du monde**, monde 1.
- [ ] Bannière de révélation à l'entrée ; les ennemis fuient et n'attaquent plus.
- [ ] L'ambiance vire au violet de plus en plus sombre au fil des salles (corruption).
- [ ] Les créatures rattrapées sont dévorées au contact (popup + petit soin) et la salle se nettoie.
- [ ] Le sous-texte de la bannière s'intensifie d'un monde à l'autre (essaie le monde 4 puis 7).
- [ ] Monde 7 en NG+2, boss vaincu : écran de fin dédié « LA BOUCLE » (aperçu direct : F10 →
      « ▶ Écran de fin »). Le texte se révèle à un rythme lisible (~17 s), un appui affiche tout,
      « Affronter ton reflet » mène au Reflet, « Menu principal » ramène au menu. Le compteur de
      créatures dévorées correspond à ta partie. Essaie aussi en anglais.

## #8 — Coop robustesse (2 instances)
- [x] Déconnexion d'un client en pleine salle : pas de softlock (levier auto, porte du voisin ouverte).
      → vérifié automatiquement en réseau réel (`tools/test_coop_drop.gd`, départ propre ET processus tué).
- [x] Départ de l'hôte : message « hôte parti » et retour propre au menu. → idem (`host_leave`).
- [ ] (Optionnel, vrai LAN entre 2 PC) débrancher le câble / couper le Wi-Fi de l'invité : la porte
      s'ouvre chez l'hôte en ~10 s.

## Cohérence de run (2026-12-10)
- [ ] Mourir au monde 3 → « Retour au campement » → la descente repart bien du **monde 1**, sans stuff.
- [ ] Pause → « Recommencer la run » : une confirmation s'affiche ; « Retour » ne perd rien ;
      « Oui » repart du monde 1.
- [ ] Cycle-malédiction : quitter vers le menu puis « Reprendre » → la salle reste aussi violette.
- [ ] Vitesse ou crit au plafond : ces reliques ne tombent plus (coffres, boss, autel).

---
Quand un bloc est entièrement coché, passe la tâche en ✅ dans `ROADMAP.md` (ou signale-moi les
écarts : chaque retour chiffré, comme « boss 6 tué en 25 s avec le Berserker max », me permet
d'ajuster précisément).

## NEXT Mode 3D — Phase 0 (2026-12-10)
- [ ] Réglages › Vidéo › Rendu = NEXT, puis F10 → monde 1 → « devant le boss » : l'arène 3D apparaît,
      le HUD reste lisible ; repasser en OG en pause → retour 2D immédiat.
- [ ] Duel complet contre le Roi Gobelin en NEXT : déplacements fidèles, frappe de massue visible,
      zones de danger au sol lisibles, projectiles visibles, victoire normale.
- [ ] Hors salle du boss (et pour les autres boss) : rendu OG strictement inchangé.

## Mobile / tactile (2026-12-10) — sur PC : Réglages › Gameplay › Commandes tactiles = Activées
- [ ] Joystick flottant (moitié gauche) : déplacement fluide, analogique.
- [ ] Pad d'attaque : tap = frappe vers l'ennemi le plus proche ; glisser = viser.
- [ ] Esquive / objet / bombe / interaction / pause / carte : chacun déclenche la bonne action.
- [ ] Éditeur de disposition : déplacer, agrandir, opacité, réinitialiser ; conservé après relance.
- [ ] Commandes masquées dans les menus et la pause ; aucune attaque « fantôme » en touchant un bouton.
- [ ] (Appareil Android) mise en arrière-plan → pause + run reprenable ; bouton Retour = pause.
- [ ] (Appareil Android à encoche) menus, HUD, dialogues et popups entièrement HORS de l'encoche et de la
      barre gestuelle ; fondu de salle / bandes ciné / filtre daltonien couvrent bien tout l'écran.
- [ ] (Appareil Android) boutons de menu confortables au doigt ; une liste longue défile au doigt.
- [ ] (Appareil Android) avec le compteur FPS : 30 au menu / en pause, la limite réglée en jeu.
- [ ] NEXT : chiffres de dégâts 3D lisibles (et masqués si l'option « chiffres de dégâts » est coupée).
- [ ] NEXT : F10 → monde 2 → boss : le Roi Liche 3D flotte, son cercle runique s'intensifie en désespoir.
- [ ] Transfert : Réglages › Gameplay › Transférer → « Copier mon code » sur une machine, « Coller un
      code » sur l'autre → or/forge/succès identiques ; un code abîmé est refusé sans rien perdre.
- [ ] NEXT : F10 → monde 3 → Reine Démoniaque 3D (ailes qui battent, repliées en garde) ; monde 4 →
      Roi Golem 3D (pas lourds, fissures qui s'embrasent en désespoir).
- [ ] NEXT : F10 → monde 5 → Aetherax 3D (orbes + anneau en orbite, s'emballent en désespoir) ;
      monde 6 → Le Créateur 3D (auréole qui tourne, lévitation).
- [ ] NEXT : monde 7 → L'Ombre Primordiale 3D ; Créateur vaincu une 1re fois → le modèle grandit
      et vire au magenta SANS saut, caméra qui recule ; monde nocturne → Le Reflet = ton héros corrompu.
- [ ] NEXT : chaque boss tire SON projectile 3D (Liche = glace, Reine = feu, Golem = roche…) ;
      tirs hostiles bien lisibles pour l'esquive ; flèches de l'archer orientées.
- [ ] NEXT Phase 2 : Réglages › Rendu = NEXT dès la salle de départ → salles normales en 3D (murs,
      portes, herses qui se lèvent au nettoyage, seuils verts, piliers, pièges, caisses, coffres
      qui s'ouvrent, butin) ; un pilier devant le héros devient translucide ; boutique / trésor /
      pacte → retour automatique à l'image OG, puis 3D à nouveau dans la salle suivante.
- [ ] NEXT : boutique (marchand + casino), salle trésor (piédestal, énigme : les dalles s'allument
      comme en OG, relique grisée puis dorée), pacte (autel ; bougies éteintes après le pacte),
      portail de sortie après le boss — tout en 3D, plus aucun retour à l'image OG.
- [ ] NEXT : hub en 3D — statues de classe (choisir une classe : anneau doré + héros 3D change de
      tenue/arme), forgeron (le menu de forge s'ouvre par-dessus ; étincelles à chaque achat), feu de
      camp, porte du donjon (halo vert à l'approche) ; entrer au donjon enchaîne sur la salle 3D.
- [ ] NEXT coop (donjon partagé, 2 postes) : chacun voit la 3D, sa caméra suit SON héros ; herses
      fermées pendant le combat, levées après ; passage de porte en équipe ; explosions visibles.
- [ ] NEXT coop « énigmes » (2 postes) : chacun voit SA salle en 3D ; tirer un levier -> le bras bascule
      (lampe pleine, couleur de la paire) et la herse du voisin s'enfonce dans le sol ; le nom au-dessus
      d'une herse = joueur qui détient son levier ; clé ramassée disparaît ; tous sur le sceau -> boss en 3D.
- [ ] HUD : texte à 120 % (Réglages) + défi quotidien actif -> lignes du HUD sans chevauchement ;
      compteur FPS en bas à gauche.
- [ ] (Appareil Android) forge / inventaire / réglages : glisser au doigt fait défiler, même en partant
      d'un bouton, sans déclencher ce bouton ; un tap simple reste un appui.
- [ ] Coop donjon partagé (OG ou NEXT) : l'équipe reste dans la salle de départ à l'apparition ;
      entrer dans une salle sûre ne renvoie plus en arrière ; on peut ressortir par la porte d'entrée
      après s'en être éloigné.

## Lot PB1-PB9 (2026-12-10)
- [ ] PB1 : réveil d'un boss -> carte du boss entière à l'écran ; ses répliques n'arrivent qu'APRÈS, une à la fois.
- [ ] PB2 : mur secret = pierre fissurée (plus d'ébauche) ; bombe -> poussière, passage ouvert.
- [ ] PB3 : boss tué -> portail ; sortir de la salle puis revenir -> portail toujours là ; objectif « retourne au portail ».
- [ ] PB4 : bombe posée -> rebond, mèche qui brûle, cercle d'avertissement = vraie portée, clignote avant
      l'explosion ; explosion (éclair, anneau, éclats, fumée, brûlure au sol) ; dégâts au même instant ;
      ennemi « volatil » : explosion violette ; idem en NEXT et en coop (les 2 postes).
- [ ] PB5 : boutique ouverte -> Échap / Start / B ferme ET ouvre la pause ; on ne traverse plus le marchand
      (ni le forgeron du campement), on peut toujours lui parler.
- [ ] PB6 : coop NEXT, les 2 postes en 3D -> portes/herses visibles dès l'arrivée dans chaque salle.
- [ ] PB7 : coop « Énigmes » (seul ou à 2) : leviers/herses/sceau dessinés ; un levier et la herse qu'il
      ouvre ont même couleur + même rune ; à 2 : « → Nom » sur le levier, « ← Nom » sur la herse ; objectif
      qui change (tirer -> attendre -> sceau -> équipe x/n) ; alerte « Herse ouverte par X ! ».
- [ ] PB8 : HUD : PV « 750 / 1 000 PV » (traînée rouge qui rattrape, pulsation en danger) ; emplacements
      R/F/dash avec recharge radiale ; barre de boss (repères 2/3 et 1/3, PHASE II/III, rage) sans
      chevauchement ; en coop : carte de l'équipier (PV, À TERRE, Déconnecté, latence) ; rien ne masque
      boss/portes/télégraphes ; en NEXT : chiffres de dégâts de taille normale.
- [ ] PB9 : lancer 10 parties (solo + coop) : jamais de monde vide.
- [ ] Android : APK installé depuis le lien Wi-Fi ; le jeu se lance, commandes tactiles OK, HUD lisible.

## Intervention majeure (2026-12-11) — à jouer
Réglages › Vidéo › Rendu = NEXT, puis Qualité 3D = Haute, sauf mention contraire.
- [ ] Lancer 5 parties solo de suite, OG puis NEXT : jamais de carte vide, feu de camp visible au départ.
- [ ] Coop, hôte en OG et client en NEXT (puis l'inverse) : mêmes portes, mêmes monstres, aucune porte invisible.
- [ ] Battre le Roi Gobelin avec un équipement de début : viser environ une minute, sans ennui.
- [ ] Passer un palier de phase : « INVULNÉRABLE » puis « VULNÉRABLE ! » au-dessus du boss, rugissement et onde.
- [ ] Tuer un boss pendant son dialogue : le texte disparaît aussitôt, chez tous les joueurs.
- [ ] Salle à effet : encart en haut, bord d'écran vert ou rouge, effet ressenti, plus rien en sortant.
- [ ] Chaque biome : les zones de danger restent plus visibles que le sol.
- [ ] Bombe posée en NEXT : cercle, explosion, secousse ; un mur fissuré cède.
- [ ] Qualité 3D Basse : fluide, HUD toujours net.
- [ ] Mode OG : strictement comme avant (hors équilibrage et effets de salle).
- [ ] NEXT, combat de CHAQUE boss : le tir visé, l'anneau, la ruée, l'invocation et l'attaque signature ont chacun
      leur geste ; le coup au sol de la signature tombe en même temps que la détonation des zones.
- [ ] NEXT coop (2 postes) : l'invité voit les mêmes gestes de boss, la phase 2/3 et l'ouverture du boss.
- [ ] NEXT : caisse cassée -> échardes ; bombe près d'un pilier -> il tremble et s'effrite ; tir contre un
      pilier -> éclats ; marcher dans une flaque -> rides ; mer de lave / lac autour des mondes 2, 3 et 4.
- [ ] NEXT : Qualité 3D Basse / Moyenne / Haute -> modèles simples en Basse, sculptés sinon ; fluidité.
- [ ] NEXT : frapper sans arrêt avec chaque classe -> un geste par coup, trois coups différents qui s'enchaînent, rythme
      agréable (ni trop lent ni saccadé) ; un ennemi meurt en autant de temps qu'avant.
- [ ] Trouver deux armes dans une run : C / molette / 1 à 5 / inventaire changent d'arme ; l'arme se voit en main
      gauche et son tir est différent ; quitter puis reprendre la partie -> toutes les armes sont encore là.
- [ ] Marchand : une arme déjà possédée est marquée « possédée » et ne coûte rien.
- [ ] NEXT : chaque monde a ses murs sculptés ; les piliers restent visibles ; rien ne bloque là où rien ne se voit.
- [ ] Version Linux : le jeu se lance, plein écran, son, manette.

## Combat, boss, NG+ et interface (2026-12-11) — à jouer
- [ ] Progression puis Retour puis Jouer : la partie se lance, rien ne reste affiché par-dessus.
- [ ] Attaquer en haut, bas, gauche, droite et en diagonale en se déplaçant dans un autre sens : le coup part vers la souris. À la manette, vers le stick.
- [ ] Plein écran, deux écrans : le curseur disparaît en combat, revient en pause, inventaire et menu.
- [ ] Guerrier : Maj lève le bouclier ; coup de face réduit, coup de dos plein ; parade au dernier moment ; garde brisée.
- [ ] Changer de bouclier dans l'inventaire : il change aussi en 3D ; quitter puis reprendre : il est toujours là.
- [ ] Boss 4 et 5 : seconde forme, vie pleine. Boss 6, 7 et Le Reflet : trois formes. Chacune une seule fois, coop comprise.
- [ ] NG+ : les plafonds passent à 20, une arme NG+ finit par tomber, jamais dès la première salle.
- [ ] NEXT : cape et écharpe suivent la course, l'esquive et l'arrêt sans traverser le corps.
- [ ] NEXT : l'éclat d'un coup se voit sans cacher la cible ; la lave du monde 3 n'est plus prise pour un piège ; les ondes au sol se
  fondent sans contour découpé ; la poussière des coups de boss reste mate, la colonne de transformation se fond ; contre les murs, les filons (monde 1), la lave (monde 3), les lianes (monde 4) et les monolithes (monde 5) collent au mur et se lisent.
- [ ] Monde 2 nommé « Glacier » partout (titre, salles, carte) ; colonnes givrées, monolithes du monde 7, rosace au centre
  des salles et caisses variées, sans rien prendre pour un obstacle ou un piège.
- [ ] NEXT : une élite se repère de loin (couronne, cercle d'or) sans être prise pour un danger au sol.
- [ ] NEXT : parade, garde brisée, or ramassé et énigme affichent leur texte ; OG et NEXT : le nom du lieu ne couvre plus le héros.
- [ ] NEXT : les monstres frappent au moment où leur tir part ; les armes des boss visent la cible ; aucun pied dans le sol.
- [ ] NEXT : course, recul, esquive, coups reçus, monstres qui surgissent ; caméra confortable (sinon baisser les secousses).
- [ ] Inventaire plein : tout est atteignable au clavier, à la souris et à la manette.

## Chantier du 2026-12-13 — à jouer
- [ ] Souris : mêlée et tir partent vers le curseur, en OG et en NEXT ; le bouclier levé fait face au curseur et protège.
- [ ] Profils Faible, Moyen, Élevé, Ultra : différences visibles, fluidité correcte dans les deux rendus.
- [ ] Mort en NG+ : le choix de la boucle est proposé ; quitter puis « Reprendre » en solo retrouve la partie.
- [ ] NEXT : héros, monstres et boss fidèles à leur design d'origine, mieux réalisés ; rien ne manque sur un modèle.
- [ ] NEXT : pointes, dalles fragiles, poison et murs fissurés se reconnaissent du premier coup d'œil.
- [ ] NEXT : boss transformés (mondes 4 à 7, Reflet) lisibles, couleur propre à chaque forme.
- [ ] Succès débloqué : la notification arrive à droite, sous la mini-carte, sans gêner.
- [ ] « Esquive totale » (succès caché) : au cycle maudit, nettoyer une salle de combat sans être touché la débloque, en solo et en coop ; être touché une fois l’empêche pour cette salle.
- [ ] Téléphone : Retour, éditeur de commandes, mini-carte, une partie entière en OG, puis NEXT (chaleur, mémoire, fluidité).

## Audit du 2026-12-18 — à jouer
- [ ] Passer trois mondes d'affilée : l'or ajouté au campement correspond à l'or gagné dans chaque monde, pas au total porté.
- [ ] Acheter des PV max au marchand, finir le monde : ils sont encore là au suivant, et après « Reprendre ».
- [ ] Amulette de renaissance utilisée : elle ne resservira pas au monde suivant.
- [ ] Commencer une partie, jouer le défi du jour, revenir : la partie normale est intacte ; défi fini, il n'est plus proposé.
- [ ] Échap, ou Retour sur téléphone, avec l'inventaire, la carte, la boutique ou la forge ouverte : le panneau se ferme, sans pause.
- [ ] Coop « énigmes » : après la victoire, chaque joueur a 40 or de plus au campement (monde 1), puis 15 de plus par monde.
- [ ] Coop, donjon partagé (2 postes) : ouvrir un coffre (E / X / cercle) -> il s'ouvre chez tous, chacun reçoit SON butin
      et son message ; il ne se rouvre pas, et une salle revisitée n'en redonne pas. À voir en OG et en NEXT.
- [ ] Coop « énigmes » : le coffre est derrière la deuxième herse ; l'ouvrir donne aussi un butin aux autres salles.
- [ ] Coop, donjon partagé (2 postes) : le marchand est au milieu de la salle de la boutique chez tous ; chacun achète avec SON
      or, sans figer l'autre. Joueur immobile pendant l'achat, clic sans coup d'épée ; Échap, B ou Retour ferme sans pause.
- [ ] Même chose avec un « Marchand errant » (monde 2 et plus) : un coup reçu referme la boutique. Voir en OG et en NEXT.
- [ ] Coop « énigmes » : un marchand en haut de la dernière chambre ; ni bombes ni Clignotement en vente.
- [ ] Téléphone, en coop : les pads disparaissent quand la boutique est ouverte et reviennent à la fermeture.
- [ ] Coop, prix : deux à trois achats par monde au donjon partagé, est-ce assez ?
- [ ] Coop, un poste resté sur une version plus ancienne : il ne rejoint pas. L'invité à jour lit « Versions différentes », l'hôte
      à jour voit « Joueur refusé » (après 6 s si l'autre jeu est d'avant la fabrication 13), et le salon reste ouvert.
- [ ] Mage, début de partie : moins punitif, sans devenir la classe évidente.
- [ ] Forge : la progression permanente, plus lente pour qui va loin, reste satisfaisante.
