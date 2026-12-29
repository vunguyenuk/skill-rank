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


## Figma sync completed — 2026-12-28

The earlier blocked proposal is now historical. FigCraft reconnected to actual Skill Hot document E66TxmX8A0Raqy0U66zZFj on Mobile design page 197:13781. [QA section 415:11269](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=415-11269) contains 11 actual editable states:

- 415:11270 Top 10, 415:11292 expanded 12, 415:11314 manual Compare menu, 415:11331 manual Compare picker.
- 415:11348 Today large Dynamic Type Light, 415:11365 full-height large time sheet, 415:11400 cached Light, 415:11417 Saved empty large Light.
- 415:13338 custom time wheel Dark, 415:13373 onboarding large Light, 415:13624 share card using app-owned icon and strip assets.

Existing reference frames retained; native tab variants use monochrome selected label and ember glyph (dark #FA681D / light #B8430A), matching the system behavior. Accessibility Body text style added. Version snapshots saved before component change and after sync. Exported and inspected 33 actual Figma reference PNGs. Native keyboard, locale text and live data are adaptations rather than exact frame/fixture matches.

## Run #74 — actual visual evidence (2026-12-29)

[Run #74](https://github.com/vunguyenuk/skill-rank/actions/runs/52329064020) exact pull_request head `2bae24cbab4b6294e24998d6c08ac3e701ca9de4`, base `8be72f7052db985730223c0799696897b6f12dbc`, checkout `0d55b50444cbcdc569507976d7c6ffc3fde4014b`. Four jobs and all 12 stages PASS. Artifact [18067722096](https://github.com/vunguyenuk/skill-rank/actions/runs/52329064020/artifacts/18067722096), 27,950,595 bytes; downloaded SHA-256 `56bb1721820f000c271aed86f201d2c1580384afb3fdfe3a7c7a5d488146c707` matches GitHub, ZIP test OK. All 43 named captures present, 36 XCTest matched to raw attachment bytes and seven independent live smoke images. Traceability identity, unit/UI inventories match; release-review gate remains manual.

All 43 PNGs visually inspected in side-by-side pairs with 33 actual previously exported Figma PNG references. 42 satisfy the reviewed visual checks within native/layout/live-data limits; one **capture-evidence issue** requires correction. No pixel-perfect or formal release approval.

| Group | Reviewed | Findings |
|---|---:|---|
| Onboarding/time | 7/7 | Status safe area; Back/CTA; continuous rounded preset outline and native wheel within group; full-height Dynamic Type, readable choices and actions |
| Today/states | 11/11 | Selected Today ember glyph in Dark/Light; 7 skeleton rows; offline/cache/retry; keyboard/empty; safety tip; vertically expanded accessibility row with GitHub glyph adjacent to text |
| Detail/share | 6/6 | Live Share now visible; conditional checked pixel strip, unchecked glow only; provider-leading safety state; Light, fixed footer and truthful no-history state; share format and current live data |
| Saved/Compare | 12/12 | Native Saved ember glyph; shared scales, 6 days of real live history (Dec 23–28); no fabricated fixture history; both Keep directions and Undo, multi-Undo, Light/large empty |
| Settings | 3/3 | Dark/Light, Vietnamese/legal rows, safety alert toggle and native chrome |
| New feature states | 4/4 | Expanded ranks 11–12 and collapse button, native manual menu/picker all visible. **Top 10 screenshot** captures Show all button partly underneath floating tab because reveal accepted isHittable before final scroll |

Top 10 root cause: the native floating tab intentionally layers over scrolling content until it reaches the viewport end. Run #73 shows the same unchanged Today layout at full scroll, with all of the Show all 12 skills control above the tab; #74 expanded capture also shows the full bottom action above tab. #74 XCTest passed its tap and reached real expanded rows. This is transient capture position, not proof of a product layout regression. Strengthen XCTest for both board-action captures: retain visibility/hittability and additionally require the full accessibility frame to clear the native Today tab by >=12pt; use bounded slow scrolls if needed, assert expected Show all 12 skills label. Fail closed if clearance cannot be reached. No production source, workflow, screenshot inventory or gates changed. Swift frontend parse and simulator-SDK XCTest typecheck with Xcode 27.3 pass locally; 13 traceability tests pass. Local simulator CoreSimulator service unavailable in restricted session; actual new XCTest result and new 43-image review must come from the exact next PR run. Do not merge, mark ready, publish or treat CI success as manual approval.
