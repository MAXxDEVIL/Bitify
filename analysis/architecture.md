# Architecture

## Confirmed boundaries (E4, E6)

```mermaid
flowchart LR
    P["spotify.Endpoint"] -->|value copied by caller| C["oauth2.Config.Endpoint"]
    C -->|AuthURL| A["Config.AuthCodeURL"]
    C -->|TokenURL and AuthStyle| T["retrieveToken"]
    T --> R["internal.RetrieveToken"]
```

Go initializes the exported variable during package initialization. The caller decides when to copy it. No `main`, explicit `init`, event loop, callbacks, workers or configuration readers exist here. The diagram shows a possible consumer path, not an observed running client.

## Proposed Bitify boundaries

```mermaid
flowchart TD
    CLI["Desktop CLI"] --> D["Go session controller"]
    UI["Android activity"] --> A["Kotlin session controller"]
    D --> K["Desktop credential store"]
    A --> S["Keystore-backed encrypted storage"]
    D --> B["System browser"]
    A --> B
    B -->|authorization| P["Spotify Accounts"]
    P -->|redirect via browser| C["Registered platform callback"]
    C -->|desktop loopback| D
    C -->|Android link| A
    A -->|exchange or refresh| P
    D -->|exchange or refresh| P
```

Each installation manages its own authorization attempt. Only the initiating platform receives its callback. No background daemon or cross-device session transfer is planned.
