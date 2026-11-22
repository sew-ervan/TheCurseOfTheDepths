# Checklist de sortie Steam — The Curse of the Depths

> Ce que **toi seul** peux faire (compte, paiements, formulaires Valve) vs ce qui est **prêt côté
> jeu**. Les cases ☐ sont pour toi ; les ✅ sont déjà faites dans le projet.

## A. Compte & administratif (obligatoire, seulement toi)

- ☐ **Steamworks** : créer/valider le compte partenaire, payer les **100 $** de frais Steam Direct
  par app.
- ☐ **Identité & fiscalité** : formulaire d'identité + **questionnaire fiscal** (W-8/W-9 selon pays)
  + **coordonnées bancaires** pour être payé. *(Aucune de ces données ne me passe entre les mains.)*
- ☐ Choisir l'**App ID** (nécessaire aussi pour l'intégration Steam en jeu : classement/amis).

## B. Fiche boutique (Store page)

- ☐ Nom : **The Curse of the Depths** (déjà le nom du build ✅).
- ☐ Description courte + longue, **capsules/visuels** (plusieurs tailles), **au moins 5 captures**,
  idéalement un **trailer**.
- ☐ Tags, catégories, **langues supportées** (le jeu gère **FR + EN** ✅).
- ☐ Fonctionnalités : **Coop en réseau local** (à cocher ; le jeu est LAN ✅). Ne **pas** cocher
  « classement Steam / coop en ligne » tant que l'intégration Steam n'est pas branchée.
- ☐ Prix + dates.

## C. Classification & conformité contenu

- ☐ **Content Survey** Steamworks (violence, etc.) — le jeu a de la **violence fantasy** (combats,
  sang stylisé) : le déclarer.
- ☐ Âge / classification : **IARC** (via Steam) et, selon marchés, **PEGI/ESRB**. Renseigner le
  questionnaire ; en général automatique via IARC pour Steam.
- ☐ **Politique de confidentialité** : fournir l'URL (brouillon prêt : `legal/PRIVACY.md`).

## D. Build & dépôts (SteamPipe)

- ☐ Configurer les **dépôts** (depots) Windows + Linux.
- ☐ Uploader via **SteamPipe** (`steamcmd` / ContentBuilder) les binaires **déjà exportés** :
  `dist/windows/The Curse of the Depths.exe` ✅ et `dist/linux/The Curse of the Depths.x86_64` ✅.
- ☐ Inclure **`THIRD_PARTY_LICENSES.txt`** à côté de l'exécutable dans le dépôt.
- ☐ Définir l'exécutable de lancement par OS + (Linux) s'assurer du bit exécutable.
- ☐ Tester l'installation via un **build par défaut** sur une branche de test avant `default`.

## E. Intégration Steam en jeu (optionnelle, quand tu veux le mondial)

- ☐ Installer le plugin **GodotSteam** (4.7) + placer les libs Steam.
- ☐ Renseigner l'**App ID** ; `steam.appid` en dev.
- ☐ Brancher : classement en ligne (Steam Leaderboards) et amis (Steam friends) dans
  `Social._merge_steam()` — l'**abstraction est déjà prête**, il ne reste qu'à remplir ce hook
  (voir `STEAM_INTEGRATION.md`). Le reste du jeu (`Social.leaderboard()/record_score()`) est agnostique. ✅ (prêt)
- ☐ (Option) Succès Steam : mapper les succès locaux existants → `Steam.setAchievement`.

## F. Juridique (voir dossier `legal/`)

- ☐ **Licences tierces vérifiées** (musiques, sprites) pour usage **commercial** — voir
  `THIRD_PARTY_LICENSES.md`. **C'est le point bloquant n°1 : à confirmer avant la vente.**
- ☐ Écran « Licences » en jeu (Godot MIT + attributions CC-BY).
- ☐ CLUF (`legal/EULA.md`) et Politique de confidentialité (`legal/PRIVACY.md`) finalisés et relus.

## G. Rappels

- Un **avis juridique professionnel** est recommandé pour les points fiscaux, contractuels et de
  licences. Les documents du dossier `legal/` sont des **brouillons**, pas des conseils juridiques.
- Ne mets **jamais** tes identifiants/clés (butler, Steamworks, bancaire) dans le dépôt ou le build.
