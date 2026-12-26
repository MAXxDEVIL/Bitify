package auth

import (
	"context"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"

	"golang.org/x/oauth2"
)

func TestLoginAndRefresh(t *testing.T) {
	type attempt struct{ challenge, redirect string }
	pending := make(chan attempt, 1)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" || r.FormValue("client_id") != "demo" || r.Header.Get("Authorization") != "" || r.Form.Has("client_secret") {
			t.Error("expected public client POST")
		}
		w.Header().Set("Content-Type", "application/json")
		switch r.FormValue("grant_type") {
		case "authorization_code":
			want := <-pending
			if r.FormValue("code") != "sample" || r.FormValue("redirect_uri") != want.redirect ||
				oauth2.S256ChallengeFromVerifier(r.FormValue("code_verifier")) != want.challenge {
				t.Error("incorrect exchange")
			}
			fmt.Fprint(w, `{"access_token":"first","refresh_token":"keep","expires_in":3600}`)
		case "refresh_token":
			if r.FormValue("refresh_token") != "keep" {
				t.Error("missing refresh token")
			}
			fmt.Fprint(w, `{"access_token":"second","expires_in":3600}`)
		default:
			t.Error("unexpected grant")
		}
	}))
	defer server.Close()
	c := Config("demo")
	c.Endpoint.TokenURL = server.URL
	ctx, cancel := context.WithTimeout(t.Context(), 5*time.Second)
	defer cancel()
	token, err := Login(ctx, c, func(link string) error {
		u, err := url.Parse(link)
		if err != nil {
			return err
		}
		q := u.Query()
		challenge, redirect := q.Get("code_challenge"), q.Get("redirect_uri")
		pending <- attempt{challenge, redirect}
		state := q.Get("state")
		if state == "" || challenge == "" || q.Get("code_challenge_method") != "S256" {
			t.Fatal("missing PKCE or state")
		}
		for _, bad := range []string{"wrong", state + "&state=other", state + "&error=denied"} {
			callback(t, redirect+"?code=sample&state="+bad, 400)
		}
		callback(t, redirect+"?code=sample&state="+state, 200)
		callback(t, redirect+"?code=sample&state="+state, 410)
		return nil
	})
	if err != nil || token.AccessToken != "first" {
		t.Fatalf("login failed: %v", err)
	}
	next, err := Refresh(ctx, c, token)
	if err != nil || next.AccessToken != "second" || next.RefreshToken != "keep" {
		t.Fatalf("refresh failed: %v", err)
	}
}

func TestRefreshErrors(t *testing.T) {
	for _, status := range []int{400, 429, 503} {
		s := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(status)
			fmt.Fprint(w, `{"error":"invalid_grant","error_description":"private detail"}`)
		}))
		c := Config("demo")
		c.Endpoint.TokenURL = s.URL
		_, err := Refresh(t.Context(), c, &oauth2.Token{RefreshToken: "sample"})
		s.Close()
		if err == nil || strings.Contains(err.Error(), "private detail") {
			t.Fatal("provider error ignored or leaked")
		}
	}
}

func TestCancellation(t *testing.T) {
	ctx, cancel := context.WithCancel(t.Context())
	defer cancel()
	_, err := Login(ctx, Config("demo"), func(string) error {
		cancel()
		return nil
	})
	if err != context.Canceled {
		t.Fatalf("expected cancellation, got %v", err)
	}
}

func callback(t *testing.T, link string, want int) {
	t.Helper()
	resp, err := (&http.Client{Timeout: time.Second}).Get(link)
	if err != nil {
		t.Fatal("callback unavailable")
	}
	defer resp.Body.Close()
	if resp.StatusCode != want {
		t.Fatalf("callback status %d, want %d", resp.StatusCode, want)
	}
}

func TestDenied(t *testing.T) {
	ctx, cancel := context.WithTimeout(t.Context(), 3*time.Second)
	defer cancel()
	_, err := Login(ctx, Config("demo"), func(link string) error {
		u, _ := url.Parse(link)
		q := u.Query()
		callback(t, q.Get("redirect_uri")+"?error=access_denied&state="+q.Get("state"), 403)
		return nil
	})
	if err == nil || ctx.Err() != nil {
		t.Fatal("expected immediate denial")
	}
}
