package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"unicode/utf8"
)

func call(t *testing.T, h http.HandlerFunc, token string, body any) (int, map[string]any) {
	t.Helper()
	b, _ := json.Marshal(body)
	r := httptest.NewRequest("POST", "/", bytes.NewReader(b))
	r.Header.Set("X-Token", token)
	w := httptest.NewRecorder()
	harden(h)(w, r)
	out := map[string]any{}
	json.Unmarshal(w.Body.Bytes(), &out)
	return w.Code, out
}

func reg(t *testing.T, s *Store, name string) (string, string) {
	t.Helper()
	s.lastReg = map[string]int64{} // la limite par adresse n'est pas l'objet de ces tests
	c, o := call(t, s.handleRegister, "", map[string]string{"name": name})
	if c != 200 {
		t.Fatalf("inscription : %d", c)
	}
	return o["id"].(string), o["token"].(string)
}

// Le jeton n'était jamais écrit : après un redémarrage, plus personne ne pouvait s'identifier.
func TestComptesSurviventAuRedemarrage(t *testing.T) {
	f := filepath.Join(t.TempDir(), "d.json")
	s := newStore(f)
	id, tok := reg(t, s, "Ana")
	s2 := newStore(f)
	if c, _ := call(t, s2.handlePresence, tok, map[string]string{"activity": "Menu"}); c != 200 {
		t.Fatalf("jeton refusé après redémarrage : %d", c)
	}
	if s2.byCode[id].Name != "Ana" {
		t.Fatal("compte perdu")
	}
	if _, err := os.Stat(f + ".tmp"); err == nil {
		t.Fatal("fichier temporaire laissé")
	}
}

// Ancien fichier (tables absentes, sans jeton) : lu sans planter.
func TestAncienFichier(t *testing.T) {
	f := filepath.Join(t.TempDir(), "d.json")
	os.WriteFile(f, []byte(`{"AAAAAAAAA":{"id":"AAAAAAAAA","name":"Vieux"},"BBBBBBBBB":null}`), 0o600)
	s := newStore(f)
	_, tok := reg(t, s, "Neuf")
	if c, _ := call(t, s.handleRequest, tok, map[string]string{"code": "AAAAAAAAA"}); c != 200 {
		t.Fatalf("demande vers un ancien compte : %d", c)
	}
}

// Bloquer quelqu'un à qui on avait écrit : il pouvait encore accepter et devenir ami.
func TestBlocageAnnuleLaDemandeEnvoyee(t *testing.T) {
	s := newStore("")
	a, ta := reg(t, s, "A")
	b, tb := reg(t, s, "B")
	call(t, s.handleRequest, ta, map[string]string{"code": b})
	call(t, s.handleBlock, ta, map[string]string{"code": b})
	if c, _ := call(t, s.handleRespond, tb, map[string]any{"code": a, "accept": true}); c == 200 {
		t.Fatal("demande encore acceptable après blocage")
	}
	if s.byCode[a].Friends[b] {
		t.Fatal("ami malgré le blocage")
	}
}

func TestBornes(t *testing.T) {
	s := newStore("")
	a, ta := reg(t, s, strings.Repeat("é", 40))
	if n := s.byCode[a].Name; !utf8.ValidString(n) || utf8.RuneCountInString(n) != 24 {
		t.Fatalf("nom mal coupé : %q", n)
	}
	for i := 0; i < 50; i++ {
		call(t, s.handleBlock, ta, map[string]string{"code": strings.Repeat("x", 100+i)})
	}
	if len(s.byCode[a].Blocked) != 0 {
		t.Fatal("codes inexistants stockés")
	}
	call(t, s.handlePresence, ta, map[string]string{"activity": strings.Repeat("z", 5000)})
	if len(s.byCode[a].Activity) > 64 {
		t.Fatal("activité non bornée")
	}
}

// À lancer avec -race quand un compilateur C est présent.
func TestAccesSimultanes(t *testing.T) {
	s := newStore("")
	_, ta := reg(t, s, "A")
	var wg sync.WaitGroup
	for i := 0; i < 20; i++ {
		wg.Add(1)
		go func() { defer wg.Done(); call(t, s.handleUsername, ta, map[string]string{"name": "B"}) }()
	}
	wg.Wait()
}
