# Data models

## Confirmed endpoint defaults (E3, E4, E6)

| Field | Go type | Initial value |
|---|---|---|
| AuthURL | string | `https://accounts.spotify.com/authorize` |
| TokenURL | string | `https://accounts.spotify.com/api/token` |
| DeviceAuthURL | string | empty |
| AuthStyle | oauth2.AuthStyle | `0` (auto-detect) |

The package holds an in-memory value. It defines no serialization, persistent store, cache or synchronization. The parent configuration has its own authentication-style cache. An empty device URL does not establish provider capabilities.

## Proposed Bitify data lifecycle

- Public configuration: client ID, allowed redirect URI and minimal requested scopes. No embedded client secret.
- Pending attempt: state, verifier, redirect and deadline. Keep in memory and discard on completion, cancellation or expiry.
- Session: access token, token type, expiry and optional refresh token. Use the OS credential store on desktop. On Android encrypt app-private records with a Keystore-protected key. Refuse plaintext fallback.
- Protocol: authorization query, form-encoded token request and JSON response are planned integration formats. Validate them against provider requirements before release.

The provider handles account credentials and consent. Bitify handles callback validation and local persistence. No live requests or recordings established server behavior.
