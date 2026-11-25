// Passerelle Discord Rich Presence pour « The Curse of the Depths ».
// Le jeu (Godot) ne peut pas ouvrir l'IPC local de Discord ; ce petit programme Go s'en
// charge : il parle le protocole IPC de Discord (named pipe sous Windows, socket Unix
// sinon) et expose un endpoint localhost que le jeu interroge. Bibliothèque standard
// uniquement (compile hors-ligne). Aucun service payant.
//
// IMPORTANT : pour que l'activité APPARAISSE réellement dans Discord, il faut :
//   1. créer une application Discord GRATUITE (https://discord.com/developers) -> Client ID ;
//   2. lancer :  discord-presence --client-id <ID>  (Discord doit tourner) ;
//   3. le jeu poste son état sur http://127.0.0.1:8077/presence.
// Sans Client ID ou sans Discord, la passerelle tourne mais ne fait rien (dégradation propre).
// Join/Spectate ne sont PAS implémentés (non simulés) : ils exigent des « secrets » de session.
package main

import (
	"encoding/binary"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"runtime"
	"sync"
	"time"
)

type activity struct {
	State      string                 `json:"state,omitempty"`
	Details    string                 `json:"details,omitempty"`
	Timestamps map[string]int64       `json:"timestamps,omitempty"`
	Assets     map[string]string      `json:"assets,omitempty"`
	Party      map[string]interface{} `json:"party,omitempty"`
}

type Discord struct {
	mu       sync.Mutex
	conn     io.ReadWriteCloser
	clientID string
	start    int64
}

// Chemins IPC candidats selon l'OS.
func ipcPaths() []string {
	if runtime.GOOS == "windows" {
		p := []string{}
		for i := 0; i < 10; i++ {
			p = append(p, fmt.Sprintf(`\\.\pipe\discord-ipc-%d`, i))
		}
		return p
	}
	base := os.Getenv("XDG_RUNTIME_DIR")
	if base == "" {
		base = os.TempDir()
	}
	p := []string{}
	for i := 0; i < 10; i++ {
		p = append(p, fmt.Sprintf("%s/discord-ipc-%d", base, i))
	}
	return p
}

// Encode une frame IPC : [opcode LE][longueur LE][payload JSON].
func writeFrame(w io.Writer, op int32, payload []byte) error {
	var hdr [8]byte
	binary.LittleEndian.PutUint32(hdr[0:], uint32(op))
	binary.LittleEndian.PutUint32(hdr[4:], uint32(len(payload)))
	if _, err := w.Write(hdr[:]); err != nil {
		return err
	}
	_, err := w.Write(payload)
	return err
}

func readFrame(r io.Reader) (int32, []byte, error) {
	var hdr [8]byte
	if _, err := io.ReadFull(r, hdr[:]); err != nil {
		return 0, nil, err
	}
	op := int32(binary.LittleEndian.Uint32(hdr[0:]))
	n := binary.LittleEndian.Uint32(hdr[4:])
	buf := make([]byte, n)
	if _, err := io.ReadFull(r, buf); err != nil {
		return 0, nil, err
	}
	return op, buf, nil
}

// Tente de se connecter à Discord et fait la poignée de main (handshake).
func (d *Discord) connect() bool {
	if d.clientID == "" {
		return false
	}
	for _, p := range ipcPaths() {
		c := dial(p)
		if c == nil {
			continue
		}
		hs, _ := json.Marshal(map[string]interface{}{"v": 1, "client_id": d.clientID})
		if writeFrame(c, 0, hs) != nil {
			c.Close()
			continue
		}
		if _, _, err := readFrame(c); err != nil { // attend READY
			c.Close()
			continue
		}
		d.conn = c
		d.start = time.Now().Unix()
		log.Printf("Discord connecté via %s", p)
		return true
	}
	return false
}

func (d *Discord) setActivity(a activity) {
	d.mu.Lock()
	defer d.mu.Unlock()
	if d.conn == nil {
		if !d.connect() {
			return // Discord absent ou pas de Client ID : no-op propre
		}
	}
	if a.Timestamps == nil {
		a.Timestamps = map[string]int64{"start": d.start}
	}
	frame := map[string]interface{}{
		"cmd":   "SET_ACTIVITY",
		"nonce": fmt.Sprintf("%d", time.Now().UnixNano()),
		"args":  map[string]interface{}{"pid": os.Getpid(), "activity": a},
	}
	payload, _ := json.Marshal(frame)
	if err := writeFrame(d.conn, 1, payload); err != nil {
		log.Printf("Discord déconnecté (%v) — nouvelle tentative au prochain état", err)
		d.conn.Close()
		d.conn = nil
		return
	}
	// Fire-and-forget : la réponse SET_ACTIVITY n'est pas nécessaire (évite de bloquer).
}

func main() {
	clientID := flag.String("client-id", "", "Client ID de l'application Discord (obligatoire pour afficher)")
	addr := flag.String("addr", "127.0.0.1:8077", "endpoint HTTP local que le jeu interroge")
	flag.Parse()

	d := &Discord{clientID: *clientID, start: time.Now().Unix()}
	if *clientID == "" {
		log.Printf("ATTENTION : aucun --client-id. La passerelle tourne mais Discord n'affichera rien.")
	} else {
		d.connect() // tentative initiale (sans bloquer si Discord est absent)
	}

	// POST /presence {state, details, large_image, large_text}
	http.HandleFunc("/presence", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			State      string `json:"state"`
			Details    string `json:"details"`
			LargeImage string `json:"large_image"`
			LargeText  string `json:"large_text"`
			StartTs    int64  `json:"start_ts"`
		}
		json.NewDecoder(r.Body).Decode(&body)
		a := activity{State: body.State, Details: body.Details}
		if body.LargeImage != "" {
			a.Assets = map[string]string{"large_image": body.LargeImage, "large_text": body.LargeText}
		}
		if body.StartTs > 0 {
			a.Timestamps = map[string]int64{"start": body.StartTs} // durée de session
		}
		d.setActivity(a)
		w.WriteHeader(204)
	})
	http.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) {
		connected := d.conn != nil
		json.NewEncoder(w).Encode(map[string]interface{}{"ok": true, "discord_connected": connected, "has_client_id": d.clientID != ""})
	})
	log.Printf("Passerelle Discord sur http://%s", *addr)
	log.Fatal(http.ListenAndServe(*addr, http.DefaultServeMux))
}
