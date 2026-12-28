# SkillRank iOS · Architecture & Traceability

Scope: the current iOS draft and its QA contract. This is the **engineering map** for the existing [Figma Flow & Architecture page](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=104-251), not a replacement for the UI design.

## Runtime architecture

```mermaid
flowchart TB
  Store["BoardStore · refresh, cache, history"] 
  Blob["Live data · latest.json / history.json"]
  Cache["Local cache · latest-board, history, ETag"]
  Model["Board / BoardHistory · decode"]
  App["SkillRankApp · preferences and environment"]
  Root["RootView · onboarded state / tab selection"]
  Onboard["OnboardingView / NotifyTimeSheet"]
  Today["TodayView · loading, board, error and retry"]
  Saved["SavedView · list, empty, search and Undo"]
  Detail["SkillDetailView · scores, history, save / share"]
  Compare["CompareView · overlap, history and Keep"]
  Settings["SettingsView · appearance, language, legal"]
  Row["SkillRow + Typography + Colors"]
  Local["SavedSkills / ScoreHistory · LocalHistory.swift"]
  L10n["L10n · Board.swift"]
  Notify["DailyNotification / SavedWatch"]
  Blob --> Store
  Store <--> Cache
  Store --> Model
  App --> Store
  App --> Local
  App --> Root
  Root --> Onboard
  Root --> Today
  Root --> Saved
  Today --> Detail
  Today --> Settings
  Saved --> Detail
  Saved --> Compare
  Today --> Row
  Store --> Today
  Store --> Detail
  Store --> Compare
  Local <--> Saved
  Local <--> Detail
  L10n --> Root
  L10n --> Settings
  Store --> Notify
  Local --> Notify
  Onboard --> Notify
```

**Source map:** [App](../SkillRank/App/SkillRankApp.swift) · [BoardStore](../SkillRank/Data/BoardStore.swift) · [Board & L10n](../SkillRank/Data/Board.swift) · [LocalHistory](../SkillRank/Data/LocalHistory.swift) · [Today](../SkillRank/Screens/TodayView.swift) · [Saved](../SkillRank/Screens/SavedView.swift) · [Compare](../SkillRank/Screens/CompareView.swift) · [Settings](../SkillRank/Screens/SettingsView.swift) · [Onboarding](../SkillRank/Screens/OnboardingView.swift) · [Detail](../SkillRank/Screens/SkillDetailView.swift).

## Quality architecture · prevent avoidable CI failures

```mermaid
flowchart TD
  R["Figma requirement · stable SR ID"] --> C["Implementation path + symbol"]
  C --> T["Unit / XCTest declarations"]
  T --> M["Traceability manifest · exact test-to-capture mapping"]
  M --> P{"Linux preflight · source, coverage, SHA"}
  P -- Fail --> Fix["Stop macOS run · fix exact contract"]
  P -- Pass --> B["Mac: boot early / build-for-testing once"]
  B --> U["33 unit + 1 live decode / 9 XCTest"]
  B --> S["7 live screenshots / 29 UI attachments"]
  U --> E["Exact-SHA evidence: log + xcresult + PNG"]
  S --> E
  E --> G{"Automated QA gate"}
  G -- Fail --> Fix
  G -- Pass --> V{"Manual design and accessibility review"}
  V -- Pending or blocked --> Fix
  V -- Approved --> A["Owner may review merge eligibility"]
  Fix --> C
```

The independent measure job remains required. Preflight runs on Linux before the expensive macOS job. It rejects missing source symbols, orphan requirements, mismatched UI test-to-capture ownership, missing/duplicate expected tests and screenshots, unknown design references and the wrong PR checkout. Preflight also checks source invariants for the Geist Medium 16pt Hot Score token, native TabView and Compare history anchor, and runs its own negative-case regression tests. It verifies the merge checkout's ordered base/head parents, not merely the head branch name.

The Mac still runs every required check; no skip, fake image, or reuse of an earlier successful commit. The runtime report checks each test and screenshot against the same run, exact unit/live case inventory and exact SHA; then generates a standalone interactive dashboard with original screenshot links.

