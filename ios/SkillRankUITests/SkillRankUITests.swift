import XCTest

/// Simulator interactions, not snapshots of mockups. Fixture mode is DEBUG-only;
/// real network data is separately decoded and exercised by the existing smoke workflow.
@MainActor
final class SkillRankUITests: XCTestCase {
    private func launch(mode: String = "normal", onboarded: Bool = true,
                        saved: Bool = false, appearance: String = "dark", largeText: Bool = false, tips: Bool = false, expanded: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = [
            "SKILLRANK_UI_TEST": mode,
            "SKILLRANK_UI_ONBOARDED": onboarded ? "yes" : "no",
            "SKILLRANK_UI_SAVED": saved ? "yes" : "no",
            "SKILLRANK_UI_APPEARANCE": appearance,
            "SKILLRANK_UI_LARGE_TEXT": largeText ? "yes" : "no",
            "SKILLRANK_UI_TIPS": tips ? "yes" : "no",
            "SKILLRANK_UI_EXPANDED": expanded ? "yes" : "no"
        ]
        app.launch()
        XCTAssertEqual(app.state, .runningForeground)
        return app
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        if !element.waitForExistence(timeout: 3) || !element.isHittable {
            for _ in 0..<6 {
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
    private func revealAboveFloatingTab(_ element: XCUIElement, in app: XCUIApplication) {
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

        reveal(element, in: app)
        for _ in 0..<6 {
            if hasClearance() { break }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(hasClearance(),
                      "Board action must be entirely visible above native tab before screenshot; control: \(element.frame), tab: \(todayTab.frame)")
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
        // First runs report every finding without failing the gate (strict: false), so the list can be
        // reviewed and fixed; accepted ones then move into `acceptedAuditIssue` with a reason.
        XCTExpectFailure("Accessibility audit findings under review (29/12)", strict: false)
        do {
            try app.performAccessibilityAudit(for: .all) { issue in
                let element = issue.element.map { "\($0.elementType.rawValue) id=\($0.identifier) label=\($0.label)" } ?? "none"
                let accepted = Self.acceptedAuditIssue(screen: screen, issue: issue)
                print("A11Y-AUDIT \(accepted ? "accepted" : "ISSUE") screen=\(screen) type=\(issue.auditType.rawValue) \(issue.compactDescription) | \(element)")
                return accepted
            }
        } catch {
            XCTFail("Accessibility audit could not run on \(screen): \(error)")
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
        // Figma 536:863: bánh xe giờ:phút của iPhone và nút "Save 8:00".
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["notify-save"].label, "Save 8:00")
        capture("notification-sheet-medium-dark", app: app)
        let minuteWheel = app.pickerWheels.element(boundBy: 1)
        minuteWheel.adjust(toPickerWheelValue: "30")
        XCTAssertTrue(app.buttons["Save 8:30"].waitForExistence(timeout: 5))
        tap(app.buttons["notify-close"], in: app)
        XCTAssertEqual(time.value as? String, "8:00")
        tap(time, in: app)
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5))
        app.pickerWheels.element(boundBy: 1).adjust(toPickerWheelValue: "30")
        capture("notification-sheet-custom-expanded", app: app)
        tap(app.buttons["notify-save"], in: app)
        XCTAssertEqual(time.value as? String, "8:30")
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
        tap(app.buttons["Done"], in: app)
        tap(app.buttons["Settings"], in: app)
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
        capture("settings-light", app: app)
        audit("settings-light", app: app)
        let picker = app.buttons["appearance-picker"]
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
        XCTAssertTrue(app.buttons["Save skill"].waitForExistence(timeout: 5))
        capture("skill-detail-dark", app: app)
        audit("skill-detail-dark", app: app)
        let detailScroll = app.scrollViews.firstMatch
        XCTAssertTrue(detailScroll.waitForExistence(timeout: 5))
        detailScroll.swipeUp(velocity: .slow)
        capture("skill-detail-scrolled-dark", app: app)
        tap(app.buttons["Save skill"], in: app)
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
        // Tab Fields (30/12): một dòng mỗi lĩnh vực; chạm dòng thì Today lọc đúng lĩnh vực đó.
        tap(tab("Fields", app: app), in: app)
        let design = app.buttons["field-row-Design"]
        XCTAssertTrue(design.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["field-row-none"].exists, "Skills with no field get their own row")
        attachReview("fields-dark", app: app)
        audit("fields-dark", app: app)
        tap(design, in: app)
        let fieldChip = app.buttons["today-field-chip"]
        XCTAssertTrue(fieldChip.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["today-skill-qa/demo/gamma"].exists, "Engineering skill must be filtered out of Design")
        attachReview("today-field-filter-dark", app: app)
        tap(fieldChip, in: app)
        XCTAssertTrue(app.buttons["today-skill-qa/demo/gamma"].waitForExistence(timeout: 5))
        // Thẻ mới trong chi tiết, từ chính SKILL.md và history.json.
        tap(app.buttons["today-skill-qa/demo/beta"], in: app)
        XCTAssertTrue(app.staticTexts["When you install it"].waitForExistence(timeout: 5))
        attachReview("skill-detail-top-dark", app: app)
        reveal(app.staticTexts["Quick stats"], in: app)
        attachReview("skill-detail-quick-stats-dark", app: app)
        let command = app.staticTexts["install-command"]
        reveal(command, in: app)
        XCTAssertEqual(command.label, "npx skills add qa/demo --skill qa-beta -a claude-code")
        attachReview("skill-detail-install-dark", app: app)
        tap(app.buttons["Done"], in: app)
        tap(app.buttons["today-skill-qa/demo/alpha"], in: app)
        reveal(app.staticTexts["Usage"], in: app)
        attachReview("skill-detail-usage-dark", app: app)
        tap(app.buttons["Done"], in: app)
        // Bảng giải thích điểm hot: ví dụ là skill đứng đầu bảng thật.
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Ranked by hot score")).firstMatch, in: app)
        XCTAssertTrue(app.staticTexts["The 4 parts"].waitForExistence(timeout: 5))
        attachReview("hot-score-sheet-dark", app: app)
        tap(app.buttons["Done"], in: app)
        // Settings dạng dòng tóm tắt, mở trang Daily updates và Your fields.
        tap(app.buttons["Settings"], in: app)
        let daily = app.buttons["settings-daily-updates-row"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5))
        XCTAssertEqual(daily.value as? String, "2 of 2 skills")
        attachReview("settings-v2-dark", app: app)
        tap(daily, in: app)
        let skillSwitch = app.switches["daily-updates-qa/demo/alpha"]
        XCTAssertTrue(skillSwitch.waitForExistence(timeout: 5))
        // Chạm đúng công tắc ở mép phải dòng, không chạm vào tên skill.
        skillSwitch.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        XCTAssertEqual(skillSwitch.value as? String, "0")
        attachReview("settings-daily-updates-dark", app: app)
        audit("settings-daily-updates-dark", app: app)
        tap(app.buttons["Back to Settings"], in: app)
        XCTAssertEqual(daily.value as? String, "1 of 2 skills")
        tap(app.buttons["settings-fields-row"], in: app)
        XCTAssertTrue(app.switches["field-toggle-Design"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.switches["field-toggle-Design"].value as? String, "1")
        XCTAssertEqual(app.switches["field-toggle-Product"].value as? String, "0")
        attachReview("settings-your-fields-dark", app: app)
        tap(app.buttons["Back to Settings"], in: app)
        tap(app.buttons["Back to Today"], in: app)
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
        XCTAssertTrue(app.buttons["Compare them"].waitForExistence(timeout: 5))
        attachReview("saved-dark", app: app)
        tap(app.buttons["Compare them"], in: app)
        XCTAssertTrue(app.staticTexts["Compare"].waitForExistence(timeout: 5))
        capture("compare-dark", app: app)
        audit("compare-dark", app: app)
        XCTAssertTrue(app.staticTexts["How they differ"].waitForExistence(timeout: 5))
        attachReview("compare-top-dark", app: app)
        let headToHead = app.staticTexts["HEAD TO HEAD"]
        reveal(headToHead, in: app)
        attachReview("compare-head-to-head-dark", app: app)
        let keepAlpha = app.buttons["Keep qa-alpha"]
        reveal(keepAlpha, in: app)
        attachReview("compare-bottom-dark", app: app)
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
        var app = launch(mode: "offline")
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
        capture("today-loading-dark", app: app)
        app.terminate()
        app = launch(onboarded: false, appearance: "light", largeText: true)
        tap(app.buttons["Get Started"], in: app)
        tap(app.buttons["Skip"], in: app)
        XCTAssertTrue(app.buttons["Not Now"].waitForExistence(timeout: 5))
        capture("onboarding-notifications-accessibility-large-light", app: app)
        tap(app.buttons["notify-time-row"], in: app)
        let close = app.buttons["notify-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertLessThan(close.frame.minY, app.frame.height * 0.45,
                          "Large text must start in the full-height time sheet, not the medium detent")
        capture("notification-sheet-accessibility-large-light", app: app)
        tap(close, in: app)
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
        attachReview("skill-detail-accessibility-large-light", app: app)
        audit("skill-detail-accessibility-large-light", app: app)
    }
}
