# secscan — scan de sécurité statique (Phase 7)

Outil Go autonome (bibliothèque standard uniquement, gratuit, hors-ligne) à lancer **avant un
build / en CI**. Il **ne modifie rien** : il lit le code et signale.

## Contrôles
1. **Secrets en dur** : mots de passe / clés / jetons littéraux dans `.gd` / `.go`.
2. **RPC `any_peer` non gardés** : chaque `@rpc("any_peer", …)` doit, dans son corps, valider
   l'expéditeur/l'autorité (`_from_host`, `is_server`, `get_remote_sender_id`) ou borner ses
   entrées (`clampi`, bornes d'index…). Un handler sans garde = porte ouverte à un client forgé.

## Lancer
```
cd godot/tools/secscan
go run . ../../..      # scanne la racine du dépôt
```
Code de sortie **1** si au moins un problème **CRITIQUE** (pour bloquer un build en CI), **0** sinon.

## Suite de sécurité complète (avant une version distribuable)
```
# 1. Scan statique (secrets / RPC) :
cd godot/tools/secscan && go run . ../../..
# 2. Tests runtime de sécurité / robustesse (Godot headless) :
Godot --headless --path godot --script res://tools/test_anticheat.gd   # anti-triche (FAILS 0)
Godot --headless --path godot --script res://tools/test_launch.gd      # boot solo+coop (FAILS 0)
# 3. Service Go d'amis :
cd server/friends && go vet ./... && go build ./...
```

Dernier scan du dépôt : **0 problème** (aucun secret en dur, tous les RPC `any_peer` gardés).
Validé contre des cas connus (RPC non gardé + clé `sk_live_…` → tous deux signalés, code 1).
