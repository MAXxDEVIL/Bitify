# Feature inventory

## Observed (E2–E4)

One developer feature: read `spotify.Endpoint` without arguments. The result contains two configured URLs. No validation, error channel or user-facing actions exist. No tests or resources ship in this directory.

Despite the package comment describing constants, `Endpoint` is a mutable variable. A caller can overwrite it, affecting later reads. Concurrent unsynchronized writes risk a data race.

## Proposed Bitify scope

| Action | Success | Failure handling |
|---|---|---|
| Connect | Browser consent completes and session is stored | Denial, timeout or invalid callback leaves no new session |
| Status | Show local session state and expiry | Distinguish locked storage from signed out |
| Refresh | Persist updated session | Request fresh consent for invalid grants; retain session on transient errors |
| Disconnect | Remove local session and pending attempts | Report deletion failure; never claim remote revocation |

Music playback, library access and account synchronization are outside the requested login scope.
