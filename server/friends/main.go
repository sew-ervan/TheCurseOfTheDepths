// Service d'amis INDÉPENDANT DE STEAM pour « The Curse of the Depths ».
// Serveur HTTP/JSON autonome (bibliothèque standard uniquement : compile hors-ligne).
// Comptes par JETON (aucun mot de passe en clair : le client génère/garde un token
// secret reçu à l'inscription), amis, demandes, présence en ligne, invitations, blocage.
//
// Stockage : en mémoire + persistance JSON optionnelle (--data). Pour un déploiement
// réel, voir README.md (hébergement requis — ce service NE tourne PAS en ligne tout seul).
package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"flag"
	"log"
	"net/http"
	"os"
	"sync"
	"time"
)

// Un joueur. Code = identifiant public partageable ; Token = secret d'authentification.
type Player struct {
	ID       string            `json:"id"`     // = Code public (9 caractères)
	Token    string            `json:"-"`      // secret, jamais renvoyé dans les listes
	Name     string            `json:"name"`
	Friends  map[string]bool   `json:"friends"`  // code -> true
	Incoming map[string]bool   `json:"incoming"` // demandes reçues : code -> true
	Outgoing map[string]bool   `json:"outgoing"` // demandes envoyées : code -> true
	Blocked  map[string]bool   `json:"blocked"`  // bloqués : code -> true
	Invites  []Invite          `json:"invites"`  // invitations à rejoindre reçues
	LastSeen int64             `json:"last_seen"`
	Activity string            `json:"activity"` // "Menu", "En jeu", etc.
}

type Invite struct {
	From     string `json:"from"`      // code de l'invitant
	FromName string `json:"from_name"`
	Join     string `json:"join"`      // info de connexion (ex. IP:port LAN, ou code de session)
	At       int64  `json:"at"`
}

// Vue publique d'un ami (pas de token).
type FriendView struct {
	Code     string `json:"code"`
	Name     string `json:"name"`
	Online   bool   `json:"online"`
	Activity string `json:"activity"`
}

type Store struct {
	mu        sync.Mutex
	byCode    map[string]*Player
	byToken   map[string]*Player
	dataPath  string
	// anti-abus : horodatage de la dernière action par token (limitation de débit simple)
	lastAction map[string]int64
}

const onlineWindow = 60 // secondes : en ligne si vu il y a moins de 60 s

func newStore(dataPath string) *Store {
	s := &Store{byCode: map[string]*Player{}, byToken: map[string]*Player{},
		dataPath: dataPath, lastAction: map[string]int64{}}
	s.load()
	return s
}

func randHex(n int) string {
	b := make([]byte, n)
	rand.Read(b)
	return hex.EncodeToString(b)
}

// Code public lisible (9 hex maj), unique.
func (s *Store) newCode() string {
	for {
		c := randHex(5)[:9]
		up := ""
		for _, r := range c {
			if r >= 'a' && r <= 'f' {
				up += string(r - 32)
			} else {
				up += string(r)
			}
		}
		if _, ok := s.byCode[up]; !ok {
			return up
		}
	}
}

func (s *Store) online(p *Player) bool {
	return time.Now().Unix()-p.LastSeen < onlineWindow
}

// Limitation de débit : au plus une action toutes les ~200 ms par token (anti-spam).
func (s *Store) allow(token string) bool {
	now := time.Now().UnixMilli()
	if last, ok := s.lastAction[token]; ok && now-last < 150 {
		return false
	}
	s.lastAction[token] = now
	return true
}

func writeJSON(w http.ResponseWriter, code int, v interface{}) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	json.NewEncoder(w).Encode(v)
}

