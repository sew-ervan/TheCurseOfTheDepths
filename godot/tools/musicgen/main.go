// Générateur de MUSIQUE D'AMBIANCE algorithmique pour « The Curse of the Depths ».
// Compose une piste ORIGINALE et DISTINCTE par monde (progression d'accords diatonique propre à
// chaque biome, instrumentation en couches : nappe, basse, arpège, pulsation), pas un filtre sur
// une piste commune. Synthèse additive (ondes douces, basses marquées, peu d'aigus), écho multi-
// tap CIRCULAIRE + passe-bas -> boucle sans couture. Sortie : WAV 44.1 kHz 16 bits mono.
// Bibliothèque standard uniquement (compile hors-ligne). Conversion WAV->OGG : ffmpeg (externe).
package main

import (
	"encoding/binary"
	"fmt"
	"math"
	"os"
	"path/filepath"
)

const sr = 44100.0

// --- Gammes (demi-tons depuis la tonique) ---
var (
	aeolian  = []int{0, 2, 3, 5, 7, 8, 10}  // mineur naturel : lourd, sombre
	lydian   = []int{0, 2, 4, 6, 7, 9, 11}  // majeur #4 : aérien, cosmique
	ionian   = []int{0, 2, 4, 5, 7, 9, 11}  // majeur : noble, lumineux
	phrygian = []int{0, 1, 3, 5, 7, 8, 10}  // b2 : angoisse, dissonance
)

// degToSemi : demi-ton d'un degré de gamme (avec octaves au-delà de 7 degrés).
func degToSemi(mode []int, deg int) int {
	n := len(mode)
	oct := deg / n
	idx := ((deg % n) + n) % n
	return mode[idx] + 12*oct
}

func hz(root float64, semi int) float64 { return root * math.Pow(2, float64(semi)/12.0) }

// Voix additive avec enveloppe ADSR et léger vibrato (phase intégrée). Écrit en CIRCULAIRE dans
// buf (les queues de release repassent au début -> boucle continue).
func voice(buf []float64, startSec, durSec, freq, gain float64, harm []float64, a, d, s, rel, vibDepth, vibRate float64) {
	N := len(buf)
	start := int(startSec * sr)
	nSus := int(durSec * sr)
	nRel := int(rel * sr)
	phase := 0.0
	for i := 0; i < nSus+nRel; i++ {
		idx := (((start+i)%N)+N)%N
		t := float64(i) / sr
		var env float64
		switch {
		case t < a:
			env = t / a
		case t < a+d:
			env = 1 - (1-s)*((t-a)/d)
		case i < nSus:
			env = s
		default:
			env = s * (1 - float64(i-nSus)/float64(nRel))
		}
		vib := 1 + vibDepth*math.Sin(2*math.Pi*vibRate*t)
		phase += 2 * math.Pi * freq * vib / sr
		var v float64
		for h, amp := range harm {
			v += amp * math.Sin(phase*float64(h+1))
		}
		buf[idx] += v * gain * env
	}
}

// Pulsation grave (kick sinus balayé) — présence rythmique discrète sans aigus.
func kick(buf []float64, atSec, gain float64) {
	N := len(buf)
	start := int(atSec * sr)
	dur := int(0.22 * sr)
	phase := 0.0
	for i := 0; i < dur; i++ {
		idx := (((start+i)%N)+N)%N
		t := float64(i) / sr
		f := 110*math.Exp(-22*t) + 42 // balayage 150->42 Hz
		phase += 2 * math.Pi * f / sr
		env := math.Exp(-9 * t)
		buf[idx] += math.Sin(phase) * gain * env
	}
}

