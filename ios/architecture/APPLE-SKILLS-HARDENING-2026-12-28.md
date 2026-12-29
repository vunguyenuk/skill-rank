# Apple Skills — quality hardening and targeted UX
Base: `ios-b1-today` at `8be72f7052db985730223c0799696897b6f12dbc`.
Draft only. No merge, signing, deployment, or App Store submission.

The installed Apple Skills (iOS development, Swift/SwiftUI best practices,
testing/TDD, HIG UI review, accessibility audit and release review) inform
these changes. The project retains its iOS 18+ SwiftUI/Observation design and
Teera tokens, instead of introducing a new app-wide framework.

| Audit item | Implementation | Evidence gate |
| --- | --- | --- |
| Saved iCloud re-save deleted by stale entry | Filter each candidate against the removal marker before selecting the merged entry. Separate operation timestamp from display order; backward-decode existing records. | Three Saved merge regressions; two Keep/Undo paths and repeated Undo XCTest. |
| Board/cache rollback | Shared BoardRevision, compare calendar day and parsed ISO timestamp before app/widget replacement. Keep local history window anchored at newest recorded date. | Version/history unit cases, live decode and screenshot smoke. |
| Daily notification same-day rerun | Revision-aware persistent Plan, observe board revision and serialize notification center requests; retry on activation. | Daily plan regression, previous notification time/message cases. |
| Lost warning on notification error | Persist pending alert outbox alongside observed statuses, acknowledge only after add succeeds, retry on activation/background; OSLog errors. | Outbox persistence/acknowledgement regression and prior separate safety-feed tests. |
| Dynamic Type clipping | Accessibility-sized vertical skill row, multiline text and badges, retain original regular-size layout. | Existing onboarding sheet and Saved checks + new large-text Today screenshot and tap assertion. |
| CI hooks in Release | One DEBUG-only launch-argument policy, Release-specific test plus unsigned device build including Widget. | Required RELEASE gate, not signing or upload. |
| History race | Cancel obsolete request and isolate cleanup/result by UUID generation. Revalidate present same-day history rank/score; missing points stay gaps. | History contract regression, existing real-data smoke and comparison chart. |

## Data and state boundaries

```mermaid
flowchart TD
  Latest["latest.json (public board)"] --> Rev["BoardRevision: valid and nondecreasing"]
  Rev --> Store["MainActor BoardStore · atomic cache"]
  Rev --> Widget["Widget cache"]
  Store --> Epoch["Generation-scoped history request"]
  Epoch --> History["Real history or local gap-preserving history"]
  Store --> Today["Today / Detail / Compare"]
  Store --> Daily["Revision-aware daily plan"]
  Store --> Watch["SavedWatch observation + persistent outbox"]
  Saved["Saved operation clock + display order"] --> Watch
  Saved --> Cloud["iCloud KVS"]
  Daily --> Queue["Serialized notification operations"]
  Watch --> Queue
```

## Targeted product polish

- Today keeps the Top 10 default and offers the remaining actual matches.
- Saved row native action menu opens a native picker to compare any two saved
  skills. Suggestions describe shared words, not proven contradictory advice.
- Detail uses the current audit for the saved/open skill and marks cached
  results as possibly outdated. Existing Warn/Fail install-prompt block remains.
- No new personalization model, collection feature or speculative content.
  New menu/picker and expand affordance still need visual/user review.

## QA contract

No prior UI test or screenshot removed: 9 XCTest interactions, 30 named
XCTest screenshots (29 existing + 1), 7 live screenshots, 42 offline unit
cases + 1 real-data case, and new unsigned Release compilation/flag isolation.
Traceability remains fail-closed, with actual SHA and explicit manual design
review required. A pass of the automated suite is not Figma approval.
 
Limitations: iCloud merge tests exercise the production merge policy, not
two-device real iCloud delivery; old app builds ignore the optional operation
timestamp. iOS background execution and notification delivery are best-effort;
history feed lacks a publication timestamp, so matched points cannot prove
all historical data came from precisely the same publication. Device
VoiceOver, real signing and TestFlight remain separate. Existing Figma file
E66TxmX8A0Raqy0U66zZFj is reference for prior UI states; new UI needs review.
Actual CI and images must be recorded against this draft HEAD before approval.
