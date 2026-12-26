#!/bin/sh
# Release packaging replaces the version and digest placeholders.
set -eu
version='@VERSION@'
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
case "$os-$arch" in
    linux-amd64) expected='@linux-amd64@' ;;
    linux-arm64) expected='@linux-arm64@' ;;
    darwin-amd64) expected='@darwin-amd64@' ;;
    darwin-arm64) expected='@darwin-arm64@' ;;
esac
if [ "${#expected}" -ne 64 ]; then
    echo "Use the packaged installer, not the source template." >&2
    exit 1
fi
asset="bitify-$os-$arch"
dest="${HOME:?}/.local/bin"
mkdir -p "$dest"
tmp=$(mktemp "$dest/.bitify.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
if [ "$#" -eq 2 ] && [ "$1" = "--local" ]; then
    cp "$2/$asset" "$tmp"
elif [ "$#" -eq 0 ]; then
    curl -q -fsSL --proto '=https' --proto-redir '=https' --max-time 180 \
        "https://github.com/MAXxDEVIL/Bitify/releases/download/$version/$asset" -o "$tmp"
else
    echo "Usage: install.sh [--local DIRECTORY]" >&2
    exit 1
fi
if command -v sha256sum >/dev/null; then
    sum=$(sha256sum < "$tmp")
else
    sum=$(shasum -a 256 < "$tmp")
fi
if [ "${sum%% *}" != "$expected" ]; then
    echo "Bitify checksum mismatch. Installation stopped." >&2
    exit 1
fi
if [ -d "$dest/bitify" ]; then
    echo "Destination is a directory." >&2
    exit 1
fi
chmod 755 "$tmp"
mv -f "$tmp" "$dest/bitify"
echo "Installed $version at $dest/bitify"
case ":$PATH:" in
    *":$dest:"*) ;;
    *) echo 'Add $HOME/.local/bin to PATH or use the full path.' ;;
esac
