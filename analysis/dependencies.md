# Dependencies

**Confirmed (E4–E7).** The sole direct import is `golang.org/x/oauth2`. The package uses its `Endpoint` type. The parent module requires `cloud.google.com/go/compute/metadata v0.3.0`; the Spotify file does not import it. The source header references a BSD-style license. The module's full transitive graph was outside scope.

**Proposed.** Pin the observed OAuth version for the desktop contract. Keep upstream source outside Bitify. Preserve applicable notices for distributed dependencies. Review dependency licenses again when packaging binaries.

Later integration requires a browser, an OS credential service, provider registration and signing keys controlled by the release owner. The endpoint tests require none of these services.
