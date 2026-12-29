# Detail prompt blocks — Teera refinement · 2026-12-29

Original base: `e41e121d9f30293b6599f324b1f8e260e7983ea0` (merged PR #9; run #75 review).
Reconciled with current base `1a0ae2f436fc3cc4a3ef601b3e24d67f1a813b92` (Apple skills review fixes).
Draft PR #10. Scope: Install/Remove prompt presentation only; no merge or deployment.

## Approved visual direction

Vũ confirmed a compact code-block-like treatment with one surface and a single
header line, no divider and no separate agent subtitle. Teera's own tokens and
native iOS behaviors preserve a distinct SkillRank implementation.

- One color/bg/hover surface (Dark #232323, Light #F2F2F2), neutral
  color/border/default outline, continuous 16pt radius. Horizontal inset 16,
  top 4, bottom 16; header/body gap 4.
- Header: code glyph, localized Install or Remove title (Geist Medium 14/20),
  independent 44pt minimum copy button with icon, success check and Copied.
- Body: Geist Mono 13/20, Dynamic Type relative to body, selectable; actual skill
  name and URL highlighted with Ember Text adaptive color (#FCA777 / #B8430A).
  This is a plain-language agent prompt, not Bash.
- At accessibility sizes or narrow width the header may stack without clipping;
  the original install-vs-remove safety checks, exact clipboard payload, footer
  CTA, haptic and VoiceOver announcement remain unchanged.

## Verified design

Figma file E66TxmX8A0Raqy0U66zZFj: [existing Prompt Block master](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-19002).
Saved the pre-edit version history snapshot; updated the existing four variants
197:19003, 197:19009, 197:19015 and 197:19021 in place, preserving component
text property references. Exported and visually verified the complete variant
set on the actual canvas (Dark/Light, Copy/Copied). Base colors and highlights
are mode-bound Teera variables. Added local Mono/Prompt Body text style.
Native code glyph in SwiftUI is an SF Symbol; Figma uses the corresponding
outline code glyph, rather than a screenshot or raster mock.
FigCraft reconnected on design-1. Updated twelve existing Detail instances on Mobile design (all six Detail frames), shortened Remove labels, restored the full frontend-design repository path where truncated, and applied mode-bound Ember Text highlights to skill names and URLs. Resized the existing component section/backdrop to contain all four variants; verified the complete section export. Scrolled and Copied visible prompt exports verified; offscreen instances are clipped by the screen viewport as intended. Full native screen visual parity still pending exact CI evidence.

## QA

Retain 9 XCTest methods and 43 original required images. Added two captures
for Light and accessibility-large prompt blocks (38 XCTest + 7 live = 45).
Dark scrolled capture checks both independent copy controls, 44pt target and
success feedback. Preserved the latest base Apple accessibility audits on eight screens and Voice Control input labels, including the large-text Detail header audit before capturing the prompt. No gate reduced or skipped. Local actual SDK component
and XCTest typecheck + 13/13 traceability preflight tests passed. Full CI
and exact artifact screenshot review pending.

Reconciliation verification: exact previous PR files matched GitHub blob SHAs;
three-way integration preserved both parents. Traceability validate and all 13
traceability tests passed on reconciled sources. The extracted PromptBlock
(with actual colors, spacing and typography) and complete XCTest source
typechecked against the installed iOS Simulator SDK. Full local app typecheck
is blocked by the host's SwiftUI macro server; simulator service is unavailable
to this workspace. The new pull_request run and its original artifact remain
the acceptance evidence, not the prior run #77 or supplementary log images.


## Run #79 corrective action (not visual approval)

Exact PR head `8a4622fb62684053ca036df8069f6630f102f8a9`, pull_request run
[52445364226](https://github.com/vunguyenuk/skill-rank/actions/runs/52445364226).
[Original artifact 18114009092](https://github.com/vunguyenuk/skill-rank/actions/runs/52445364226/artifacts/18114009092)
SHA-256 `1bd0d6301131eb6e228ddfea1ae683b183d16f9752d8b0fdf9c2e514cab1b6b4`
verified on download. 36 of 38 named XCTest images plus all 7 live images;
five of nine XCTest cases failed. The missing captures are Today Show More
and Show All after the Copy assertion timed out. The standard and accessibility
Light prompt captures were also byte-identical (SHA-256
`b53cb3c66dd8275a269a3025a921215ff84fe9a8c3c03eb86b10593dda08e28a`);
the extra Detail screenshot showed standard-size text despite large Today text.

Corrective scope: explicitly pass the active text size to Detail sheets; expand
score breakdown, publisher, field/source metadata, badges and Settings row
layouts where the audit found clipping; scale mono labels relative to body;
keep real 44pt Done/Share controls and readable copy feedback for six seconds
with cancellation on repeat; preserve native tab and provide a Settings bottom
safe-area gap; strengthen the audited foregrounds and selected checkbox
contrast; collect distinct prompt screenshots and require actual enlarged text.
Retry only the observed XCTest runtime timeout (domain
`com.apple.xcode.xctest.accessibilityAudit`, code -56), at most twice; each attempt
still runs .all, every real reported issue remains a failure, and exhausting
the timeout fails the test. All 9 methods, 38+7 captures and existing gates
remain required. An identical restored Compare state is valid, not a separate
visual result.

New simulator result, full image review and any necessary Figma accessibility
variant updates are pending; this entry records observed failure evidence and
the corrective implementation, not a completed review.

## Integrate updated base (conflict resolution; not visual approval)

PR head `2e25dd7d9a5e826e6f249c287194ec265582cea4` diverged from
`ios-b1-today` at `97d678ce6425f1ca0098a3f9075d45f622292ad8`
(common ancestor `1a0ae2f436fc3cc4a3ef601b3e24d67f1a813b92`).
Three-way merge verified exact GitHub blobs for all 19 PR files and the
10 overlapping paths; manually resolved Settings, Detail, Today and XCTest.
Keep the base's 3pt checkbox radius and Reduce Motion transitions while
retaining the PR's black tick contrast, accessibility semantics, responsive
action bar, measured Undo toast clearance and inherited Dynamic Type.
Keep the base's selected bookmark glyph, DEBUG sheet text-size modifier,
rank medals, size-specific icons and extra expanded-list review capture.
Do not adopt the base's blanket XCTExpectFailure for accessibility audits:
the PR's strict real-issue gate and narrowly scoped runtime retry remain.
Existing required 38 XCTest + 7 live captures remain unchanged.

Local verification: all 13 traceability tests passed; app Swift syntax parsed
and complete XCTest source typechecked with the installed simulator SDK.
Full app typecheck remains blocked by the host macro-server sandbox failure;
the exact merge-head pull_request simulator workflow and actual Figma
comparison of the required screenshots are still necessary.