type world struct {
	name     string
	root     float64 // Hz de la tonique basse
	mode     []int
	bpm      float64
	chordBts float64 // beats par accord
	prog     []int   // degrés (racine de chaque accord)
	cycles   int
	padGain  float64
	padHarm  []float64
	arpGain  float64 // 0 = pas d'arpège
	arpOct   int     // octave de l'arpège (en degrés d'octave au-dessus de la nappe)
	bassGain float64
	kickGain float64 // 0 = pas de pulsation
	cutoff   float64 // passe-bas (Hz) : plus bas = plus chaud/sourd
}

func main() {
	outDir := "."
	if len(os.Args) > 1 {
		outDir = os.Args[1]
	}
	os.MkdirAll(outDir, 0o755)

	warm := []float64{1.0, 0.0, 0.16, 0.0, 0.05}   // nappe douce (impairs faibles)
	choir := []float64{1.0, 0.45, 0.22, 0.10, 0.05} // plus riche (chœur « divin »)

	worlds := []world{
		// 3 — Pierre / Golem : lourd, martelé, mineur ; pulsation sismique, basse profonde.
		{"amb_stone", 73.42 /*D2*/, aeolian, 66, 4, []int{0, 5, 2, 6}, 3,
			0.30, warm, 0.10, 1, 0.34, 0.16, 3200},
		// 4 — Éther / Aetherax : aérien, lydien, arpèges scintillants, basse légère, peu de pulse.
		{"amb_ether", 110.0 /*A2*/, lydian, 88, 4, []int{0, 3, 4, 1}, 3,
			0.24, warm, 0.20, 2, 0.16, 0.0, 4200},
		// 5 — Le Créateur : noble, majeur, nappes amples « chœur », lent et solennel.
		{"amb_divine", 98.0 /*G2*/, ionian, 58, 4, []int{0, 3, 4, 5}, 3,
			0.30, choir, 0.12, 1, 0.22, 0.0, 3800},
		// 6 — Abysse / Ombre : phrygien sombre, sub-basse continue, lent, oppressant.
		{"amb_abyss", 65.41 /*C2*/, phrygian, 54, 4, []int{0, 1, 0, 6}, 3,
			0.28, warm, 0.08, 1, 0.40, 0.14, 2600},
	}

	for _, w := range worlds {
		path := filepath.Join(outDir, w.name+".wav")
		if err := render(w, path); err != nil {
			fmt.Fprintln(os.Stderr, "ERREUR", w.name, err)
			os.Exit(1)
		}
		fmt.Println("écrit", path)
	}
}

func render(w world, path string) error {
	beat := 60.0 / w.bpm
	totalBeats := float64(len(w.prog)) * w.chordBts * float64(w.cycles)
	totalSec := totalBeats * beat
	N := int(totalSec * sr)
	buf := make([]float64, N)
	chordDur := w.chordBts * beat

	t := 0.0
	for c := 0; c < len(w.prog)*w.cycles; c++ {
		deg := w.prog[c%len(w.prog)]
		// Triade diatonique (tierces empilées dans la gamme) : deg, deg+2, deg+4.
		triad := []int{degToSemi(w.mode, deg), degToSemi(w.mode, deg+2), degToSemi(w.mode, deg+4)}

		// Basse : racine de l'accord une octave sous la tonique, tenue tout l'accord.
		voice(buf, t, chordDur, hz(w.root, degToSemi(w.mode, deg)-12), w.bassGain,
			[]float64{1.0, 0.28, 0.08}, 0.02, 0.3, 0.9, 0.5, 0, 0)

		// Nappe : la triade à l'octave médiane, attaque lente, release qui déborde (lié).
		for _, s := range triad {
			voice(buf, t, chordDur*0.98, hz(w.root, s+12), w.padGain, w.padHarm,
				0.35, 0.6, 0.85, chordDur*0.5, 0.004, 4.5)
		}

		// Arpège : notes de la triade + passage, sur les temps, doux (si activé).
		if w.arpGain > 0 {
			steps := int(w.chordBts * 2) // doubles-croches lentes (2 par temps)
			for k := 0; k < steps; k++ {
				at := t + float64(k)*(chordDur/float64(steps))
				sel := triad[k%len(triad)] + 12*(1+w.arpOct)
				voice(buf, at, chordDur/float64(steps)*0.9, hz(w.root, sel), w.arpGain,
					[]float64{1.0, 0.0, 0.08}, 0.01, 0.1, 0.6, 0.25, 0.006, 5.5)
			}
		}

		// Pulsation : sur les 1er et 3e temps (si activée).
		if w.kickGain > 0 {
			nb := int(w.chordBts)
			for b := 0; b < nb; b += 2 {
				kick(buf, t+float64(b)*beat, w.kickGain)
			}
		}
		t += chordDur
	}

	// Écho multi-tap CIRCULAIRE (espace/ambiance, sans couture à la boucle).
	echo(buf, beat*0.75, []float64{0.30, 0.17, 0.09})
	// Passe-bas chaud (moins d'aigus) — primé en circulaire pour éviter un clic à la boucle.
	lowpass(buf, w.cutoff)
	normalize(buf, 0.86)
	return writeWAV(path, buf)
}

