package main

import (
	"crypto/sha256"
	"embed"
	"encoding/hex"
	"errors"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
)

//go:embed assets
var assets embed.FS

// Set by release packaging with -ldflags.
var version, expected string

func verify(payload []byte, want string) error {
	if len(want) != 64 {
		return errors.New("missing embedded payload digest")
	}
	sum := sha256.Sum256(payload)
	if !strings.EqualFold(hex.EncodeToString(sum[:]), want) {
		return errors.New("embedded payload checksum mismatch")
	}
	return nil
}

func install(payload []byte, want, ver, destDir, name string, updatePath bool) (string, string, error) {
	if err := verify(payload, want); err != nil {
		return "", "", err
	}
	if err := os.MkdirAll(destDir, 0o755); err != nil {
		return "", "", err
	}
	tmp, err := os.CreateTemp(destDir, ".bitify-setup-*")
	if err != nil {
		return "", "", err
	}
	tmpName := tmp.Name()
	defer os.Remove(tmpName)
	if _, err := tmp.Write(payload); err != nil {
		tmp.Close()
		return "", "", err
	}
	if err := tmp.Chmod(0o755); err != nil {
		tmp.Close()
		return "", "", err
	}
	if err := tmp.Close(); err != nil {
		return "", "", err
	}
	target := filepath.Join(destDir, name)
	if err := os.Rename(tmpName, target); err != nil {
		return "", "", err
	}
	hint := ""
	if updatePath {
		hint, err = updateUserPath(destDir)
		if err != nil {
			return target, "", err
		}
	}
	return target, hint, nil
}

func payloadPath(goos, goarch string) string {
	name := "assets/bitify-" + goos + "-" + goarch
	if goos == "windows" {
		name += ".exe"
	}
	return name
}

func run(noPath, noDialog bool) error {
	payload, err := assets.ReadFile(payloadPath(runtime.GOOS, runtime.GOARCH))
	if err != nil {
		return fmt.Errorf("missing embedded payload for %s/%s", runtime.GOOS, runtime.GOARCH)
	}
	var destDir, name string
	switch runtime.GOOS {
	case "windows":
		base := os.Getenv("LOCALAPPDATA")
		if base == "" {
			return errors.New("LOCALAPPDATA is not set")
		}
		destDir = filepath.Join(base, "Programs", "Bitify")
		name = "bitify.exe"
	default:
		home := os.Getenv("HOME")
		if home == "" {
			return errors.New("HOME is not set")
		}
		destDir = filepath.Join(home, ".local", "bin")
		name = "bitify"
	}
	target, hint, err := install(payload, expected, version, destDir, name, !noPath)
	if err != nil {
		return err
	}
	msg := fmt.Sprintf("Installed %s at %s", version, target)
	if hint != "" {
		msg += "\n" + hint
	}
	fmt.Println(msg)
	if !noDialog {
		showDialog("Bitify", msg, false)
	}
	return nil
}

func main() {
	noPath := flag.Bool("NoPath", false, "do not change user PATH")
	noDialog := flag.Bool("NoDialog", false, "do not show a completion dialog")
	flag.Parse()
	if err := run(*noPath, *noDialog); err != nil {
		fmt.Fprintln(os.Stderr, "Bitify setup failed:", err)
		showDialog("Bitify setup failed", err.Error(), true)
		os.Exit(1)
	}
}
