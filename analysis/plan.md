# Independent implementation plan

1. Document the observed endpoint contract and test its four defaults offline. Return a fresh `oauth2.Endpoint` per call to avoid shared mutable configuration. This deliberately changes the Go API from a variable to a function.
2. Build `internal/auth` for desktop authorization and refresh. Add `cmd/bitify` commands and `internal/store` adapters for Keychain, Windows Credential Manager and Linux Secret Service. Fail clearly if storage is unavailable.
3. Build `android/` with native browser authorization and secure persistence. Share protocol fixtures with desktop. Prefer a verified HTTPS app link if supported and a domain is available. Confirm allowed redirects before choosing the final callback.
4. Add `installers/install.ps1` and `installers/install.sh` for Windows `irm` and macOS/Linux `curl` downloads. Verify downloaded installers before execution using an independently trusted key or digest. Verify signed release metadata and artifacts before replacing a working installation. Deliver a signed Android APK.
5. Validate with authorized test accounts on each supported platform. Keep credentials and signing material outside the repository.

Provider registration, redirect policy, release host and signing identities remain open. No upstream implementation or visual assets need copying.
