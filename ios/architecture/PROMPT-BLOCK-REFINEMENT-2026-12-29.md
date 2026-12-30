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

## Run #86 — exact merged-base failure evidence and corrective scope

- Pull request head: `0a5ec2483b2a31a47be5c1e8b84303bf031fb03e`.
- Current named base: `97d678ce6425f1ca0098a3f9075d45f622292ad8`.
- Tested pull_request checkout: `7b8a34d594bd1802296db45687cd51fad629a273`.
- [Run #86](https://github.com/vunguyenuk/skill-rank/actions/runs/52516800790)
  completed failure; 5/9 XCTest methods failed with 36 failures. 42 unit tests,
  one live test, and simulator/release compilation passed. Traceability and
  required iOS QA correctly blocked release.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52516800790/artifacts/18146302272)
  downloaded and SHA-256 verified:
  `c97c37b7be20a8f7f5207c864d752a653457f24920ff9e2e10892cfb0f3efe3c`.
  The report confirms exact revision identity and all 38 required XCTest and
  seven live screenshots. The screenshot validator passed; this is not
  visual approval. Normal/AX3 prompt images differ (SHA-256
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2` and
  `464b12224d659f66e7523755de9194a1309639149f551403c1979e6e01dbf880`).
- Diagnostic images and audit element crops inspected: welcome preview
  combined-label bounds and fixed score height, field row separator inside
  button bounds, and AX3 labels. The audit reported contrast and clipped
  text on welcome, contrast on five field rows, unsupported Dynamic Type
  on the step label and 15 AX3 elements, and audit-service timeout (-56)
  on four screens. No full Figma visual comparison was performed.

Corrections: replace pinned DEBUG/sheet Dynamic Type environments with
the actual simulator system content size and inherited environment;
partition the same nine XCTest methods exactly once between normal and AX3
batches. Assert both result sets, all 32 screen/group audit completions,
and no skipped, duplicate, unexpected, failed or accepted issues. Retain
every audit type (union equals .all), with the existing bounded -56 retry
per type group to isolate audit-service timeouts. Preserve original and
merged result bundles for attachments. Allow 90 rather than 60 job minutes
for the strict checks, not fewer checks. Make welcome and rank rows
flexible earlier, expose preview labels, separate field separators from
button bounds, and use a semantic monospaced step font. Keep rank medals,
icons and the full 45 required captures; the extra review capture is not
a replacement. No blanket XCTExpectFailure or audit exception.

Local Python traceability tests: 16/16 pass; the static contract validates
11 requirements, 43 unit/live tests, nine XCTest methods and 45 screenshots.
New simulator execution, all strict audit outcomes, and full actual Figma
comparison remain pending; the cloud Linux environment cannot execute Xcode
or access the local FigCraft bridge. This is corrective implementation
evidence, not UI approval or permission to merge.

## Run #87 — actual system Dynamic Type now passes; remaining visual audit findings

- [Run #87](https://github.com/vunguyenuk/skill-rank/actions/runs/52527959358),
  exact head `0c71a16dcddd44c01832ef9f51a1d4025935e110`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`,
  checkout `cd0c9315742c20c95f0620e9f2e8787fb1af644a`, pull_request.
- Measure, architecture preflight (16 tests), 42 unit tests, one live test,
  simulator/release compilation, export and both screenshot validators passed.
  5/9 XCTest methods passed; four failed with 66 audit issues. All 32 required
  audit groups actually completed (one bounded textClipped retry in Compare);
  the real AX3 batch, including all four Detail audit groups, passed.
  Traceability and required iOS QA correctly failed closed.
- [Artifact #87](https://github.com/vunguyenuk/skill-rank/actions/runs/52527959358/artifacts/18149958351)
  downloaded and verified SHA-256
  `10d7059bba7fa2fcfdaacd564aecfb71e628f482fc77b93ef046a2cd5aceaf03`.
  Report and actual 38 XCTest + 7 live images match the exact revision.
  Their automated validators pass, not Figma review. Prompt normal
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`
  differs from AX3
  `14ee27b1ef27cd4319fe800034394d9c48372263a4fd788960ca8de6241fbb55`.
- Diagnostic audit screenshots inspected (66 issues): Compare 12 contrast
  and 16 partial Dynamic Type; welcome six contrast and five potential
  clipping; fields five contrast; Settings seven contrast, one potential
  clipping, two partial Dynamic Type; Today six contrast and three potential
  clipping, and Detail three partial Dynamic Type. Compare crop of chart
  title/no-history text is visibly occluded by native floating tab; Settings
  appearance crops are blank/offscreen. Compare card pixels show several
  near-identical background shades where the elevation is composited across
  content. Field label crops remain visually legible, but report contrast
  problems, and light field dots/checkbox use insufficiently distinct fills.
  Emoji crops are color pictographs classified as text. No audit result has
  been accepted or suppressed.

Corrective implementation for the subsequent revision: move the existing
card elevations to the shape backgrounds with flat interiors, preserve
outer radii and borders; strengthen the light-specific field indicator
hues and checkbox fill (native selected tab Ember unchanged); keep the
Apple rank medals as native rendered illustrations with meaningful rank
labels, rather than fixed-size text. Use semantic system fonts for the
flagged Compare labels and compact headings, leaving prompt Geist Mono
intact, and allow larger text to wrap/stack earlier; release vertical
row constraints and keep separators outside interactive bounds.
Give Settings and Compare clipped scroll viewports above the floating tab
and lazy sections; explicitly audit the lower Appearance and chart/Keep
viewports in addition to all original eight screens (40 groups total).
No change to shared score scales, server history or keep/undo semantics.
Keep the nine XCTest methods and exact 45 required screenshots.

The 16 local traceability tests and static contract pass; actual Apple
simulator compile/audit is pending. These corrections are based on the
observed failure crops and layout code, not a claim of a passing audit.
Changing native semantic fonts/indicator shades or viewport geometry may
affect Figma parity: inspect the next exact artifact and reconcile Figma
before any merge. Full Figma review is still pending.

## Run #88 — remaining strict accessibility findings

- [Run #88](https://github.com/vunguyenuk/skill-rank/actions/runs/52538042339),
  event pull_request, exact head
  `130549e4c3eb6b3371d7960a1bad7203dc549b3f`, named base
  `97d678ce6425f1ca0098a3f9075d45f622292ad8`, checkout
  `bcc0f9789aedcc9d47b4f6880397a1cb53466ef8`.
- All architecture preflight (16 tests), 42 offline unit tests, one live
  test, simulator/release compilation, screenshot collection and both
  automated image validators passed. All 40 accessibility groups ran;
  5 of 9 XCTest methods passed. Required iOS QA and trace report failed
  with 34 issues (down from 66 in #87): no issue was suppressed.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52538042339/artifacts/18154809692)
  downloaded, SHA-256 verified:
  `faa706e199aff7c3c38d6b9b792d467b9c410736ccffde398bb70974457e4433`.
  Exact report head/base/checkout and all 45 required physical image files
  (38 XCTest, seven live) verified. Prompt normal and AX3 are distinct:
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`,
  `91ddbc268eecff5c6a612255808059117e7da7010049d0cbdcaab56708c541c6`.
  This is not visual sign-off.
- Diagnostic audit screenshots inspected: Compare 3 contrast and 8 partial
  Dynamic Type, Welcome 2 potential clipping (unidentified text), Settings 3
  contrast, 3 potential clipping and 12 partial Dynamic Type, Detail 3 partial
  Dynamic Type. Today and onboarding fields now pass. The Compare contrast
  crops depict the native tab, rather than the chart title, no-history text
  or +2 value; Settings crops depict blank/tab or status-bar pixels rather
  than Appearance or Off. The full screenshots show the affected labels
  outside or partly crossing the visible scroll viewport. This suggests an
  accessibility geometry/scroll visibility problem, not simply low contrast.
  Some compact semantic labels still report a partial supported size range.
  The unidentified clipping reports have no reliable element image.

Corrections for the next revision: give Compare and Settings finite native
plain List rows with transparent native backgrounds and the existing
card spacing/insets, so the scroll container can manage real visible
cell geometry instead of a clipped lazy stack. Preserve native tab,
all actions, actual comparison data/scale/history and chart anchor.
Use stable adaptive layout identities for Compare sides and series
legend, Settings appearance/language/version and value rows; stack
earlier as text increases and allow labels to wrap. Give the chart
card full content width; assign its identifier to the actual header
instead of propagating the same ID to unrelated chart descendants.
Use native body metrics for the affected Detail, Settings and Compare
section labels and flagged secondary text with the monospaced section
role retained. Keep the welcome preview labels and rank illustrations,
but use stable wrapping metadata and allow the safety badge to wrap
below the title rather than measuring duplicate candidate texts.
No modifications to XCTest audit filters, groups, required images,
gate policy or the live/fixture data contract.

Local 16/16 traceability tests and exact static contract pass. Linux
workspace does not have the iOS SDK; new simulator compile, audit
results and 45-image Figma comparison are not yet verified. Figma
file access succeeded, but design reconciliation must follow the next
actual simulator evidence, particularly the deliberately more readable
native section typography and native list viewport, before merging.

## Run #89 — strict audits improved to 7/9 cases, native List regression

- [Run #89](https://github.com/vunguyenuk/skill-rank/actions/runs/52560201533),
  pull_request exact head `b17ccb9ddcadcc5e3ddfb802705ff3e4cfda00b8`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`,
  checkout `c7ffa12a84c41fed768af991de43ef019b57b45e`.
- Build, unsigned release, 16/16 preflight unit tests, 42 offline tests,
  one live decode and both automated image validators pass. All 40 audit
  groups completed, including Compare text clipping after two bounded
  retries. 7/9 XCTest cases pass; welcome and Detail now pass in addition
  to the other prior successes. Compare and Settings remain failed,
  with 52 audit issues (3 contrast, 14 clipping, 35 Dynamic Type).
  Trace report and required iOS QA correctly fail.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52560201533/artifacts/18166043155)
  downloaded and verified SHA-256
  `3d47ea968766beccfaf08f529a997457ad929712151df4db23116817a1abb8fc`.
  Report exact revision and actual 38 XCTest + seven live files verified.
  Normal light prompt SHA-256
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`
  is distinct from AX3
  `1832ec640daf0f91db56580afef0fd6fc4b225a32283aa4e56ec8ee784151a07`.
  No visual approval.
- Diagnostic screenshots from both failing XCTest methods inspected.
  In the normal-size lower Compare viewport the chart and two Keep
  buttons are visibly present, yet all report clipping and unsupported
  font sizes during audit resizing. Entire lower Settings section texts
  likewise report unsupported sizes including already-native body fonts.
  This distribution suggests lost/recycled view identities/viewport
  geometry during size reflow rather than truly fixed fonts. Native List
  also visibly adds duplicated Appearance/Language picker titles.
  Figma original Compare (347:8992) and Settings (197:15262) screenshots
  inspected; the duplicate picker titles are a confirmed deviation.
  Native tab remains present in the failed artifact. Typography changes
  remain subject to design reconciliation.

Next revision: replace the two finite native List layouts with eagerly
mounted ScrollView/VStack content and distinct semantic scroll targets.
Use native ScrollPosition so reading position survives layout reflow,
with a separate canvas spacer rather than a clipping/padding modifier
around the scroll itself. Keep the same Compare data and live history
target. The metric layout now shares the exact same measured meter width
in both normal and stacked modes, with stable value/meter identities;
Keep buttons also preserve identity when stacking. Use scalable
subheadline metric labels, stable native picker labels and a 44-point
minimum picker target. Remove the duplicated picker title while retaining
its accessible name. Retain the successful welcome/Detail fixes.

No changes to required XCTest method/capture counts, 40 audit groups,
issue acceptance policy, or workflow. Traceability's two source-pattern
invariants are updated to verify the semantically equivalent actual
history target and the shared-width layout explicitly in both modes.
Added a negative regression test for both source invariants and extra
actual AX3 Settings/Compare interaction assertions/captures in the
existing required large-text XCTest. Extra captures do not replace the
45 required images. Local 17/17 preflight regression tests and exact
traceability contract pass. Apple SDK unavailable in this environment,
so simulator compile, audit and full 45-image/Figma review are pending.

## Run #90 — four remaining contrast reports, dynamic-size audits pass

- [Run #90](https://github.com/vunguyenuk/skill-rank/actions/runs/52582386058),
  pull_request exact head `769d88584bfab9b857d22c8beaff4c88f0048c0d`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`, checkout
  `8517538607c6e94d290f9d27710a91c9aaaf2923`.
- 17/17 preflight, 42 offline unit tests, one live decode, simulator and
  unsigned release build, screenshot export and both image validators pass.
  All 40 accessibility audit groups completed. 7/9 XCTest methods pass,
  including the real AX3 Settings and Compare interaction assertions with
  their extra review captures. Reported audit issues dropped from 52 to
  four: zero clipping and zero Dynamic Type reports. Both lower-screen
  Compare and Settings audit groups pass. Trace report and required iOS QA
  correctly remain failed because four contrast issues remain.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52582386058/artifacts/18174456587)
  downloaded through the GitHub connector; verified SHA-256
  `1a9e9cdf6782625e9dafd840b8b41c1dee6338bd94f38a3f19e09d32cd99fc4f`.
  Verified exact revision metadata and 45 actual required files (38 XCTest
  and seven live). Normal light prompt SHA-256
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`
  differs from AX3
  `9ab365c168397466fa170ba8df48b9cbbdc116860b2145bc6dd77ecb832895d7`.
  These checks are not visual approval.
- Inspected all four failed element crops with their full app screenshots:
  Compare chart title crop depicts the native tab; the Places moved up
  crop shows the title physically cut off at the bottom of the content
  viewport (starts at y=714.33pt in the 402x874pt screen). Settings safety
  disclaimer crop contains the first truncated line, blank canvas and
  native tab; Appearance section title crop is blank. Both top-screen
  screenshots show a large fixed blank strip between the scrolling
  content and native tab. This is a confirmed double-reservation/
  viewport problem rather than evidence of insufficient foreground
  contrast for those four labels. Reopened Figma original Compare
  (347:8992) and Settings (197:15262); the unwarranted blank strip is
  inconsistent with the native-tab and scroll content treatment there.

Next revision: remove the separate fixed-height canvas spacer on both
screens and return the scroll viewport to the native tab's safe area
(as on Today). Compare uses a direct ScrollView; Settings retains the
fixed back control. Slightly tighten the Compare metric group and
Settings section rhythm using existing 12pt and 16pt spacing tokens.
Keep the working eager stable scroll identities, semantic Dynamic
Type fonts, shared scale and real history, navigation and all controls;
no content or accessibility nodes are hidden, no issue is accepted, and
no test, required capture, validator or gate is weakened. No changes to
the Figma file in this revision: native safe-area behavior is being
restored toward the existing reference; revised simulator output and
all 45 image comparisons are still required before signing off or merging.

## Run #91 — native edge-fade regression and AX runner initialization failure

- [Run #91](https://github.com/vunguyenuk/skill-rank/actions/runs/52592909656):
  pull_request head `1919e655b4b191e496ee52f39fedd2f5fbdd192b`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`, checkout
  `da705811de7c9af5cafe8eaee9aa35b8a7bfe4a2`. Preflight 17/17,
  42 offline tests, live decode, simulator and unsigned release builds,
  seven real smoke captures and their validation pass.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52592909656/artifacts/18178439420)
  downloaded and exact SHA-256 verified:
  `66b4a2b996a3a434fa17036a23b50ed1084d0f44ff83a9dcd53bcb2897ec1c14`.
  Exact report revision verified, only 40 of 45 physical required
  screenshots (33 XCTest + seven live). The real AX3 batch failed
  to initialize, with `XCTDaemonErrorDomain Code=18` and
  `Timed out waiting for AX loaded notification`; all five of its
  mandatory screenshots are missing. Attachment export succeeded, but the collector, image validator
  and required QA correctly failed; no AX3/regular byte comparison
  is possible in this run.
- Six of nine required XCTest methods passed; Compare and Settings
  failed and the AX3 test did not execute. 35/40 audit groups completed.
  24 audit issues: six contrast, two potentially inaccessible-text
  reports and sixteen Dynamic Type issues (all in the top Settings
  audit). The lower Compare contrast audit exhausted its bounded
  timeout retries. No visual approval.
- Compared actual full run #90 vs #91 screenshots and all six contrast
  diagnostic crops. Removing the physical viewport boundary restored
  a larger reading area but introduced a native iOS 26 scroll-edge
  fade under the floating tab. The Compare chart title is visibly
  obscured by the tab, its no-history message darkened by the edge
  fade, and the Settings disclaimer and Appearance text fade into
  the tab. The +2 crop is actually high contrast and its audit report
  does not itself establish a bad text color. The two unidentified
  accessible-text reports have no isolated reliable element crop.
  These are regressions, not successful fixes.

Next revision: use one shared, bounded native tab scroll viewport
for Compare and Settings, with a small 8-point non-scrolling canvas
clearance rather than the run #90 extra 64 points. Disable the native
bottom scroll-edge effect on iOS 26 for this intentionally
non-overlapping viewport. Retain real TabView, selected ember,
semantic scroll-position IDs, native scalable fonts, actual history,
shared meter widths, complete content and actions. Lazy-mount complete
sections with the existing stable scroll target identities so offscreen
sections need not be laid out behind the tab, rather than suppressing
their accessibility nodes. Settings-only field rows use compact spacing
and a minimum 44-point target; onboarding row size is unchanged.
Added real native scroll-frame clearance assertions in both normal-size
and AX3 Compare/Settings interaction tests; the original 40 audit groups
and required evidence are unchanged.

Restart the same simulator (no erase) and require boot completion
before the second required content-size batch to isolate the AX daemon
from the preceding repeated system-size audit session. Run each
original method exactly once at its required size; no test retry,
skip, acceptance, fake capture, or gate weakening. Boot errors fail
the existing required batch; a regression test verifies all three
checked simctl commands and failure propagation. All 18 local
traceability tests and the exact 43 unit/live, nine XCTest, 40 audit
group and 45-image contract pass. Apple SDK and simulator are not
available in this workspace. The next real run must verify the
viewport and the AX3 startup recovery; neither is claimed fixed
until the CI evidence arrives. No Figma change yet: restore the
existing native-tab design treatment, then reconcile actual visual
evidence with Figma before merging.

## Run #92 — real AX3 runner recovered; offscreen accessibility bounds remain

- [Run #92](https://github.com/vunguyenuk/skill-rank/actions/runs/52614106711):
  pull_request head `7afdb2a624ca225bd24550a157db817c17e0ce38`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`,
  checkout `6e38fa83cb71245947d31230578583db89c845db`.
  18/18 preflight, 42 offline tests, one real live decode, simulator
  and unsigned release builds, attachment export, collectors and both
  image validators pass. The same-device reboot between batches worked:
  the actual AX3 XCTest and its new Settings/Compare viewport assertions
  pass, together with the corresponding standard-size frame assertions.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52614106711/artifacts/18187451695)
  downloaded and verified SHA-256
  `773ff83265702039f3e8c426815cd723710a8edd5742789cddf790db20d87605`.
  Exact report revision and all 45 physical required files verified
  (38 XCTest + seven live). Normal light prompt SHA-256
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`
  differs from actual AX3
  `b43475e342e190476ccc169de45c3b0bb3751bcea19a6be52b2180a24d762b9a`.
  Not visual approval.
- Seven of nine XCTest methods passed, 39/40 audit groups completed.
  Nine audit issues (five contrast, four Dynamic Type), down from 24
  in #91; one Compare top textClipped audit still timed out after all
  bounded attempts. Settings Dynamic Type passes again. Compare and
  Settings methods, trace report and required QA correctly fail.
- Inspected all nine diagnostic element images and actual top/lower
  Compare and Settings screenshots. The visual overlap/fade at the
  tab is gone; the real native scroll frame clearance assertions pass.
  All five remaining contrast crops contain tab, canvas or status-bar
  pixels instead of the reported text: two chart labels below the
  top Compare viewport, two Appearance labels below the top Settings
  viewport, and the Compare summary above the lower viewport. The
  four lower Compare Dynamic Type crops show the visible chart header,
  no-history message and both actual Keep controls. This is consistent
  with section recreation during the audit's text-size reflow, not
  a fixed-font design. The failed artifact also exposes a real lateral
  layout regression: after scrolling, Compare cards and Settings
  sections are flush to the left instead of their 20pt screen inset.

Next revision: keep the proven 8pt bounded native-tab viewport and
bottom edge-effect behavior, but establish explicit accessibility
containment at the viewport and each logical section using
`accessibilityElement(children: .contain)` (not ignore, combine,
synthetic replacement, or visibility gating). The real headings,
values, controls and scroll actions remain children and must be
exercised. Return Compare's finite section stack to eager mounting
to preserve those child identities during native Dynamic Type changes;
Settings already passed its dynamic-size audit, so retain its stack
strategy. Move the 20pt horizontal margins into the native scroll
content margins and explicitly fill its available width outside the
section target layout to prevent lateral position drift.

Add assertions that the real chart and empty-history labels and
Appearance headings/labels are exposed and inside the visible native
scroll area after scrolling, with their original screen insets; retain
two additional lower-screen review captures. The 38 required XCTest
captures, seven live captures, 40 strict audit groups, test count,
audit acceptance policy, shared-scale/history data and simulator
reboot are unchanged. All 18 local traceability tests and exact
contract pass; the new accessibility geometry and scrolling behavior
must be verified by the next iOS simulator run. No Figma edits were
made for this repair of deviations from the existing design, and
the complete 45-image visual sign-off remains pending.

## Run #93 — five remaining off-viewport contrast reports; actual AX3 passes

- [Run #93](https://github.com/vunguyenuk/skill-rank/actions/runs/52624165514):
  exact pull_request head `9415366ab6ced731a9daf13ab2789f8d4de9d99f`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`, checkout
  `d5ecb6c18f806ad96015e924111706a5f7050ed7`. All gates except iOS
  XCTest, trace report and required iOS QA passed: 18/18 trace tests,
  42 unit tests, one live decode, simulator and unsigned release builds,
  attachment export, collectors and automated image validators.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52624165514/artifacts/18191690048)
  downloaded and verified SHA-256
  `0c38d799474506b0fb682887062488082f4577d47cc0b2eef39d982581fa28f7`.
  Exact report revision and all 45 physical PNGs verified (38 XCTest +
  seven live). Normal light prompt SHA-256
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`
  differs from actual AX3
  `6a73f8fbb4936db8faf56bdcc7af2d2495a80b0fb04cda30ea900499b7554b1c`.
- Seven of nine XCTest cases passed, all 40 audit groups completed;
  no audit timeout, no reported Dynamic Type or clipping issue.
  Actual AX3 and the explicit visible child and scroll frame assertions
  pass. All five contrast crops inspected: the top Compare chart title
  and empty-history label, lower Compare shared-terms summary, and top
  Settings Appearance heading and label. The crops actually contain tab,
  status bar or empty canvas pixels, not the reported characters.
  The two extra screenshots of the lower Compare and Settings viewports
  show readable real labels, proper 20pt side inset and no text crossing
  the native tab. The strict failures remain unresolved; this is not
  approval of either contrast gate or the complete visual requirement.

Next revision: replace only the Compare and Settings finite section
scroll implementations with self-sizing native UITableView rows using
UIHostingConfiguration. UIKit owns row recycling, scroll bounds and
accessibility lifecycle; real SwiftUI cards, section children, controls,
callbacks, labels, history, scales, margins and inset remain in place.
Stable per-section observable models update existing hosted views rather
than reassigning their configurations on environment changes. Native
Dynamic Type is inherited; keep the current semantic section reachable on
reflow. The live chart request still resolves the actual named history
row and scrolls to its top; traceability now enforces both the named
request and native scroll operation, with negative regression tests.
XCTest viewport and visible-child assertions now address the native
table itself, retaining the same bounds and 20pt margin thresholds.
All original strict audit types/groups, 9 XCTest cases, 42 unit + one
live case, 38 XCTest + 7 live images and acceptance policy are unchanged.
19 local traceability tests and exact contract passed. iOS SDK is
unavailable locally, so native hosting compilation and simulator
interaction/audit verification are pending. This is a root-cause repair
attempt based on actual offscreen bounds evidence, not a claim of pass.
No intentional design change or Figma mutation; final visual review
against Figma remains pending.

## Run #94 — native section hosting regressed contrast reports

- [Run #94](https://github.com/vunguyenuk/skill-rank/actions/runs/52633742005),
  pull_request exact head `1560289f015092b5337462f75ac0b0ef601b66d6`,
  named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`, checkout
  `df9f926962ac8ede0e81a63b6b2f6b515efc615f`. All gates other than
  XCTest, trace report, and required iOS QA pass: 19 preflight tests,
  42 unit tests, one live decode, simulator and release compilation,
  export, collection and both automated image validators.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52633742005/artifacts/18196266730)
  downloaded and verified SHA-256
  `e6334b16492d734d00de864971b738db04a20e4e0d3ec9f2b2535c4b6ceec724`.
  Report identity and actual 45 files (38 XCTest + seven live) verified.
  Normal prompt SHA-256
  `09320e5f5059e969bcfc5fdb56434aa80f255a8733d31dc508cd7fd5b5e702f2`
  differs from actual AX3
  `ebaeef21ad7e771687f18d3e70752154af9e14cc4cd47c9320c88f5b8f4dd104`.
- All 40 required audit groups completed (Compare clipping and Dynamic Type
  each required one bounded retry). Seven of nine XCTest methods pass,
  including AX3. Compare and Settings report ten contrast failures,
  five more than #93. The native table did not solve the reported geometry.
- Inspected all ten element crops and the actual top/lower screen images.
  Five crops contain unrelated canvas, status or tab pixels; the other
  five show the actual HEAD TO HEAD heading (twice), chart heading and
  both Keep labels. Representative foreground/background pixel pairs
  from those visible crops have ratios approximately 9.8 to 15.3:1;
  this is diagnostic pixel evidence, not acceptance of a failed audit.
  The screenshots show subtle shadow-composited surfaces despite high
  actual glyph/background contrast. No Dynamic Type or clipping finding
  was reported, and all actual interaction checks and AX3 captures
  remain intact except the strict contrast gates.

Next revision: remove the unsuccessful native UITableView hosting layer
and restore the proven bounded native SwiftUI ScrollView, stable semantic
scroll positions, actual viewport margins and history anchor from #93.
Use actual native UIKit UILabel views for the independently readable
section headings, summary and history prose in Compare and section
headings, footnotes and standalone settings labels in Settings. UIKit
owns their real accessibility elements and geometry; no frame overrides,
offscreen masks, synthetic labels, hiding, conditional test behavior or
audit exceptions. The labels use native semantic UIFont/UIFontMetrics
with genuine system content size, real text, native static-text/header
traits, and explicit existing Figma surface colors behind glyphs.
Content, actions, localization, metric scales, history, native tabs and
the original design tokens are retained. Native line measurement may
affect wrapping and must be visually checked against Figma.

Keep all forty strict audit groups and 45 required captures in all nine
XCTest methods, with unchanged acceptance and failure rules. Restore the
actual history anchor source invariant, retain the seventh invariant to
enforce real accessible native labels and Dynamic Type, and add assertions
for the top and lower real text frames and AX3 label growth. Include each
reported native element's frame in diagnostic audit logs. Local 19/19
traceability tests and the full source contract pass. No Apple SDK or
interactive Accessibility Inspector is available in this Linux workspace;
native compile, semantics and audit effectiveness require the next
exact PR CI. No Figma mutation, full visual sign-off, or merge approval.


## Run #95 — automated QA passed; visual review and missing Copied evidence

- [Run #95](https://github.com/vunguyenuk/skill-rank/actions/runs/52652836911), pull_request exact head `e6eb92920e232ad9482f1cb3a93cc4f6e3e4f7d8`, named base `97d678ce6425f1ca0098a3f9075d45f622292ad8`, checkout `52aacdcd3a1f24e1c7eb3c34047e985045731f3e`. All four jobs and all diagnostic gates passed, all nine XCTest interactions passed, and all 40 strict audit groups completed without an ISSUE or accepted finding.
- [Artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52652836911/artifacts/18204080381) downloaded; SHA-256 `d66b271c02e439746980fd2aacd6be0862f95e29c5268f1a55f381ac0b69c393` verified, report identity matches and exactly 45 required PNGs (38 XCTest + 7 live). Standard and AX3 prompt hashes differ; real scaled text visibly confirmed.
- Inspected all 45 actual images alongside current Figma exports. The selected native glyph is ember; the current Figma tab component 402:7015 itself now shows the native monochrome selected label. Medium/custom/AX3 notification time sheets, onboarding safe area, real history with both series/shared metric scales, detail pixel strip, warning/unchecked states, prompt Default Dark/Light and AX3, settings, both Keep/Undo paths and empty/multi-Undo are visible. Adaptive layouts, fixture content, native sheet controls and native text styles differ from older static frames. Some newer states have no identified exact one-to-one Figma frame, including Share and native compare picker; do not claim pixel-identical parity. Current notification preview in 197:15159 depicts the SkillRank app mark, not the sun icon shown in the run #95 screenshot. Actual clipboard copy assertions passed, but no Copied screenshots were exported, so the four Figma Prompt Block variants cannot yet be fully visually approved.
- Corrective change: use the existing ShareAppIcon asset in the onboarding notification preview, preserving its size and accessibility semantics; add supplemental review attachments immediately after copy assertions in Light/Dark Install/Remove and AX3 Install. Keep all 45 required captures and all strict audits unchanged; these attachments are additive evidence, not replacements. No new Figma mutation is needed for the existing app-icon/Copied references. Full visual acceptance and merge remain pending the next exact PR artifact.

## Run #101 — Today / welcome gain-row regression (30 December)

- [Run #101](https://github.com/vunguyenuk/skill-rank/actions/runs/52675864677),
  pull_request head `179851c56959591bedddde417d57434dd636269e`, base
  `804336aca3a541f8be6608210d6b29bcb3d6c2a8`. Seven of nine XCTest methods
  passed. The two failed methods were testOnboardingBackSkipAndNativeTimeSheet
  and testTodaySearchKeyboardAndDetailSave: each reported one contrast issue
  for the unavailable gain em dash plus two text-clipping issues. The
  screenshot and build gates completed but the strict UI and required QA
  aggregate failed. The passing run #98 no longer qualifies.
- [Run #101 artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52675864677/artifacts/18212298370)
  SHA-256 `a784ae87dc2a1e037220b26d944cf4db1ccbe49716c709b4d9abad62eb85da9f`
  verified against the downloaded ZIP. Inspected the actual failure
  attachments (welcome F0690857, Today BC2AC806; both 43×62px em-dash
  crops 9D9953B2 / DD49EE2C). Both qa-alpha and qa-beta descriptions
  visibly end in an ellipsis after two squeezed lines. Apple's complete
  issue description explicitly reports potential clipping at larger
  Dynamic Type sizes. Both dash crops contain real #F9FBFF glyph pixels
  over #1E1E1E, but the actual strict contrast finding remains a failure.
- Fresh Figma Today frame 197:14574 confirms the gain column and standard
  compact two-line design. Adaptive remediation: let descriptions use
  the existing text-area width below the two columns and grow if necessary,
  rather than forcing truncation on live text. Preserve the rank, repo
  typography, gain/caption, tooltip, embodied hot-score ranking, field/source
  metadata, and stacked Dynamic Type layouts. Use the existing genuine
  native UILabel rendering path for the unavailable gain glyph, retaining
  the Geist titleMD size, literal dash, native Dynamic Type and actual card
  foreground/background. Numeric gains continue using titleMD as before.
  No text is hidden from the auditor and no audit issue is accepted.
  The reference compact artificial sample remains unchanged; the wider
  adaptive description area and native glyph must be checked on the next
  artifact before visual approval.
- Integrate the new base `69a344a9fd50fcd5471e1762f08a547d7c8a5d32`:
  the base's only change since 804336a is iOS build timeout 60→90 minutes,
  already present in the PR; exact three-way merge resolves to the existing
  PR workflow blob, preserving all gates. Local preflight and 19/19
  traceability tests pass; 9 XCTest, 45 mandatory images and all 40
  strict audit groups remain required. Simulator compile, contrast and
  clipping remediation, Figma adaptive review and 45+supplemental
  screenshot approval remain pending. No merge or ready transition.
