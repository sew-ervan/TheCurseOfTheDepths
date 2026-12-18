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
	Avatar   int               `json:"avatar"`   // photo de profil choisie : 0=L'Ombre, 1..6=classes
	Friends  map[string]bool   `json:"friends"`  // code -> true
	Incoming map[string]bool   `json:"incoming"` // demandes reçues : code -> true
	Outgoing map[string]bool   `json:"outgoing"` // demandes envoyées : code -> true
	Blocked  map[string]bool   `json:"blocked"`  // bloqués : code -> true
	Invites  []Invite          `json:"invites"`  // invitations à rejoindre reçues
	LastSeen int64             `json:"last_seen"`
	Activity string            `json:"activity"` // "Menu", "En jeu", etc.
}

// avatarMax : borne supérieure de l'identifiant d'avatar (0=L'Ombre, 1..6=classes). Un identifiant
// est un SIMPLE ENTIER borné -> aucune référence de fichier/URL ne transite (pas de chargement
// arbitraire possible côté client, qui n'indexe que ses textures livrées).
const avatarMax = 6

func clampAvatar(a int) int {
	if a < 0 {
		return 0
	}
	if a > avatarMax {
		return avatarMax
	}
	return a
}

type Invite struct {
	From       string `json:"from"`      // code de l'invitant
	FromName   string `json:"from_name"`
	FromAvatar int    `json:"from_avatar"` // avatar de l'invitant (entier 0..6)
	Join       string `json:"join"`      // info de connexion (ex. IP:port LAN, ou code de session)
	At         int64  `json:"at"`
}

// Vue publique d'un ami (pas de token).
type FriendView struct {
	Code     string `json:"code"`
	Name     string `json:"name"`
	Avatar   int    `json:"avatar"`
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
	// anti-flood de comptes : dernière inscription par IP
	lastReg map[string]int64
}

const onlineWindow = 60 // secondes : en ligne si vu il y a moins de 60 s

// Corps JSON maximal accepté (les requêtes de ce service sont minuscules) : borne
// anti-DoS (épuisement mémoire par corps géant). Au-delà -> 400.
const maxBody = 8 << 10 // 8 KiB

// Bornes de ce qui est CONSERVÉ : sans elles, un seul compte pouvait faire grossir la mémoire et le
// fichier, réécrit en entier à chaque changement.
const (
	maxName     = 24    // caractères
	maxText     = 64    // activité, information de connexion
	maxRelation = 200   // amis, demandes ou blocages par compte
	maxAccounts = 20000 // comptes au total
)

// Coupe à n CARACTÈRES : couper des octets cassait les lettres accentuées.
func clip(t string, n int) string {
	r := []rune(t)
	if len(r) > n {
		r = r[:n]
	}
	return string(r)
}

// Taille max de la table anti-abus avant purge (évite une croissance mémoire non bornée).
const rateMapCap = 50000

func newStore(dataPath string) *Store {
	s := &Store{byCode: map[string]*Player{}, byToken: map[string]*Player{},
		dataPath: dataPath, lastAction: map[string]int64{}, lastReg: map[string]int64{}}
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

// Limitation de débit : au plus une action toutes les ~150 ms par token (anti-spam).
// Appelé sous s.mu. Purge la table si elle grossit trop (anti-fuite mémoire).
func (s *Store) allow(token string) bool {
	now := time.Now().UnixMilli()
	if len(s.lastAction) > rateMapCap {
		for k, t := range s.lastAction {
			if now-t > 60000 { // > 60 s d'inactivité : on oublie
				delete(s.lastAction, k)
			}
		}
	}
	if last, ok := s.lastAction[token]; ok && now-last < 150 {
		return false
	}
	s.lastAction[token] = now
	return true
}

// Anti-flood d'inscription : au plus une inscription toutes les 2 s par IP. Appelé sous s.mu.
func (s *Store) allowRegister(ip string) bool {
	now := time.Now().UnixMilli()
	if len(s.lastReg) > rateMapCap {
		for k, t := range s.lastReg {
			if now-t > 60000 {
				delete(s.lastReg, k)
			}
		}
	}
	if last, ok := s.lastReg[ip]; ok && now-last < 2000 {
		return false
	}
	s.lastReg[ip] = now
	return true
}

// Adresse IP du client (sans le port) pour la limitation par IP.
func clientIP(r *http.Request) string {
	host := r.RemoteAddr
	for i := len(host) - 1; i >= 0; i-- {
		if host[i] == ':' {
			return host[:i]
		}
	}
	return host
}

// Enveloppe un handler : borne la taille du corps (anti-DoS mémoire). La borne de corps
// s'applique à la lecture du Body par les handlers.
func harden(h http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		r.Body = http.MaxBytesReader(w, r.Body, maxBody)
		h(w, r)
	}
}

