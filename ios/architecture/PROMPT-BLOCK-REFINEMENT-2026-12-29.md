# Detail prompt blocks — Teera refinement · 2026-12-29

Base: `e41e121d9f30293b6599f324b1f8e260e7983ea0` (merged PR #9; run #75 review).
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
FigCraft disconnected while returning to Mobile design; twelve Detail
instances need explicit title/range-override verification after reconnect.
Do not claim final instance parity without this evidence.

## QA

Retain 9 XCTest methods and 43 original required images. Added two captures
for Light and accessibility-large prompt blocks (38 XCTest + 7 live = 45).
Dark scrolled capture checks both independent copy controls, 44pt target and
success feedback. No gate reduced or skipped. Local actual SDK component
and XCTest typecheck + 13/13 traceability preflight tests passed. Full CI
and exact artifact screenshot review pending.
