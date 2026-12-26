# Bitify

Bitify provides a Spotify login CLI for Windows, macOS and Linux and a native
Android app. Installers are planned. See [source analysis](analysis/README.md).

## Desktop setup

1. In your Spotify developer app, register `http://127.0.0.1:8000/callback`.
   Bitify uses [PKCE with a dynamic loopback port](https://developer.spotify.com/personal/documentation/web-api/concepts/redirect_uri).
2. Set `BITIFY_CLIENT_ID` to the app's **public client ID** in each shell.
   Never enter a client secret. Use `export BITIFY_CLIENT_ID='your-id'` on
   macOS/Linux or `$env:BITIFY_CLIENT_ID = 'your-id'` in PowerShell.
3. With Go 1.26.0 or newer, run these commands from the project root:

```sh
go run ./cmd/bitify login
go run ./cmd/bitify status
go run ./cmd/bitify refresh
go run ./cmd/bitify logout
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

Run `go test ./...` for local mock tests. No Spotify account is needed.

## Android debug APK

Use JDK 21, Android SDK platform 35 and Build Tools 35.0.0. Set `JAVA_HOME`
and `ANDROID_HOME`, then run from `android/`:

```sh
./gradlew testDebugUnitTest lintDebug assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

The debug build targets Android 8.0 and newer. Use a test account on a
trusted device. Release signing is pending.

1. Register `bitify-login://callback` in the Spotify developer dashboard.
2. Enter the app's public client ID in Bitify and select **Connect Spotify**.
3. Approve in the browser. Return to Bitify within three minutes. If Android
   terminates the app during login, start again.

The app uses PKCE and single-use state. Another installed app could claim the
same custom scheme and interrupt the redirect. Use a verified HTTPS App Link
when a controlled domain is available. One session is stored per installation,
encrypted with an Android Keystore key. The app checks expiry on startup and
resume. **Refresh session** forces renewal. **Disconnect** clears local data.
