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

## Run #73 — actual 43-image review (2026-12-28)

[Run #73](https://github.com/vunguyenuk/skill-rank/actions/runs/52262955223) was found through the exact head `3fff1c835648c085af1c7e0f0d52543c4620f7ce`, event pull_request. Four jobs and 12 QA stages success; traceability identity and inventory match. [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52262955223/artifacts/18040401028), 27,539,945 bytes; downloaded ZIP SHA-256 `1861b90bd58b4901e71c42b152186c48d6349f5a5ab118193b71a8572bb195b5` matched GitHub, integrity OK, 43 original PNG files. All 43 visually inspected. Reviewed against prior actual Figma frame renders (existing references) and expected interaction states. No current Figma edit or new-feature exact-reference approval: FigCraft initially connected to the correct Skill Hot document but lost connection at save_version_history, before any write.

| Capture group | Count | Actual observations |
|---|---:|---|
| Onboarding/time | 7 | Welcome pixel strip and safe area, Back labels, single-line default notification title, suggested time subtitle, full-height accessibility sheet and expanded native wheel. Dark preset outline absent; custom picker region visually disconnected; follow-up fixes below. |
| Today/states | 11 | Dark/light/VI, large type source glyph and GitHub label inline, seven compact divided skeleton rows, offline illustration, warning cached banner before chips and Retry, keyboard/results/empty, unchecked safety tip anchor. |
| Detail/share | 6 | Safety leading colored dot and explicit right status, checked dark pixel strip, unchecked glow only, Light contrast, persistent Copy/Save, scrolled no fabricated history with prompts and disclaimer. Share card renders; live Detail header Share not yet visible in that capture while fixture captures show it. |
| Saved/Compare | 12 | Native selected ember icons in both themes, correct pair counts, real six-day live history and each pair uses shared tick scale, fixture no fabricated history, both Keep directions and Undo restored, multi-undo banner, accessible empty state. |
| Settings | 3 | Light fields and toggles; Dark scrolled legal, Vietnamese legal labels readable. |
| New feature states | 4 | Today Top 10 affordance and expanded ranks 11/12 with Show Top 10; Saved system menu with Compare with… and Remove; manual picker source separate from eligible target, self excluded. These four have no dedicated verified Figma frames yet. |

Visual correction from Run #73: restore the Figma 292:5817 continuous rounded 1pt preset-group outline, 52pt standard rows and dividers, including wheel inside same group when expanded. Keep native NavigationStack toolbar, presentation detents, wheel DatePicker, >44pt touch targets, draft/cancel/done logic, subtitle based on real timezone. This changes only the presentation content; all 43 existing required captures/gates retained; new exact-head CI and visual check required. No claim of pixel-perfect parity: iOS native selected tab text stays system monochrome, native sheet controls differ, live data varies, and new Figma frame creation is blocked until Vũ reconnects FigCraft.

