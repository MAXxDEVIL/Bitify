# Workflows

## Confirmed (E4, E6)

1. Package initialization assigns the URL pair.
2. A consumer can copy the endpoint into its OAuth configuration.
3. The parent URL builder reads `AuthURL`. A separate exchange operation passes `TokenURL` to token retrieval. Reading the endpoint triggers neither operation.

## Proposed login

```mermaid
sequenceDiagram
    participant U as User
    participant C as Bitify
    participant B as Browser
    participant S as Spotify Accounts
    U->>C: Connect
    C->>C: Prepare callback, state and PKCE
    C->>B: Open authorization URL
    B->>S: Request consent
    S-->>B: Redirect with state and result
    B-->>C: Deliver callback
    C->>C: Validate and consume pending attempt
    alt Valid authorization code
        C->>S: Exchange code with verifier
        S-->>C: Session or error
        C->>C: Store validated success only
    else Denial or invalid callback
        C-->>U: Explain failure without sensitive details
    end
```

Desktop binds a loopback listener before opening the browser. Limit it to the registered path and a short deadline. Close it on completion or cancellation. Android returns through a registered link. If pending state was lost after process death, restart login.

Refresh only when needed. Serialize refresh per session. Disconnect cancels pending work before clearing storage so a late response cannot restore the session.
