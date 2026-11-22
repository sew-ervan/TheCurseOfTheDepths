// Outil d'IA hors-ligne pour The Curse of the Depths.
// Rôle : définir les profils comportementaux (catalogues d'attaques + règles), les VALIDER
// par un simulateur de combat (Utility-AI + mémoire court-terme), produire un rapport
// d'équilibrage, et exporter ai_profiles.json consommé par Godot (GDScript) à l'exécution.
//
// Architecture : Go = outils/équilibrage HORS LIGNE ; GDScript = moteur de décision à
// l'exécution (mêmes règles). Aucun pont natif fragile à l'export.
package main

import (
	"encoding/json"
	"fmt"
	"math"
	"math/rand"
	"os"
	"sort"
)

// --- Modèle de données (exporté en JSON pour Godot) ---

type Attack struct {
	Name     string  `json:"name"`
	Type     string  `json:"type"`      // melee, ranged, aoe, charge, summon, dash, defend
	Damage   float64 `json:"damage"`
	RangeMin float64 `json:"range_min"` // portée utile mini
	RangeMax float64 `json:"range_max"` // portée utile maxi
	Windup   float64 `json:"windup"`    // télégraphe (s) : fenêtre de riposte
	Cooldown float64 `json:"cooldown"`  // recharge (s)
	Weight   float64 `json:"weight"`    // poids de base de sélection
	MinPhase int     `json:"min_phase"` // phase mini (boss) ; 1 = toujours
}

type Profile struct {
	Name       string   `json:"name"`
	Family     string   `json:"family"`       // melee, archer, mage, flyer, summoner, slime, boss
	EngageDist float64  `json:"engage_dist"`  // distance d'engagement
	KeepDist   float64  `json:"keep_dist"`    // distance à maintenir (0 = corps à corps)
	MoveSpeed  float64  `json:"move_speed"`
	FleeHpPct  float64  `json:"flee_hp_pct"`  // fuit sous cette fraction de PV (0 = jamais)
	Phases     int      `json:"phases"`       // nb de phases (1 = ennemi normal)
	MemorySize int      `json:"memory_size"`  // mémoire anti-répétition
	Attacks    []Attack `json:"attacks"`
}

// --- Roster : identité comportementale par famille (adapté aux monstres du jeu) ---

