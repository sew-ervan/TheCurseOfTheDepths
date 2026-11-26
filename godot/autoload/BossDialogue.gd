extends Node
## === DIALOGUES DE BOSS DYNAMIQUES ============================================
## Système CENTRALISÉ de répliques contextuelles : chaque boss a une personnalité,
## et parle selon le contexte (changement de phase, PV bas, provocation périodique,
## classe du joueur, défaite). Anti-répétition immédiate + anti-chevauchement.
## Cohérent avec le lore (cf. GameData.get_boss_intro / mémoire lore-final).

var _en := false
var _last_idx: Dictionary = {}     # "boss:trigger" -> dernier index joué (anti-répétition)
var _last_ms := 0                   # horodatage de la dernière réplique (anti-chevauchement)

func _ready() -> void:
	var gd = get_node_or_null("/root/GameData")
	_en = gd != null and gd.language == 1
	_last_ms = -10000     # la première réplique peut toujours sortir

## Répliques par boss (0..6) et par déclencheur. FR / EN. Personnalités distinctes.
const LINES := {
	0: { # Le Roi Gobelin — vantard, cupide, grossier
		"phase2": [["Hé ! Tu tapes pour de vrai ? Les Profondeurs vont adorer tes tripes.", "Hey! You actually hit? The Depths will love your guts."]],
		"phase3": [["ASSEZ ! Je vais te réduire en bouillie, petit fouineur !", "ENOUGH! I'll grind you to paste, little snoop!"]],
		"low":    [["Non… non ! J'ai encore tant à piller !", "No… no! I still have so much to loot!"]],
		"taunt":  [["Cours, petit rat, cours !", "Run, little rat, run!"], ["Lâche mon trésor !", "Drop my treasure!"], ["Tu brilles trop pour un mort.", "You shine too bright for a dead man."]],
		"defeat": [["Mes pièces… gardez-les… elles sont maudites de toute façon…", "My coins… keep them… they're cursed anyway…"]],
	},
	1: { # Le Roi Liche — froid, philosophe, obsédé par la mort
		"phase2": [["La douleur ? Je l'ai oubliée voilà des siècles. Et toi ?", "Pain? I forgot it centuries ago. And you?"]],
		"phase3": [["Tu t'acharnes contre l'inévitable. Comme c'est… vivant.", "You struggle against the inevitable. How… alive."]],
		"low":    [["Ce corps n'est qu'une enveloppe. Tu ne détruis rien.", "This body is a husk. You destroy nothing."]],
		"taunt":  [["La mort n'est qu'une porte. Je la tiens ouverte pour toi.", "Death is but a door. I hold it open for you."], ["Tu respires encore. Quelle obstination touchante.", "Still breathing. What touching stubbornness."]],
		"defeat": [["Je reviendrai. La mort et moi sommes de vieux complices.", "I will return. Death and I are old accomplices."]],
	},
	2: { # La Reine Démoniaque — séductrice, cruelle, intime
		"phase2": [["Tu trembles ? C'est l'excitation, je le sais.", "Trembling? It's excitement, I know it."]],
		"phase3": [["Je sens déjà notre marque battre en toi. Abandonne-toi.", "I feel our mark beating in you already. Surrender."]],
		"low":    [["Tu me blesses… et pourtant je souris. Curieux, non ?", "You wound me… yet I smile. Curious, no?"]],
		"taunt":  [["Viens plus près, mon cœur.", "Come closer, my heart."], ["Ta rage est délicieuse.", "Your rage is delicious."]],
		"defeat": [["Ce n'est qu'un au revoir. Nous nous retrouverons, chair contre chair.", "Only a goodbye. We'll meet again, flesh to flesh."]],
	},
	3: { # Le Roi Golem — devoir, résigné, pierre
		"phase2": [["Je garde ce seuil. Je n'ai pas le choix. Toi non plus.", "I guard this threshold. I have no choice. Nor do you."]],
		"phase3": [["Fais demi-tour… non. Tu ne le peux déjà plus. Alors bats-toi.", "Turn back… no. You already can't. So fight."]],
		"low":    [["La pierre se fend… Peut-être trouverai-je enfin le repos.", "The stone cracks… Perhaps I'll find rest at last."]],
		"taunt":  [["Nous sommes deux prisonniers, toi et moi.", "We are two prisoners, you and I."], ["Je fus façonné pour ça. Et toi, pour quoi ?", "I was shaped for this. And you, for what?"]],
		"defeat": [["Merci… d'avoir brisé ma garde éternelle.", "Thank you… for breaking my eternal watch."]],
	},
	4: { # Aetherax l'Infini — cosmique, détaché, conscient de la boucle
		"phase2": [["Cinq seuils. Tu crois approcher. Il n'y a pas de fin.", "Five thresholds. You think you near. There is no end."]],
		"phase3": [["Tu tournes en rond sans le savoir. Comme nous tous.", "You go in circles unknowing. As do we all."]],
		"low":    [["Détruis cette forme. J'en ai mille autres, à travers les boucles.", "Destroy this form. I have a thousand more, across the loops."]],
		"taunt":  [["Il n'y a que Lui, et la boucle.", "There is only Him, and the loop."], ["Tu as déjà fait cela. Tu le referas.", "You have done this. You will do it again."]],
		"defeat": [["Une boucle se referme. Une autre s'ouvre. Toujours.", "One loop closes. Another opens. Always."]],
	},
	5: { # Le Créateur — le twist, lucide, mélancolique
		"phase2": [["Tu te bats avec ferveur. Comme toujours. Comme chaque fois.", "You fight with fervor. As always. As every time."]],
		"phase3": [["Tu attends une fin héroïque. Il n'y en a pas. Juste nous deux, encore.", "You await a heroic end. There is none. Just us two, again."]],
		"low":    [["Me vaincre ne te libère pas. Tu ne l'as pas encore compris.", "Beating me frees you not. You haven't understood yet."]],
		"taunt":  [["La malédiction s'est déjà abattue sur toi.", "The curse has already fallen upon you."], ["Tu vas me vaincre. Et tu recommenceras.", "You will beat me. And you will begin again."]],
		"defeat": [["Voilà. Tu as gagné. Et maintenant… recommence.", "There. You won. And now… begin again."]],
	},
	6: { # L'Ombre Primordiale — incompréhensible, effroi
		"phase2": [["Ce-qui-vit-sous n'a pas de nom.", "What-dwells-beneath has no name."]],
		"phase3": [["Tu as bouclé la boucle une fois de trop.", "You closed the loop one time too many."]],
		"low":    [["On ne tue pas ce qui n'a jamais commencé.", "One cannot kill what never began."]],
		"taunt":  [["Ici finit tout. Ou rien ne finit jamais.", "Here all ends. Or nothing ever ends."], ["Tu n'aurais pas dû descendre si bas.", "You should not have come so low."]],
		"defeat": [["…le silence… enfin…", "…silence… at last…"]],
	},
}

