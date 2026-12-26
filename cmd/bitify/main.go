package main

import (
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"runtime"
	"time"

	"bitify/internal/auth"
	"bitify/internal/store"
)

const desktopClientID = "8e87cb45b1b548299e4b5098d79df17c"
const usage = "Usage: bitify login|status|refresh|logout\nOptional: set BITIFY_CLIENT_ID to override Bitify's public desktop client ID."

func main() {
	ctx, cancel := signal.NotifyContext(context.Background(), os.Interrupt)
	err := run(ctx, os.Args[1:])
	cancel()
	if err != nil {
		fmt.Fprintln(os.Stderr, "bitify:", err)
		os.Exit(1)
	}
}

func run(ctx context.Context, args []string) error {
	if len(args) == 0 || args[0] == "--help" || args[0] == "-h" {
		fmt.Println(usage)
		return nil
	}
	if len(args) != 1 {
		return errors.New(usage)
	}
	switch args[0] {
	case "login", "status", "refresh", "logout":
	default:
		return errors.New(usage)
	}
	id := os.Getenv("BITIFY_CLIENT_ID")
	if id == "" {
		id = desktopClientID
	}
	if !regexp.MustCompile(`^[a-zA-Z0-9_-]{1,128}$`).MatchString(id) {
		return errors.New("set BITIFY_CLIENT_ID to your public Spotify client ID")
	}
	lock, err := sessionLock()
	if err != nil {
		return err
	}
	defer lock.Close()
	if args[0] == "logout" {
		if err := store.Delete(id); err != nil {
			return err
		}
		fmt.Println("Local session removed.")
		return nil
	}
	c := auth.Config(id)
	ctx, cancel := context.WithTimeout(ctx, 3*time.Minute)
	defer cancel()
	if args[0] == "login" {
		fmt.Println("Complete authorization in your browser. Press Ctrl+C to cancel.")
		token, err := auth.Login(ctx, c, openBrowser)
		if err != nil {
			return err
		}
		if err := store.Save(id, token); err != nil {
			return err
		}
		fmt.Println("Connected.")
		return nil
	}
	token, err := store.Load(id)
	if err != nil {
		return err
	}
	if token == nil {
		if args[0] == "refresh" {
			return errors.New("no session; run bitify login")
		}
		fmt.Println("Signed out.")
		return nil
	}
	if args[0] == "refresh" || !token.Valid() {
		token, err = auth.Refresh(ctx, c, token)
		if err != nil {
			return err
		}
		if err := store.Save(id, token); err != nil {
			return err
		}
	}
	fmt.Println("Local session active. Expires:", token.Expiry.Format(time.RFC3339))
	return nil
}

func openBrowser(link string) error {
	var cmd *exec.Cmd
	switch runtime.GOOS {
	case "windows":
		cmd = exec.Command("rundll32.exe", "url.dll,FileProtocolHandler", link)
	case "darwin":
		cmd = exec.Command("/usr/bin/open", link)
	default:
		cmd = exec.Command("xdg-open", link)
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	go cmd.Wait()
	return nil
}

// Hold the OS lock across read, refresh and write, including concurrent CLI invocations.
func sessionLock() (*os.File, error) {
	dir, err := os.UserConfigDir()
	if err != nil {
		return nil, err
	}
	dir = filepath.Join(dir, "bitify")
	if err := os.MkdirAll(dir, 0700); err != nil {
		return nil, err
	}
	f, err := os.OpenFile(filepath.Join(dir, "session.lock"), os.O_CREATE|os.O_RDWR, 0600)
	if err != nil {
		return nil, err
	}
	if err := tryLock(f); err != nil {
		f.Close()
		return nil, errors.New("cannot lock session; finish any pending Bitify command first")
	}
	return f, nil
}
