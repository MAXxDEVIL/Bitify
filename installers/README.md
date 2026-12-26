# Bitify release packaging

Build from the repository root on Linux with Bash, Go, OpenSSL, GNU coreutils,
Python 3, JDK 21, Android SDK 35 and Build Tools 35.0.0. Set `JAVA_HOME` and `ANDROID_HOME`.
The script uses the checked-in Gradle wrapper unless `GRADLE` points to an
installed Gradle 8.13 executable.

```sh
scripts/release.sh --test
scripts/test-installers.sh build/releases/v0.1.0-test
```

Tests require `pwsh`, `python3` and `wine`. They run with temporary home and
install directories, simulate all six OS/CPU combinations for the scripted
installers, check the Linux one-click installer and its tamper rejection, and
run the Windows one-click installer under Wine. Run native tests separately
before distributing.

The build creates `build/releases/v<versionName>-test/`. It contains the
self-contained one-click installers:

- `bitify-setup-{linux,darwin}-{amd64,arm64}`
- `BitifySetup-{amd64,arm64}.exe`
- `BitifyInstaller-{amd64,arm64}.app` and `BitifyInstaller-{amd64,arm64}.app.zip`

Each embeds the matching desktop binary and checks its SHA-256 at install time.
It also keeps `install.sh`, `install.ps1`, the six desktop binaries and
`bitify-android.apk`. Private test keys are discarded after packaging. Keep
the test build local. Move an existing output directory aside before rebuilding
the same version.

## Owner-signed builds

Increment `versionCode` and `versionName` in `android/app/build.gradle` for
each production update. Supply these environment variables privately:

- `BITIFY_SIGNING_KEY`: path to an RSA private PEM for signing `SHA256SUMS`.
  Set `BITIFY_SIGNING_PASS` for an encrypted PEM.
- `BITIFY_KEYSTORE`: path to the persistent Android release keystore.
- `BITIFY_ALIAS`, `BITIFY_STORE_PASS`: signing alias and keystore password.
  Set `BITIFY_KEY_PASS` if the key password differs.

Keep keys and backups outside the repository. Never commit passwords or use
test keys for public releases. Run `scripts/release.sh --release`. It writes
`build/releases/v<versionName>/` and does not publish anything. It signs
the APK and the checksum manifest. It does not perform Windows Authenticode
signing or macOS Developer ID signing and notarization.

Before publishing, check signing identities, review dependency notices and
test on each OS. Upload the directory contents as individual assets under
the exact version tag at `MAXxDEVIL/Bitify`. Provide the public key and
installer hashes through an independently trusted channel.

For a full local bundle, use the previously trusted key:

```sh
openssl dgst -sha256 -verify /path/to/trusted-release.pub -signature SHA256SUMS.sig SHA256SUMS
sha256sum --check SHA256SUMS
```

Stop if either check fails. A public key downloaded beside the signature
cannot independently authenticate the publisher.

## HTTPS installation after publication

These examples require a published version and an independently verified
SHA-256 hash of the matching installer. Replace the placeholders first.
Each packaged installer pins its version and binary hashes. It downloads
one binary, verifies it and replaces the old executable in the same directory.

macOS/Linux (`$HOME/.local/bin/bitify`):

```sh
(
  set -eu
  version=v0.1.0
  expected='REPLACE_WITH_TRUSTED_INSTALL_SH_SHA256'
  tmp=$(mktemp)
  trap 'rm -f "$tmp"' EXIT
  curl -q -fsSL --proto '=https' --proto-redir '=https' \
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

Windows PowerShell (`%LOCALAPPDATA%\Programs\Bitify\bitify.exe`):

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

The PowerShell installer adds the installation directory to the user's PATH
unless given `-NoPath`. Neither installer needs administrator privileges.
