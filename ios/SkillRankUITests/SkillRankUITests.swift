import XCTest

/// Simulator interactions, not snapshots of mockups. Fixture mode is DEBUG-only;
/// real network data is separately decoded and exercised by the existing smoke workflow.
@MainActor
final class SkillRankUITests: XCTestCase {
    private func launch(mode: String = "normal", onboarded: Bool = true,
                        saved: Bool = false, appearance: String = "dark", tips: Bool = false, expanded: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = [
            "SKILLRANK_UI_TEST": mode,
            "SKILLRANK_UI_ONBOARDED": onboarded ? "yes" : "no",
            "SKILLRANK_UI_SAVED": saved ? "yes" : "no",
            "SKILLRANK_UI_APPEARANCE": appearance,
            "SKILLRANK_UI_TIPS": tips ? "yes" : "no",
            "SKILLRANK_UI_EXPANDED": expanded ? "yes" : "no"
        ]
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
        return app
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) {
        if !element.waitForExistence(timeout: 3) || !element.isHittable {
            for _ in 0..<maxSwipes {
                if element.exists && element.isHittable { break }
                app.swipeUp()
            }
        }
        XCTAssertTrue(element.exists && element.isHittable, "Missing or not hittable: \(element)")
    }

    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        reveal(element, in: app)
        element.tap()
    }

    // Native floating tabs permit content to scroll underneath their glass surface.
    // isHittable alone can be true for a partially obscured control. Evidence of
    // the final board action must show the entire control clear of the tab.
    private func revealAboveFloatingTab(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) {
        let todayTab = tab("Today", app: app)
        XCTAssertTrue(todayTab.waitForExistence(timeout: 5), "Native Today tab must exist")
        func hasClearance() -> Bool {
            guard element.exists, element.isHittable, todayTab.exists else { return false }
            let control = element.frame
            let tabFrame = todayTab.frame
            return !control.isEmpty && !tabFrame.isEmpty
                && control.maxY <= tabFrame.minY - 12
                && app.frame.contains(control)
        }

        reveal(element, in: app, maxSwipes: maxSwipes)
        for _ in 0..<maxSwipes {
            if hasClearance() { break }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(hasClearance(),
                      "Board action must be entirely visible above native tab before screenshot; control: \(element.frame), tab: \(todayTab.frame)")
    }

    // Pushed Compare and Settings use a bounded scroll viewport. The actual
    // native scroll frame, not an overlaid mask, must stop above the glass tab.
    private func assertNativeTabScrollViewport(in app: XCUIApplication) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        let scroll = app.scrollViews.firstMatch
        let todayTab = tab("Today", app: app)
        guard scroll.waitForExistence(timeout: 5), todayTab.waitForExistence(timeout: 5) else {
            XCTFail("Missing native scroll viewport or tab")
            return
        }
        XCTAssertFalse(scroll.frame.isEmpty)
        XCTAssertFalse(todayTab.frame.isEmpty)
        XCTAssertLessThanOrEqual(scroll.frame.maxY, todayTab.frame.minY + 2,
                                 "Native scroll viewport must end above the tab: scroll=\(scroll.frame), tab=\(todayTab.frame)")
    }

    // Containment must preserve real child text, not replace it with an
    // accessibility-only surrogate or hide it when the section is scrolled.
    private func assertReadableWithinNativeScroll(_ element: XCUIElement, in app: XCUIApplication) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        let scroll = app.scrollViews.firstMatch
        guard element.waitForExistence(timeout: 5), scroll.exists else {
            XCTFail("Missing real text or native scroll container")
            return
        }
        let frame = element.frame
        XCTAssertFalse(frame.isEmpty)
        XCTAssertTrue(scroll.frame.insetBy(dx: -2, dy: -2).contains(frame),
                      "Accessible text must have a visible frame in the real viewport: \(element.label), \(frame)")
        // The design's 20-point horizontal screen margin must also survive
        // scrolling and font-size reflow; allow 2pt for screenshot rounding.
        XCTAssertGreaterThanOrEqual(frame.minX, app.frame.minX + 18)
        XCTAssertLessThanOrEqual(frame.maxX, app.frame.maxX - 18)
    }

    private func capture(_ name: String, app: XCUIApplication) {
        XCTAssertEqual(app.state, .runningForeground)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Extra review image for a human (not part of the required screenshot contract).
    private func attachReview(_ name: String, app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "extra-" + name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Apple's automated accessibility audit (WWDC23 "Perform accessibility audits") for the screen on display.
    /// Every issue is printed with its screen, then fails the test unless it is listed in `acceptedAuditIssue`.
    private func audit(_ screen: String, app: XCUIApplication) {
        let previous = continueAfterFailure
        continueAfterFailure = true
        defer { continueAfterFailure = previous }
        // One .all request times out on complex screens (#86). Run the exact
        // same set of audit types in bounded batches, never treating a timeout
        // or a reported issue as a pass.
        let isolated: XCUIAccessibilityAuditType = [.contrast, .textClipped, .dynamicType]
        let groups: [(name: String, types: XCUIAccessibilityAuditType)] = [
            ("contrast", .contrast),
            ("textClipped", .textClipped),
            ("dynamicType", .dynamicType),
            ("remaining", XCUIAccessibilityAuditType.all.subtracting(isolated))
        ]
        XCTAssertEqual(groups.reduce(into: XCUIAccessibilityAuditType(rawValue: 0)) {
            $0.formUnion($1.types)
        }, .all, "Every accessibility audit type remains mandatory")
        for group in groups {
            for attempt in 1...3 {
                do {
                    try app.performAccessibilityAudit(for: group.types) { issue in
                        let element = issue.element.map { "\($0.elementType.rawValue) id=\($0.identifier) label=\($0.label) frame=\($0.frame)" } ?? "none"
                        let accepted = Self.acceptedAuditIssue(screen: screen, issue: issue)
                        print("A11Y-AUDIT \(accepted ? "accepted" : "ISSUE") screen=\(screen) type=\(issue.auditType.rawValue) \(issue.compactDescription) | \(element)")
                        return accepted
                    }
                    print("A11Y-AUDIT complete screen=\(screen) group=\(group.name)")
                    break
                } catch {
                    let failure = error as NSError
                    if failure.domain == "com.apple.xcode.xctest.accessibilityAudit", failure.code == -56, attempt < 3 {
                        print("A11Y-AUDIT retry screen=\(screen) group=\(group.name) attempt=\(attempt) error=\(error)")
                        Thread.sleep(forTimeInterval: 1)
                        continue
                    }
                    XCTFail("Accessibility audit could not run on \(screen) group=\(group.name): \(error)")
                    break
                }
            }
        }
    }

    /// Issues reviewed and accepted, each with its reason. Empty until a real run shows otherwise.
    private static func acceptedAuditIssue(screen: String, issue: XCUIAccessibilityAuditIssue) -> Bool {
        false
    }

    private func tab(_ name: String, app: XCUIApplication) -> XCUIElement {
        app.tabBars.buttons[name].firstMatch
    }

    func testOnboardingBackSkipAndNativeTimeSheet() {
        let app = launch(onboarded: false)
        XCTAssertTrue(app.buttons["Get Started"].waitForExistence(timeout: 5))
        audit("onboarding-welcome-dark", app: app)
        tap(app.buttons["Get Started"], in: app)
        capture("onboarding-fields-dark", app: app)
        audit("onboarding-fields-dark", app: app)
        tap(app.buttons["Back to Welcome"], in: app)
        tap(app.buttons["Get Started"], in: app)
        tap(app.buttons["Skip"], in: app)
        XCTAssertTrue(app.staticTexts["Choose a notification time"].waitForExistence(timeout: 5))
        capture("onboarding-notifications-dark", app: app)
        let time = app.buttons["notify-time-row"]
        tap(time, in: app)
        capture("notification-sheet-medium-dark", app: app)
        let noon = app.buttons["notify-preset-720"]
        tap(noon, in: app)
        tap(app.buttons["Cancel"], in: app)
        XCTAssertEqual(time.value as? String, "8:00")
        tap(time, in: app)
        tap(noon, in: app)
        tap(app.buttons["Done"], in: app)
        XCTAssertEqual(time.value as? String, "12:00")
        tap(time, in: app)
        tap(app.buttons["notify-custom"], in: app)
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 5) || app.pickerWheels.firstMatch.exists)
        capture("notification-sheet-custom-expanded", app: app)
        tap(app.buttons["Cancel"], in: app)
        tap(app.buttons["Not Now"], in: app)
        XCTAssertTrue(tab("Today", app: app).waitForExistence(timeout: 5))
    }

    func testSavedEmptyLightAndSettingsAppearance() {
        let app = launch(appearance: "light")
        tap(tab("Saved", app: app), in: app)
        XCTAssertTrue(app.staticTexts["Save skills to compare them later"].waitForExistence(timeout: 5))
        capture("saved-empty-light", app: app)
        audit("saved-empty-light", app: app)
        tap(tab("Today", app: app), in: app)
        XCTAssertTrue(app.buttons["today-skill-qa/demo/alpha"].waitForExistence(timeout: 5))
        capture("today-light-matched", app: app)
        tap(app.buttons["today-skill-qa/demo/alpha"], in: app)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        capture("skill-detail-light", app: app)
        reveal(app.buttons["prompt-copy-remove"], in: app)
        app.scrollViews.firstMatch.swipeUp(velocity: .slow)
        XCTAssertTrue(app.buttons["prompt-copy-install"].isHittable)
        XCTAssertTrue(app.buttons["prompt-copy-remove"].isHittable)
        capture("skill-detail-prompts-light", app: app)
        let lightInstall = app.buttons["prompt-copy-install"]
        let lightRemove = app.buttons["prompt-copy-remove"]
        tap(lightInstall, in: app)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Copied"), object: lightInstall)], timeout: 4), .completed)
        attachReview("prompt-install-copied-light", app: app)
        tap(lightRemove, in: app)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Copied"), object: lightRemove)], timeout: 4), .completed)
        attachReview("prompt-remove-copied-light", app: app)
        tap(app.buttons["Done"], in: app)
        tap(app.buttons["Settings"], in: app)
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
        assertNativeTabScrollViewport(in: app)
        assertReadableWithinNativeScroll(app.staticTexts["YOUR FIELDS"].firstMatch, in: app)
        assertReadableWithinNativeScroll(app.staticTexts["NOTIFICATIONS"].firstMatch, in: app)
        capture("settings-light", app: app)
        audit("settings-light", app: app)
        let picker = app.buttons["appearance-picker"]
        revealAboveFloatingTab(picker, in: app)
        assertReadableWithinNativeScroll(app.staticTexts["APPEARANCE"].firstMatch, in: app)
        assertReadableWithinNativeScroll(app.staticTexts["Appearance"].firstMatch, in: app)
        attachReview("settings-appearance-light", app: app)
        audit("settings-light-appearance", app: app)
        tap(picker, in: app)
        tap(app.buttons["Dark"], in: app)
        // The native liquid-glass transition must settle before evidence is captured.
        // The screenshot validator independently rejects the bright tab on a dark screen.
        let settled = NSPredicate(format: "exists == true AND hittable == true")
        expectation(for: settled, evaluatedWith: picker)
        waitForExpectations(timeout: 5)
        Thread.sleep(forTimeInterval: 2)
        capture("settings-dark", app: app)
        let back = app.buttons["Back to Today"]
        XCTAssertTrue(back.waitForExistence(timeout: 5) && back.isHittable, "Back must remain reachable when Settings is scrolled")
        back.tap()
        XCTAssertTrue(app.textFields["Search skills"].waitForExistence(timeout: 5))
        capture("today-dark-after-appearance", app: app)
    }

    func testTodaySearchKeyboardAndDetailSave() {
        let app = launch()
        let field = app.textFields["Search skills"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        audit("today-dark", app: app)
        tap(field, in: app)
        field.typeText("qa-alpha")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        capture("today-search-keyboard", app: app)
        let row = app.buttons["today-skill-qa/demo/alpha"]
        tap(row, in: app)
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 5))
        capture("skill-detail-dark", app: app)
        audit("skill-detail-dark", app: app)
        let detailScroll = app.scrollViews.firstMatch
        XCTAssertTrue(detailScroll.waitForExistence(timeout: 5))
        detailScroll.swipeUp(velocity: .slow)
        let installCopy = app.buttons["prompt-copy-install"]
        let removeCopy = app.buttons["prompt-copy-remove"]
        reveal(removeCopy, in: app)
        detailScroll.swipeUp(velocity: .slow)
        XCTAssertTrue(installCopy.exists && installCopy.isHittable)
        XCTAssertTrue(removeCopy.isHittable)
        XCTAssertGreaterThanOrEqual(installCopy.frame.height, 44)
        XCTAssertGreaterThanOrEqual(removeCopy.frame.height, 44)
        capture("skill-detail-scrolled-dark", app: app)
        installCopy.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Copied"), object: installCopy)], timeout: 4), .completed)
        attachReview("prompt-install-copied-dark", app: app)
        tap(removeCopy, in: app)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Copied"), object: removeCopy)], timeout: 4), .completed)
        attachReview("prompt-remove-copied-dark", app: app)
        tap(app.buttons["Save"], in: app)
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 5))
        tap(app.buttons["Done"], in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 8), "Search keyboard must stay dismissed after closing detail")
        let savedTab = tab("Saved", app: app)
        XCTAssertTrue(savedTab.waitForExistence(timeout: 5) && savedTab.isHittable)
        savedTab.tap()
        XCTAssertTrue(app.buttons["saved-row-qa/demo/alpha"].waitForExistence(timeout: 5))
        app.terminate()
        let fullBoard = launch(expanded: true)
        let overflow = fullBoard.buttons["today-skill-qa/demo/extra-12"]
        let more = fullBoard.buttons["today-show-more"]
        XCTAssertTrue(fullBoard.buttons["today-skill-qa/demo/alpha"].waitForExistence(timeout: 8))
        attachReview("today-expanded-dark", app: fullBoard)
        XCTAssertFalse(overflow.exists)
        revealAboveFloatingTab(more, in: fullBoard)
        XCTAssertEqual(more.label, "Show all 12 skills")
        capture("today-show-more-dark", app: fullBoard)
        more.tap()
        XCTAssertTrue(overflow.waitForExistence(timeout: 5), "Expanded view must contain remaining real matching rows")
        revealAboveFloatingTab(more, in: fullBoard)
        XCTAssertEqual(more.label, "Show Top 10")
        capture("today-show-all-dark", app: fullBoard)
        tap(overflow, in: fullBoard)
        XCTAssertTrue(fullBoard.buttons["Done"].waitForExistence(timeout: 5))
    }

    func testRepeatedUndoRestoresBothSavedItems() {
        let app = launch(saved: true)
        tap(tab("Saved", app: app), in: app)
        for key in ["alpha", "beta"] {
            tap(app.buttons["saved-actions-qa/demo/\(key)"], in: app)
            tap(app.buttons["Remove from Saved"], in: app)
        }
        XCTAssertTrue(app.staticTexts["2 skills removed"].waitForExistence(timeout: 5), "Two consecutive removes must remain available for LIFO Undo")
        capture("saved-multi-undo-dark", app: app)
        tap(app.buttons["Undo"], in: app)
        tap(app.buttons["Undo"], in: app)
        XCTAssertTrue(app.buttons["saved-row-qa/demo/alpha"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["saved-row-qa/demo/beta"].exists)
        capture("saved-restored-dark", app: app)
    }

    func testCompareKeepAndUndo() {
        let app = launch(saved: true)
        tap(tab("Saved", app: app), in: app)
        tap(app.buttons["Compare the Two"], in: app)
        XCTAssertTrue(app.staticTexts["Compare"].waitForExistence(timeout: 5))
        assertNativeTabScrollViewport(in: app)
        assertReadableWithinNativeScroll(app.staticTexts["compare-summary"].firstMatch, in: app)
        assertReadableWithinNativeScroll(app.staticTexts["compare-metrics-title"].firstMatch, in: app)
        capture("compare-dark", app: app)
        audit("compare-dark", app: app)
        // Also audit the real lower chart/Keep viewport, without the floating tab
        // covering the chart's labels. This is additional required coverage.
        revealAboveFloatingTab(app.buttons["Keep qa-alpha"], in: app)
        assertReadableWithinNativeScroll(app.staticTexts["compare-history-card"].firstMatch, in: app)
        assertReadableWithinNativeScroll(app.staticTexts["No comparable history available yet."].firstMatch, in: app)
        attachReview("compare-bottom-fixture-dark", app: app)
        audit("compare-dark-bottom", app: app)
        for (kept, removed) in [("alpha", "beta"), ("beta", "alpha")] {
            if kept == "beta" {
                tap(app.buttons["saved-actions-qa/demo/beta"], in: app)
                let compareAction = app.buttons["Compare with…"]
                XCTAssertTrue(compareAction.waitForExistence(timeout: 5))
                capture("saved-compare-menu-dark", app: app)
                tap(compareAction, in: app)
                let candidate = app.buttons["compare-with-qa/demo/alpha"]
                XCTAssertTrue(candidate.waitForExistence(timeout: 5))
                XCTAssertFalse(app.buttons["compare-with-qa/demo/beta"].exists, "Do not offer the source skill as its own pair")
                capture("saved-compare-picker-dark", app: app)
                tap(candidate, in: app)
                XCTAssertTrue(app.staticTexts["Compare"].waitForExistence(timeout: 5))
            }
            tap(app.buttons["Keep qa-\(kept)"], in: app)
            XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["saved-row-qa/demo/\(kept)"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["saved-row-qa/demo/\(removed)"].waitForNonExistence(timeout: 5))
            if kept == "alpha" { capture("compare-keep-alpha", app: app) }
            else { capture("compare-keep-beta", app: app) }
            tap(app.buttons["Undo"], in: app)
            XCTAssertTrue(app.buttons["saved-row-qa/demo/alpha"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["saved-row-qa/demo/beta"].waitForExistence(timeout: 5))
            if kept == "alpha" { capture("compare-undo-alpha", app: app) }
            else { capture("compare-undo-beta", app: app) }
        }
    }

    func testColdOfflineRetryAndCachedBoard() {
        // The standard-size loading capture belongs to the normal-size batch.
        var app = launch(mode: "loading")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Loading today’s board")).firstMatch.waitForExistence(timeout: 5))
        capture("today-loading-dark", app: app)
        app.terminate()
        app = launch(mode: "offline")
        XCTAssertTrue(app.staticTexts["Can’t load today’s board"].waitForExistence(timeout: 5))
        capture("today-offline-dark", app: app)
        tap(app.buttons["Try Again"], in: app)
        XCTAssertTrue(app.textFields["Search skills"].waitForExistence(timeout: 5))
        app.terminate()
        app = launch(mode: "cached", appearance: "light")
        XCTAssertTrue(app.buttons["Try Again"].waitForExistence(timeout: 5))
        capture("today-cached-light", app: app)
        tap(app.buttons["Try Again"], in: app)
        XCTAssertTrue(app.textFields["Search skills"].waitForExistence(timeout: 5))
    }

    func testVietnameseLanguageAndLegalSettings() {
        let app = launch()
        tap(app.buttons["Settings"], in: app)
        tap(app.buttons["language-picker"], in: app)
        tap(app.buttons["Tiếng Việt"], in: app)
        XCTAssertTrue(tab("Hôm nay", app: app).waitForExistence(timeout: 8))
        capture("today-vietnamese-dark", app: app)
        tap(app.buttons["Cài đặt"], in: app)
        let privacy = app.buttons["legal-privacy"]
        for _ in 0..<6 {
            if privacy.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(privacy.exists && privacy.isHittable)
        XCTAssertTrue(app.buttons["legal-eula"].exists)
        XCTAssertTrue(app.buttons["legal-support"].exists)
        capture("settings-legal-vietnamese-dark", app: app)
        let picker = app.buttons["language-picker"]
        for _ in 0..<4 {
            if picker.isHittable { break }
            app.swipeDown()
        }
        tap(picker, in: app)
        tap(app.buttons["English"], in: app)
        XCTAssertTrue(tab("Today", app: app).waitForExistence(timeout: 8))
    }

    func testSafetyTipAndUncheckedDetail() {
        let app = launch(tips: true)
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 8))
        tap(next, in: app)
        let gotIt = app.buttons["Got it"]
        XCTAssertTrue(gotIt.waitForExistence(timeout: 8))
        capture("today-safety-tip-dark", app: app)
        tap(gotIt, in: app)
        tap(app.buttons["today-skill-qa/demo/gamma"], in: app)
        XCTAssertTrue(app.staticTexts["Not fully safety-checked. SkillRank has no current result showing all three required checks passed."].waitForExistence(timeout: 5))
        capture("skill-detail-unchecked-dark", app: app)
        tap(app.buttons["Done"], in: app)
        let field = app.textFields["Search skills"].firstMatch
        tap(field, in: app)
        field.typeText("no-matching-fixture")
        XCTAssertTrue(app.staticTexts["No skills on today’s board match."].waitForExistence(timeout: 5))
        capture("today-search-empty-dark", app: app)
    }

    func testLoadingAndAccessibilityTextSize() {
        var app = launch(mode: "loading")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Loading today’s board")).firstMatch.waitForExistence(timeout: 5))
        // The runner sets the actual simulator to AX3 for this entire method.
        app.terminate()
        app = launch(onboarded: false, appearance: "light")
        tap(app.buttons["Get Started"], in: app)
        tap(app.buttons["Skip"], in: app)
        XCTAssertTrue(app.buttons["Not Now"].waitForExistence(timeout: 5))
        capture("onboarding-notifications-accessibility-large-light", app: app)
        tap(app.buttons["notify-time-row"], in: app)
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 5))
        let accessiblePreset = app.buttons["notify-preset-480"]
        XCTAssertTrue(accessiblePreset.waitForExistence(timeout: 5))
        XCTAssertLessThan(accessiblePreset.frame.minY, app.frame.height * 0.45,
                          "Large text must start in the full-height time sheet, not the medium detent")
        capture("notification-sheet-accessibility-large-light", app: app)
        tap(app.buttons["Cancel"], in: app)
        tap(app.buttons["Not Now"], in: app)
        tap(tab("Saved", app: app), in: app)
        capture("saved-empty-accessibility-large-light", app: app)
        XCTAssertTrue(tab("Today", app: app).exists)
        tap(tab("Today", app: app), in: app)
        let row = app.buttons["today-skill-qa/demo/alpha"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(row.frame.height, 100, "Accessibility rows must expand instead of clipping text into fixed heights")
        capture("today-accessibility-large-light", app: app)
        tap(row, in: app)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        // Detail sheet at the largest tested text size: the top bar must grow, not clip Share and Done.
        XCTAssertTrue(app.buttons["Done"].isHittable)
        XCTAssertGreaterThanOrEqual(app.buttons["Done"].frame.width, 44)
        XCTAssertGreaterThanOrEqual(app.buttons["Done"].frame.height, 44)
        // A separately hosted sheet must inherit Dynamic Type. The standard
        // size #79 Detail screenshot had a short title despite the large-text Today.
        let detailTitle = app.staticTexts["qa-alpha"].firstMatch
        XCTAssertTrue(detailTitle.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(detailTitle.frame.height, 35)
        attachReview("skill-detail-accessibility-large-light", app: app)
        audit("skill-detail-accessibility-large-light", app: app)
        let accessibleCopy = app.buttons["prompt-copy-install"]
        reveal(accessibleCopy, in: app, maxSwipes: 16)
        XCTAssertGreaterThanOrEqual(accessibleCopy.frame.height, 44)
        XCTAssertGreaterThanOrEqual(accessibleCopy.frame.width, 44)
        let promptText = app.descendants(matching: .any)["prompt-copy-install-text"].firstMatch
        XCTAssertTrue(promptText.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(promptText.frame.height, 58, "Large-text prompt must not silently fall back to standard text")
        capture("skill-detail-prompts-accessibility-large-light", app: app)
        tap(accessibleCopy, in: app)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Copied"), object: accessibleCopy)], timeout: 4), .completed)
        attachReview("prompt-install-copied-accessibility-large-light", app: app)

        // In addition to the unchanged ten-screen, forty-group strict audit,
        // exercise the two formerly problematic scroll surfaces at real AX3.
        // Extra captures do not replace any of the 38 required XCTest images.
        app.terminate()
        app = launch(saved: true, appearance: "light")
        tap(app.buttons["Settings"], in: app)
        assertNativeTabScrollViewport(in: app)
        let fieldsHeading = app.staticTexts["YOUR FIELDS"].firstMatch
        revealAboveFloatingTab(fieldsHeading, in: app, maxSwipes: 16)
        XCTAssertGreaterThan(fieldsHeading.frame.height, 25, "Settings section heading must scale at AX3")
        attachReview("settings-accessibility-large-light", app: app)
        let axAppearanceTitle = app.staticTexts["APPEARANCE"].firstMatch
        revealAboveFloatingTab(axAppearanceTitle, in: app, maxSwipes: 16)
        XCTAssertGreaterThan(axAppearanceTitle.frame.height, 25, "Appearance label must grow at AX3")
        let axAppearance = app.buttons["appearance-picker"]
        revealAboveFloatingTab(axAppearance, in: app, maxSwipes: 16)
        XCTAssertGreaterThanOrEqual(axAppearance.frame.height, 44)
        attachReview("settings-appearance-accessibility-large-light", app: app)
        tap(app.buttons["Back to Today"], in: app)
        tap(tab("Saved", app: app), in: app)
        let compare = app.buttons["Compare the Two"]
        revealAboveFloatingTab(compare, in: app, maxSwipes: 16)
        compare.tap()
        assertNativeTabScrollViewport(in: app)
        let metricsTitle = app.staticTexts["compare-metrics-title"].firstMatch
        revealAboveFloatingTab(metricsTitle, in: app, maxSwipes: 16)
        XCTAssertGreaterThan(metricsTitle.frame.height, 25, "Compare section heading must scale at AX3")
        attachReview("compare-accessibility-large-light", app: app)
        let axHistoryTitle = app.staticTexts["compare-history-card"].firstMatch
        revealAboveFloatingTab(axHistoryTitle, in: app, maxSwipes: 16)
        XCTAssertGreaterThan(axHistoryTitle.frame.height, 25, "History label must grow at AX3")
        let axKeep = app.buttons["Keep qa-alpha"]
        revealAboveFloatingTab(axKeep, in: app, maxSwipes: 16)
        XCTAssertGreaterThanOrEqual(axKeep.frame.height, 44)
        XCTAssertGreaterThanOrEqual(axKeep.frame.width, 44)
        attachReview("compare-keep-accessibility-large-light", app: app)
    }
}
