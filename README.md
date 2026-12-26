# Bitify

Bitify provides a Spotify login CLI for Windows, macOS and Linux and a native
Android app. See [source analysis](analysis/README.md) and [release packaging](installers/README.md).

## Install from a trusted local build

The generated files in `build/releases/v0.1.0-test/` are for testing only.
From that directory, run `sh ./install.sh --local .` on Linux or macOS.
On Windows, run `.\install.ps1 -LocalDirectory $PWD.Path` in PowerShell.
Use `bitify --help` after installation. Windows may require reopening the
terminal. The source templates in `installers/` cannot install binaries.

Android users can sideload `bitify-android.apk` on a test device. Each test
package has a disposable signing identity. It cannot update the debug APK or
another test build. Uninstalling an existing build deletes its saved session.

## Desktop setup

Run `bitify login` after installation. Windows, macOS and Linux use Bitify's
public Spotify client ID by default.

For a different Spotify app, set `export BITIFY_CLIENT_ID='your-id'` on
macOS/Linux or `$env:BITIFY_CLIENT_ID = 'your-id'` in PowerShell. Never
enter a client secret. The app owner must register `http://127.0.0.1:8000/callback`.
Bitify uses [PKCE with a dynamic loopback port](https://developer.spotify.com/personal/documentation/web-api/concepts/redirect_uri).

To run from source with Go 1.26.0 or newer:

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
trusted device. Production signing requires the owner's keystore.

1. The Android app owner must register `bitify-login://callback` in the Spotify developer dashboard.
2. Select **Connect Spotify**. The Android client ID is prefilled. Override it only to use your own Spotify app.
3. Approve in the browser. Return to Bitify within three minutes. If Android
   terminates the app during login, start again.

The app uses PKCE and single-use state. Another installed app could claim the
same custom scheme and interrupt the redirect. Use a verified HTTPS App Link
when a controlled domain is available. One session is stored per installation,
encrypted with an Android Keystore key. The app checks expiry on startup and
resume. **Refresh session** forces renewal. **Disconnect** clears local data.
