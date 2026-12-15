package main

// Générateur HORS LIGNE du catalogue de succès -> assets/data/achievements.json.
// GDScript (GameData) charge ce JSON et évalue les conditions de façon GÉNÉRIQUE
// (stat >= need) contre un tableau de stats aplaties (meta persistantes + run courante).
// Même architecture que l'IA (Go = données/outil, GDScript = runtime).

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
)

// Un succès. `Stat` doit exister dans _eval_stats (GDScript). `Need` = seuil (>=).
// `Hidden` masque le libellé tant que non débloqué. `Goal` sert la barre de progression
// (= Need si non précisé). `TitleFr/En` = titre cosmétique récompense (optionnel).
type Ach struct {
	ID      string `json:"id"`
	Cat     string `json:"cat"`
	Hidden  bool   `json:"hidden,omitempty"`
	NameFr  string `json:"name_fr"`
	NameEn  string `json:"name_en"`
	DescFr  string `json:"desc_fr"`
	DescEn  string `json:"desc_en"`
	Stat    string `json:"stat"`
	Need    int    `json:"need"`
	Goal    int    `json:"goal,omitempty"`
	TitleFr string `json:"title_fr,omitempty"`
	TitleEn string `json:"title_en,omitempty"`
}

func a(id, cat string, hidden bool, nfr, nen, dfr, den, stat string, need int, tfr, ten string) Ach {
	return Ach{id, cat, hidden, nfr, nen, dfr, den, stat, need, need, tfr, ten}
}

