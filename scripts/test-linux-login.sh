#!/usr/bin/env bash
set -euo pipefail
binary=${1:?Supply a Linux Bitify binary}
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export HOME="$temp" XDG_CONFIG_HOME="$temp/config"
unset BITIFY_CLIENT_ID
export DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null
export PATH="$temp:$PATH"

# Simulate browser denial without contacting Spotify or touching a user profile.
cat > "$temp/xdg-open" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ $1 == https://accounts.spotify.com/authorize\?* ]]
[[ $1 =~ [\?\&]client_id=$EXPECTED_ID\& ]]
[[ $1 == *code_challenge_method=S256* ]]
[[ $1 =~ [\?\&]state=([a-zA-Z0-9_-]+) ]]
state=${BASH_REMATCH[1]}
[[ $1 =~ [\?\&]redirect_uri=http%3A%2F%2F127\.0\.0\.1%3A([0-9]+)%2Fcallback(\&|$) ]]
port=${BASH_REMATCH[1]}
url="http://127.0.0.1:$port/callback"
status=$(curl -q --noproxy '*' --max-time 3 -s -o /dev/null -w '%{http_code}' "$url?error=access_denied&state=wrong")
[[ $status == 400 ]]
curl -q --noproxy '*' --max-time 3 -s -o /dev/null "$url?error=access_denied&state=$state"
EOF
chmod 700 "$temp/xdg-open"
check_login() {
    if timeout 10 "$binary" login >"$temp/output" 2>&1; then
        echo "Denied login unexpectedly succeeded." >&2
        exit 1
    fi
    grep -Fxq 'bitify: authorization declined or cancelled' "$temp/output"
    if grep -Eq 'state=|access_token|refresh_token|code_verifier|https?://' "$temp/output"; then
        echo "Unexpected authorization details in CLI output." >&2
        exit 1
    fi
}
export EXPECTED_ID=8e87cb45b1b548299e4b5098d79df17c
check_login
export BITIFY_CLIENT_ID=offline-demo EXPECTED_ID=offline-demo
check_login
echo "Default and custom client IDs, loopback denial and output checks passed."
