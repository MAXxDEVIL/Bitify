package auth

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/url"
	"sync/atomic"
	"time"

	"golang.org/x/oauth2"
)

func Config(clientID string) *oauth2.Config {
	endpoint := SpotifyEndpoint()
	// Public PKCE clients send the ID in the form, with no client secret.
	endpoint.AuthStyle = oauth2.AuthStyleInParams
	return &oauth2.Config{ClientID: clientID, Endpoint: endpoint}
}

func Login(ctx context.Context, c *oauth2.Config, open func(string) error) (*oauth2.Token, error) {
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return nil, errors.New("cannot open local callback listener")
	}
	// Browser launch can fail before Serve registers the listener with the server.
	defer listener.Close()
	host := listener.Addr().String()
	c.RedirectURL = "http://" + host + "/callback"
	state, verifier := rand.Text(), oauth2.GenerateVerifier()
	result := make(chan string, 1)
	var consumed atomic.Bool
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("Referrer-Policy", "no-referrer")
		w.Header().Set("Content-Security-Policy", "default-src 'none'")
		q, err := url.ParseQuery(r.URL.RawQuery)
		if r.Method != "GET" || r.Host != host || r.URL.EscapedPath() != "/callback" ||
			err != nil || len(q["state"]) != 1 || subtle.ConstantTimeCompare([]byte(q.Get("state")), []byte(state)) != 1 ||
			len(q["code"])+len(q["error"]) != 1 || (q.Get("code") == "" && q.Get("error") == "") {
			http.Error(w, "Invalid callback.", http.StatusBadRequest)
			return
		}
		if !consumed.CompareAndSwap(false, true) {
			http.Error(w, "Callback already used.", http.StatusGone)
			return
		}
		if q.Has("error") {
			http.Error(w, "Authorization declined. Return to Bitify.", http.StatusForbidden)
		} else {
			fmt.Fprintln(w, "Callback received. Return to Bitify to check login status.")
		}
		result <- q.Get("code")
	})
	server := &http.Server{Handler: handler, ReadTimeout: 5 * time.Second, WriteTimeout: 5 * time.Second, MaxHeaderBytes: 8192}
	done := make(chan struct{})
	go func() {
		defer close(done)
		_ = server.Serve(listener)
	}()
	defer server.Close()
	if err := open(c.AuthCodeURL(state, oauth2.S256ChallengeOption(verifier))); err != nil {
		return nil, errors.New("cannot launch browser; check the desktop default browser")
	}
	select {
	case <-ctx.Done():
		return nil, ctx.Err()
	case <-done:
		return nil, errors.New("callback listener stopped")
	case code := <-result:
		drain, cancel := context.WithTimeout(context.Background(), time.Second)
		defer cancel()
		_ = server.Shutdown(drain)
		if code == "" {
			return nil, errors.New("authorization declined or cancelled")
		}
		return checked(c.Exchange(tokenContext(ctx), code, oauth2.VerifierOption(verifier)))
	}
}

func Refresh(ctx context.Context, c *oauth2.Config, current *oauth2.Token) (*oauth2.Token, error) {
	if current.RefreshToken == "" {
		return nil, errors.New("missing refresh token; run bitify login")
	}
	// Explicit refresh must work even before the access token expires.
	seed := &oauth2.Token{RefreshToken: current.RefreshToken}
	return checked(c.TokenSource(tokenContext(ctx), seed).Token())
}

func tokenContext(ctx context.Context) context.Context {
	client := &http.Client{
		Timeout: 20 * time.Second,
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}
	return context.WithValue(ctx, oauth2.HTTPClient, client)
}

func checked(token *oauth2.Token, err error) (*oauth2.Token, error) {
	// Provider errors may include the entire response body.
	var failure *oauth2.RetrieveError
	if errors.As(err, &failure) && failure.ErrorCode == "invalid_grant" {
		return nil, errors.New("authorization expired or invalid; run bitify login")
	}
	if err != nil || token == nil || !token.Valid() || token.Expiry.IsZero() || token.RefreshToken == "" {
		return nil, errors.New("could not obtain a usable Spotify session; check client ID and connection")
	}
	return token, nil
}
