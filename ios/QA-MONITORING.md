# iOS QA monitoring and merge gate

## Source of truth
PR `pull_request` checks must match the current PR head and base. For PR #8's
draft branch specifically, the redundant push trigger is excluded; other iOS
branches retain push CI. A new commit cancels older in-flight runs for the same
PR and event. Never reuse evidence from an earlier commit, a push-only check,
a cancelled run, or an unrelated PR.

## Pipeline
- **Measure (Linux):** download/HTTP and cache metrics.
- **Xcode / SDK (macOS):** runner setup.
- **Unit tests:** non-network tests; live decoding runs separately against the
  real board and history files.
- **Simulator build:** compile and verify installation.
- **Live smoke capture:** seven named screenshots from live data; collect logs.
- **XCTest:** all eight interaction scenarios listed in `scripts/qa_contract.py`.
  This must pass with no failures, skips, duplicates, or unexpected cases.
- **Export and collect:** extract xcresult attachments; collect 20 unique named
  captures, preserving partial evidence even when a test fails.
- **Image quality gates:** independently validate every required live and UI
  screenshot, fail on missing, unreadable, undersized or blank captures. Live
  smoke captures additionally use Vision OCR marker checks to catch obvious
  wrong-screen captures. OCR is a heuristic, not proof of complete UI behavior.
  False negatives must be investigated, not bypassed.
- **Diagnostics:** GitHub Actions Summary has per-stage, per-test, per-image
  outcomes and error excerpts, plus HEAD/base/checkout SHA, attempt and
  artifact link. The archive also contains `qa/report.json`, `qa/report.md`,
  original PNGs, result bundle and logs. Missing results are NOT_RUN/BLOCKED,
  not green. A successful upload does not make failed QA pass.
- **Required iOS QA:** fail if measure/build or any required step fails,
  is cancelled or is skipped as a consequence of failure. This is a CI job,
  not a repository branch-protection change.

## Failure handling
(1) Open Actions → the current PR run → Summary → failing test or screenshot.
(2) Download ios-build and inspect the raw evidence. Classify app/UI defects,
runner/network incidents, or QA tooling/capture bugs. Preserve failing evidence.
(3) Make one narrow fix on the draft branch, review the diff, and run CI at that
new SHA. Retry transient runner/network errors at most once with evidence;
do not repeatedly rerun a reproducible defect. Never skip tests, weaken
requirements or replace real screenshots with design mockups.
(4) After CI passes, inspect real screenshots against Figma sheet 292:5817 in
E66TxmX8A0Raqy0U66zZFj: tab bar, Hot Score 16pt, Saved / Compare, light/dark,
loading/error/empty, English/Vietnamese, Dynamic Type and accessibility.
Manual real-device VoiceOver remains separate.
(5) Owner approval and the visual review are separate from automated checks.
No workflow step merges, marks ready, or publishes. A required branch-protection
rule for the check **Required iOS QA** can be configured by the repository owner
after this workflow is verified; CI alone cannot enforce repository policy.

## Initial incident (HEAD 380bb81)
PR run 62: 33 unit + live decode + 8/8 UI interactions passed. Artifact has all
20 named UI captures; at least two live smoke screenshots are blank
(today-dark and compare-bottom-dark) and skill-detail-dark actually shows Today.
Push run 61: the same blank-image fail plus a test failure at
SkillRankUITests.swift:123 (two removals not coalesced; first undo likely expired
during slow UI automation). Its raw manifest lacks the two Undo screenshots.
These findings are not fixed by adding monitoring. The smoke launch/capture
readiness and Undo timing require separate fixes, followed by the full gate.

## Architecture traceability

See [Architecture & Traceability](architecture/ARCHITECTURE.md) and [machine-readable requirement map](architecture/traceability.json). Linux preflight must pass before the Mac build. The same-SHA artifact contains the requirement-level dashboard; manual Figma review remains separate.


Run #64 (52054938746) failed a semantic live screenshot gate despite 8/8 XCTest and 20/20 UI captures. Preserve its artifact: [ios-build #64](https://github.com/vunguyenuk/skill-rank/actions/runs/52054938746/artifacts/17954946847). The actual bottom screenshot had five days of live history but its 11pt title was missed by Vision; the baseline repair 75e38653639f6359e0fa98babb8f38a873f7cae9 uses 16pt and requires both the actual observed history count and Keep marker. Re-run all gates at [run #65](https://github.com/vunguyenuk/skill-rank/actions/runs/52057881733); only integrate this architecture/design-sync changeset after an exact-SHA baseline succeeds. The [full audit ledger](architecture/FIGMA-AUDIT-2026-12-27.md) tracks design and release gaps separately.

**Baseline #65 confirmed:** all required gates succeeded for pull_request HEAD `75e38653639f6359e0fa98babb8f38a873f7cae9`, base `6902b4ddc36d1af441d886c548b05c54e9d71037`. The [original artifact](https://github.com/vunguyenuk/skill-rank/actions/runs/52057881733/artifacts/17955474490) has all 27 real captures. Architecture and design-sync now proceed as a new draft-only commit and full CI; prior pass cannot approve the new SHA. Baseline image review identified Compare status-area and Saved preview text layout; both adjusted in the integration, pending actual new screenshot review.
