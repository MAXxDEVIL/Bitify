//go:build !windows

package main

import (
	"os"
	"strings"
)

func updateUserPath(destDir string) (string, error) {
	for _, dir := range strings.Split(os.Getenv("PATH"), string(os.PathListSeparator)) {
		if dir == destDir {
			return "", nil
		}
	}
	return "Add $HOME/.local/bin to PATH or use the full path.", nil
}

func showDialog(title, message string, isError bool) {}
