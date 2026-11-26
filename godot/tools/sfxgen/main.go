// Synthétiseur de SFX HORS LIGNE pour « The Curse of the Depths ».
// Génère des effets sonores ORIGINAUX (synthèse procédurale : oscillateurs + enveloppes +
// bruit), 100 % code maison -> licence CC0, aucune ressource externe, aucun service payant.
// Déterministe (graine fixe par son) : régénérer donne exactement les mêmes fichiers.
// Bibliothèque standard uniquement. Sortie : fichiers WAV PCM 16 bits mono 44.1 kHz.
//
// Usage : go run . <dossier_sortie>   (ex. ../../assets/sounds)
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"path/filepath"
)

const sampleRate = 44100

// Formes d'onde.
const (
	waveSine = iota
	waveSquare
	waveSaw
	waveTri
	waveNoise
)

type params struct {
	wave                            int
	f0, f1                          float64 // fréquence début/fin (glissando exponentiel)
	dur                             float64 // durée (s)
	attack, decay, sustain, release float64 // ADSR (fractions de durée ; sustain = niveau)
	noiseMix                        float64 // 0..1 : part de bruit blanc
	vibrato, vibFreq                float64 // profondeur (demi-tons) / vitesse (Hz) du vibrato
	drive                           float64 // saturation douce (0 = aucune)
	partial2                        float64 // ratio d'une 2e harmonique (0 = aucune)
	gain                            float64 // volume final (0..1)
	seed                            uint32  // graine du bruit (déterminisme)
}

// Bruit déterministe (xorshift) : indépendant de la plateforme.
type rng struct{ s uint32 }

func (r *rng) next() float64 {
	r.s ^= r.s << 13
	r.s ^= r.s >> 17
	r.s ^= r.s << 5
	return float64(r.s)/float64(math.MaxUint32)*2.0 - 1.0
}

func osc(wave int, phase float64, r *rng) float64 {
	switch wave {
	case waveSquare:
		if math.Sin(phase) >= 0 {
			return 1
		}
		return -1
	case waveSaw:
		t := math.Mod(phase/(2*math.Pi), 1.0)
		return 2*t - 1
	case waveTri:
		t := math.Mod(phase/(2*math.Pi), 1.0)
		return 4*math.Abs(t-0.5) - 1
	case waveNoise:
		return r.next()
	default:
		return math.Sin(phase)
	}
}

func env(t, dur, a, d, s, rel float64) float64 {
	at := a * dur
	dt := d * dur
	rt := rel * dur
	st := dur - at - dt - rt
	if st < 0 {
		st = 0
	}
	switch {
	case t < at:
		if at <= 0 {
			return 1
		}
		return t / at
	case t < at+dt:
		if dt <= 0 {
			return 1
		}
		return 1 - (1-s)*(t-at)/dt
	case t < at+dt+st:
		return s
	default:
		if rt <= 0 {
			return 0
		}
		rp := (t - at - dt - st) / rt
		if rp > 1 {
			rp = 1
		}
		return s * (1 - rp)
	}
}

func render(p params) []int16 {
	n := int(p.dur * sampleRate)
	out := make([]int16, n)
	r := &rng{s: p.seed | 1}
	phase, phase2 := 0.0, 0.0
	for i := 0; i < n; i++ {
		t := float64(i) / sampleRate
		frac := t / p.dur
		// Glissando exponentiel f0 -> f1.
		f := p.f0 * math.Pow(p.f1/p.f0, frac)
		if p.vibrato > 0 {
			f *= math.Pow(2.0, p.vibrato/12.0*math.Sin(2*math.Pi*p.vibFreq*t))
		}
		phase += 2 * math.Pi * f / sampleRate
		phase2 += 2 * math.Pi * f * 2.0 / sampleRate
		v := osc(p.wave, phase, r)
		if p.partial2 > 0 {
			v = v*(1-0.4) + osc(p.wave, phase2*p.partial2, r)*0.4
		}
		if p.noiseMix > 0 {
			v = v*(1-p.noiseMix) + r.next()*p.noiseMix
		}
		v *= env(t, p.dur, p.attack, p.decay, p.sustain, p.release)
		if p.drive > 0 {
			v = math.Tanh(v * (1 + p.drive*4))
		}
		v *= p.gain
		if v > 1 {
			v = 1
		} else if v < -1 {
			v = -1
		}
		out[i] = int16(v * 32767)
	}
	return out
}