func writeJSON(w http.ResponseWriter, code int, v interface{}) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	json.NewEncoder(w).Encode(v)
}

// Authentifie via l'en-tête X-Token UNIQUEMENT. On n'accepte PAS le token en query
// string : il fuirait dans les journaux d'accès / l'historique des proxies.
func (s *Store) auth(r *http.Request) *Player {
	tok := r.Header.Get("X-Token")
	if tok == "" {
		return nil
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.byToken[tok]
}

// ---- Handlers ----------------------------------------------------------------

// POST /register {name} -> {id, token}
func (s *Store) handleRegister(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeJSON(w, 405, map[string]string{"error": "method"})
		return
	}
	var body struct{ Name string `json:"name"` }
	json.NewDecoder(r.Body).Decode(&body)
	if body.Name == "" {
		body.Name = "Joueur"
	}
	body.Name = clip(body.Name, maxName)
	s.mu.Lock()
	defer s.mu.Unlock()
	// Anti-flood : limite la création de comptes par IP (évite de remplir la mémoire).
	if !s.allowRegister(clientIP(r)) {
		writeJSON(w, 429, map[string]string{"error": "rate"})
		return
	}
	if len(s.byCode) >= maxAccounts {
		writeJSON(w, 503, map[string]string{"error": "full"})
		return
	}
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
		p.Name = clip(body.Name, maxName)
	}
	name := p.Name // copié sous verrou : une autre requête peut le changer pendant l'envoi
	s.save()
	s.mu.Unlock()
	writeJSON(w, 200, map[string]string{"name": name})
}

// POST /presence {activity} -> met à jour last_seen (battement de cœur)
func (s *Store) handlePresence(w http.ResponseWriter, r *http.Request) {
	p := s.auth(r)
	if p == nil {
		writeJSON(w, 401, map[string]string{"error": "auth"})
		return
	}
	// Avatar en POINTEUR : un ancien client qui ne l'envoie pas laisse la valeur inchangée
	// (rétrocompatibilité). Transmis à CHAQUE battement -> auto-réparation après redémarrage
	// serveur / reconnexion, sans endpoint dédié.
	var body struct {
		Activity string `json:"activity"`
		Avatar   *int   `json:"avatar"`
	}
	json.NewDecoder(r.Body).Decode(&body)
	s.mu.Lock()
	p.LastSeen = time.Now().Unix()
	if body.Activity != "" {
		p.Activity = clip(body.Activity, maxText)
	}
	if body.Avatar != nil {
		p.Avatar = clampAvatar(*body.Avatar)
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
	writeJSON(w, 200, FriendView{Code: t.ID, Name: t.Name, Avatar: t.Avatar, Online: s.online(t), Activity: t.Activity})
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
		if len(p.Outgoing) >= maxRelation || len(t.Incoming) >= maxRelation || len(p.Friends) >= maxRelation {
			writeJSON(w, 409, map[string]string{"error": "limit"})
			return
		}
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
	t, ok := s.byCode[body.Code]
	if !ok || t.ID == p.ID || len(p.Blocked) >= maxRelation {
		writeJSON(w, 404, map[string]string{"error": "not_found"})
		return
	}
	p.Blocked[t.ID] = true
	// Les DEUX sens : la demande déjà envoyée restait acceptable par la personne bloquée.
	delete(p.Friends, t.ID)
	delete(p.Incoming, t.ID)
	delete(p.Outgoing, t.ID)
	delete(t.Friends, p.ID)
	delete(t.Incoming, p.ID)
	delete(t.Outgoing, p.ID)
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
	t.Invites = append(t.Invites, Invite{From: p.ID, FromName: p.Name, FromAvatar: p.Avatar, Join: clip(body.Join, maxText), At: time.Now().Unix()})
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
			friends = append(friends, FriendView{Code: t.ID, Name: t.Name, Avatar: t.Avatar, Online: s.online(t), Activity: t.Activity})
		}
	}
	incoming := []FriendView{}
	for code := range p.Incoming {
		if t, ok := s.byCode[code]; ok {
			incoming = append(incoming, FriendView{Code: t.ID, Name: t.Name, Avatar: t.Avatar, Online: s.online(t)})
		}
	}
	invites := p.Invites
	if invites == nil {
		invites = []Invite{} // jamais null : le client attend un tableau
	}
	resp := map[string]interface{}{
		"me":       map[string]interface{}{"code": p.ID, "name": p.Name, "avatar": p.Avatar},
		"friends":  friends,
		"incoming": incoming,
		"invites":  invites,
	}
	writeJSON(w, 200, resp)
}

