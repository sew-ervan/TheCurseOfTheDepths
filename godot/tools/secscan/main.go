// Scanner de sécurité STATIQUE pour « The Curse of the Depths ».
// Bibliothèque standard uniquement (gratuit, reproductible, hors-ligne, intégrable en CI /
// avant un build). NE modifie rien : il lit et signale. Deux contrôles principaux :
//
//  1. SECRETS EN DUR : mots de passe / clés / jetons littéraux dans le code (.gd / .go).
//  2. RPC `any_peer` NON GARDÉS : tout @rpc("any_peer", …) doit, dans son corps, valider
//     l'expéditeur / l'autorité (_from_host, is_server, get_remote_sender_id) ou borner ses
//     entrées (clamp…). Un handler sans aucune garde = porte ouverte à un client malveillant.
//
// Code de sortie : 0 si aucun problème CRITIQUE, 1 sinon (pour bloquer un build en CI).
//
// Usage : go run . [racine]   (racine par défaut : ../../..  = la racine du dépôt)
package main

import (
	"bufio"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strings"
)

type Finding struct {
	Sev  string // CRITIQUE / ÉLEVÉ / MOYEN / INFO
	File string
	Line int
	Msg  string
}

var (
	// Secret littéral assigné à un identifiant sensible (évite les chaînes vides et les en-têtes).
	reSecret = regexp.MustCompile(`(?i)(password|passwd|secret|api[_-]?key|private[_-]?key|access[_-]?token)\s*[:=]\s*["']([^"']{8,})["']`)
	// Jeton/clé en dur : longue chaîne hex/base64 assignée.
	reHardToken = regexp.MustCompile(`(?i)(token|key|secret)\s*[:=]\s*["']([A-Za-z0-9+/]{24,}={0,2})["']`)
	reAnyPeer   = regexp.MustCompile(`@rpc\(\s*["']any_peer["']`)
	reFuncDecl  = regexp.MustCompile(`^\s*func\s+(\w+)`)
	// ConfigFile déclaré (var c := ConfigFile.new() / var c: ConfigFile) : sa lecture directe construit
	// les « Object(…) » du texte, scripts compris (exécution de code). Passer par scripts/SafeCfg.gd.
	reCfgDecl  = regexp.MustCompile(`var\s+(\w+)\s*(?::\s*ConfigFile|:?=\s*ConfigFile\.new\(\))`)
	reStrToVar = regexp.MustCompile(`\b(str_to_var|bytes_to_var_with_objects)\(|bytes_to_var\([^)]*,\s*true\)`)
	// Gardes acceptées dans le corps d'un handler any_peer.
	guards = []string{"_from_host", "is_server()", "get_remote_sender_id", "multiplayer.is_server",
		"clampi", "clampf", "clamp(", "sender ==", "sender !=", "mini(", "maxi(", ">= 0", "< _n",
		".size()", "has(", "is_multiplayer_authority"}
)

func isFalseSecret(val string) bool {
	low := strings.ToLower(val)
	// Faux positifs courants : noms d'en-têtes, placeholders, chemins.
	for _, f := range []string{"x-token", "content-type", "bearer", "example", "your_", "changeme", "res://", "http"} {
		if strings.Contains(low, f) {
			return true
		}
	}
	return false
}

