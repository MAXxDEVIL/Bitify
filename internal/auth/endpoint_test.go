package auth

import (
	"testing"

	"golang.org/x/oauth2"
)

func TestSpotifyEndpoint(t *testing.T) {
	want := oauth2.Endpoint{
		AuthURL:   "https://accounts.spotify.com/authorize",
		TokenURL:  "https://accounts.spotify.com/api/token",
		AuthStyle: oauth2.AuthStyleAutoDetect,
	}
	got := SpotifyEndpoint()
	if got != want {
		t.Fatalf("endpoint = %+v, want %+v", got, want)
	}
	got.TokenURL = "https://example.invalid"
	if SpotifyEndpoint() != want {
		t.Fatal("caller changed the default endpoint")
	}
}