`ios-build` artifact:
- `qa/report.json` and `qa/report.md`: job/step diagnosis.
- `qa/traceability-report.json`: requirement-level evidence.
- `qa/traceability.md`: requirement-level summary.
- `qa/traceability.html`: **interactive dashboard** (extract ZIP, open locally; filter PASS / FAIL / BLOCKED and expand source/test/image links).
- `shots/`, logs, `ui-tests.xcresult`, failed real screenshot attempts.

## Requirement matrix (machine-readable source: traceability.json)

| ID | Requirement | Figma source | Automated evidence |
|---|---|---|---|
| SR-01 | Onboarding & native sheet | [292:5817](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=292-5817) | Notification unit tests; onboarding XCTest; 4 UI captures and Welcome smoke |
| SR-02 | Today, Hot Score 16pt, detail | [197:14574](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14574) | Search/detail save XCTest, score window tests; live Today/detail/share |
| SR-03 | Saved empty, Settings, light/dark | [197:15089](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15089) | Appearance and navigation XCTest; five UI captures |
| SR-04 | Multiple Undo | [197:15209](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15209) | LIFO Undo XCTest; saved merge tests; six Undo/Keep captures |
| SR-05 | Compare & real history | [347:8992](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=347-8992) | Compare/Keep/Undo XCTest; overlap tests; three live captures |
| SR-06 | Loading/error/cached/retry | [197:14789](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-14789) | Two UI scenarios; fetch decisions; three state captures |
| SR-07 | English/Vietnamese & legal | [391:6892](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=391-6892) | Language test and XCTest; two UI captures |
| SR-08 | Accessibility & Dynamic Type | [197:15159](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15159) | Accessibility and keyboard scenarios; large-text captures |
| SR-09 | Tab bar alignment | [395:12](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=395-12) | Four interaction tests + actual tab screenshots; manual alignment blocker |
| SR-10 | Live board/history contract | [104:257](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=104-257) | Decode tests including required live test |
| SR-11 | Safety notices and Saved watch | [197:15287](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=197-15287) | Safety/watch unit tests; dedicated fixture tip/detail screenshots; real-device gap |

Traceability is **not** proof of design fidelity. Fourteen-point tab alignment drift was observed in multiple design frames by metadata, not a new visual audit. See FIG-01 in the manifest. A dedicated Vietnamese-layout frame, multi-remove design, some error/safety variants and real-device VoiceOver remain review gaps. Backend deployment, release signing, widget release and actual network reliability are outside this iOS gate.

## Keep the contract current

1. New behavior: add/update a stable SR ID, verified Figma node (or document a gap), source symbols, explicit acceptance criteria and linked test/real capture.
2. Update the manifest and qa_contract together when changing coverage. The current baseline is locked to 33 unit + 1 live, 9 UI cases and 36 images; changes require explicit review.
3. Run locally from repo root:
   ```sh
   python3 ios/scripts/traceability.py validate
   python3 -m unittest discover -s ios/scripts -p 'test_traceability.py' -v
   ```
4. Review GitHub diff. On a new PR SHA, CI preflight + full Mac QA run again.
5. Inspect actual screenshots versus Figma (including open findings and review gaps); record owner approval against the exact tested head/base. Do not equate a green automated job with approval to merge.

No pipeline can guarantee zero defects. This one fails early on known contract mistakes and fails closed on missing evidence. Branch protection is not changed by this commit; the owner can require the existing **Required iOS QA** check and review before merge. No workflow publishes or merges.


## Design audit and repair ledger

See [Figma audit, 27 Dec 2026](FIGMA-AUDIT-2026-12-27.md). The original inspection remains immutable in the report, followed by a remediation ledger with the actual run #64 artifact. Active navigation frames now use the [canonical floating tab component](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=402-7015); the [scrolled Compare reference](https://www.figma.com/design/E66TxmX8A0Raqy0U66zZFj?node-id=404-7118) records the reachable chart and Keep controls. The dashboard keeps all unresolved findings OPEN until a new exact-SHA runtime and manual inspection verifies them.