func catalog() []Ach {
	return []Ach{
		// ---- PROGRESSION ----
		a("deep_diver", "progression", false, "Plongeur des abysses", "Deep Diver", "Atteindre le monde 4", "Reach world 4", "max_world", 3, "", ""),
		a("abyss_walker", "progression", false, "Marcheur de l'Abysse", "Abyss Walker", "Atteindre le dernier monde", "Reach the final world", "max_world", 6, "l'Abyssal", "the Abyssal"),
		a("eternal", "progression", false, "Éternel retour", "Eternal Return", "Entrer en New Game+", "Enter New Game+", "max_loop", 1, "", ""),
		a("loop_master", "progression", false, "Maître des boucles", "Loop Master", "Atteindre la boucle 3", "Reach loop 3", "max_loop", 3, "l'Intemporel", "the Timeless"),
		a("first_run", "progression", false, "La première descente", "First Descent", "Terminer une run", "Complete a run", "runs_completed", 1, "", ""),
		a("veteran", "progression", false, "Vétéran du donjon", "Dungeon Veteran", "Terminer 10 runs", "Complete 10 runs", "runs_completed", 10, "le Vétéran", "the Veteran"),
		a("relentless", "progression", false, "Increvable", "Relentless", "Terminer 25 runs", "Complete 25 runs", "runs_completed", 25, "l'Increvable", "the Relentless"),
		a("daily_warrior", "progression", false, "Habitué du donjon", "Daily Regular", "Terminer une run quotidienne", "Finish a daily run", "daily_completed", 1, "", ""),
		a("daily_devotee", "progression", false, "Pèlerin quotidien", "Daily Devotee", "Terminer 7 runs quotidiennes", "Finish 7 daily runs", "daily_completed", 7, "le Dévot", "the Devotee"),

		// ---- COMBAT ----
		a("first_blood", "combat", false, "Premier sang", "First Blood", "Tuer 10 ennemis en une run", "Kill 10 enemies in a run", "run_kills", 10, "", ""),
		a("slayer_100", "combat", false, "Fléau", "Scourge", "Tuer 100 ennemis au total", "Kill 100 enemies total", "total_kills", 100, "", ""),
		a("slayer_1000", "combat", false, "Moissonneur", "Reaper", "Tuer 1000 ennemis au total", "Kill 1000 enemies total", "total_kills", 1000, "le Moissonneur", "the Reaper"),
		a("slayer_5000", "combat", false, "Extinction", "Extinction", "Tuer 5000 ennemis au total", "Kill 5000 enemies total", "total_kills", 5000, "l'Extincteur", "the Extinction"),
		a("elite_hunter", "combat", false, "Chasseur d'élites", "Elite Hunter", "Tuer 50 ennemis d'élite", "Kill 50 elite enemies", "total_elite_kills", 50, "le Chasseur", "the Hunter"),
		a("purge", "combat", false, "Purge", "Purge", "Tuer 50 ennemis en une run", "Kill 50 enemies in a run", "run_kills", 50, "", ""),
		a("carnage", "combat", false, "Carnage", "Carnage", "Tuer 120 ennemis en une run", "Kill 120 enemies in a run", "run_kills", 120, "le Carnassier", "the Carnage"),
		a("combo_10", "combat", false, "Enchaîneur", "Chainer", "Combo de 10", "Reach a 10 combo", "max_combo_ever", 10, "", ""),
		a("combo_30", "combat", false, "Danse mortelle", "Deadly Dance", "Combo de 30", "Reach a 30 combo", "max_combo_ever", 30, "le Danseur", "the Dancer"),
		a("combo_50", "combat", false, "Tempête", "Tempest", "Combo de 50", "Reach a 50 combo", "max_combo_ever", 50, "la Tempête", "the Tempest"),
		a("untouchable_run", "combat", false, "Intouchable", "Untouchable", "Nettoyer 8 salles sans subir de dégâts en une run", "Clear 8 rooms damage-free in a run", "run_flawless_rooms", 8, "l'Intouchable", "the Untouchable"),

		// ---- BOSS ----
		a("boss_slayer", "boss", false, "Tueur de Gardien", "Guardian Slayer", "Vaincre un boss", "Defeat a boss", "bosses_beaten", 1, "", ""),
		a("boss_hunter", "boss", false, "Bourreau des Gardiens", "Guardian Bane", "Vaincre 3 boss différents", "Defeat 3 different bosses", "bosses_beaten", 3, "", ""),
		a("boss_all", "boss", false, "Panthéon brisé", "Broken Pantheon", "Vaincre les 7 boss", "Defeat all 7 bosses", "bosses_beaten", 7, "le Régicide", "the Kingslayer"),
		a("flawless_boss", "boss", false, "Sans une égratignure", "Not a Scratch", "Vaincre un boss sans subir de dégâts", "Defeat a boss without taking damage", "no_hit_bosses", 1, "l'Impeccable", "the Flawless"),
		a("flawless_3", "boss", false, "Intangible", "Intangible", "Vaincre 3 boss sans subir de dégâts", "Defeat 3 bosses flawlessly", "no_hit_bosses", 3, "l'Intangible", "the Intangible"),
		a("reflection", "boss", true, "Face à soi-même", "Facing Yourself", "Vaincre Le Reflet", "Defeat The Reflection", "reflection_beaten", 1, "le Rédempteur", "the Redeemer"),

		// ---- CLASSES ----
		a("try_knight", "classes", false, "Voie de l'acier", "Path of Steel", "Jouer le Guerrier", "Play the Knight", "class_0", 1, "", ""),
		a("try_mage", "classes", false, "Voie des arcanes", "Path of Arcana", "Jouer le Mage", "Play the Mage", "class_2", 1, "", ""),
		a("polyvalent", "classes", false, "Caméléon", "Chameleon", "Jouer 3 classes différentes", "Play 3 different classes", "classes_played", 3, "", ""),
		a("all_classes", "classes", false, "Maître d'armes", "Weapon Master", "Jouer les 6 classes", "Play all 6 classes", "classes_played", 6, "le Polymorphe", "the Polymorph"),

		// ---- EXPLORATION ----
		a("explorer", "exploration", false, "Explorateur", "Explorer", "Visiter 50 salles au total", "Visit 50 rooms total", "rooms_total", 50, "", ""),
		a("cartographer", "exploration", false, "Cartographe", "Cartographer", "Visiter 300 salles au total", "Visit 300 rooms total", "rooms_total", 300, "le Cartographe", "the Cartographer"),
		a("treasure_hunter", "exploration", false, "Chasseur de trésors", "Treasure Hunter", "Ouvrir 25 coffres", "Open 25 chests", "chests_opened", 25, "", ""),
		a("grave_robber", "exploration", false, "Pilleur de tombes", "Grave Robber", "Ouvrir 100 coffres", "Open 100 chests", "chests_opened", 100, "le Pilleur", "the Robber"),
		a("gilded", "exploration", true, "Éclat doré", "Golden Glint", "Ouvrir un coffre rare", "Open a rare chest", "gold_chests_opened", 1, "", ""),

		// ---- COLLECTION ----
		a("collector", "collection", false, "Collectionneur", "Collector", "Débloquer 3 perks au forgeron", "Unlock 3 blacksmith perks", "perks_unlocked", 3, "", ""),
		a("hoarder", "collection", false, "Thésauriseur", "Hoarder", "Débloquer 8 perks au forgeron", "Unlock 8 blacksmith perks", "perks_unlocked", 8, "l'Artisan", "the Artisan"),
		a("relic_seeker", "collection", false, "Quêteur de reliques", "Relic Seeker", "Collecter 20 reliques", "Collect 20 relics", "relics_collected", 20, "", ""),
		a("relic_lord", "collection", false, "Seigneur des reliques", "Relic Lord", "Collecter 60 reliques", "Collect 60 relics", "relics_collected", 60, "le Reliquaire", "the Reliquary"),
		a("tycoon", "collection", false, "Fortune", "Tycoon", "Amasser 500 or au total", "Bank 500 gold total", "gold_total", 500, "", ""),
		a("midas", "collection", false, "Touche de Midas", "Midas Touch", "Amasser 5000 or au total", "Bank 5000 gold total", "gold_total", 5000, "Midas", "Midas"),
		a("companion", "collection", false, "Jamais seul", "Never Alone", "Débloquer un familier", "Unlock a familiar", "familiars_unlocked", 1, "", ""),

		// ---- DÉFIS ----
		a("rich_run", "challenge", false, "Magot", "Big Haul", "Récolter 300 or en une run", "Collect 300 gold in a run", "run_gold", 300, "", ""),
		a("glass_cannon", "challenge", true, "Canon de verre", "Glass Cannon", "Infliger 3000 dégâts en une run", "Deal 3000 damage in a run", "run_damage", 3000, "le Dévastateur", "the Devastator"),
		a("speedrunner", "challenge", true, "Sprinteur", "Speedrunner", "Nettoyer un monde en moins de 4 minutes", "Clear a world in under 4 minutes", "fastest_world_ok", 1, "l'Éclair", "the Flash"),

		// ---- SECRETS ----
		a("secret_curse", "secret", true, "La malédiction es-tu", "You Are the Curse", "Découvrir la vérité du cycle maudit", "Uncover the cursed cycle's truth", "curse_cycle_seen", 1, "le Maudit", "the Cursed"),
		a("gambler", "secret", true, "Flambeur", "High Roller", "Décrocher un jackpot au bandit manchot", "Hit a jackpot on the slot machine", "jackpots", 1, "le Flambeur", "the High Roller"),
		a("pacifist_room", "secret", true, "Esquive totale", "Total Evasion", "Nettoyer une salle de combat du cycle maudit sans subir de dégât", "Clear a cursed-cycle combat room without taking damage", "curse_flawless_room", 1, "", ""),
	}
}

