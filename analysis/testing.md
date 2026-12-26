# Verification strategy

## M1: offline

Run `GOPROXY=off go test ./internal/auth` with the pinned module cached. Verify exact URLs, empty device URL and auto-detection. Mutating a returned value must leave subsequent calls unchanged. No network access or credentials are needed.

## Later acceptance checks

- Mock authorization: successful exchange, denial, expired or replayed state, duplicate query keys, wrong callback path, verifier mismatch and timeouts. Reject invalid callbacks before token exchange.
- Mock refresh: rotation, omitted replacement token, invalid grant, rate limits, server errors and simultaneous requests. Verify logout wins over pending refresh.
- Desktop: test Windows, macOS and Linux on supported architectures. Exercise locked or missing stores, browser launch failure, loopback port conflicts and listener cleanup.
- Android: exercise browser return, process recreation, duplicate links, large text, screen reader navigation and interrupted storage writes.
- Release: reject altered downloads, invalid signatures and unsupported architectures. Preserve the previous install on failure. Verify APK upgrade signing continuity.
- Live: use only authorized accounts after registration. Inspect redacted outcomes. Never store real credentials in fixtures or logs.

Cross-compilation alone cannot verify browser, credential store or installer behavior.
