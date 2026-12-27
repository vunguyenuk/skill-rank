"""Required QA coverage. Changes require explicit review; do not silently drop cases."""
UI_TESTS = (
    "testOnboardingBackSkipAndNativeTimeSheet", "testSavedEmptyLightAndSettingsAppearance",
    "testTodaySearchKeyboardAndDetailSave", "testRepeatedUndoRestoresBothSavedItems",
    "testCompareKeepAndUndo", "testColdOfflineRetryAndCachedBoard",
    "testVietnameseLanguageAndLegalSettings", "testLoadingAndAccessibilityTextSize",
)
UI_SHOTS = (
    "onboarding-fields-dark", "onboarding-notifications-dark",
    "notification-sheet-medium-dark", "notification-sheet-custom-expanded",
    "saved-empty-light", "settings-light", "settings-dark", "today-dark-after-appearance",
    "today-search-keyboard", "skill-detail-dark", "saved-multi-undo-dark",
    "saved-restored-dark", "compare-dark", "today-offline-dark", "today-cached-light",
    "today-loading-dark", "onboarding-notifications-accessibility-large-light",
    "saved-empty-accessibility-large-light",
    "today-vietnamese-dark", "settings-legal-vietnamese-dark",
)
SMOKE_SHOTS = (
    "welcome-dark", "today-dark", "skill-detail-dark", "saved-compare-hint-dark",
    "compare-dark", "compare-bottom-dark", "share-card",
)