func scanFile(path string, findings *[]Finding) {
	f, err := os.Open(path)
	if err != nil {
		return
	}
	defer f.Close()
	var lines []string
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 1024*1024), 1024*1024)
	for sc.Scan() {
		lines = append(lines, sc.Text())
	}
	// 3. Lecture de fichier/texte non sûre (code du jeu seulement : les outils de test sont exclus).
	game := strings.HasSuffix(path, ".gd") && !strings.Contains(filepath.ToSlash(path), "/tools/") &&
		!strings.HasSuffix(filepath.ToSlash(path), "/SafeCfg.gd") && strings.Contains(filepath.ToSlash(path), "godot/")
	cfgVars := map[string]bool{}
	if game {
		for _, ln := range lines {
			for _, m := range reCfgDecl.FindAllStringSubmatch(ln, -1) {
				cfgVars[m[1]] = true
			}
		}
	}
	for i, ln := range lines {
		if game {
			code := strings.SplitN(ln, "#", 2)[0]
			for v := range cfgVars {
				if regexp.MustCompile(`\b` + v + `\.(load|parse)\(`).MatchString(code) {
					*findings = append(*findings, Finding{"CRITIQUE", path, i + 1,
						"ConfigFile lu directement : passer par SafeCfg.load_into / parse_into (objets construits = code exécuté)"})
				}
			}
			if reStrToVar.MatchString(code) {
				*findings = append(*findings, Finding{"CRITIQUE", path, i + 1,
					"str_to_var / objets décodés : construit des objets (scripts compris) depuis des données"})
			}
		}
		// 1. Secrets en dur.
		for _, m := range reSecret.FindAllStringSubmatch(ln, -1) {
			if !isFalseSecret(m[2]) {
				*findings = append(*findings, Finding{"CRITIQUE", path, i + 1,
					fmt.Sprintf("secret potentiel en dur (%s=...)", strings.ToLower(m[1]))})
			}
		}
		for _, m := range reHardToken.FindAllStringSubmatch(ln, -1) {
			if !isFalseSecret(m[2]) {
				*findings = append(*findings, Finding{"CRITIQUE", path, i + 1,
					"jeton/clé littéral en dur (longue chaîne assignée)"})
			}
		}
		// 2. RPC any_peer non gardé (seulement .gd).
		if strings.HasSuffix(path, ".gd") && reAnyPeer.MatchString(ln) {
			name, guarded := inspectHandler(lines, i)
			if !guarded {
				*findings = append(*findings, Finding{"CRITIQUE", path, i + 1,
					fmt.Sprintf("RPC any_peer sans garde visible: %s (valider expéditeur/bornes)", name)})
			}
		}
	}
}

// Inspecte le corps du handler suivant l'annotation @rpc à l'index `at` : renvoie son nom et
// si une garde y apparaît dans les ~20 premières lignes (jusqu'au prochain func/@rpc).
func inspectHandler(lines []string, at int) (string, bool) {
	name := "?"
	start := -1
	for i := at + 1; i < len(lines) && i < at+4; i++ {
		if m := reFuncDecl.FindStringSubmatch(lines[i]); m != nil {
			name = m[1]
			start = i
			break
		}
	}
	if start < 0 {
		return name, true // pas un handler reconnaissable : on n'alerte pas
	}
	for i := start; i < len(lines) && i < start+20; i++ {
		if i > start && (reFuncDecl.MatchString(lines[i]) || reAnyPeer.MatchString(lines[i])) {
			break
		}
		for _, g := range guards {
			if strings.Contains(lines[i], g) {
				return name, true
			}
		}
	}
	return name, false
}

func main() {
	root := "../../.."
	if len(os.Args) > 1 {
		root = os.Args[1]
	}
	var findings []Finding
	skip := map[string]bool{".godot": true, ".git": true, "dist": true, "node_modules": true, ".import": true}
	filepath.Walk(root, func(path string, info os.FileInfo, err error) error {
		if err != nil {
			return nil
		}
		if info.IsDir() {
			if skip[info.Name()] {
				return filepath.SkipDir
			}
			return nil
		}
		ext := filepath.Ext(path)
		if ext == ".gd" || ext == ".go" {
			if strings.Contains(path, string(filepath.Separator)+"secscan"+string(filepath.Separator)) {
				return nil // ne pas s'auto-signaler (ce fichier contient les motifs)
			}
			scanFile(path, &findings)
		}
		return nil
	})

	fmt.Println("=== Scan de sécurité statique ===")
	crit := 0
	if len(findings) == 0 {
		fmt.Println("Aucun problème détecté (secrets en dur / RPC any_peer non gardés / lectures de ConfigFile non sûres).")
	}
	for _, f := range findings {
		fmt.Printf("[%s] %s:%d — %s\n", f.Sev, f.File, f.Line, f.Msg)
		if f.Sev == "CRITIQUE" {
			crit++
		}
	}
	fmt.Printf("\nTotal: %d problème(s), dont %d CRITIQUE(s).\n", len(findings), crit)
	if crit > 0 {
		os.Exit(1)
	}
}