// ---- Persistance (optionnelle) ----------------------------------------------

// Forme écrite sur disque : le jeton y figure. Player.Token est exclu du JSON pour ne jamais partir dans
// une réponse ; il manquait donc aussi au fichier, et un redémarrage rendait tous les comptes inutilisables.
type savedPlayer struct {
	*Player
	SavedToken string `json:"token"`
}

func (s *Store) save() {
	if s.dataPath == "" {
		return
	}
	out := make(map[string]savedPlayer, len(s.byCode))
	for code, p := range s.byCode {
		out[code] = savedPlayer{p, p.Token}
	}
	data, err := json.MarshalIndent(out, "", "  ")
	if err != nil {
		log.Printf("sauvegarde impossible : %v", err)
		return
	}
	// 0o600 : le fichier contient les TOKENS (secrets) -> lisible par le seul propriétaire.
	// Écrit à côté puis renommé : une coupure ne laisse jamais un fichier à moitié écrit.
	tmp := s.dataPath + ".tmp"
	if err := os.WriteFile(tmp, data, 0o600); err != nil {
		log.Printf("sauvegarde impossible : %v", err)
		return
	}
	if err := os.Rename(tmp, s.dataPath); err != nil {
		log.Printf("sauvegarde impossible : %v", err)
	}
}

func (s *Store) load() {
	if s.dataPath == "" {
		return
	}
	data, err := os.ReadFile(s.dataPath)
	if err != nil {
		return
	}
	var m map[string]savedPlayer
	if err := json.Unmarshal(data, &m); err != nil {
		// Mis de côté : la prochaine écriture l'aurait remplacé par une base vide.
		log.Printf("fichier illisible, conservé en %s.bad : %v", s.dataPath, err)
		os.Rename(s.dataPath, s.dataPath+".bad")
		return
	}
	for code, sp := range m {
		p := sp.Player
		if p == nil {
			continue
		}
		p.Token = sp.SavedToken
		for _, t := range []*map[string]bool{&p.Friends, &p.Incoming, &p.Outgoing, &p.Blocked} {
			if *t == nil {
				*t = map[string]bool{}
			}
		}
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
	// harden() borne la taille du corps de chaque requête (anti-DoS mémoire).
	mux.HandleFunc("/register", harden(s.handleRegister))
	mux.HandleFunc("/username", harden(s.handleUsername))
	mux.HandleFunc("/presence", harden(s.handlePresence))
	mux.HandleFunc("/search", harden(s.handleSearch))
	mux.HandleFunc("/request", harden(s.handleRequest))
	mux.HandleFunc("/respond", harden(s.handleRespond))
	mux.HandleFunc("/remove", harden(s.handleRemove))
	mux.HandleFunc("/block", harden(s.handleBlock))
	mux.HandleFunc("/invite", harden(s.handleInvite))
	mux.HandleFunc("/state", harden(s.handleState))
	mux.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) { writeJSON(w, 200, map[string]bool{"ok": true}) })
	// Timeouts : anti-Slowloris (connexions lentes qui bloquent les ressources) + borne d'en-têtes.
	srv := &http.Server{
		Addr:           *addr,
		Handler:        mux,
		ReadTimeout:    10 * time.Second,
		WriteTimeout:   15 * time.Second,
		IdleTimeout:    60 * time.Second,
		MaxHeaderBytes: 16 << 10, // 16 KiB
	}
	log.Printf("Service d'amis sur http://%s (persistance: %q)", *addr, *data)
	log.Fatal(srv.ListenAndServe())
}