func roster() []Profile {
	return []Profile{
		{Name: "goblin", Family: "melee", EngageDist: 520, KeepDist: 0, MoveSpeed: 110, FleeHpPct: 0, Phases: 1, MemorySize: 2,
			Attacks: []Attack{
				{"slash", "melee", 12, 0, 60, 0.35, 1.2, 1.0, 1},
				{"lunge", "charge", 16, 80, 240, 0.5, 3.0, 0.6, 1},
			}},
		{Name: "skeleton", Family: "melee", EngageDist: 560, KeepDist: 0, MoveSpeed: 150, FleeHpPct: 0, Phases: 1, MemorySize: 2,
			Attacks: []Attack{
				{"quick_slash", "melee", 10, 0, 55, 0.25, 0.9, 1.0, 1},
				{"bone_throw", "ranged", 9, 120, 420, 0.4, 1.8, 0.8, 1},
				{"shield_block", "defend", 0, 0, 120, 0.2, 4.0, 0.4, 1},
			}},
		{Name: "flying_eye", Family: "flyer", EngageDist: 700, KeepDist: 0, MoveSpeed: 190, FleeHpPct: 0, Phases: 1, MemorySize: 2,
			Attacks: []Attack{
				{"dive", "dash", 20, 60, 300, 0.45, 2.2, 1.0, 1},
				{"eye_beam", "ranged", 11, 150, 480, 0.5, 1.6, 0.9, 1},
				{"detonate", "aoe", 40, 0, 70, 0.7, 99, 0.5, 1},
			}},
		{Name: "mushroom", Family: "slime", EngageDist: 440, KeepDist: 180, MoveSpeed: 55, FleeHpPct: 0, Phases: 1, MemorySize: 2,
			Attacks: []Attack{
				{"spore_shot", "ranged", 10, 120, 420, 0.4, 1.6, 1.0, 1},
				{"spore_cloud", "aoe", 8, 0, 160, 0.6, 3.5, 0.5, 1},
			}},
		{Name: "shooter", Family: "archer", EngageDist: 600, KeepDist: 300, MoveSpeed: 90, FleeHpPct: 0, Phases: 1, MemorySize: 2,
			Attacks: []Attack{
				{"arrow", "ranged", 12, 200, 560, 0.45, 1.5, 1.0, 1},
				{"reposition", "dash", 0, 0, 120, 0.2, 2.5, 0.6, 1},
				{"power_arrow", "ranged", 22, 250, 560, 0.8, 4.0, 0.5, 1},
			}},
		{Name: "necromancer", Family: "summoner", EngageDist: 640, KeepDist: 360, MoveSpeed: 70, FleeHpPct: 0.25, Phases: 1, MemorySize: 3,
			Attacks: []Attack{
				{"dark_bolt", "ranged", 14, 150, 560, 0.5, 1.8, 0.9, 1},
				{"summon_skeleton", "summon", 0, 0, 640, 0.9, 7.0, 0.7, 1},
				{"teleport", "dash", 0, 0, 999, 0.3, 5.0, 0.5, 1},
			}},
		{Name: "sorcerer", Family: "mage", EngageDist: 620, KeepDist: 320, MoveSpeed: 80, FleeHpPct: 0, Phases: 1, MemorySize: 3,
			Attacks: []Attack{
				{"fireball", "ranged", 15, 180, 560, 0.5, 1.6, 1.0, 1},
				{"fire_zone", "aoe", 12, 100, 420, 0.8, 4.5, 0.6, 1},
				{"nova", "aoe", 20, 0, 220, 1.0, 6.0, 0.4, 1},
			}},
		// --- BOSS (3 phases, catalogues riches) ---
		bossProfile("boss_roi_gobelin", []Attack{
			{"spread3", "ranged", 10, 150, 560, 0.6, 2.0, 1.0, 1},
			{"charge", "charge", 20, 100, 400, 0.7, 4.0, 0.8, 1},
			{"spread5", "ranged", 10, 150, 560, 0.6, 1.6, 1.0, 2},
			{"summon_add", "summon", 0, 0, 640, 1.0, 8.0, 0.7, 2},
			{"ring_burst", "aoe", 14, 0, 300, 0.9, 5.0, 0.9, 3},
		}),
		bossProfile("boss_roi_liche", []Attack{
			{"bone_spread", "ranged", 11, 150, 560, 0.6, 1.8, 1.0, 1},
			{"teleport_strike", "dash", 16, 0, 300, 0.5, 4.5, 0.7, 1},
			{"summon_skeletons", "summon", 0, 0, 640, 1.0, 7.0, 0.9, 2},
			{"frost_nova", "aoe", 18, 0, 260, 0.9, 5.5, 0.8, 2},
			{"death_ring", "aoe", 16, 0, 320, 1.0, 4.0, 1.0, 3},
		}),
		bossProfile("boss_reine_demoniaque", []Attack{
			{"fire_spread", "ranged", 12, 150, 560, 0.55, 1.7, 1.0, 1},
			{"dive_slash", "dash", 18, 80, 360, 0.5, 4.0, 0.8, 1},
			{"flame_zone", "aoe", 14, 100, 420, 0.8, 4.5, 0.8, 2},
			{"meteor", "aoe", 24, 0, 280, 1.1, 6.0, 0.7, 2},
			{"inferno_ring", "aoe", 18, 0, 340, 1.0, 3.8, 1.0, 3},
		}),
		bossProfile("boss_roi_golem", []Attack{
			{"rock_throw", "ranged", 14, 150, 520, 0.7, 2.2, 1.0, 1},
			{"slam", "aoe", 22, 0, 240, 0.9, 4.5, 0.9, 1},
			{"ground_wave", "aoe", 16, 0, 360, 1.0, 5.0, 0.8, 2},
			{"charge", "charge", 26, 120, 420, 0.8, 5.5, 0.8, 2},
			{"quake", "aoe", 20, 0, 420, 1.2, 4.0, 1.0, 3},
		}),
		bossProfile("boss_aetherax", []Attack{
			{"void_bolts", "ranged", 12, 150, 560, 0.5, 1.6, 1.0, 1},
			{"phase_shift", "dash", 0, 0, 999, 0.4, 5.0, 0.6, 1},
			{"spiral", "ranged", 11, 100, 560, 0.7, 2.5, 0.9, 2},
			{"gravity_well", "aoe", 16, 0, 320, 1.0, 5.5, 0.8, 2},
			{"supernova", "aoe", 28, 0, 420, 1.3, 5.0, 1.0, 3},
		}),
		bossProfile("boss_le_createur", []Attack{
			{"geometry_bolts", "ranged", 13, 150, 560, 0.55, 1.6, 1.0, 1},
			{"summon_shards", "summon", 0, 0, 640, 1.0, 7.0, 0.8, 1},
			{"laser_sweep", "aoe", 18, 100, 520, 0.9, 4.5, 0.9, 2},
			{"radiant_ring", "aoe", 16, 0, 340, 1.0, 3.5, 1.0, 2},
			{"genesis", "aoe", 30, 0, 460, 1.4, 6.0, 1.0, 3},
		}),
	}
}

