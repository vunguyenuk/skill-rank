"""Required QA coverage. Run #66 baseline kept; additional visual regression captures are required."""
UI_TESTS = (
    "testOnboardingBackSkipAndNativeTimeSheet",
    "testSavedEmptyLightAndSettingsAppearance",
    "testTodaySearchKeyboardAndDetailSave",
    "testRepeatedUndoRestoresBothSavedItems",
    "testCompareKeepAndUndo",
    "testColdOfflineRetryAndCachedBoard",
    "testVietnameseLanguageAndLegalSettings",
    "testSafetyTipAndUncheckedDetail",
    "testLoadingAndAccessibilityTextSize",
)
UI_SHOTS = (
    "onboarding-fields-dark",
    "onboarding-notifications-dark",
    "notification-sheet-medium-dark",
    "notification-sheet-custom-expanded",
    "saved-empty-light",
    "today-light-matched",
    "settings-light",
    "settings-dark",
    "today-dark-after-appearance",
    "today-search-keyboard",
    "skill-detail-dark",
    "saved-multi-undo-dark",
    "saved-restored-dark",
    "compare-dark",
    "compare-keep-alpha",
    "compare-keep-beta",
    "compare-undo-alpha",
    "compare-undo-beta",
    "today-offline-dark",
    "today-cached-light",
    "today-vietnamese-dark",
    "settings-legal-vietnamese-dark",
    "today-safety-tip-dark",
    "skill-detail-unchecked-dark",
    "today-search-empty-dark",
    "today-loading-dark",
    "onboarding-notifications-accessibility-large-light",
    "notification-sheet-accessibility-large-light",
    "saved-empty-accessibility-large-light",
    "today-accessibility-large-light",
    "skill-detail-light",
    "skill-detail-scrolled-dark",
    "skill-detail-prompts-light",
    "skill-detail-prompts-accessibility-large-light",
    "today-show-more-dark",
    "today-show-all-dark",
    "saved-compare-menu-dark",
    "saved-compare-picker-dark",
)
SMOKE_SHOTS = (
    "welcome-dark",
    "today-dark",
    "skill-detail-dark",
    "saved-compare-hint-dark",
    "compare-dark",
    "compare-bottom-dark",
    "share-card",
)

# Run the same nine methods at real simulator content sizes, not an app-level
# SwiftUI override. The standard loading capture is in the standard-size batch.
AX3_TEST = "testLoadingAndAccessibilityTextSize"
UI_TEST_GROUPS = (
    ("large", tuple(method for method in UI_TESTS if method != AX3_TEST)),
    ("accessibility-extra-large", (AX3_TEST,)),
)
UI_AUDIT_SCREENS = (
    "onboarding-welcome-dark", "onboarding-fields-dark", "saved-empty-light",
    "settings-light", "settings-light-appearance", "today-dark", "skill-detail-dark", "compare-dark", "compare-dark-bottom",
    "skill-detail-accessibility-large-light",
)
UI_AUDIT_GROUPS = ("contrast", "textClipped", "dynamicType", "remaining")


def verify_ui_test_groups(groups=UI_TEST_GROUPS):
    from collections import Counter
    if tuple(size for size, _ in groups) != ("large", "accessibility-extra-large"):
        raise ValueError("Expected exactly the normal and AX3 simulator batches")
    if tuple(groups[1][1]) != (AX3_TEST,):
        raise ValueError("AX3 test must run with the actual AX3 system category")
    if Counter(method for _, methods in groups for method in methods) != Counter(UI_TESTS):
        raise ValueError("Simulator batches must partition all nine methods exactly once")


def verify_ui_test_results(log, expected=UI_TESTS):
    import re
    from collections import Counter
    pattern = r"Test Case '-\[SkillRankUITests\.SkillRankUITests (test\w+)\]' (passed|failed|skipped)"
    results = re.findall(pattern, log)
    if Counter(results) != Counter((method, "passed") for method in expected):
        raise ValueError(f"Required XCTest results missing, duplicate, failed or unexpected: {results}")


def verify_ui_audit_results(log):
    import re
    from collections import Counter
    completed = re.findall(r"(?m)^A11Y-AUDIT complete screen=([\w-]+) group=(\w+)\s*$", log)
    if Counter(completed) != Counter((screen, group) for screen in UI_AUDIT_SCREENS for group in UI_AUDIT_GROUPS):
        raise ValueError(f"All required screen states must complete every audit group exactly once: {completed}")
    if re.search(r"(?m)^A11Y-AUDIT (ISSUE|accepted) ", log):
        raise ValueError("Unresolved accessibility audit finding")
