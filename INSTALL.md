# Installing Bitify

Bitify provides a Spotify login CLI for Windows, macOS and Linux, and a native
Android app. Login uses browser OAuth with PKCE; no client secret is required.
See [source analysis](analysis/README.md) for how authentication works and
[release packaging](installers/README.md) for building signed bundles.

No public release has been published yet. The files in
`build/releases/v0.1.0-test/` and `build/android/bitify-debug.apk` are local test
builds signed with disposable keys. Keep them for testing.

## Verify files before installing

Each release directory includes `SHA256SUMS`, `SHA256SUMS.sig` and `release.pub`.
Verify the manifest with a public key you already trust, then check the files:

```sh
openssl dgst -sha256 -verify /path/to/trusted-release.pub -signature SHA256SUMS.sig SHA256SUMS
sha256sum --check SHA256SUMS
```

On macOS without `sha256sum`, use `shasum -a 256 -c SHA256SUMS`. On Windows,
compare `Get-FileHash -LiteralPath <file> -Algorithm SHA256` with the entry in
`SHA256SUMS`; signature verification needs OpenSSL. A `release.pub` downloaded
beside the signature cannot independently authenticate the publisher. Stop if
any check fails.

Installers also verify a pinned SHA-256 digest of the binary before replacing
an existing installation. Never run an installer whose checksum failed.

## macOS and Linux

Supported: macOS or Linux on x86_64 or arm64. No administrator privileges.
Install location: `$HOME/.local/bin/bitify`.

### One-click installer (local test build)

From the release directory, run the binary for your OS and CPU:

```sh
cd build/releases/v0.1.0-test
./bitify-setup-linux-amd64    # Linux x86_64
./bitify-setup-linux-arm64    # Linux arm64
./bitify-setup-darwin-amd64   # macOS Intel
./bitify-setup-darwin-arm64   # macOS Apple Silicon
```

Each binary embeds the matching `bitify` executable and checks its SHA-256
before replacing an existing installation. `-NoPath` leaves `PATH` unchanged;
otherwise the installer prints a hint if `$HOME/.local/bin` is not on `PATH`.

Add the install directory to `PATH` if needed:

```sh
# In ~/.profile, ~/.bashrc or ~/.zshrc
export PATH="$HOME/.local/bin:$PATH"
```

Reopen the terminal, then run `command -v bitify` and `bitify --help`.

On macOS, double-click `BitifyInstaller-arm64.app` or
`BitifyInstaller-amd64.app` (extract from the matching `.app.zip` first). The
app shows a notification or
error dialog. Unsigned builds trigger Gatekeeper until the owner notarizes
them; only open a build whose checksum you verified.

### One-click installer from future public release (`curl`)

Once a `v0.1.0` release is published, download the setup binary over HTTPS,
check its SHA-256 against the trusted entry in `SHA256SUMS`, then run it:

```sh
(
  set -eu
  version=v0.1.0
  case "$(uname -s)" in
    Linux) os=linux ;;
    Darwin) os=darwin ;;
    *) echo "Bitify requires Linux or macOS." >&2; exit 1 ;;
  esac
  case "$(uname -m)" in
    x86_64|amd64) arch=amd64 ;;
    arm64|aarch64) arch=arm64 ;;
    *) echo "Unsupported CPU." >&2; exit 1 ;;
  esac
  asset="bitify-setup-$os-$arch"
  expected='REPLACE_WITH_TRUSTED_SETUP_SHA256'
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  curl -q -fsSL --proto '=https' --proto-redir '=https' --max-time 180 \
    "https://github.com/MAXxDEVIL/Bitify/releases/download/$version/$asset" -o "$tmp"
  if command -v sha256sum >/dev/null; then
    actual=$(sha256sum < "$tmp")
  else
    actual=$(shasum -a 256 < "$tmp")
  fi
  [ "${actual%% *}" = "$expected" ] || { echo "Installer checksum mismatch" >&2; exit 1; }
  chmod 755 "$tmp"
  "$tmp"
)
```

### Scripted installer (`install.sh`)

The packaged `install.sh` verifies a pinned binary digest, needs `curl`, and
supports local or HTTPS installation. The template in `installers/install.sh`
has placeholder digests and cannot install binaries.

