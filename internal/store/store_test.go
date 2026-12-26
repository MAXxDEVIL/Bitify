package store

import (
	"crypto/rand"
	"os"
	"testing"
	"time"

	"github.com/zalando/go-keyring"
	"golang.org/x/oauth2"
)

func TestSessionRoundTrip(t *testing.T) {
	// Only enable native storage inside a disposable test profile.
	if os.Getenv("BITIFY_TEST_NATIVE_STORE") != "1" {
		keyring.MockInit()
		t.Cleanup(keyring.MockRestore)
	}
	id := "bitify-test-" + rand.Text()
	if token, err := Load(id); err != nil || token != nil {
		t.Fatal("expected an unused test entry")
	}
	t.Cleanup(func() {
		if err := Delete(id); err != nil {
			t.Error("test entry cleanup failed")
		}
	})
	for _, value := range []string{"synthetic-first", "synthetic-second"} {
		want := &oauth2.Token{AccessToken: value, RefreshToken: "fixture", Expiry: time.Now().Add(time.Hour).UTC()}
		if err := Save(id, want); err != nil {
			t.Fatal(err)
		}
		got, err := Load(id)
		if err != nil || got == nil || got.AccessToken != value || got.RefreshToken != want.RefreshToken || !got.Expiry.Equal(want.Expiry) {
			t.Fatal("session round trip failed")
		}
	}
	if err := Delete(id); err != nil {
		t.Fatal(err)
	}
	if token, err := Load(id); err != nil || token != nil {
		t.Fatal("session remained after deletion")
	}
}
