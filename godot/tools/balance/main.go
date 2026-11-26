// Analyseur d'ÉQUILIBRAGE des classes de « The Curse of the Depths ».
// Modèle analytique (pas une simulation temps réel) : encode les stats et passifs
// de chaque classe (cf. Player._apply_class_stats) et calcule un DPS effectif, une
// survie effective (EHP) et un score de puissance global, puis signale les classes
// nettement au-dessus/sous la médiane. Aide à ajuster les valeurs AVEC MÉTHODE.
// Bibliothèque standard uniquement. Rien n'est modifié : c'est un outil de mesure.
package main

import (
	"fmt"
	"sort"
)

type Class struct {
	Name    string
	HP      float64
	DMG     float64
	Speed   float64
	Armor   float64
	Crit    float64 // %
	AtkRate float64 // attaques/s (mêlée ~ selon cadence ; distance selon cooldown)
	// Passifs (multiplicateurs effectifs moyens, estimés) :
	DpsPass float64 // bonus DPS moyen du passif (rage, canalisation, ombre, volée…)
	DefPass float64 // bonus de survie du passif (garde, régén, soin/kill…)
	Ranged  bool
	Dash    bool
}

// Stats réelles (Player._apply_class_stats) + estimation des passifs.
var classes = []Class{
	// Garde : -35 % dégâts sous 40 % PV ≈ +12 % survie effective moyenne.
	{"Guerrier", 185, 22, 165, 15, 5, 1.3, 1.00, 1.12, false, false},
	// Dash (survie) + Frappe de l'ombre (crit garanti périodique) ≈ +15 % DPS burst.
	{"Assassin", 70, 15, 250, 4, 22, 2.0, 1.15, 1.25, false, true},
	// Canalisation (1 crit /4 tirs) ≈ +12 % DPS ; distance = survie situationnelle.
	// (Dégâts 19->21 : sim moteur + ce modèle concordent sur un DPS trop bas.)
	{"Mage", 58, 21, 200, 0, 10, 1.6, 1.12, 1.05, true, false},
	// Rage (jusqu'à +50 % à bas PV) ≈ +18 % DPS moyen + régén ≈ +12 % survie.
	{"Berserker", 140, 27, 190, 7, 15, 1.4, 1.18, 1.12, false, false},
	// Volée de 3 flèches à 50 % (après équilibrage) ≈ 1,5× une frappe -> DpsPass 1.5 ;
	// cadence 1/0.35s. (Le modèle sous-estimait le Rôdeur : la sim moteur l'a révélé à +114 %.)
	{"Rôdeur", 82, 16, 220, 4, 18, 2.86, 1.50, 1.05, true, false},
	// Lumière (soin à chaque kill) + régén + grosse armure ≈ +22 % survie.
	{"Paladin", 170, 20, 172, 14, 8, 1.3, 1.00, 1.22, false, false},
}

// DPS effectif : dégâts * (1 + p(crit)*(x2-1)) * cadence * passif DPS.
func (c Class) DPS() float64 {
	critMult := 1.0 + (c.Crit/100.0)*(2.0-1.0)
	return c.DMG * critMult * c.AtkRate * c.DpsPass
}

// Survie effective (EHP) : PV * mitigation d'armure * passif défensif * confort de distance/dash.
func (c Class) EHP() float64 {
	armorMit := 1.0 + c.Armor*0.03 // ~3 % d'EHP par point d'armure (modèle)
	mobility := 1.0
	if c.Ranged {
		mobility += 0.20 // éviter le contact = survie situationnelle
	}
	if c.Dash {
		mobility += 0.15
	}
	return c.HP * armorMit * c.DefPass * mobility
}

// Score de puissance : moyenne géométrique DPS × survie (équilibre offense/défense).
func (c Class) Power() float64 {
	return (c.DPS() * c.EHP())
}

func median(v []float64) float64 {
	s := append([]float64(nil), v...)
	sort.Float64s(s)
	n := len(s)
	if n%2 == 1 {
		return s[n/2]
	}
	return (s[n/2-1] + s[n/2]) / 2
}

func main() {
	powers := make([]float64, len(classes))
	for i, c := range classes {
		powers[i] = c.Power()
	}
	med := median(powers)

	fmt.Println("=== Équilibrage des classes (modèle analytique) ===")
	fmt.Printf("%-11s %8s %8s %8s  %s\n", "Classe", "DPS", "EHP", "Écart", "Note")
	for _, c := range classes {
		dev := (c.Power()/med - 1.0) * 100.0
		note := "OK"
		if dev > 20 {
			note = "⚠ FORT (à surveiller / baisser)"
		} else if dev < -20 {
			note = "⚠ FAIBLE (à renforcer)"
		}
		fmt.Printf("%-11s %8.0f %8.0f %+7.0f%%  %s\n", c.Name, c.DPS(), c.EHP(), dev, note)
	}
	fmt.Printf("\nMédiane de puissance : %.0f\n", med)
	fmt.Println("Écart = puissance relative à la médiane. |écart| ≤ 20 % = équilibré.")
	fmt.Println("NB : modèle approximatif (passifs estimés) — à confirmer en jeu.")
}