From the local release directory:

```sh
cd build/releases/v0.1.0-test
sh ./install.sh --local .
```

From a future published release:

```sh
(
  set -eu
  version=v0.1.0
  expected='REPLACE_WITH_TRUSTED_INSTALL_SH_SHA256'
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  curl -q -fsSL --proto '=https' --proto-redir '=https' --max-time 180 \
    "https://github.com/MAXxDEVIL/Bitify/releases/download/$version/install.sh" -o "$tmp"
  if command -v sha256sum >/dev/null; then
    actual=$(sha256sum < "$tmp")
  else
    actual=$(shasum -a 256 < "$tmp")
  fi
  [ "${actual%% *}" = "$expected" ] || { echo "Installer checksum mismatch" >&2; exit 1; }
  sh "$tmp"
)
```

### Desktop requirements

- macOS: Keychain for session storage.
- Linux: a desktop D-Bus session, Secret Service keyring and `xdg-open`.
  Headless SSH sessions and systems without a keyring cannot store sessions;
  there is no plaintext fallback.

## Windows

Supported: 64-bit Windows on x64 or ARM64, PowerShell 5.1 or newer. No
administrator privileges. Install location:
`%LOCALAPPDATA%\Programs\Bitify\bitify.exe`.

### One-click installer (local test build)

Double-click `BitifySetup-amd64.exe` or `BitifySetup-arm64.exe` in the release
directory, or run one in PowerShell:

```powershell
cd build\releases\v0.1.0-test
.\BitifySetup-amd64.exe
```

Each executable embeds the matching `bitify.exe`, checks its SHA-256 before
replacing an existing installation, and adds the install directory to the user
`PATH`. Use `-NoPath` to skip the `PATH` change and `-NoDialog` to suppress the
completion or error dialog in scripts. Reopen the terminal, then run
`Get-Command bitify` and `bitify --help`.

### One-click installer from future public release (`irm`)

Once a `v0.1.0` release is published, download the setup executable with
`irm`, check its SHA-256 against the trusted entry in `SHA256SUMS`, then run it:

```powershell
$version = 'v0.1.0'
$cpu = $env:PROCESSOR_ARCHITEW6432
if (!$cpu) { $cpu = $env:PROCESSOR_ARCHITECTURE }
switch ($cpu) {
    'AMD64' { $arch = 'amd64' }
    'ARM64' { $arch = 'arm64' }
    default { throw 'Unsupported CPU. Use 64-bit Windows on x64 or ARM64.' }
}
$asset = "BitifySetup-$arch.exe"
$expected = 'REPLACE_WITH_TRUSTED_SETUP_SHA256'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName() + '.exe')
try {
    irm "https://github.com/MAXxDEVIL/Bitify/releases/download/$version/$asset" -OutFile $tmp -ErrorAction Stop
    if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $expected) {
        throw 'Installer checksum mismatch'
    }
    & $tmp -NoDialog
} finally {
    Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
}
```

### Scripted installer (`install.ps1`)

The packaged `install.ps1` verifies a pinned binary digest and supports local
or HTTPS installation. The template in `installers/install.ps1` has placeholder
digests and cannot install binaries.

From the local release directory:

```powershell
cd build\releases\v0.1.0-test
.\install.ps1 -LocalDirectory $PWD.Path
```

From a future published release:

```powershell
$version = 'v0.1.0'
$expected = 'REPLACE_WITH_TRUSTED_INSTALL_PS1_SHA256'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName() + '.ps1')
try {
    irm "https://github.com/MAXxDEVIL/Bitify/releases/download/$version/install.ps1" -OutFile $tmp -ErrorAction Stop
    if ((Get-FileHash -LiteralPath $tmp -Algorithm SHA256).Hash -ne $expected) {
        throw 'Installer checksum mismatch'
    }
    & $tmp
} finally {
    Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
}
```

Without `-LocalDirectory`, `install.ps1` downloads the matching
`bitify-windows-<arch>.exe` asset from the version-tagged release and verifies
its pinned digest. Pass `-NoPath` to leave the user `PATH` unchanged.

Sessions are stored in Windows Credential Manager. Test builds are unsigned:
Windows SmartScreen may warn before execution. Only proceed after verifying the
checksum.

