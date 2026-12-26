package store

import (
	"encoding/json"
	"errors"

	"github.com/zalando/go-keyring"
	"golang.org/x/oauth2"
)

const service = "Bitify.Spotify"

var unavailable = errors.New("cannot access OS credential store; check that it is available and unlocked")

func Load(id string) (*oauth2.Token, error) {
	raw, err := keyring.Get(service, id)
	if errors.Is(err, keyring.ErrNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, unavailable
	}
	var token oauth2.Token
	if json.Unmarshal([]byte(raw), &token) != nil || token.RefreshToken == "" || token.AccessToken == "" || token.Expiry.IsZero() {
		return nil, errors.New("invalid stored session; run bitify login")
	}
	return &token, nil
}

func Save(id string, token *oauth2.Token) error {
	data, err := json.Marshal(token)
	if err != nil || keyring.Set(service, id, string(data)) != nil {
		return errors.New("session could not be saved in the OS credential store")
	}
	return nil
}

func Delete(id string) error {
	err := keyring.Delete(service, id)
	if err != nil && !errors.Is(err, keyring.ErrNotFound) {
		return unavailable
	}
	return nil
}
