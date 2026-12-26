# Bitify

Bitify provides a Spotify login CLI for Windows, macOS and Linux and a native
Android app. Login uses browser OAuth with PKCE; no client secret is required.

## Installation

See [INSTALL.md](INSTALL.md) for macOS, Linux, Windows and Android installation,
checksum verification, first-run steps and troubleshooting.

Generated files in `build/releases/v0.1.0-test/` and
`build/android/bitify-debug.apk` are local test builds signed with disposable
keys. No public release has been published. The source templates in
`installers/` cannot install binaries. For release packaging and signing, see
[installers/README.md](installers/README.md).

## Desktop usage

Run `bitify login` after installation. Windows, macOS and Linux use Bitify's
public Spotify client ID by default.

For a different Spotify app, set `export BITIFY_CLIENT_ID='your-id'` on
macOS/Linux or `$env:BITIFY_CLIENT_ID = 'your-id'` in PowerShell. Never
enter a client secret. The app owner must register `http://127.0.0.1:8000/callback`.
Bitify uses [PKCE with a dynamic loopback port](https://developer.spotify.com/personal/documentation/web-api/concepts/redirect_uri).

```sh
bitify login
bitify status
bitify refresh
bitify logout
```

Login opens your default browser. Complete consent within three minutes or
press Ctrl+C. Bitify requests no additional Spotify scopes. It stores one
session per client ID in Keychain, Windows Credential Manager or Linux
Secret Service. Linux also needs `xdg-open` and a desktop D-Bus session.
There is no plaintext fallback.

Status reports local expiry and refreshes an expiring session on demand.
It cannot confirm remote revocation while a cached token is current.
Refresh forces renewal. Logout removes the local session only. Finish or
cancel a pending command before starting another. The empty `session.lock`
file in the user config directory contains no tokens.

## From source

With Go 1.26.0 or newer:

```sh
go run ./cmd/bitify login
go test ./...
```

Local mock tests need no Spotify account. Android build instructions are in
[INSTALL.md](INSTALL.md). See [source analysis](analysis/README.md) for
architecture and design notes.
