# Verification strategy

## M1: offline

Run `GOPROXY=off go test ./internal/auth` with the pinned module cached. Verify exact URLs, empty device URL and auto-detection. Mutating a returned value must leave subsequent calls unchanged. No network access or credentials are needed.

## M5 validation results

Tested source at `4405b75` plus the M5 test additions, using local package
`build/releases/v0.1.0-test`. No production accounts or remote OAuth endpoints
were used. The release public key digest matched the M4 record.

| Environment | Passed | Remaining |
|---|---|---|
| Linux amd64 | Three race-enabled test runs; vet; packaged CLI help, missing browser, unavailable store, simulated browser handoff, wrong state and denial | Desktop browser and unlocked Secret Service |
| Windows amd64 under Wine | Packaged help and signed-out status; Windows OAuth and lock tests; synthetic credential create, overwrite, read and delete in a disposable Wine prefix | Native Windows Credential Manager, PATH and browser |
| macOS amd64/arm64, Windows arm64, Linux arm64 | Test compilation and installer asset selection | Native execution and credential services |
| Android | Four JVM tests in both debug and release variants; test APK signature verified | Device installation, callback routing, Keystore and accessibility |
| Packaging | Signed manifest verification, altered manifest rejection, all six installer targets, replacement and corrupt download rejection | Published HTTPS downloads, stable owner keys and signed APK upgrades |

The Linux CLI smoke test replaces `xdg-open` only inside a temporary profile.
It sends a bad state followed by a valid denial to the actual loopback listener.
No authorization URL or token should appear in CLI output. The Go suite also
checks timeout and launch-failure listener cleanup, duplicate callbacks, wrong
paths, refresh rotation and reuse when a replacement is omitted.

```sh
go test -race -count=3 ./...
go vet ./...
bash scripts/test-linux-login.sh build/releases/v0.1.0-test/bitify-linux-amd64
scripts/test-installers.sh build/releases/v0.1.0-test
cd android
./gradlew testDebugUnitTest testReleaseUnitTest lintDebug
```

`internal/store` uses a memory store by default. Only in an isolated test
profile, run `BITIFY_TEST_NATIVE_STORE=1 go test -count=1 ./internal/store`
to exercise the platform adapter using a randomized synthetic entry.

## Outstanding acceptance checks

- Verify provider rejection of an incorrect verifier and concurrent refresh behavior.
- The desktop CLI rejects logout during another command. Retry once the pending operation finishes. Android disables disconnect while busy. Neither client currently cancels an active refresh on logout.
- Desktop: test Windows, macOS and Linux on supported architectures. Exercise locked or missing stores, browser launch failure, loopback port conflicts and listener cleanup.
- Android: exercise browser return, process recreation, duplicate links, large text, screen reader navigation and interrupted storage writes.
- Release: reject altered downloads, invalid signatures and unsupported architectures. Preserve the previous install on failure. Verify APK upgrade signing continuity.
- Live: register `http://127.0.0.1:8000/callback` and `bitify-login://callback`. Use a public client ID and an authorized test account. Complete consent in the browser, check status, force refresh, restart, disconnect and confirm signed-out status. Also test denial. Record only outcomes. Never store real credentials in fixtures or logs.

Cross-compilation alone cannot verify browser, credential store or installer behavior.
