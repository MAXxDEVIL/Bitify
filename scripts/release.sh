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
(cd "$dir" && sha256sum bitify-* install.* *.txt release.pub > SHA256SUMS)
openssl dgst -sha256 -sign "$BITIFY_SIGNING_KEY" "${pass[@]}" -out "$dir/SHA256SUMS.sig" "$dir/SHA256SUMS"
openssl dgst -sha256 -verify "$dir/release.pub" -signature "$dir/SHA256SUMS.sig" "$dir/SHA256SUMS"
(cd "$dir" && sha256sum --check SHA256SUMS)
mv "$dir" "$out"
echo "Local package: $out"
