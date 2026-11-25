// Générateur DÉTERMINISTE des défis quotidiens de « The Curse of the Depths ».
// Produit assets/data/daily_challenges.json : une liste de configs (une par index de
// jour, 0..N-1). Le jeu calcule l'index du jour (jours UTC) modulo N et lit la config.
// Déterministe : même entrée -> même sortie ; tous les joueurs ont la même config
// pour une date donnée. Régénérer en changeant VERSION invalide/évolue la rotation.
package main

import (
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"path/filepath"
)

const (
	VERSION    = 1   // incrémenter = nouvelle rotation (ne pas faire à la légère : casse la comparabilité)
	DAYS       = 366 // nombre de défis distincts avant rotation (~1 an)
	CLASSCOUNT = 6
)

// Modificateurs : ids alignés sur GameData.NGPLUS_MODS (effets gameplay déjà implémentés).
var MODS = []string{"swift", "tough", "scarce", "elites", "greed"}

// Objectifs (affichés) : défis thématiques, bilingues.
var OBJECTIVES = [][2]string{
	{"Atteins le monde 3", "Reach world 3"},
	{"Vaincs un boss sans subir de dégât", "Beat a boss without taking damage"},
	{"Termine le monde en moins de 12 minutes", "Clear the world in under 12 minutes"},
	{"Nettoie au moins 15 salles", "Clear at least 15 rooms"},
	{"Accumule 500 d'or en une run", "Collect 500 gold in one run"},
	{"Survis à la classe imposée jusqu'au boss", "Survive the forced class to the boss"},
	{"Enchaîne un combo de 10 éliminations", "Chain a 10-kill combo"},
}

type Challenge struct {
	Day         int      `json:"day"`
	Class       int      `json:"class"`
	Mods        []string `json:"mods"`
	Difficulty  int      `json:"difficulty"` // 0 facile, 1 normal, 2 difficile
	ObjectiveFr string   `json:"objective_fr"`
	ObjectiveEn string   `json:"objective_en"`
	Seed        int64    `json:"seed"`
}

// PRNG déterministe pour un jour donné (indépendant de l'OS / de la version de Go).
func rngFor(day int) *rand.Rand {
	s := int64(day)*2654435761 + int64(VERSION)*1013904223 + 0x9E3779B1
	return rand.New(rand.NewSource(s))
}

// Choisit k éléments distincts d'une liste (mélange partiel).
func pick(r *rand.Rand, pool []string, k int) []string {
	cp := append([]string(nil), pool...)
	r.Shuffle(len(cp), func(i, j int) { cp[i], cp[j] = cp[j], cp[i] })
	if k > len(cp) {
		k = len(cp)
	}
	return cp[:k]
}

func gen(day int) Challenge {
	r := rngFor(day)
	class := r.Intn(CLASSCOUNT)
	// 1 à 3 modificateurs (plus la difficulté est haute, moins on en empile : combo jouable).
	diff := r.Intn(3)
	maxMods := 3
	if diff == 2 {
		maxMods = 2 // en difficile, on limite pour éviter l'injouable
	}
	nMods := 1 + r.Intn(maxMods)
	mods := pick(r, MODS, nMods)
	obj := OBJECTIVES[r.Intn(len(OBJECTIVES))]
	// Graine de donjon du jour : déterministe, distincte de l'index.
	seed := int64(r.Uint32())
	return Challenge{
		Day:         day,
		Class:       class,
		Mods:        mods,
		Difficulty:  diff,
		ObjectiveFr: obj[0],
		ObjectiveEn: obj[1],
		Seed:        seed,
	}
}

func main() {
	out := make([]Challenge, 0, DAYS)
	for d := 0; d < DAYS; d++ {
		out = append(out, gen(d))
	}
	payload := map[string]interface{}{
		"version":    VERSION,
		"days":       DAYS,
		"challenges": out,
	}
	data, err := json.MarshalIndent(payload, "", "  ")
	if err != nil {
		panic(err)
	}
	// Écrit dans assets/data/ (relatif à la racine du module tools/daily : ../../assets/data).
	dest := filepath.Join("..", "..", "assets", "data", "daily_challenges.json")
	if len(os.Args) > 1 {
		dest = os.Args[1]
	}
	if err := os.MkdirAll(filepath.Dir(dest), 0o755); err != nil {
		panic(err)
	}
	if err := os.WriteFile(dest, data, 0o644); err != nil {
		panic(err)
	}
	fmt.Printf("daily_challenges.json: %d défis (version %d) -> %s\n", DAYS, VERSION, dest)
}