func writeWAV(path string, samples []int16) error {
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	dataLen := len(samples) * 2
	w := func(v any) { binary.Write(f, binary.LittleEndian, v) }
	f.WriteString("RIFF")
	w(uint32(36 + dataLen))
	f.WriteString("WAVE")
	f.WriteString("fmt ")
	w(uint32(16))            // taille du sous-bloc fmt
	w(uint16(1))             // PCM
	w(uint16(1))             // mono
	w(uint32(sampleRate))    // fréquence d'échantillonnage
	w(uint32(sampleRate * 2)) // octets/s
	w(uint16(2))             // alignement de bloc
	w(uint16(16))            // bits par échantillon
	f.WriteString("data")
	w(uint32(dataLen))
	return binary.Write(f, binary.LittleEndian, samples)
}

// Catalogue des sons générés : nom de fichier -> paramètres de synthèse.
// Chaque son vise une IDENTITÉ reconnaissable (classe / type d'impact).
var catalog = map[string]params{
	// --- Compétences / identité de classe ---
	// Guerrier & Paladin : lourd coup d'acier (souffle grave + impact).
	"sfx_melee_heavy": {waveSaw, 320, 90, 0.22, 0.01, 0.3, 0.3, 0.4, 0.35, 0, 0, 0.6, 0, 0.9, 11},
	// Assassin : taillade vive et sèche (aigu, bref).
	"sfx_slash_light": {waveNoise, 1800, 600, 0.12, 0.005, 0.2, 0.2, 0.3, 0.55, 0, 0, 0.5, 0, 0.75, 23},
	// Rôdeur : flèche (corde + sifflement descendant).
	"sfx_arrow": {waveSaw, 900, 420, 0.14, 0.004, 0.25, 0.25, 0.4, 0.45, 0, 0, 0.4, 0, 0.7, 37},
	// Mage : sort arcanique (scintillement vibré montant).
	"sfx_magic": {waveTri, 700, 1400, 0.30, 0.02, 0.2, 0.5, 0.4, 0.1, 0.9, 14, 0, 1.5, 0.65, 41},
	// Paladin : lumière sacrée (accord chaud, attaque douce).
	"sfx_holy": {waveSine, 520, 660, 0.50, 0.15, 0.2, 0.6, 0.4, 0.05, 0, 0, 0, 1.5, 0.6, 53},
	// Berserker : proc de Rage (grondement grave pulsé).
	"sfx_rage": {waveSquare, 110, 70, 0.40, 0.02, 0.3, 0.5, 0.4, 0.2, 0.6, 9, 0.5, 0, 0.6, 67},
	// Assassin : proc de Frappe de l'ombre (souffle sombre descendant).
	"sfx_shadow": {waveNoise, 520, 120, 0.25, 0.01, 0.3, 0.3, 0.5, 0.7, 0, 0, 0.3, 0, 0.6, 71},
	// Défensif : bouclier / garde (anneau métallique).
	"sfx_shield": {waveSquare, 900, 820, 0.30, 0.004, 0.4, 0.25, 0.4, 0.1, 0, 0, 0, 1.5, 0.55, 83},
	// --- Variété d'impacts ---
	"sfx_impact_light": {waveNoise, 500, 240, 0.08, 0.004, 0.3, 0.1, 0.4, 0.5, 0, 0, 0.3, 0, 0.6, 97},
	"sfx_impact_heavy": {waveNoise, 220, 90, 0.18, 0.004, 0.3, 0.2, 0.4, 0.45, 0, 0, 0.6, 0, 0.75, 101},
	"sfx_crit":         {waveSine, 1500, 900, 0.18, 0.004, 0.2, 0.2, 0.5, 0.4, 0, 0, 0.4, 2.0, 0.7, 103},
	"sfx_hit_boss":     {waveSine, 90, 55, 0.30, 0.004, 0.3, 0.4, 0.4, 0.3, 0, 0, 0.5, 0, 0.8, 107},
	"sfx_kill":         {waveSquare, 520, 120, 0.16, 0.004, 0.25, 0.2, 0.4, 0.45, 0, 0, 0.3, 0, 0.6, 109},
}

func main() {
	outDir := "../../assets/sounds"
	if len(os.Args) > 1 {
		outDir = os.Args[1]
	}
	if err := os.MkdirAll(outDir, 0o755); err != nil {
		fmt.Fprintln(os.Stderr, "mkdir:", err)
		os.Exit(1)
	}
	for name, p := range catalog {
		path := filepath.Join(outDir, name+".wav")
		if err := writeWAV(path, render(p)); err != nil {
			fmt.Fprintln(os.Stderr, "write", name, ":", err)
			os.Exit(1)
		}
		fmt.Printf("généré : %s.wav (%.2fs, %s)\n", name, p.dur, waveName(p.wave))
	}
	fmt.Printf("%d SFX originaux générés dans %s\n", len(catalog), outDir)
}

func waveName(w int) string {
	return [...]string{"sine", "square", "saw", "triangle", "noise"}[w]
}
