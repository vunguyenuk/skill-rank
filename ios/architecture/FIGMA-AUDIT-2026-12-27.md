# SkillRank iOS — Figma QA audit, 2026-12-27 (Asia/Saigon)

**Design QA: BLOCKED.** This is a read-only Figma design inspection, not an iOS simulator sign-off. Current draft PR [#8](https://github.com/vunguyenuk/skill-rank/pull/8), baseline head `b40b4280fffc22affb327349b8af9d49edf3ef5d`, base `6902b4ddc36d1af441d886c548b05c54e9d71037`. [Baseline run #64](https://github.com/vunguyenuk/skill-rank/actions/runs/52054938746) was still executing smoke screenshots after measure, unit tests, live decode and simulator build succeeded at inspection time. No claim about visual parity or screenshot/XCTest completion. Do not merge, publish or mark ready; wait for the baseline run to pass before introducing the architecture staged branch.

## Scope and evidence

- Figma file [Mobile / current screens](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-13781). Visually inspected Figma-rendered group screenshots for all **32 active mobile design frames** across [Today](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=355-6872) (12), [Detail](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=355-6873) (6), [Saved/Compare](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=355-6874) (7), [First launch](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=355-6875) (4), [Settings and notification](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=355-6876) (3), plus the isolated [notification sheet](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5817). Two archived Compare frames excluded from active-spec counts.
- Queried frame/layer coordinates and text font properties through Figma plugin API. Screen count is design frames, not test or screenshot count. Detail modal backgrounds are included in tab measurements even when the underlying tabs are hidden.
- Also inspected [tab component variants](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-19173), [widget designs](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=353-9198) (6 Dark/Light variants), [24 Dec Store designs](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=331-7209) and [25 Dec Store designs](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=344-7791) (5 each). [Design system](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=106-251) and [UI component inventory](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-18388) checked by metadata; not an exhaustive visual inspection of every component variant. Store and widget are outside the baseline 27 iOS captures.
- No Figma writes; no app source changes in this audit commit.

## Confirmed design defects, with acceptance criteria

| ID | Severity | Evidence | Required correction / regression |
|---|---|---|---|
| FIG-01 | P1 | 26/27 frames with tab overlays have mismatched Y for Today/Saved (+14.50 or −14.25pt); only [Today](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14574) both Y=881. [Saved](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15031) and [Compare](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=347-8992) visually show duplicate Today icon/label; [Settings legal](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=391-6892) also shows overlapping tab contents. | One source-of-truth tab component, same Y baseline/alignment and no duplicate content; validate both selections, including modal backdrop and Light. Do not overlay duplicated icon/label on visible native tab content. |
| FIG-02 | P1 | [Keep A Undo](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15209), [Keep A](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15194), [Keep B Undo](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15243), [Keep B](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15228) all say 3 skills but render 4 rows. Undo banners say removed ui-ux-pro-max or web-design-guidelines yet those rows remain. | State count = rendered saved list, exactly removed skill absent, remaining skill/New version preserved, Undo restores original order and count. Distinct snapshots after both A/B and after Undo. |
| FIG-03 | P1 | [Compare](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=347-8992) 440×956 parent, nav begins Y=827 vs Y=861 in normal screens; content height 1320, fixed tab overlays chart summary and blocks lower chart at first viewport. Figma metadata confirms [history line chart](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=372-7488) and [Keep actions](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=347-9094) lower in content; no separate current Compare scrolled screen in active inventory. Keep buttons height 42pt. | Use consistent safe area/tab placement; provide explicit scrolled/bottom view and ensure history/Keep buttons are reachable; design target ≥44pt. No fixed controls obscure chart or last row. |
| FIG-04 | P1 | [Dark Today](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14574) uses different screen title/date presentation and data from [Light Today](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14716); settings icon Y=68 vs 84.5. Dates/data can differ in live UI but prevent controlled Dark/Light parity verification; other Today states retain older header. | Use same fixture/date, shared header/controls geometry; appearance should change tokens not information architecture. |
| FIG-05 | P1 | [Not safety-checked detail](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15287) warning says skills.sh hasn't run its 3 security checks; safety panel shows four Pass and one Not checked yet. [Tip 2](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5715) has no visible matching safety badge under pointer. | Clarify independent source checks and missing status; ensure safety warnings, provider results and tip anchor are consistent; do not imply a blanket safety guarantee. |
| FIG-06 | P2 | Store sets [24 Dec](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=331-7209) and [25 Dec](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=344-7791) depict old tab design and Compare bars; 25 Dec uses column history while active Compare specifies line history and tick meters. | Regenerate release assets from accepted current design + actual simulator after QA; do not publish now. |
| FIG-07 | P2 | [Tab component](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-19173) variants are aligned but designed as full-width flat bar, whereas active screens use floating glass pill and manually positioned overlays. | Unify component variants and active screen instance usage; no detached duplicate artwork. |

## Missing acceptance evidence (not a demonstrated runtime defect)

| ID | Missing Figma state / verification | Acceptance |
|---|---|---|
| FIG-08 | No active full-screen Light Saved, Compare, Settings/first-launch or loading/error/empty variants; only Today and Detail are explicit Light screens. Components contain Dark/Light variants. | Same fixture and states in Dark & Light, plus contrast over glass and dynamic content. |
| FIG-09 | [Notification sheet](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5817) shows 5 rows, 52pt each, time presets + Custom time; no dedicated custom time or permission-denied sheet in current active frames. | Presets, Custom time picker, cancel/Done, selected checkmark, permission denied/system Settings, VoiceOver, 12h/24h locale. |
| FIG-10 | No dedicated Vietnamese screen, larger Dynamic Type, VoiceOver focus order, Reduce Transparency, keyboard/search-no-results screen or narrow-phone layout in active set. Settings language row exists. | Verify real runtime accessibility labels, focus, ≥44pt hit areas, Dynamic Type and long localized text, including time and number formats. Contrast testing requires measured effective composited colors; cannot certify WCAG from pictures. |
| FIG-11 | Loading skeleton, not ready, offline cached, offline empty, missing source and notifications disabled have visual references, but real runtime data/error transitions still need deterministic assertions and screenshots; Figma is static. | All state gates need evidence at exact PR SHA, including retry success, last-known timestamp and no misleading values. |
| FIG-12 | Six widget variants exist; small widget visibly ellipsizes long skill name. No widget error/empty variant in inspected group and no simulator widget result in current QA envelope. | Verify live widget appearance, long labels, cache freshness, unavailable board and placement, in separately scoped widget QA. |

## Per-group inspection

- Today: primary and scrolled ranking, Light, Hot Score explainer, skeleton, prior-day board, cached offline, cold offline (Try Again), missing source banner, two instructional tips and notifications-disabled banner were visually inspected. Tab overlap and header drift are the principal confirmed inconsistencies; search controls and score columns are visually present. Hot Score in board rows: all scored row samples in the inspected screens measured **Geist Medium 16pt**. Detail hero score and Compare hero score intentionally use larger sizes and are not row-level failure.
- Detail: top, scroll, under-7-day, copied prompt, Light, unchecked-security. Fixed footer includes Copy Install Prompt and Save; charts specify historical score and no/limited history; need real app scroll, button copy/save behavior and safety state validation. The “not safety-checked” message needs the clarification in FIG-05.
- Saved/Compare: base list, current Compare, both Keep/Undo pairs, empty. FIG-01, FIG-02 and FIG-03 block acceptance. Empty Saved provides guidance; search/filter/no-results and long skill names need real evidence.
- First launch: Welcome, field selection, notification screen, time sheet. Sheet 292:5817 renders 440×472; header with Cancel/Done, five 52pt rows, 8:00 annotation/check, visible footer. No visible justify defect in the currently isolated sheet screenshot; verify real simulator layout, selected row alignment and custom time.
- Settings and notification: lock screen example, settings top and lower legal/language scroll. English/system selector copy, appearance, notification fields, support, privacy and EULA present; no actual external link or permission behavior validated.
- Widget/Store: six widget representations and both five-screen App Store sets reviewed visually; release discrepancies in FIG-06, no widget validation.

## Layer inventory and measured tab geometry

Signed delta = Saved Y − Today Y (same parent coordinate system). A nonzero delta is a structural error in overlay alignment. In modal-backed screens this may be hidden under the sheet. Rows containing board behind sheet contribute to score counts. Only numeric strings matching three decimals counted; not all numeric scores (e.g. 2 or 1.5).

| Active frame | Tab ΔY | Matching score font samples |
|---|---:|---|
| [Today](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14574) | 0.00pt | 7 × 16 Geist Medium |
| [Today · Scrolled](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=316-6885) | 14.50pt | 7 × 16 Geist Medium |
| [Today · Light](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14716) | 14.50pt | 7 × 16 Geist Medium |
| [Today · How the hot score works](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=284-4021) | 14.50pt | 7 × 16 Geist Medium |
| [Today · Loading](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14734) | 14.50pt | — |
| [Today · Not ready yet](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14752) | 14.50pt | 7 × 16 Geist Medium |
| [Today · Offline, board saved](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14770) | 14.50pt | 7 × 16 Geist Medium |
| [Today · Offline, nothing saved](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14789) | 14.50pt | — |
| [Today · A source missing](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14826) | 14.50pt | 7 × 16 Geist Medium |
| [Today · First visit tip 1 of 2](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5669) | 14.50pt | 7 × 16 Geist Medium |
| [Today · First visit tip 2 of 2](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5715) | 14.50pt | 7 × 16 Geist Medium |
| [Today · Notifications off](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5761) | 14.50pt | 7 × 16 Geist Medium |
| [Skill detail](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14592) | 14.50pt | 7 × 16 Geist Medium; 1 × 40 Geist SemiBold |
| [Skill detail · scrolled](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14654) | 14.50pt | 7 × 16 Geist Medium; 1 × 40 Geist SemiBold |
| [Skill detail · Under 7 days of data](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14845) | 14.50pt | 7 × 16 Geist Medium |
| [Skill detail · Prompt copied](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14907) | 14.50pt | 7 × 16 Geist Medium |
| [Skill detail · Light](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14969) | 14.50pt | 7 × 16 Geist Medium |
| [Skill detail · Not safety-checked](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15287) | 14.50pt | 7 × 16 Geist Medium |
| [Saved](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15031) | -14.25pt | — |
| [Saved · Compare](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=347-8992) | -14.25pt | 2 × 24 Geist SemiBold; 1 × 28 Geist SemiBold |
| [Saved · Kept hig-review · Undo](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15209) | -14.25pt | — |
| [Saved · Kept hig-review](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15194) | -14.25pt | — |
| [Saved · Kept a11y-contrast-check · Undo](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15243) | -14.25pt | — |
| [Saved · Kept a11y-contrast-check](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15228) | -14.25pt | — |
| [Saved · Empty](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15089) | -14.25pt | — |
| [First launch · Welcome](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15124) | — | — |
| [First launch · Pick your field](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15141) | — | — |
| [First launch · Notifications](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15159) | — | — |
| [First launch · Notifications · Pick a time](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5803) | — | — |
| [Lock screen · 8:00 notification](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15171) | — | — |
| [Settings](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15262) | 14.50pt | — |
| [Settings · Language & Legal (scrolled)](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=391-6892) | 14.50pt | — |

## Release gate and traceability

Automated pass requires exact PR head/base, measure, 33 unit tests plus live board/history decode, simulator build, 8 XCTest interactions with zero skips/failures, 20 XCTest captures and 7 live smoke screenshots, validation and artifact upload. Only after baseline gate passes may the staged architecture/traceability be integrated and CI rerun. Then inspect original 27 images against the design; no approval based on file existence, OCR or CI alone. Track FIG-01…FIG-12 as open requirements; design gaps must be resolved or explicitly dispositioned by the owner, with app vs design discrepancy documented. No release until owner accepts the exact evidence.

---

## Remediation ledger – 27 Dec 2026 (after original inspection)

Original audit above is retained as historical evidence. Corrected designs are not an approval of the rebuilt app.

- Baseline [run #64](https://github.com/vunguyenuk/skill-rank/actions/runs/52054938746), HEAD `b40b4280fffc22affb327349b8af9d49edf3ef5d`, BASE `6902b4ddc36d1af441d886c548b05c54e9d71037` completed **FAIL**. Measure, unit tests, live board/history decode, simulator build, 8/8 XCTest interactions (0 failures/skips), export, 20/20 UI screenshot collection/validation, and artifact upload succeeded; 6/7 live smoke succeeded. `compare-bottom-dark.png` failed Vision OCR on its 11pt title. 
- [Actual simulator artifact #64](https://github.com/vunguyenuk/skill-rank/actions/runs/52054938746/artifacts/17954946847), digest `sha256:66e38134afcec2e5fb8f3e4f233ebe4b38e7f219aa15cd142a593565f50b0b2c`. Downloaded, digest verified, extracted and visually reviewed all 27 via contact sheets, Compare/notification at larger size. Actual bottom screenshot contains five live days Dec 23–27, visible title and two Keep buttons; original chart bars are visibly different from active Figma line chart. Scroll top content intrudes into status bar. Not a live data failure. A nonblank check is not design sign-off.
- [Baseline repair](https://github.com/vunguyenuk/skill-rank/commit/75e38653639f6359e0fa98babb8f38a873f7cae9) changes chart title to 16pt and adds observed history count, strengthens smoke markers (title, history coverage, Keep). [Run #65](https://github.com/vunguyenuk/skill-rank/actions/runs/52057881733) in progress when staging; no skip/fail relaxation.
- **FIG-01/07:** canonical [floating-tab variant set](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=402-7015) used by all 27 active screens; legacy overlays hidden, not removed. Dark selection and Light Today visually checked; app already uses native TabView rather than simulated overlays.
- **FIG-02:** all four Keep-state Figma frames now render exactly three rows and the correct removed item is absent. Staged app freezes Compare selection before mutation and extends both Keep and Undo paths in the existing test (same eight tests and 20 UI shots).
- **FIG-03:** tab Y=861, Keep height 44, [scrolled reference](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=404-7118) bottom Y=841. Chart header Geist Medium 16pt, corrected rendered design visually inspected. Staged app real line history, gaps for unavailable values keyed by skill identity, tick meters with real values, explicit no-comparable-history, dynamic wrapping and 44pt Keep. No invented scores; same strict smoke validation.
- **FIG-04:** Light gear contrast and top alignment corrected; layout spacing and list fixture names/scores synchronized while preserving correct Light variant. A naïve Dark-to-Light clone was visibly low contrast and was reverted, not accepted. Header date now exactly Dec 25; some category metadata differs and further visual parity remains open.
- **FIG-05:** unchecked safety detail and first-visit tip copy corrected to accurately describe missing checks; visible detail warning confirmed, pointer/badge coverage still open.
- **FIG-06:** release asset sets not regenerated; never publish while QA is incomplete.
- **FIG-08/09/10:** Light-state, custom time/permission-denied and accessibility/localized/search-empty design coverage not complete. Staged native time row aligns trailing annotation and independently aligned check, wraps for larger text, uses localized notification preview time. Actual run #64 shows preset and expanded custom picker, large text, Vietnamese and cached Light; locale time note varies by machine timezone. Need actual new SHA review; VoiceOver/Reduce Transparency and narrow-device verification remain open.
- **FIG-11:** 20 baseline UI images validate; loading/offline/cache/retry test succeeded. Description contrast adjusted in Figma offline/Saved-empty; Retry switched to the existing Secondary LG 44pt component variant (verified height); actual new simulator review pending. Re-run exact staged SHA.
- **FIG-12:** widget empty/error, freshness and long-label runtime validation remain separate release QA.
- Staged architecture preflight completed locally (11 requirements, 33 unit + 1 live decode, 8 XCTest, 27 images; 13/13 architecture regression cases). macOS Swift/Xcode compilation and simulator verification not available in this environment, so staged Swift changes are unverified until real CI.
- User Vũ explicitly authorized adding this Markdown audit to draft PR #8 and syncing Figma/app, conditional on baseline full pass before architecture rollout. No merge, publish, or mark ready. Keep findings OPEN until exact new runtime evidence and manual design review; don't infer approval from OCR or preflight.

### Additional Figma checks after staging

- Today Light now uses Dec 25, same seven row identities and scores as Dark; category metadata that was not present in matching Dark rows was hidden. Its actual image was inspected after restoring correct Light colors. Review actual runtime fixture at exact new SHA.
- [Light Saved tab component](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=410-454) completes the four Mode/Selection combinations with aligned icon/label and glass positions. [Light Saved Empty candidate](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=410-7342) is editable, has correct illustration, text contrast and selected tab. Status bar matches the source instance and its glyphs are black in metadata but Figma composite render omitted them; it stays in a clearly named QA candidate section, not accepted. Light Compare/Settings/onboarding/loading/error coverage remains open.
- Native Date and time picker component was located in the iOS library, but importing it was denied by Figma: `Not permitted to upsert from library`. No fake native picker was authored. Custom-wheel/permission-denied Figma states remain open; real custom-expanded screenshot is available in #64.

- Safety tip [292:5715](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5715) now uses the existing unchecked ponytail example, with an explicit "Example · safety notice" header, actual visible badge anchored by the pointer and corrected honest wording. The resulting Figma render was inspected; new exact-SHA app safety-tip evidence is still needed.

## Baseline #65 verified and integration review

[Run #65](https://github.com/vunguyenuk/skill-rank/actions/runs/52057881733) completed on the pull-request event with head `75e38653639f6359e0fa98babb8f38a873f7cae9`, base `6902b4ddc36d1af441d886c548b05c54e9d71037`, checkout `9dba930949de3aea14ebae28857b3eaa67267293`. Measure, 33 offline unit tests, one live decode, simulator build, all eight required UI interactions (zero failures/skips), all 20 UI captures, all seven smoke images and upload passed. Downloaded and verified the original [artifact #65](https://github.com/vunguyenuk/skill-rank/actions/runs/52057881733/artifacts/17955474490) (SHA-256 `140772f97aa947d0f9569367d88ab41dff72a77075cc0857c29a6cec92441b77`). Reviewed all 27 images via contact sheets and the bottom Compare at larger size; its real five-day chart/Keep text is visible and semantic OCR now passes. Some initial smoke attempts were transiently blank or wrong-screen and recovered within the strict capture loop; the final seven validated independently.

Open visual issues remaining in the #65 baseline: Compare scrolled score content intrudes into the system status bar and the live Saved list can be dominated by long descriptions. This integration adds an opaque top safe-area backdrop to Compare and limits openable Saved preview text to two lines at ordinary Dynamic Type sizes (full text remains available through detail and for accessibility or missing-detail states). The staged Compare uses real-data line chart, signed tick meters, 16pt heading, observed history count, and 44pt Keep controls. The baseline semantic screenshot validator is identical byte-for-byte. All these changes require new exact-SHA macOS build, UI interaction, and visual evidence; do not close design findings based on #65 or preflight. Figma import permission, remaining Light/accessibility/widget coverage and release review remain open. No merge, mark ready, or publication.

## Run #66 manual visual review and follow-up

[Run #66](https://github.com/vunguyenuk/skill-rank/actions/runs/52062686419) passed at head `ac850c64215e2ad5521a1269cb38c5d03d366b67`. Reviewed all 27 screenshots (20 fixture interactions and seven live smoke captures) against the current Figma frames; [review record](https://github.com/vunguyenuk/skill-rank/pull/8#pullrequestreview-6520890687). The [original complete artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52062686419/artifacts/17958132325) was downloaded, ZIP integrity checked and SHA-256 verified: `27d0a683121f8440d88ea7d4f71e40a83909b5ac17d4e1cbbf85d51908b5a4cf`.

| Finding | Follow-up | Exact new build evidence |
|---|---|---|
| P1 Compare metric tracks unequal due to trailing value widths | Shared track and value columns, scaled row height, accessible stacked layout | Compare top, both fixture and live |
| P2 Settings Dark has bright Light tab pill | Explicit native tab appearance, settle before capture, independent luminance gate | Matched Light and Dark Today, Settings Dark and Vietnamese |
| P2 Welcome heading missing ember strip | Reuse existing pixel artwork; omit decorative art at accessibility sizes | Welcome Dark; warm-pixel gate |
| P2 Compare history misses icon, fill and observed numeric summary | Reuse analytics icon; gradient across contiguous data only; show actual endpoints and day-on-day change only when observed | Compare bottom fixture and live |
| Safety tip wording differs from verified safety semantics | Explain absence of a current result showing all required checks passed; avoid implying checks never ran | Tip and unchecked detail |

Added nine captures: Today Light (matched to the existing Dark capture), A/B Keep and A/B Undo, safety tip, unchecked detail, search-empty, and large-text notification picker (29 fixture + seven smoke = 36 total). The gate's old-artifact negative check rejects #66's bright Settings tab and missing Welcome art while accepting its stable Vietnamese Dark tab. Keep the originating findings pending until the new artifact is actually inspected. Neither CI nor this audit implies approval to merge.

Real-device VoiceOver, Reduce Transparency, permission-denied, additional Light and narrow-device design states, and widget runtime/release assets remain separate open design/release coverage, not asserted verified by the simulator.

## Run #67 — complete screenshot review (new fixes pending)

[Run #67](https://github.com/vunguyenuk/skill-rank/actions/runs/52108333443), tested head `e1a4ea15c69e77496e2da7c1c504ff610377cbc8`: all four jobs, 34 unit/live cases, nine XCTest interactions, 29 UI screenshots, seven live shots, traceability and upload passed. [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52108333443/artifacts/17977781362) expected SHA-256 `9e35887d9a088f32c38205ac320571c1d49d174c837f2a1ddd1f8da78c0489fa`. User downloaded the artifact; all 36 complete image entries were extracted from the still-downloading ZIP and verified against each entry's ZIP CRC32 and uncompressed length. On download completion the full ZIP SHA-256 matched GitHub, unzip integrity passed, and all 36 reviewed image bytes matched the full archive exactly. Every image was actually inspected, including an enlarged Welcome and side-by-side grouped comparison against freshly rendered Figma groups (Today, Detail, Saved/Compare, First launch, Settings, scrolled Compare, Light Saved, notification sheet). Dynamic content, native OS controls and fixture counts are not expected to pixel-match static examples.

| Screenshot | Visual finding and reference |
|---|---|
| compare-bottom-dark | 404:7118 — shared scales, real two lines, icon, gradient, numeric summary and reachable Keep; selected accent missing. |
| compare-dark | 347:8992 — aligned meters and safe status bar; lower content scrolls behind native pill; bottom confirmed separately. |
| saved-compare-hint-dark | 197:15031 — two real rows, compare hint, truncated previews preserve list; selected tint missing. |
| share-card | Share card render has branding, ember strip and actual score; no exact active mobile frame in reviewed groups. |
| skill-detail-dark | 197:14592 — footer, metrics and safety rows readable; checked hot-score card missing upper-right ember strip. |
| today-dark | 197:14574 / 292:5761 — live rows and honest stale/notification notices; theme selected tint mismatch. |
| ui-compare-dark | 347:8992 — fixture meters share scale; empty history honest; selected tint missing. |
| ui-compare-keep-alpha | 197:15209 — one retained alpha, beta absent, Undo visible. |
| ui-compare-keep-beta | 197:15243 — one retained beta, alpha absent, Undo visible. |
| ui-compare-undo-alpha | 197:15031 — restored two rows and compare hint. |
| ui-compare-undo-beta | 197:15031 — restored two rows and compare hint. |
| ui-notification-sheet-accessibility-large-light | 292:5817 / accessibility extension — **fail visual:** medium detent, standard-size rows, background scrolled into status bar; fix. |
| ui-notification-sheet-custom-expanded | 292:5817 extension — native wheel and selection readable; no exact Figma custom-wheel state. |
| ui-notification-sheet-medium-dark | 292:5817 — readable presets and selected check, translucent background differs from solid Figma; timezone-specific annotation absent correctly. |
| ui-onboarding-fields-dark | 197:15141 — fields, selection, hierarchy and actions match. |
| ui-onboarding-notifications-accessibility-large-light | 197:15159 accessibility extension — text wraps and actions visible; content requires scroll. |
| ui-onboarding-notifications-dark | 197:15159 — correct preview, art, time row and action; title wraps on actual smaller viewport. |
| ui-saved-empty-accessibility-large-light | 410:7342 extension — illustration and full large text fit; selected tab tint missing. |
| ui-saved-empty-light | 410:7342 — illustrated empty layout readable, selected tint differs. |
| ui-saved-multi-undo-dark | 197:15089 / Keep-state extension — empty, 2 skills removed toast, Undo visible. |
| ui-saved-restored-dark | 197:15031 — both items restored and compare hint visible. |
| ui-settings-dark | 391:6892 — dark tab background fixed, legal and appearance readable; selected tint missing. |
| ui-settings-legal-vietnamese-dark | 391:6892 localized extension — labels and legal rows fit; selected tint missing. |
| ui-settings-light | 197:15262 Light extension — fields, notification controls readable, native tab overlays scroll edge; selected tint missing. |
| ui-skill-detail-dark | 197:14592 — fixture states visible, checked card missing artwork. |
| ui-skill-detail-unchecked-dark | 197:15287 — honest warning, unknown metrics shown as dashes and footer accessible. |
| ui-today-cached-light | 197:14770 Light extension — cached notice, Retry, rows legible; selected tint missing. |
| ui-today-dark-after-appearance | 197:14574 — fixture matches Light exactly in data/layout; dark native background fixed, selected tint missing. |
| ui-today-light-matched | 197:14716 — same fixture geometry and data, selected accent missing. |
| ui-today-loading-dark | 197:14734 — skeleton and loading label visible; selected tint missing. |
| ui-today-offline-dark | 197:14789 — illustration, readable description and Retry. |
| ui-today-safety-tip-dark | 292:5715 — white popover pointer anchored to unchecked badge, revised text, CTA. |
| ui-today-search-empty-dark | 197:14574 extension — empty search text visible above keyboard; no exact Figma state. |
| ui-today-search-keyboard | 197:14574 extension — matched row, keyboard, clear affordance. |
| ui-today-vietnamese-dark | 197:14574 localization extension — readable title and badges; scrollable category strip. |
| welcome-dark | 197:15124 — restored ember strip, three real rows and CTA. |

Follow-up changes: keep native TabView, supply selected ember tint through UIKit and SwiftUI (use accessible darker Light text token), test selected-tab warm pixels on four stable captures; preserve opaque presentation backdrop, explicit caller Dynamic Type and full-height native notification sheet for accessibility, assert first preset appears above 45% of display height, prevent onboarding content painting into status bar; checked Dark detail uses existing decorative pixel strip (hidden for accessibility and unchecked/blocked states). Old screenshots fail the new tab-color gate as expected. No fabricated values, altered live data, release asset regeneration, merge, or mark-ready. These are proposed fixes until an exact new CI artifact is reviewed.

## Run #68 — exact artifact confirms selected-tab regression

[Run #68](https://github.com/vunguyenuk/skill-rank/actions/runs/52133438188), pull_request head `2d0e6e8c23bcd9d807b771997908084680320174`: architecture preflight, build, 34 unit/live cases, all nine XCTest interactions, screenshot collection and upload succeeded. The screenshot contract failed (SR-03/SR-09 and required gate downstream). [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52133438188/artifacts/17987527158), downloaded 22,244,908 bytes, SHA-256 `d61ac69b2ac52d6345cfdcc2dfa1207bdc59283481deb9653f2507f4c399ab16` matched GitHub; ZIP integrity passed, exactly 36 PNGs (29 XCTest + 7 live).

Four captures failed “Selected native tab has no ember accent”: `ui-saved-empty-light`, `ui-today-light-matched`, `ui-settings-dark`, `ui-today-dark-after-appearance`. Actual screenshot inspection confirmed monochrome selected glyphs, rather than a false-positive detector. No changes to the screenshot gate, data, or requirements. Replace ineffective global appearance configuration with original-color selected images and an instance-scoped UIKit bridge updating the two real native tab items and selected title foregrounds while preserving native TabView, glass, navigation and accessibility. Swift parse and local traceability preflight passed (13/13 validation tests); full simulator verification remains required. Run #68 is **not** final visual approval; review all 36 exact new images against Figma only after the new CI passes. All open visual findings remain open.


## Run #69 — all automated gates passed, 36 actual captures inspected

[Run #69](https://github.com/vunguyenuk/skill-rank/actions/runs/52142499708) pull_request head `cbe5fef3128ea0c3789618a1f977e89511a517c5`, base `6902b4ddc36d1af441d886c548b05c54e9d71037`, tested merge checkout `c34336ecc501c819006717a9c86999e1c1d2eab9`. All four jobs and 36 screenshot gates, 9 XCTest interactions, unit/live checks and traceability PASS. [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52142499708/artifacts/17990641121) 22,345,626 bytes, SHA-256 `982b71ecfc6de0441c6d542a0cfb283dc70df743199cbcf47e11da106a0ab1c3` matched GitHub; archive integrity passed, 36 original PNGs (29 XCTest + 7 live). Inspected all images in grouped side-by-side comparisons with 21 newly rendered Figma references. Fixture data, localization, dynamic content and native controls are not pixel-identical to static frames. Selected Today/Saved glyphs are visibly ember in both themes; iOS 26 native glass text stays monochrome rather than Figma's ember label despite selected title attributes. Keep native platform interaction rather than overlaying a fake tab bar; this remains a documented parity exception, not an exact match. No exact dedicated Figma frames for certain extensions (native keyboard, custom wheel, access sizes, share card), so compare to related frame and verify legibility/function.

| Capture | Figma node | Visual result |
|---|---|---|
| compare-bottom-dark | 404:7118 | PASS: real five-day two-line history, shared scale, gradient, endpoint scores/delta, both Keep controls visible. |
| compare-dark | 347:8992 | PASS: two live skills, common denominator tick bars, selected Saved ember glyph; native glass can overlay scrollable lower rows. |
| saved-compare-hint-dark | 197:15031 | PASS: two real rows, Compare hint/button and previews; native selection correct. |
| share-card | 197:14592 (related) | PASS for supported share composition: actual name/score/date/ember strip; no exact share reference in reviewed sets. |
| skill-detail-dark | 197:14592 | PASS: live metrics and safety checks, checked hot score ember pixel strip, fixed footer. |
| today-dark | 197:14574 | PASS: ranks and rows, real stale/notification banners; selected Today glyph ember. |
| ui-compare-dark | 347:8992 | PASS: common scale, fixture inputs; no fabricated history (empty state). |
| ui-compare-keep-alpha | 197:15209 | PASS: only alpha remains, beta removed Undo visible. |
| ui-compare-keep-beta | 197:15243 | PASS: only beta remains, alpha removed Undo visible. |
| ui-compare-undo-alpha | 197:15031 | PASS: both rows and Compare hint restored. |
| ui-compare-undo-beta | 197:15031 | PASS: both rows and Compare hint restored. |
| ui-notification-sheet-accessibility-large-light | 292:5817 (accessibility extension) | PASS: large detent near status-safe edge, native Cancel/Done, scaled presets, no clipped rows. |
| ui-notification-sheet-custom-expanded | 292:5817 (extension) | PASS: expanded solid sheet, wheel, Custom selection/check and native actions. |
| ui-notification-sheet-medium-dark | 292:5817 | PASS: solid medium surface, readable presets, check and controls; native buttons differ from flat Figma. |
| ui-onboarding-fields-dark | 197:15141 | PASS: field selectors, header safe area and CTA/Skip. |
| ui-onboarding-notifications-accessibility-large-light | 197:15159 (accessibility extension) | PASS: large title and body, status area clean, fixed actions; lower content scrolls. |
| ui-onboarding-notifications-dark | 197:15159 | PASS: art, preview, time row, action and safe header; title wraps on viewport. |
| ui-saved-empty-accessibility-large-light | 410:7342 (extension) | PASS: full large copy, art and native selected glyph, no overlap. |
| ui-saved-empty-light | 410:7342 | FOLLOW-UP: art/text readable, ember glyph fixed; content cluster visibly too high relative to center in Figma. |
| ui-saved-multi-undo-dark | 197:15089 | FOLLOW-UP: multi-Undo toast and empty copy correct; illustrated cluster too high. |
| ui-saved-restored-dark | 197:15031 | PASS: both items restored, Compare hint and native tab. |
| ui-settings-dark | 391:6892 | PASS: dark tab surface, selected glyph ember, appearance/language/legal rows readable. |
| ui-settings-legal-vietnamese-dark | 391:6892 (extension) | PASS: localized rows and legal text fit. |
| ui-settings-light | 197:15262 (light adaptation) | PASS: fields, notification toggle, controls; native tab overlay at scroll edge. |
| ui-skill-detail-dark | 197:14592 | PASS: fixture metrics, safety check, restored ember pixel strip, footer. |
| ui-skill-detail-unchecked-dark | 197:15287 | PASS: warning, unknown metrics shown as dashes, glow-only hot score, footer. |
| ui-today-cached-light | 197:14770 (light adaptation) | PASS: cached date notice, Retry and rows readable. |
| ui-today-dark-after-appearance | 197:14574 | PASS: same fixture as Light, dark background, selected ember glyph. |
| ui-today-light-matched | 197:14716 | PASS: same data and hierarchy as Dark, selected accessible deeper ember glyph. |
| ui-today-loading-dark | 197:14734 | PASS: loading label and skeleton, consistent row hierarchy (fixture skeleton differs in density). |
| ui-today-offline-dark | 197:14789 | FOLLOW-UP: retry and copy readable, center illustration cluster vertically too high. |
| ui-today-safety-tip-dark | 292:5715 | PASS: pointer anchored to unchecked badge, honest explanation, Got it. |
| ui-today-search-empty-dark | 197:14574 (extension) | PASS: clear empty search result above native keyboard. |
| ui-today-search-keyboard | 197:14574 (extension) | PASS: matched row, keyboard, clear search. |
| ui-today-vietnamese-dark | 197:14574 (extension) | PASS: Vietnamese labels, scrollable chips, badge and ember glyph. |
| welcome-dark | 197:15124 | PASS: ember strip, real three rows, readable CTA and status area. |

33 captures meet the reviewed visual checks subject to native/platform differences; 3 standard-size illustrated empty/offline states need vertical alignment. Change Today offline and Saved empty layout to use available scroll viewport height, preserving natural large Dynamic Type layout, no gate reductions. Await exact new CI and visual rereview. Formal owner review, device VoiceOver, Reduce Transparency, notification-denied and other uncovered state/device evidence remain open. No merge, mark-ready, publishing, fake tab or release asset changes.
