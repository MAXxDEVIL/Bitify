# Milestones

| Milestone | Depends on | Exit condition |
|---|---|---|
| M1: analysis and contract | Local source and REA | Fourteen linked reports and passing offline endpoint tests |
| M2: desktop CLI | M1 | Login, status, refresh and logout pass mock flows and native store checks |
| M3: Android APK | M1 and callback design | Browser return, cancellation, process loss and secure persistence pass on device |
| M4: distribution | M2, M3 and signing setup | Verified user-level installers and signed APK pass clean install and upgrade tests |
| M5: live validation | M4 and provider registration | Authorized smoke tests pass across all four operating systems |

Proceed sequentially. Resolve client registration and allowed redirects before live integration. Use mocks while release infrastructure is unavailable.