func bossProfile(name string, atks []Attack) Profile {
	return Profile{Name: name, Family: "boss", EngageDist: 900, KeepDist: 220, MoveSpeed: 90,
		FleeHpPct: 0, Phases: 3, MemorySize: 3, Attacks: atks}
}

// --- Utility-AI : sélection d'action situationnelle + mémoire (les MÊMES règles qu'en GDScript) ---

// score d'une attaque selon l'état ; renvoie <0 si inutilisable.
func scoreAttack(a Attack, dist float64, phase int, cd map[string]float64, mem []string) float64 {
	if a.MinPhase > phase {
		return -1
	}
	if cd[a.Name] > 0 {
		return -1
	}
	// exclusion franche nettement hors de portée utile (>1,3x RangeMax) ; on épargne la
	// mobilité à portée "infinie" (téléport/dash, RangeMax>=900) pour ne pas la bloquer.
	if a.RangeMax < 900 && dist > a.RangeMax*1.3 {
		return -1
	}
	// ajustement de portée : 1.0 si le joueur est dans [RangeMin,RangeMax], dégradé au-delà.
	fit := 1.0
	if dist < a.RangeMin {
		fit = math.Max(0.1, dist/math.Max(1, a.RangeMin))
	} else if dist > a.RangeMax {
		fit = math.Max(0.05, a.RangeMax/math.Max(1, dist))
	}
	s := a.Weight * fit
	// mémoire anti-répétition : pénalise une attaque récente.
	for i, n := range mem {
		if n == a.Name {
			recency := float64(len(mem)-i) / float64(len(mem)+1)
			s *= 1.0 - 0.6*recency
		}
	}
	return s
}

// choisit une attaque : utilité + aléatoire CONTRÔLÉ (roulette pondérée sur les 3 meilleures).
func chooseAttack(p Profile, dist float64, phase int, cd map[string]float64, mem []string, rng *rand.Rand) (Attack, bool) {
	type sc struct {
		a Attack
		s float64
	}
	var opts []sc
	for _, a := range p.Attacks {
		s := scoreAttack(a, dist, phase, cd, mem)
		if s > 0 {
			opts = append(opts, sc{a, s})
		}
	}
	if len(opts) == 0 {
		return Attack{}, false
	}
	sort.Slice(opts, func(i, j int) bool { return opts[i].s > opts[j].s })
	if len(opts) > 3 {
		opts = opts[:3]
	}
	total := 0.0
	for _, o := range opts {
		total += o.s
	}
	r := rng.Float64() * total
	for _, o := range opts {
		r -= o.s
		if r <= 0 {
			return o.a, true
		}
	}
	return opts[0].a, true
}

// --- Simulateur de combat ---

type Metrics struct {
	Profile      string         `json:"profile"`
	Fights       int            `json:"fights"`
	AvgDuration  float64        `json:"avg_duration_s"`
	AvgDPS       float64        `json:"avg_dps"`
	RepeatRate   float64        `json:"repeat_rate"`   // % d'actions identiques consécutives
	TelegraphPct float64        `json:"telegraph_pct"` // % du temps en télégraphe (fenêtre de riposte)
	AttackUse    map[string]int `json:"attack_use"`
	Warnings     []string       `json:"warnings"`
}

// un comportement de joueur simulé.
type playerSim struct {
	dist   float64
	target float64 // distance visée
	speed  float64
}

