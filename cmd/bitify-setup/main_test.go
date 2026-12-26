package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"os"
	"path/filepath"
	"testing"
)

func TestInstallVerifiesAndReplaces(t *testing.T) {
	dir := t.TempDir()
	target := filepath.Join(dir, "bitify")
	if err := os.WriteFile(target, []byte("old"), 0o755); err != nil {
		t.Fatal(err)
	}
	payload := []byte("new bitify binary")
	sum := sha256.Sum256(payload)
	got, _, err := install(payload, hex.EncodeToString(sum[:]), "v0.1.0-test", dir, "bitify", false)
	if err != nil {
		t.Fatal(err)
	}
	if got != target {
		t.Fatalf("target = %q", got)
	}
	data, err := os.ReadFile(target)
	if err != nil || !bytes.Equal(data, payload) {
		t.Fatalf("installed content = %q, err = %v", data, err)
	}
	entries, err := os.ReadDir(dir)
	if err != nil || len(entries) != 1 || entries[0].Name() != "bitify" {
		t.Fatalf("leftover temp files: %v, err = %v", entries, err)
	}
}

func TestInstallRejectsTamperedPayload(t *testing.T) {
	dir := t.TempDir()
	target := filepath.Join(dir, "bitify")
	if err := os.WriteFile(target, []byte("good"), 0o755); err != nil {
		t.Fatal(err)
	}
	sum := sha256.Sum256([]byte("good"))
	if _, _, err := install([]byte("tampered"), hex.EncodeToString(sum[:]), "v0.1.0-test", dir, "bitify", false); err == nil {
		t.Fatal("accepted tampered payload")
	}
	data, err := os.ReadFile(target)
	if err != nil || string(data) != "good" {
		t.Fatalf("existing install damaged: %q, err = %v", data, err)
	}
	entries, err := os.ReadDir(dir)
	if err != nil || len(entries) != 1 {
		t.Fatalf("leftover temp files: %v, err = %v", entries, err)
	}
}

func TestPayloadPath(t *testing.T) {
	if got := payloadPath("windows", "amd64"); got != "assets/bitify-windows-amd64.exe" {
		t.Fatalf("windows payload path = %q", got)
	}
	if got := payloadPath("linux", "arm64"); got != "assets/bitify-linux-arm64" {
		t.Fatalf("linux payload path = %q", got)
	}
}

func TestInstallRejectsMissingDigest(t *testing.T) {
	dir := t.TempDir()
	if _, _, err := install([]byte("payload"), "", "v0.1.0-test", dir, "bitify", false); err == nil {
		t.Fatal("accepted missing digest")
	}
}