## Réaction partagée selon la CLASSE du joueur (au début du combat).
const CLASS_REACT := {
	0: ["Un soldat d'acier ? L'acier rouille, ici.", "A steel soldier? Steel rusts down here."],
	1: ["Un rôdeur ? Tes flèches n'atteindront pas mon âme.", "A ranger? Your arrows won't reach my soul."],
	2: ["Un mage ? Tes sorts ne sont que des étincelles dans le noir.", "A mage? Your spells are mere sparks in the dark."],
	3: ["Un assassin ? L'ombre m'appartient déjà.", "An assassin? The shadow is already mine."],
	4: ["Un berserker ? Ta fureur te dévorera avant moi.", "A berserker? Your fury will devour you before I do."],
	5: ["Un paladin ? Il n'y a plus de lumière à sauver, ici.", "A paladin? There is no light left to save down here."],
}

## Choisit une réplique pour (boss, trigger), sans répéter la précédente. "" si aucune.
func line(boss_idx: int, trigger: String) -> String:
	var b: Dictionary = LINES.get(boss_idx, {})
	var pool: Array = b.get(trigger, [])
	if pool.is_empty():
		return ""
	var key := "%d:%s" % [boss_idx, trigger]
	var idx := 0
	if pool.size() > 1:
		idx = randi() % pool.size()
		if idx == int(_last_idx.get(key, -1)):     # évite la répétition immédiate
			idx = (idx + 1) % pool.size()
	_last_idx[key] = idx
	return pool[idx][_li()]

## Index de langue courant (0 FR / 1 EN), lu en direct (la langue peut changer).
func _li() -> int:
	var gd = get_node_or_null("/root/GameData")
	return 1 if (gd != null and gd.language == 1) else 0

## Réaction de classe (au début du combat).
func class_line(class_idx: int) -> String:
	var p: Array = CLASS_REACT.get(class_idx, [])
	return p[_li()] if p.size() == 2 else ""

## Anti-chevauchement : au plus une réplique toutes les ~3,5 s (hors défaite, prioritaire).
func can_speak(force := false) -> bool:
	var now := Time.get_ticks_msec()
	if force or now - _last_ms > 3500:
		_last_ms = now
		return true
	return false
