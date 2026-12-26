# Technology and platforms

## Observed (E2–E5)

Go source package `spotify`, module `golang.org/x/oauth2` v0.38.0, Go directive `1.26.0`. No framework, build tags, assembly, embedded assets or executable entry point appear in the package. No target CPU or operating system can be inferred. The inspection host runs Linux/amd64 with Go 1.27.5.

## Proposed for Bitify

Use Go and the existing OAuth module on desktop. Keep platform differences in browser launching and credential storage. Use Kotlin and Compose for an Android APK with a browser callback and native lifecycle handling. Share protocol test cases across languages. No central token service is required for independent device sessions.