func (s *Store) auth(r *http.Request) *Player {
	tok := r.Header.Get("X-Token")
	if tok == "" {
		tok = r.URL.Query().Get("token")
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.byToken[tok]
}

// ---- Handlers ----------------------------------------------------------------

// POST /register {name} -> {id, token}
func (s *Store) handleRegister(w http.ResponseWriter, r *http.Request) {
	var body struct{ Name string `json:"name"` }
	json.NewDecoder(r.Body).Decode(&body)
	if body.Name == "" {
		body.Name = "Joueur"
	}
	if len(body.Name) > 24 {
		body.Name = body.Name[:24]
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	p := &Player{
		ID: s.newCode(), Token: randHex(16), Name: body.Name,
		Friends: map[string]bool{}, Incoming: map[string]bool{},
		Outgoing: map[string]bool{}, Blocked: map[string]bool{},
		LastSeen: time.Now().Unix(), Activity: "Hors ligne",
	}
	s.byCode[p.ID] = p
	s.byToken[p.Token] = p
	s.save()
	writeJSON(w, 200, map[string]string{"id": p.ID, "token": p.Token, "name": p.Name})
}

// POST /username {name}
func (s *Store) handleUsername(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	var body struct{ Name string `json:"name"` }
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	if body.Name != "" {
		if len(body.Name) > 24 {
			body.Name = body.Name[:24]
		}
		p.Name = body.Name
	}
	s.save()
	s.mu.Unlock()
	writeJSON(w, 200, map[string]string{"name": p.Name})
}

// POST /presence {activity} -> met à jour last_seen (battement de cœur)
func (s *Store) handlePresence(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	var body struct{ Activity string `json:"activity"` }
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	p.LastSeen = time.Now().Unix()
	if body.Activity != "" {
		p.Activity = body.Activity
	}
	s.mu.Unlock()
	writeJSON(w, 200, map[string]bool{"ok": true})
}

// GET /search?code=XXXX -> {code,name,online}
func (s *Store) handleSearch(w http.ResponseWriter, r *http.Request) {
	if s.auth(r) == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	code := r.URL.Query().Get("code")
	s.mu.Lock()
	defer s.mu.Unlock()
	t, ok := s.byCode[code]
	if !ok {
		writeJSON(w, 404, map[string]string{"error": "not_found"})
		return
	}
	writeJSON(w, 200, FriendView{Code: t.ID, Name: t.Name, Online: s.online(t), Activity: t.Activity})
}

// POST /request {code} -> envoie une demande d'ami
func (s *Store) handleRequest(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil || !s.allow(p.Token) {
		writeJSON(w, 429, map[string]string{"error": "auth_or_rate"})
		return
	}
	var body struct{ Code string `json:"code"` }
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	defer s.mu.Unlock()
	t, ok := s.byCode[body.Code]
	if !ok || t.ID == p.ID {
		writeJSON(w, 404, map[string]string{"error": "not_found"})
		return
	}
	if t.Blocked[p.ID] || p.Blocked[t.ID] {
		writeJSON(w, 403, map[string]string{"error": "blocked"})
		return
	}
	// Si l'autre t'avait déjà demandé -> acceptation mutuelle immédiate.
	if p.Incoming[t.ID] {
		delete(p.Incoming, t.ID)
		delete(t.Outgoing, p.ID)
		p.Friends[t.ID] = true
		t.Friends[p.ID] = true
	} else {
		p.Outgoing[t.ID] = true
		t.Incoming[p.ID] = true
	}
	s.save()
	writeJSON(w, 200, map[string]bool{"ok": true})
}

// POST /respond {code, accept} -> accepte/refuse une demande reçue
func (s *Store) handleRespond(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	var body struct {
		Code   string `json:"code"`
		Accept bool   `json:"accept"`
	}
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	defer s.mu.Unlock()
	t, ok := s.byCode[body.Code]
	if !ok || !p.Incoming[t.ID] {
		writeJSON(w, 404, map[string]string{"error": "no_request"})
		return
	}
	delete(p.Incoming, t.ID)
	delete(t.Outgoing, p.ID)
	if body.Accept {
		p.Friends[t.ID] = true
		t.Friends[p.ID] = true
	}
	s.save()
	writeJSON(w, 200, map[string]bool{"ok": true})
}

// POST /remove {code} -> retire un ami
func (s *Store) handleRemove(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	var body struct{ Code string `json:"code"` }
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(p.Friends, body.Code)
	if t, ok := s.byCode[body.Code]; ok {
		delete(t.Friends, p.ID)
	}
	s.save()
	writeJSON(w, 200, map[string]bool{"ok": true})
}

// POST /block {code}
func (s *Store) handleBlock(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	var body struct{ Code string `json:"code"` }
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	defer s.mu.Unlock()
	p.Blocked[body.Code] = true
	delete(p.Friends, body.Code)
	delete(p.Incoming, body.Code)
	if t, ok := s.byCode[body.Code]; ok {
		delete(t.Friends, p.ID)
		delete(t.Outgoing, p.ID)
	}
	s.save()
	writeJSON(w, 200, map[string]bool{"ok": true})
}

// POST /invite {code, join} -> envoie une invitation à rejoindre
func (s *Store) handleInvite(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	var body struct {
		Code string `json:"code"`
		Join string `json:"join"`
	}
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	defer s.mu.Unlock()
	t, ok := s.byCode[body.Code]
	if !ok || !p.Friends[t.ID] { // on n'invite que ses amis
		writeJSON(w, 403, map[string]string{"error": "not_friend"})
		return
	}
	t.Invites = append(t.Invites, Invite{From: p.ID, FromName: p.Name, Join: body.Join, At: time.Now().Unix()})
	if len(t.Invites) > 10 {
		t.Invites = t.Invites[len(t.Invites)-10:]
	}
	s.save()
	writeJSON(w, 200, map[string]bool{"ok": true})
}

// GET /state -> {me, friends[], incoming[], invites[]} (un seul appel pour tout rafraîchir)
func (s *Store) handleState(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	p.LastSeen = time.Now().Unix() // consulter = présence
	friends := []FriendView{}
	for code := range p.Friends {
		if t, ok := s.byCode[code]; ok {
			friends = append(friends, FriendView{Code: t.ID, Name: t.Name, Online: s.online(t), Activity: t.Activity})
		}
	}
	incoming := []FriendView{}
	for code := range p.Incoming {
		if t, ok := s.byCode[code]; ok {
			incoming = append(incoming, FriendView{Code: t.ID, Name: t.Name, Online: s.online(t)})
		}
	}
	invites := p.Invites
	if invites == nil {
		invites = []Invite{} // jamais null : le client attend un tableau
	}
	resp := map[string]interface{}{
		"me":       map[string]string{"code": p.ID, "name": p.Name},
		"friends":  friends,
		"incoming": incoming,
		"invites":  invites,
	}
	writeJSON(w, 200, resp)
}

// ---- Persistance (optionnelle) ----------------------------------------------
func (s *Store) save() {
	if s.dataPath == "" {
		return
	}
	data, _ := json.MarshalIndent(s.byCode, "", "  ")
	os.WriteFile(s.dataPath, data, 0o644)
}

func (s *Store) load() {
	if s.dataPath == "" {
		return
	}
	data, err := os.ReadFile(s.dataPath)
	if err != nil {
		return
	}
	var m map[string]*Player
	if json.Unmarshal(data, &m) != nil {
		return
	}
	for code, p := range m {
		s.byCode[code] = p
		if p.Token != "" {
			s.byToken[p.Token] = p
		}
	}
}

func main() {
	addr := flag.String("addr", "127.0.0.1:8080", "adresse d'écoute")
	data := flag.String("data", "", "fichier de persistance JSON (vide = mémoire seule)")
	flag.Parse()
	s := newStore(*data)
	mux := http.NewServeMux()
	mux.HandleFunc("/register", s.handleRegister)
	mux.HandleFunc("/username", s.handleUsername)
	mux.HandleFunc("/presence", s.handlePresence)
	mux.HandleFunc("/search", s.handleSearch)
	mux.HandleFunc("/request", s.handleRequest)
	mux.HandleFunc("/respond", s.handleRespond)
	mux.HandleFunc("/remove", s.handleRemove)
	mux.HandleFunc("/block", s.handleBlock)
	mux.HandleFunc("/invite", s.handleInvite)
	mux.HandleFunc("/state", s.handleState)
	mux.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) { writeJSON(w, 200, map[string]bool{"ok": true}) })
	log.Printf("Service d'amis sur http://%s (persistance: %q)", *addr, *data)
	log.Fatal(http.ListenAndServe(*addr, mux))
}