## Android

Supported: Android 8.0 (API 26) or newer; target SDK 35. The app uses an
encrypted local session backed by Android Keystore and sets
`android:allowBackup="false"`.

Local builds:

- `build/releases/v0.1.0-test/bitify-android.apk`: release build signed with a
  disposable test key, listed in `SHA256SUMS`.
- `build/android/bitify-debug.apk`: debug-signed APK built from source.

Verify the test release APK from the release directory:

```sh
sha256sum --check SHA256SUMS
"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify --verbose bitify-android.apk
```

### Install the APK

On the phone, transfer the APK, allow **Install unknown apps** for the app you
open it from, and confirm the install. Over USB with Android SDK
platform-tools installed:

```sh
adb install -r bitify-android.apk
```

Debug and test release APKs use different signing keys. An APK signed with one
key cannot update an installation signed with the other; Android reports
`INSTALL_FAILED_UPDATE_INCOMPATIBLE`. Uninstall the existing Bitify build
first. Uninstalling deletes the saved session. Ongoing updates need the owner's
persistent release keystore.

### First run on Android

1. The Android app owner must register `bitify-login://callback` in the Spotify
   developer dashboard.
2. Open Bitify and select **Connect Spotify**. The Android client ID
   `78009b9f1faa407bad8ff4372fa2e168` is prefilled. Override it only to use
   your own Spotify developer app.
3. Approve in Chrome Custom Tabs and return to Bitify within three minutes.
   If Android terminates the app during login, start again.

The app uses PKCE and single-use state. Another installed app could claim
`bitify-login://callback` and interrupt the redirect. Use a verified HTTPS App
Link when a controlled domain is available. **Refresh session** forces token
renewal; **Disconnect** clears local data.

### Build the debug APK from source

Use JDK 21, Android SDK platform 35 and Build Tools 35.0.0. Set `JAVA_HOME`
and `ANDROID_HOME`, then run from `android/`:

```sh
./gradlew testDebugUnitTest lintDebug assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

For release packaging and owner-signed builds, see
[installers/README.md](installers/README.md).

## First run on desktop

Run `bitify login` after installation. Windows, macOS and Linux use Bitify's
public Spotify client ID by default. To use a different Spotify app, set
`BITIFY_CLIENT_ID` in the environment (`export BITIFY_CLIENT_ID='your-id'` on
macOS/Linux, `$env:BITIFY_CLIENT_ID = 'your-id'` in PowerShell). Never enter a
client secret. The app owner must register
`http://127.0.0.1:8000/callback`; Bitify uses a dynamic loopback port.

Login opens the default browser. Complete consent within three minutes or
press Ctrl+C. Sessions are stored per client ID in Keychain, Windows Credential
Manager or Linux Secret Service.

```sh
bitify status    # local expiry; refreshes an expiring session on demand
bitify refresh   # force renewal
bitify logout    # remove the local session
```

`status` cannot confirm remote revocation while a cached token is current.
`logout` removes the local session only. Finish or cancel a pending command
before starting another. The empty `session.lock` file in the user config
directory contains no tokens.

## Troubleshooting

- **`bitify: command not found` / not recognized:** add the install directory
  to `PATH` and reopen the terminal. On Windows, check
  `%LOCALAPPDATA%\Programs\Bitify\bitify.exe`.
- **Checksum mismatch:** stop. Do not run the file. Re-download from the
  trusted source and re-verify the manifest signature.
- **Embedded payload checksum mismatch:** the one-click installer binary is
  damaged or altered. Re-download it and verify its entry in `SHA256SUMS`.
- **macOS quarantine warning:** after verifying the checksum, remove the
  quarantine attribute on the verified binary with
  `xattr -d com.apple.quarantine "$HOME/.local/bin/bitify"`.
- **Linux login cannot open browser or store session:** run from a desktop
  session with `xdg-open`, D-Bus and a Secret Service keyring available.
- **Android `INSTALL_FAILED_UPDATE_INCOMPATIBLE`:** uninstall the previous
  build first. Saved sessions are deleted on uninstall.
- **Android redirect interrupted:** close other apps that may handle
  `bitify-login://callback`, or use your own Spotify app with a verified HTTPS
  App Link.
