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
echo "Installer checks passed."
