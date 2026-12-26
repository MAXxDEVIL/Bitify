//go:build windows

package main

import (
	"os"
	"strings"
	"syscall"
	"unsafe"

	"golang.org/x/sys/windows/registry"
)

func updateUserPath(destDir string) (string, error) {
	key, err := registry.OpenKey(registry.CURRENT_USER, "Environment", registry.QUERY_VALUE|registry.SET_VALUE)
	if err != nil {
		return "", err
	}
	defer key.Close()
	current, kind, err := key.GetStringValue("Path")
	if err != nil && err != registry.ErrNotExist {
		return "", err
	}
	for _, dir := range strings.Split(current, ";") {
		if strings.EqualFold(dir, destDir) {
			return "", nil
		}
	}
	updated := destDir
	if current != "" {
		updated = strings.TrimRight(current, ";") + ";" + destDir
	}
	if kind == registry.EXPAND_SZ {
		err = key.SetExpandStringValue("Path", updated)
	} else {
		err = key.SetStringValue("Path", updated)
	}
	if err != nil {
		return "", err
	}
	_ = os.Setenv("Path", os.Getenv("Path")+";"+destDir)
	return "Reopen your terminal to use bitify.", nil
}

func showDialog(title, message string, isError bool) {
	flags := uintptr(0x40) // MB_ICONINFORMATION
	if isError {
		flags = 0x10 // MB_ICONERROR
	}
	t, err := syscall.UTF16PtrFromString(title)
	if err != nil {
		return
	}
	m, err := syscall.UTF16PtrFromString(message)
	if err != nil {
		return
	}
	syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW").Call(
		0, uintptr(unsafe.Pointer(m)), uintptr(unsafe.Pointer(t)), flags)
}
