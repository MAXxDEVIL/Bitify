#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(awk -F"'" '/^[[:space:]]*versionName / {print "v" $2}' android/app/build.gradle)
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
case "${1:-}" in
    --test) version+=-test ;;
    --release)
        : "${BITIFY_SIGNING_KEY:?Supply a release signing PEM outside the repo}"
        : "${BITIFY_KEYSTORE:?Supply an Android keystore outside the repo}"
        : "${BITIFY_ALIAS:?Supply the Android key alias}"
        : "${BITIFY_STORE_PASS:?Set the keystore password privately}"
        ;;
    *) echo "Usage: scripts/release.sh --test|--release" >&2; exit 2 ;;
esac
tools="${ANDROID_HOME:?Set ANDROID_HOME}/build-tools/35.0.0"
out="$PWD/build/releases/$version"
[[ ! -e $out ]] || { echo "Refusing to overwrite $out" >&2; exit 1; }
mkdir -p build/releases
stage=$(mktemp -d build/releases/.stage.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
dir="$stage/assets"
mkdir "$dir"

# Keep signing credentials out of compiler and test processes.
(
    unset BITIFY_STORE_PASS BITIFY_KEY_PASS BITIFY_SIGNING_PASS
    go test ./...
    (cd android && "${GRADLE:-./gradlew}" --max-workers=4 -q testReleaseUnitTest assembleRelease)
    for os in linux darwin windows; do
        ext=''
        if [[ $os == windows ]]; then ext=.exe; fi
        for arch in amd64 arm64; do
            echo "Building $os/$arch"
            CGO_ENABLED=0 GOOS=$os GOARCH=$arch go build -mod=readonly -trimpath -buildvcs=false \
                -ldflags='-s -w' -o "$dir/bitify-$os-$arch$ext" ./cmd/bitify
        done
    done

    setup_assets=cmd/bitify-setup/assets
    trap 'rm -f "$setup_assets"/bitify-*' EXIT
    for os in linux darwin windows; do
        ext=''
        gui=''
        if [[ $os == windows ]]; then ext=.exe; gui='-H=windowsgui'; fi
        for arch in amd64 arm64; do
            asset="bitify-$os-$arch$ext"
            hash=$(sha256sum < "$dir/$asset")
            cp "$dir/$asset" "$setup_assets/$asset"
            out="bitify-setup-$os-$arch"
            if [[ $os == windows ]]; then out="BitifySetup-$arch.exe"; fi
            CGO_ENABLED=0 GOOS=$os GOARCH=$arch go build -mod=readonly -trimpath -buildvcs=false \
                -ldflags="-s -w -X main.version=$version -X main.expected=${hash%% *} $gui" \
                -o "$dir/$out" ./cmd/bitify-setup
            rm -f "$setup_assets/$asset"
        done
    done
)

if [[ $1 == --test ]]; then
    BITIFY_SIGNING_KEY="$stage/test.pem"
    BITIFY_KEYSTORE="$stage/test.p12"
    BITIFY_ALIAS=bitify-test
    export BITIFY_STORE_PASS="$(openssl rand -hex 24)"
    export BITIFY_KEY_PASS="$BITIFY_STORE_PASS"
    unset BITIFY_SIGNING_PASS
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$BITIFY_SIGNING_KEY" 2>"$stage/key.log"
    "${JAVA_HOME:?}/bin/keytool" -genkeypair -keystore "$BITIFY_KEYSTORE" -storetype PKCS12 \
        -storepass:env BITIFY_STORE_PASS -alias "$BITIFY_ALIAS" -keyalg RSA -keysize 3072 \
        -validity 30 -dname 'CN=Bitify disposable test build'
fi
export BITIFY_KEY_PASS="${BITIFY_KEY_PASS:-$BITIFY_STORE_PASS}"
apk="$dir/bitify-android.apk"
"$tools/apksigner" sign --ks "$BITIFY_KEYSTORE" --ks-key-alias "$BITIFY_ALIAS" \
    --ks-pass env:BITIFY_STORE_PASS --key-pass env:BITIFY_KEY_PASS --v4-signing-enabled false \
    --out "$apk" android/app/build/outputs/apk/release/app-release-unsigned.apk
"$tools/apksigner" verify "$apk"
unset BITIFY_KEY_PASS BITIFY_STORE_PASS

for arch in amd64 arm64; do
    app="$dir/BitifyInstaller-$arch.app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>launch</string>
<key>CFBundleIdentifier</key><string>app.bitify.installer-$arch</string>
<key>CFBundleName</key><string>Bitify Installer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>${version#v}</string>
<key>LSMinimumSystemVersion</key><string>11.0</string>
</dict></plist>
EOF
    cp "$dir/bitify-setup-darwin-$arch" "$app/Contents/MacOS/bitify-setup"
    cat > "$app/Contents/MacOS/launch" <<'EOF'
#!/bin/sh
set -e
cd "$(dirname "$0")"
out=$(./bitify-setup "$@" 2>&1) || status=$?
status=${status:-0}
if [ "$status" -eq 0 ]; then
    BITIFY_SETUP_MSG="$out" osascript -e 'display notification (system attribute "BITIFY_SETUP_MSG") with title "Bitify"' >/dev/null 2>&1 || true
else
    BITIFY_SETUP_MSG="$out" osascript -e 'display dialog (system attribute "BITIFY_SETUP_MSG") with title "Bitify setup failed" buttons {"OK"} default button "OK"' >/dev/null 2>&1 || true
fi
printf '%s\n' "$out"
exit "$status"
EOF
    chmod 755 "$app/Contents/MacOS/launch" "$app/Contents/MacOS/bitify-setup"
    (cd "$dir" && python3 - "$arch" <<'PY'
import os, sys, zipfile
root = f"BitifyInstaller-{sys.argv[1]}.app"
with zipfile.ZipFile(f"{root}.zip", "w", zipfile.ZIP_DEFLATED) as z:
    for base, _, files in os.walk(root):
        for name in files:
            path = os.path.join(base, name)
            info = zipfile.ZipInfo.from_file(path, path)
            info.compress_type = zipfile.ZIP_DEFLATED
            with open(path, "rb") as src, z.open(info, "w") as dst:
                dst.write(src.read())
PY
)
done

cp LICENSE "$dir/LICENSE.txt"
{
    cat "$(go env GOROOT)/LICENSE"
    go list -m -f '{{if .Dir}}{{if not .Main}}{{.Dir}}{{end}}{{end}}' all | while read -r module; do
        [[ -n $module && -f $module/LICENSE ]] || continue
        printf '\n%s\n' "${module##*/}"
        cat "$module/LICENSE"
    done
} > "$dir/desktop-notices.txt"

replace=(-e "s/@VERSION@/$version/g")
for file in "$dir"/bitify-{linux,darwin,windows}-*; do
    name=${file##*/bitify-}
    hash=$(sha256sum < "$file")
    replace+=(-e "s/@${name%.exe}@/${hash%% *}/g")
done
for script in install.sh install.ps1; do
    sed "${replace[@]}" "installers/$script" > "$dir/$script"
    if grep -Eq '@[A-Za-z0-9-]+@' "$dir/$script"; then
        echo "Missing installer digest" >&2
        exit 1
    fi
done
pass=()
if [[ -n ${BITIFY_SIGNING_PASS:-} ]]; then pass=(-passin env:BITIFY_SIGNING_PASS); fi
openssl pkey -in "$BITIFY_SIGNING_KEY" "${pass[@]}" -pubout -out "$dir/release.pub"
(cd "$dir" && sha256sum bitify-* BitifySetup-* BitifyInstaller-*.app.zip install.* *.txt release.pub > SHA256SUMS)
openssl dgst -sha256 -sign "$BITIFY_SIGNING_KEY" "${pass[@]}" -out "$dir/SHA256SUMS.sig" "$dir/SHA256SUMS"
openssl dgst -sha256 -verify "$dir/release.pub" -signature "$dir/SHA256SUMS.sig" "$dir/SHA256SUMS"
(cd "$dir" && sha256sum --check SHA256SUMS)
mv "$dir" "$out"
echo "Local package: $out"