func simulate(p Profile, fights int, rng *rand.Rand) Metrics {
	m := Metrics{Profile: p.Name, Fights: fights, AttackUse: map[string]int{}}
	totalDur, totalDmg, totalActs, repeats, telegraphT := 0.0, 0.0, 0, 0, 0.0
	behaviors := []playerSim{{600, 40, 220}, {300, 300, 150}, {150, 500, 200}} // agressif, kiteur, hit&run
	for f := 0; f < fights; f++ {
		pb := behaviors[f%len(behaviors)]
		cd := map[string]float64{}
		mem := []string{}
		t, dur := 0.0, 0.0
		phase := 1
		hp := 100.0
		var last string
		for t < 30 && hp > 0 {
			dt := 0.1
			t += dt
			dur += dt
			// phases boss selon PV simulés
			if p.Phases == 3 {
				if hp < 34 {
					phase = 3
				} else if hp < 67 {
					phase = 2
				}
			}
			// mouvement du joueur vers sa distance cible
			if pb.dist < pb.target {
				pb.dist += pb.speed * dt
			} else {
				pb.dist -= pb.speed * dt
			}
			if pb.dist < 20 {
				pb.dist = 20
			}
			for k := range cd {
				cd[k] -= dt
			}
			a, ok := chooseAttack(p, pb.dist, phase, cd, mem, rng)
			if !ok {
				continue
			}
			telegraphT += a.Windup
			cd[a.Name] = a.Cooldown
			m.AttackUse[a.Name]++
			totalActs++
			if a.Name == last {
				repeats++
			}
			last = a.Name
			mem = append(mem, a.Name)
			if len(mem) > p.MemorySize {
				mem = mem[1:]
			}
			// dégâts si la portée colle
			if pb.dist >= a.RangeMin-40 && pb.dist <= a.RangeMax+40 {
				totalDmg += a.Damage
			}
			// le joueur "use" le boss/ennemi
			hp -= 3.5
		}
		totalDur += dur
	}
	m.AvgDuration = totalDur / float64(fights)
	if totalDur > 0 {
		m.AvgDPS = totalDmg / totalDur
	}
	if totalActs > 0 {
		m.RepeatRate = float64(repeats) / float64(totalActs) * 100
	}
	m.TelegraphPct = telegraphT / totalDur * 100
	// garde-fous d'équilibrage
	if m.RepeatRate > 40 {
		m.Warnings = append(m.Warnings, "répétition élevée (>40%) : enrichir le catalogue ou la mémoire")
	}
	if m.TelegraphPct < 8 {
		m.Warnings = append(m.Warnings, "peu de télégraphe (<8%) : attaques peu lisibles")
	}
	if len(m.AttackUse) < 2 && len(p.Attacks) >= 2 {
		m.Warnings = append(m.Warnings, "catalogue sous-exploité : une attaque domine")
	}
	return m
}

func main() {
	rng := rand.New(rand.NewSource(42))
	profs := roster()

	// 1) export des profils pour Godot
	outDir := "../../assets/data"
	if len(os.Args) > 1 {
		outDir = os.Args[1]
	}
	pj, _ := json.MarshalIndent(map[string]any{"version": 1, "profiles": profs}, "", "  ")
	if err := os.WriteFile(outDir+"/ai_profiles.json", pj, 0644); err != nil {
		fmt.Println("ERREUR écriture profils:", err)
		os.Exit(1)
	}
	fmt.Printf("[ai] %d profils -> %s/ai_profiles.json\n", len(profs), outDir)

	// 2) simulation + rapport d'équilibrage
	var reports []Metrics
	fmt.Println("\n=== RAPPORT D'ÉQUILIBRAGE (simulation 30 combats/ennemi) ===")
	fmt.Printf("%-22s %7s %6s %8s %9s  %s\n", "profil", "durée", "dps", "répét%", "télég%", "alertes")
	for _, p := range profs {
		m := simulate(p, 30, rng)
		reports = append(reports, m)
		warn := "ok"
		if len(m.Warnings) > 0 {
			warn = fmt.Sprintf("%d alerte(s)", len(m.Warnings))
		}
		fmt.Printf("%-22s %6.1fs %6.1f %7.1f %8.1f  %s\n", p.Name, m.AvgDuration, m.AvgDPS, m.RepeatRate, m.TelegraphPct, warn)
	}
	rj, _ := json.MarshalIndent(reports, "", "  ")
	os.WriteFile(outDir+"/ai_balance_report.json", rj, 0644)
	fmt.Printf("\n[ai] rapport -> %s/ai_balance_report.json\n", outDir)
}
