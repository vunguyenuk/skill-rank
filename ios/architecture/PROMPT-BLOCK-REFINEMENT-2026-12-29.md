# Detail prompt blocks — Teera refinement · 2026-12-29

Base: `e41e121d9f30293b6599f324b1f8e260e7983ea0` (merged PR #9; run #75 visual review).
Scope: Install/Remove prompt presentation only; no merge, deployment or installation.

## Design / code

The existing user's code-block reference suggests stronger separation of header and
body, meaningful token highlighting and a compact copy action. This is a
SkillRank-native treatment, not a replica of another application's interface.

- 12pt continuous radius, neutral Teera header and darker/lighter reading surface,
  1pt divider/border, 16pt inset. No gradient or heavy shadow.
- Header: code glyph, localized Install/Remove, smaller Claude or Codex, native
  Teera copy glyph in a minimum 44×44pt button; success check and Copied feedback.
- Body: Geist Mono 13pt / 20pt, Dynamic Type relative to body, selectable with
  contrast-safe ember skill/URL token highlighting. Preserves the exact agent
  prompt string, not a shell command or simulated CLI.
- At accessibility sizes the header stacks; body wraps without a fixed height.
- Existing guarded copy action, footer CTA, haptic/announcement, install-block
  safety rules, remove prompt and clipboard payload remain unchanged.

## Verification

Keep all nine existing UI methods and 43 original required images. Add two
XCTest captures: skill-detail-prompts-light and
skill-detail-prompts-accessibility-large-light (38 XCTest + 7 live = 45).
Existing scrolled Dark capture now verifies both copy controls and success state.
No gate weakened or skipped.

Local source traceability preflight and all 13 fail-closed Python tests pass.
The changed SwiftUI block and its real Teera colors/typography/tokens typecheck
against the installed iOS Simulator SDK; the XCTest file typechecks against
the actual XCTest SDK. This is not a complete simulator build or visual review.

Figma: source component instances in the existing Skill detail group were
inspected (e.g. 197:14707, 197:14708 inside 197:14654). Actual Figma update and
visual verification require the proposed styling confirmation; no new design
node IDs are claimed until created. Exact-head CI, device checks and a visual
comparison of the new artifact are still pending.
