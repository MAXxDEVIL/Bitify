# Interaction design

**Observed (E2–E4):** no screens, navigation, typography, colors, transitions or responsive layouts. No visual properties can be reconstructed.

## Original Bitify proposal

Android uses a single account screen. Show connection status first, followed by one primary action. Connect opens the browser. Returning updates the same screen. Disconnect requires confirmation that the local session will be removed.

| State | Message | Action |
|---|---|---|
| Signed out | No account connected | Connect |
| Pending | Finish signing in through your browser | Cancel |
| Connected | Connected, with local expiry time | Disconnect |
| Consent denied | Access was declined | Try again |
| Storage unavailable | Unlock secure storage to continue | Retry |

Use system sans at 24 sp for titles, 16 sp for body and 14 sp for labels. Light palette: `#FAFAFC` background, `#161B26` text, `#2545A4` action with white text, `#A21B30` error. Use text alongside color. Verify contrast before release.

Use 8 dp spacing, 16 dp page margins and at least 48 dp touch targets. Center content up to 560 dp wide. Allow scrolling and text wrapping at large font scales. Announce state changes. Use a 150 ms fade only when motion is enabled.

Desktop mirrors the same states through `login`, `status` and `logout`. Keep status readable without color. Never display tokens, callback URLs or authorization codes.
