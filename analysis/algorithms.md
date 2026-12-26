# Algorithms

**Observed (E4, E6):** initialize an endpoint value with two literal URLs and leave remaining fields at Go zero values. No branching or parsing occurs. The parent package separately provides PKCE helpers (E7).

**Proposed callback policy:**

```text
begin:
    create fresh random state and a fresh PKCE verifier
    bind both to one redirect URI and a deadline
    send state and the S256 challenge to the authorization endpoint

callback:
    reject unexpected destination, duplicate parameters or missing state
    reject unknown, expired or mismatched attempts
    consume the matching attempt atomically
    stop on denial, conflicting results or missing code
    exchange the code with the original redirect URI and verifier
    store only a valid response for an active session
    discard pending secrets on every terminal path
```

Use established PKCE helpers. Never place the verifier in the authorization URL. Preserve the previous refresh token if a successful refresh omits a replacement. Replace rotated tokens atomically.
