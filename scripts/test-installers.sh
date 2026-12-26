#!/usr/bin/env bash
set -euo pipefail
dir=$(cd "${1:?Supply a local release directory}" && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export HOME="$temp/home"
mkdir -p "$HOME" "$temp/bin" "$temp/bad"
(cd "$dir" && sha256sum --check SHA256SUMS)
openssl dgst -sha256 -verify "$dir/release.pub" -signature "$dir/SHA256SUMS.sig" "$dir/SHA256SUMS"
echo invalid > "$temp/tampered"
if openssl dgst -sha256 -verify "$dir/release.pub" -signature "$dir/SHA256SUMS.sig" "$temp/tampered" >/dev/null 2>&1; then
    exit 1
fi

cat > "$temp/bin/uname" <<'EOF'
#!/bin/sh
case "$1" in
    -s) echo "$SYSTEM" ;;
    -m) echo "$CPU" ;;
esac
EOF
chmod +x "$temp/bin/uname"
run() {
    PATH="$temp/bin:$PATH" sh "$dir/install.sh" --local "$1"
}
export SYSTEM CPU
for SYSTEM in Linux Darwin; do
    for CPU in amd64 arm64; do
        asset="bitify-${SYSTEM,,}-$CPU"
        run "$dir"
        cmp "$dir/$asset" "$HOME/.local/bin/bitify"
        echo invalid > "$temp/bad/$asset"
        if run "$temp/bad"; then exit 1; fi
        cmp "$dir/$asset" "$HOME/.local/bin/bitify"
    done
done
CPU=unsupported
if run "$dir"; then exit 1; fi
export LOCALAPPDATA="$temp/windows"
export BITIFY_TEST_DIR="$dir"
export BITIFY_BAD_DIR="$temp/bad"
pwsh -NoProfile -NonInteractive -Command '
    $ErrorActionPreference = "Stop"
    $dir = $env:BITIFY_TEST_DIR
    $installer = Join-Path $dir "install.ps1"
    $target = Join-Path $env:LOCALAPPDATA "Programs/Bitify/bitify.exe"
    $env:PROCESSOR_ARCHITEW6432 = ""
    foreach ($arch in "amd64", "arm64") {
        $env:PROCESSOR_ARCHITECTURE = $arch
        & $installer -NoPath -LocalDirectory $dir
        $asset = "bitify-windows-$arch.exe"
        $good = (Get-FileHash (Join-Path $dir $asset)).Hash
        if ((Get-FileHash $target).Hash -ne $good) { throw "Wrong build" }
        Set-Content (Join-Path $env:BITIFY_BAD_DIR $asset) "invalid"
        try {
            & $installer -NoPath -LocalDirectory $env:BITIFY_BAD_DIR
            throw "Accepted bad download"
        } catch {
            if ($_.Exception.Message -notlike "*checksum mismatch*") { throw }
        }
        if ((Get-FileHash $target).Hash -ne $good) { throw "Damaged install" }
    }
'
setup_home="$temp/setup-home"
mkdir -p "$setup_home"
HOME="$setup_home" "$dir/bitify-setup-linux-amd64" -NoPath >/dev/null
cmp "$dir/bitify-linux-amd64" "$setup_home/.local/bin/bitify"

python3 - "$dir/bitify-linux-amd64" "$dir/bitify-setup-linux-amd64" "$temp/tampered-setup" <<'PY'
import sys
payload = open(sys.argv[1], 'rb').read()
data = bytearray(open(sys.argv[2], 'rb').read())
offset = data.find(payload[:64])
assert offset >= 0
data[offset + 10] ^= 1
open(sys.argv[3], 'wb').write(data)
PY
chmod 755 "$temp/tampered-setup"
bad_home="$temp/tampered-home"
mkdir -p "$bad_home"
if HOME="$bad_home" "$temp/tampered-setup" -NoPath >/dev/null 2>&1; then
    echo "Tampered setup accepted" >&2
    exit 1
fi
if [ -e "$bad_home/.local/bin/bitify" ]; then
    echo "Tampered setup wrote a binary" >&2
    exit 1
fi

if command -v wine >/dev/null; then
    wine_prefix="$temp/wine-setup"
    WINEPREFIX="$wine_prefix" WINEDEBUG=-all wine "$dir/BitifySetup-amd64.exe" -NoPath -NoDialog >/dev/null
    windows_target="$wine_prefix/drive_c/users/${USER:-$(id -un)}/AppData/Local/Programs/Bitify/bitify.exe"
    cmp "$dir/bitify-windows-amd64.exe" "$windows_target"
fi

echo "Installer checks passed."
