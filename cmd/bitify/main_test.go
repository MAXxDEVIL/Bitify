package main

import (
	"errors"
	"strings"
	"testing"
	"time"

	"bitify/internal/store"
	"github.com/zalando/go-keyring"
	"golang.org/x/oauth2"
)

func TestSessionCommands(t *testing.T) {
	dir := t.TempDir()
	for _, name := range []string{"XDG_CONFIG_HOME", "HOME", "AppData"} {
		t.Setenv(name, dir)
	}
	t.Setenv("BITIFY_CLIENT_ID", "demo")
	keyring.MockInit()
	defer keyring.MockRestore()
	call := func(command string) error { return run(t.Context(), []string{command}) }
	if err := call("refresh"); err == nil {
		t.Fatal("refresh without login succeeded")
	}
	token := &oauth2.Token{AccessToken: "sample", RefreshToken: "sample2", Expiry: time.Now().Add(time.Hour)}
	if err := store.Save("demo", token); err != nil {
		t.Fatal(err)
	}
	if other, err := store.Load("other"); other != nil || err != nil {
		t.Fatal("client sessions were not isolated")
	}
	if err := call("status"); err != nil {
		t.Fatal(err)
	}
	lock, err := sessionLock()
	if err != nil {
		t.Fatal(err)
	}
	if err := call("logout"); err == nil {
		t.Fatal("concurrent session mutation allowed")
	}
	lock.Close()
	if err := call("logout"); err != nil {
		t.Fatal(err)
	}
	if saved, err := store.Load("demo"); saved != nil || err != nil {
		t.Fatal("logout left a session")
	}
	keyring.MockInitWithError(errors.New("private detail"))
	if err := call("status"); err == nil || strings.Contains(err.Error(), "private detail") {
		t.Fatal("credential store failure was ignored or leaked")
	}
}