// Écho circulaire additif (feedforward) : out[i] += sum gains[k]*src[i-(k+1)*d]. Seamless par
// construction (lecture modulo N), donc parfait pour une boucle.
func echo(buf []float64, delaySec float64, gains []float64) {
	N := len(buf)
	d := int(delaySec * sr)
	if d <= 0 {
		return
	}
	src := make([]float64, N)
	copy(src, buf)
	for i := 0; i < N; i++ {
		var e float64
		for k, g := range gains {
			e += g * src[(((i-(k+1)*d)%N)+N)%N]
		}
		buf[i] += e
	}
}

// Passe-bas une pôle, primé circulairement (traite les 4000 derniers échantillons avant le début).
func lowpass(buf []float64, cutoff float64) {
	N := len(buf)
	dt := 1.0 / sr
	rc := 1.0 / (2 * math.Pi * cutoff)
	alpha := dt / (rc + dt)
	y := buf[0]
	// warm-up circulaire : prime l'état du filtre avec la fin du buffer (continuité à la boucle).
	for i := N - 4000; i < N; i++ {
		if i < 0 {
			continue
		}
		y += alpha * (buf[i] - y)
	}
	for i := 0; i < N; i++ {
		y += alpha * (buf[i] - y)
		buf[i] = y
	}
}

func normalize(buf []float64, peak float64) {
	mx := 0.0
	for _, v := range buf {
		if a := math.Abs(v); a > mx {
			mx = a
		}
	}
	if mx < 1e-9 {
		return
	}
	g := peak / mx
	for i := range buf {
		// soft-clip tanh léger pour la rondeur
		buf[i] = math.Tanh(buf[i] * g * 1.1)
	}
}

func writeWAV(path string, samples []float64) error {
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	n := len(samples)
	dataLen := n * 2
	f.WriteString("RIFF")
	binary.Write(f, binary.LittleEndian, uint32(36+dataLen))
	f.WriteString("WAVE")
	f.WriteString("fmt ")
	binary.Write(f, binary.LittleEndian, uint32(16))
	binary.Write(f, binary.LittleEndian, uint16(1))      // PCM
	binary.Write(f, binary.LittleEndian, uint16(1))      // mono
	binary.Write(f, binary.LittleEndian, uint32(sr))     // sample rate
	binary.Write(f, binary.LittleEndian, uint32(sr*2))   // byte rate
	binary.Write(f, binary.LittleEndian, uint16(2))      // block align
	binary.Write(f, binary.LittleEndian, uint16(16))     // bits
	f.WriteString("data")
	binary.Write(f, binary.LittleEndian, uint32(dataLen))
	for _, v := range samples {
		if v > 1 {
			v = 1
		} else if v < -1 {
			v = -1
		}
		binary.Write(f, binary.LittleEndian, int16(v*32767))
	}
	return nil
}
