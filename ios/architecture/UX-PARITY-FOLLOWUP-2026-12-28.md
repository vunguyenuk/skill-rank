# UX parity follow-up — 2026-12-28

Scope: draft PR #9, parent `797c02a27f08e94efa9a4401819dd8190f7abb6b`. Do not merge, mark ready or publish. Figma file E66TxmX8A0Raqy0U66zZFj.

## Run #72 evidence and code changes

Run #72 was inspected visually using its digest-verified 37 PNGs. Follow-up changes address observable mismatches, not simply adjust the comparison target.

| Finding | Correction | Reference / next evidence |
|---|---|---|
| Today accessibility source logo separated from its name | Group each source glyph with its own wrapping label; keep field and source rows vertically stacked at accessibility sizes | 197:14574; today-accessibility-large-light |
| Loading skeleton has five tall multi-line rows | Seven compact divided rows in Today; preserve welcome preview placeholder | 197:14734; today-loading-dark |
| Cached state uses gray banner after chips | Move status notice before filters in regular scroll content, warning token and truthful date/Save copy; keep pinned search/filter controls and retry | 197:14770; today-cached-light |
| First-launch back wording and notification heading | Visible Back, destination-specific accessibility label; width-adaptive header at standard/small text sizes, full-size wrapping for larger sizes | 197:15141, 197:15159; onboarding captures |
| Time row has no contextual first-preset subtitle on non-Vietnam timezone | Reflect actual board-release proximity when appropriate, otherwise Suggested time. Native Cancel/Done and DatePicker, grouped row surfaces; full-height large text unchanged | 292:5817; time captures |
| Detail check list uses pills rather than provider-leading dots and status text | Provider-leading colored dot, right-aligned explicit status, multiline text for accessibility; no change in safety calculation or install gate | 197:14592, 197:15287, 197:14969; checked/unchecked and Light |
| Show all matching skills lacks visual evidence | Full-width secondary action, default Top 10, expanded list plus collapse action; same real filtered data | Two new XCTest screens |
| Manual Compare lacks target context and visual evidence | Native menu and picker show selected source separately, candidate name/publisher/field, exclude self | Two new XCTest screens |

## New screenshot contract

Keep all 30 prior XCTest captures and all 7 actual live-board captures. Add six: skill-detail-light, skill-detail-scrolled-dark, today-show-more-dark, today-show-all-dark, saved-compare-menu-dark, saved-compare-picker-dark. Expected total: **43 PNGs** (36 XCTest + 7 live). Same 9 XCTest methods, 42 offline + 1 live core tests, unchanged Required iOS QA and Release isolation. Screenshot validation remains non-approval. No extra synthetic image or bypass.

## Figma proposal — NOT YET CREATED

FigCraft returned plugin_not_open. Hold design writes until Vũ opens the SkillRank file in desktop Figma and runs FigCraft. Do not invent Figma node IDs or rewrite the old references to make a false parity claim.

Proposed new editable frames under Mobile / Today and Saved/Compare:
- Today / all results affordance: same Teera header/search/chips, compact board, full-width outlined Show all 12 skills at end of Top 10.
- Today / expanded result: rows 11–12 follow existing rows; Show Top 10 at end. Maintain safe area and pinned controls.
- Saved / manual compare menu: existing native ellipsis menu with Compare with… and Remove from Saved.
- Saved / manual compare picker: native sheet with Cancel, Compare with, selected source section (name, publisher, field), other saved skills only.
- Add accessibility Today and time/picker variants, cache warning light, and native selected-tab appearance variant (selected ember glyph, contrast-safe native label). Use existing tokens, maintain native interaction instead of a fake overlay. Keep original design versions.

Still open: true Figma frame creation/verification, selected text color controlled by iOS 26 native glass (public tint was already tried in parent), actual screenshot review of new HEAD, real device VoiceOver/iCloud/notification behavior, live widget and release assets outside this draft. No claim of pixel-perfect alignment or production readiness.
