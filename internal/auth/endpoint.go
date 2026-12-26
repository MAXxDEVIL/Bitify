package auth

import "golang.org/x/oauth2"

// SpotifyEndpoint returns an independent configuration for each caller.
func SpotifyEndpoint() oauth2.Endpoint {
	const accounts = "https://accounts.spotify.com"
	return oauth2.Endpoint{
		AuthURL:  accounts + "/authorize",
		TokenURL: accounts + "/api/token",
	}
}