func main() {
	out := "../../assets/data"
	if len(os.Args) > 1 {
		out = os.Args[1]
	}
	cat := catalog()
	// garde-fous : ids uniques, catégories connues
	seen := map[string]bool{}
	cats := map[string]bool{"progression": true, "combat": true, "boss": true, "classes": true,
		"exploration": true, "collection": true, "challenge": true, "secret": true}
	for _, x := range cat {
		if seen[x.ID] {
			fmt.Fprintf(os.Stderr, "DOUBLON id %s\n", x.ID)
			os.Exit(1)
		}
		seen[x.ID] = true
		if !cats[x.Cat] {
			fmt.Fprintf(os.Stderr, "categorie inconnue %s (%s)\n", x.Cat, x.ID)
			os.Exit(1)
		}
	}
	doc := map[string]any{"achievements": cat, "version": 1}
	b, _ := json.MarshalIndent(doc, "", "  ")
	_ = os.MkdirAll(out, 0o755)
	p := filepath.Join(out, "achievements.json")
	if err := os.WriteFile(p, b, 0o644); err != nil {
		panic(err)
	}
	// résumé par catégorie
	byCat := map[string]int{}
	for _, x := range cat {
		byCat[x.Cat]++
	}
	fmt.Printf("[ach] %d succès -> %s\n", len(cat), p)
	for _, c := range []string{"progression", "combat", "boss", "classes", "exploration", "collection", "challenge", "secret"} {
		fmt.Printf("  %-12s %d\n", c, byCat[c])
	}
}
