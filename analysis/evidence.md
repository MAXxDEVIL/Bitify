# Evidence ledger

Scope: `/home/cat/go/pkg/mod/golang.org/x/oauth2@v0.38.0/spotify`.
Paths below use the parent module as their root. Findings are local static observations.

| ID | Source | Finding |
|---|---|---|
| E1 | REA MCP `binary_session` | Connected, no binary open. Ghidra and IDA unconfigured, Hopper missing, native UI observation unsupported on this host. |
| E2 | REA `inspect_artifact`, parent `ev_182b135cdfa1a18c8dbff727bd5643866ceda136bfab2632e81f9c96cdd0c421` | Complete directory inventory: one directory, one file, zero symlinks. |
| E3 | REA `inspect_file_strings`, parent `ev_00a6d33245468f24825c6a4dc78afd2c0c5e926499a7272454f55cacaabf39c6` | All 511 bytes scanned. Eleven UTF-8 runs. URL declaration lines start at offsets 403 and 456. |
| E4 | `spotify/spotify.go:1–16` | Direct review confirms package, import, exported variable and both literals. No other declarations. |
| E5 | `go.mod:1–5`, local module cache `@v/v0.38.0.info` | Module, Go directive, module requirement and tag. Cache reports revision `0f01e8215572819016fac21b005f5f32ba407798`. |
| E6 | `oauth2.go:48–62,74–99,159–181,222–234`; `token.go:174–175` | Parent configuration, endpoint fields, defaults and consumers. |
| E7 | `pkce.go:20–69` | Parent verifier and S256 helpers. |

REA directory tree digest: `a1149c4141eff4a66e499b5a067fae80fda9f121cef4a65c10d69880d0a02207`.

File SHA-256: `7c77bd6e6c591a6ce5b5e63c0735ba8397d8ab3df6e06b69d0f27f8077b0cc1b`.
An independent `sha256sum` matched E3. The directory digest uses REA's tree algorithm.

REA inventory establishes file coverage. Source review establishes semantics. No binary session required closure.
No target execution, service requests, private data collection or remote provenance verification occurred.
